extends RefCounted
## Owns career progression, shop purchases, and the saved state needed to resume a bout.

const Duel = preload("res://game/combat/duel.gd")
const Story = preload("res://game/campaign/story.gd")
const SAVE_VERSION := 2
const HARDCORE_SAVE_VERSION := 3
const SLOT_COUNT := 3
const LEGACY_HAMMER_ID := "bellringer"
const FALLEN_DIR := "user://fallen"
const RETIRED_DIR := "user://retired"
var data: RefCounted
# snapshot holds the starting conditions. active_bout holds the actions played since then.
var state: Dictionary = {}
var slot := 0
var save_error := ""
var _tournament_practice: bool
var _clock_running := false
var _clock_origin_ms := 0

func _init(rules_data: RefCounted, allow_tournament_practice: bool = false) -> void:
	data = rules_data
	_tournament_practice = allow_tournament_practice and OS.is_debug_build()

func path(number: int) -> String:
	return "user://gladiator_%s.json" % number

# Only elapsed time crosses a save boundary. A monotonic clock counts menus,
# loading and pauses independently of frame rate and animation speed.
func _start_clock() -> void:
	_clock_running = slot > 0 and not state.complete and not (is_hardcore() and is_fallen())
	_clock_origin_ms = Time.get_ticks_msec() - int(state.get("elapsed_ms", 0))

func elapsed_ms() -> int:
	if _clock_running:
		return Time.get_ticks_msec() - _clock_origin_ms
	return int(state.get("elapsed_ms", 0))

func _stop_clock() -> void:
	if _clock_running:
		state.elapsed_ms = elapsed_ms()
		_clock_running = false

func leave_career() -> void:
	if _clock_running:
		_stop_clock()
		save()

static func format_time(ms: int) -> String:
	@warning_ignore("integer_division")
	return "%02d:%02d:%02d.%03d" % [ms / 3600000, ms / 60000 % 60, ms / 1000 % 60, ms % 1000]

func read_slot(number: int) -> Dictionary:
	return _read_save(path(number))

func _read_save(file: String) -> Dictionary:
	if not FileAccess.file_exists(file):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not parsed is Dictionary or not parsed.get("stats") is Dictionary:
		return {"invalid": true}
	var hardcore: Variant = parsed.get("hardcore", false)
	if not hardcore is bool or parsed.get("version") != (HARDCORE_SAVE_VERSION if hardcore else SAVE_VERSION):
		return {"invalid": true, "incompatible": true}
	if not parsed.get("loadout") is Dictionary or not parsed.loadout.get("spells") is Array:
		return {"invalid": true}
	if parsed.loadout.has("upgraded_spells") and not parsed.loadout.upgraded_spells is Array:
		return {"invalid": true}
	return parsed

func resume(number: int) -> bool:
	var loaded := read_slot(number)
	if loaded.is_empty() or loaded.get("invalid", false):
		return false
	_clock_running = false
	slot = number
	state = loaded
	# Older saves can lack frozen combat rules or a separate tournament offer. Upgrade them on load.
	var migrated := _migrate_kilnfall()
	if not state.has("active_bout"):
		state.active_bout = {"actions": []} if not state.snapshot.is_empty() and state.outcome.is_empty() else {}
		migrated = true
	elif has_active_bout() and not state.outcome.is_empty():
		# Older saves could start a replay while keeping the original result. Resume from that result.
		state.active_bout = {}
		migrated = true
	if state.pending and not state.has("pending_points"):
		state.pending_points = int(data.rules.points_per_level)
		migrated = true
	if not state.snapshot.is_empty() and not state.snapshot.has("combat"):
		_record_bout_conditions(state.snapshot)
		migrated = true
	if state.get("scouted_bout", {}).get("tournament", false):
		state.scouted_tournament = state.scouted_bout
		state.scouted_bout = {}
		migrated = true
	var spells: Array = state.loadout.spells
	var max_slots: int = data.MAX_SPELL_SLOTS
	if spells.size() > max_slots:
		# Slots removed by the new limit are refunded. An active fight keeps its frozen loadout.
		var upgrades: Array = state.loadout.get("upgraded_spells", [])
		for id in spells.slice(max_slots):
			var item: Dictionary = data.items.get(id, {})
			state.gold += int(item.get("price", 0))
			if id in upgrades:
				state.gold += spell_upgrade_price(item)
				upgrades.erase(id)
		spells.resize(max_slots)
		migrated = true
	if _continue_completed_campaign():
		migrated = true
	if migrated:
		save()
	_start_clock()
	return true

# Migrate references without replacing the stats frozen when a bout began.
func _migrate_kilnfall() -> bool:
	var changed := false
	var owned: Array = state.get("owned", [])
	var index := owned.find(LEGACY_HAMMER_ID)
	if index >= 0:
		owned[index] = "kilnfall"
		changed = true
	var fighters: Array = state.snapshot.get("fighters", []).duplicate()
	for key in ["scouted_bout", "scouted_tournament"]:
		fighters.append(state.get(key, {}).get("rival", {}))
	fighters.append(state)
	var equipment: Dictionary = state.snapshot.get("equipment", {})
	if equipment.has(LEGACY_HAMMER_ID):
		equipment.kilnfall = equipment[LEGACY_HAMMER_ID]
		equipment.erase(LEGACY_HAMMER_ID)
		fighters.append({"weapon": equipment.kilnfall})
		changed = true
	for fighter in fighters:
		if fighter.get("loadout", {}).get("weapon") == LEGACY_HAMMER_ID:
			fighter.loadout.weapon = "kilnfall"
			changed = true
		if fighter.get("weapon", {}).get("id") == LEGACY_HAMMER_ID:
			fighter.weapon.id = "kilnfall"
			fighter.weapon.name = "Kilnfall"
			changed = true
	return changed

func _continue_completed_campaign() -> bool:
	if not state.complete or is_fallen() or has_active_bout() or arena_index() + 1 >= data.arenas.size():
		return false
	# A champion can continue when a new arena is appended to the campaign.
	var entry_xp: int = int(data.rules.xp_levels[int(arena().cap)])
	state.arena += 1
	state.xp = maxi(int(state.xp), entry_xp)
	state.complete = false
	state.tournament = 0
	state.scouted_bout = {}
	state.scouted_tournament = {}
	_queue_journey(Story.arena_id(arena_index()))
	consider_level_up()
	return true

func slot_revision(number: int) -> String:
	return FileAccess.get_sha256(path(number)) if FileAccess.file_exists(path(number)) else ""

func create(number: int, name: String, skin: int, hair: int, stats: Dictionary, replace_revision: String = "",
		hardcore: bool = false, speed_run: bool = false) -> bool:
	# Match the slot to the revision the player confirmed before replacing it.
	if number >= 1 and FileAccess.file_exists(path(number)):
		var revision := slot_revision(number)
		if revision.is_empty() or revision != replace_revision:
			save_error = "This slot changed. Choose Replace save again."
			return false
		if not _archive_save(number, revision):
			return false
	var previous_slot := slot
	var previous_state := state
	var was_running := _clock_running
	_clock_running = false
	slot = number
	state = {
		"version": HARDCORE_SAVE_VERSION if hardcore else SAVE_VERSION,
		"name": name, "skin": skin, "hair": hair, "stats": stats.duplicate(), "hardcore": hardcore,
		"speed_run": speed_run, "elapsed_ms": 0,
		"career_id": Crypto.new().generate_random_bytes(16).hex_encode() if number >= 1 else "",
		"level": 1, "xp": 0, "gold": int(data.rules.starting_gold), "arena": 0, "complete": false, "revivals": 0,
		"pending": false, "pending_points": 0, "tournament": 0, "bouts": 0, "snapshot": {}, "outcome": {}, "active_bout": {},
		"scouted_bout": {}, "scouted_tournament": {}, "tournament_seed": "", "fallen": false,
		"owned": [data.rules.starter_weapon],
		"loadout": {"weapon": data.rules.starter_weapon, "armor": data.rules.opening_armour.duplicate(), "spells": [], "draught": ""},
	}
	_queue_journey(Story.arena_id(0))
	for item in state.loadout.armor.values():
		state.owned.append(item)
	save()
	if not save_error.is_empty():
		slot = previous_slot
		state = previous_state
		_clock_running = was_running
		return false
	_start_clock()
	return true

func _archive_save(number: int, fingerprint: String) -> bool:
	var source := ProjectSettings.globalize_path(path(number))
	var directory := ProjectSettings.globalize_path(FALLEN_DIR if read_slot(number).get("fallen", false) else RETIRED_DIR)
	var destination := directory.path_join("gladiator_%d_%s.json" % [number, fingerprint])
	if not fingerprint.is_empty() and FileAccess.file_exists(destination) and FileAccess.get_sha256(destination) == fingerprint:
		return true
	if (fingerprint.is_empty() or DirAccess.make_dir_recursive_absolute(directory) != OK
			or DirAccess.copy_absolute(source, destination) != OK or FileAccess.get_sha256(destination) != fingerprint):
		save_error = "Couldn't archive the previous save."
		return false
	return true

func hall_of_fame() -> Array[Dictionary]:
	var scores: Array[Dictionary] = []
	var seen := {}
	for number in range(1, SLOT_COUNT + 1):
		_add_record(path(number), false, seen, scores)
	for directory in [FALLEN_DIR, RETIRED_DIR]:
		var archive := DirAccess.open(directory)
		if archive == null:
			continue
		for file in archive.get_files():
			if file.ends_with(".json"):
				_add_record(directory.path_join(file), true, seen, scores)
	scores.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		var left_hardcore_clear: bool = left.hardcore and left.status == "Champion"
		var right_hardcore_clear: bool = right.hardcore and right.status == "Champion"
		if left_hardcore_clear != right_hardcore_clear:
			return left_hardcore_clear
		if left.crowns != right.crowns:
			return left.crowns > right.crowns
		if left.crowns > 0 and left.hardcore != right.hardcore:
			return left.hardcore
		if left.level != right.level:
			return left.level > right.level
		if left.revivals != right.revivals:
			return left.revivals < right.revivals
		# A missing clock is never a faster run. Only compare speed for completed careers.
		if (left.elapsed_ms >= 0) != (right.elapsed_ms >= 0):
			return left.elapsed_ms >= 0
		if left.status == "Champion" and right.status == "Champion" and left.elapsed_ms != right.elapsed_ms:
			return left.elapsed_ms < right.elapsed_ms
		if left.xp != right.xp:
			return left.xp > right.xp
		return left.name.naturalnocasecmp_to(right.name) < 0)
	return scores

static func fastest_times(records: Array) -> Array:
	var finishers := records.filter(func(record: Dictionary) -> bool:
		return record.status == "Champion" and record.get("elapsed_ms", 0) > 0 \
			and not record.get("used_training", false) and not record.get("custom_balance", false))
	finishers.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		if left.elapsed_ms != right.elapsed_ms:
			return left.elapsed_ms < right.elapsed_ms
		return left.name.naturalnocasecmp_to(right.name) < 0)
	return finishers

func _add_record(file: String, archived: bool, seen: Dictionary, scores: Array[Dictionary]) -> void:
	var saved := _read_save(file)
	if saved.is_empty() or saved.get("invalid", false):
		return
	var career: String = saved.get("career_id", "")
	if career.is_empty():
		career = FileAccess.get_sha256(file)
	if seen.has(career):
		return
	seen[career] = true
	var complete := bool(saved.get("complete", false))
	var status := "Retired" if archived else "Active"
	if complete:
		status = "Champion"
	elif saved.get("fallen", false):
		status = "Fallen"
	# Both choices at creation store speed_run. Older careers lack the field
	# and only have partial timing, even after their first timed save.
	var elapsed := int(saved.get("elapsed_ms", -1)) if saved.has("speed_run") else -1
	# Only bonus training writes this key. It remains after the last point is spent.
	var used_training := saved.has("training_points")
	var loadout: Dictionary = saved.loadout
	if loadout.get("weapon") == LEGACY_HAMMER_ID:
		loadout.weapon = "kilnfall"
	scores.append({"name": str(saved.get("name", "Gladiator")), "level": int(saved.get("level", 1)),
		"xp": int(saved.get("xp", 0)), "crowns": int(saved.get("arena", 0)) + int(complete), "status": status,
		"elapsed_ms": elapsed, "used_training": used_training,
		"custom_balance": saved.get("custom_balance", false),
		"stats": data.stats_empty().merged(saved.stats, true), "loadout": loadout,
		"skin": int(saved.get("skin", 0)), "hair": int(saved.get("hair", 0)),
		"revivals": int(saved.get("revivals", 0)), "hardcore": bool(saved.get("hardcore", false))})

## Write a temporary file beside the slot, then rename it after the write succeeds.
## Slot zero is in memory so campaign sims never write player saves.
func save() -> void:
	if slot < 1:
		return
	# Keep the flag if the player switches back to bundled rules before finishing.
	if data.custom_balance and not state.complete:
		state.custom_balance = true
	if _clock_running:
		state.elapsed_ms = elapsed_ms()
	var destination := path(slot)
	var temp := "%s.%d.tmp" % [destination, OS.get_process_id()]
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		save_error = "Couldn't open the save file."
		return
	var stored := file.store_string(JSON.stringify(state))
	file.flush()
	var write_error := file.get_error()
	file.close()
	if not stored or write_error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		save_error = "Couldn't write the save file."
		return
	var code := DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(destination))
	save_error = "" if code == OK else "Couldn't update the save file (%s)." % code

func arena_index() -> int:
	return int(state.arena)

func arena() -> Dictionary:
	return data.arenas[arena_index()]

## A journey is saved with the victory. It never grants rewards or changes combat rules.
## Missing fields on older careers mean there is no historical scene to replay.
func pending_journey() -> Dictionary:
	if state.is_empty() or is_fallen() or has_active_bout():
		return {}
	var journey: Dictionary = state.get("journey", {})
	if journey.is_empty() or Story.chapter(str(journey.get("id", ""))).is_empty():
		return {}
	return journey

func _queue_journey(id: String) -> void:
	if not Story.chapter(id).is_empty():
		state.journey = {"id": id, "section": 0}

func advance_journey(id: String, section: int, skip: bool = false) -> bool:
	var pending := pending_journey()
	if pending.is_empty() or pending.id != id or int(pending.section) != section:
		return false
	var previous := state
	state = state.duplicate()
	if skip or section + 1 >= Story.chapter(id).sections.size():
		state.journey = {}
	else:
		state.journey = {"id": id, "section": section + 1}
	save()
	if not save_error.is_empty():
		state = previous
		return false
	return true

func is_fallen() -> bool:
	return state.get("fallen", false)

func is_hardcore() -> bool:
	return state.get("hardcore", false)

func is_speed_run() -> bool:
	return state.get("speed_run", false)

static func can_revive(saved: Dictionary) -> bool:
	return (not saved.get("hardcore", false) and saved.get("fallen", false) and saved.get("outcome", {}).get("fallen", false)
		and saved.get("snapshot", {}).get("tournament", false) and saved.get("active_bout", {}).is_empty())

func revive(fight_seed: int) -> Dictionary:
	if not can_revive(state):
		return {}
	var previous := state
	state = previous.duplicate()
	state.snapshot = previous.snapshot.duplicate(true)
	state.snapshot.seed = str(fight_seed)
	state.active_bout = {"actions": []}
	state.outcome = {}
	state.fallen = false
	state.revivals = int(previous.get("revivals", 0)) + 1
	save()
	if not save_error.is_empty():
		state = previous
		return {}
	return state.snapshot.duplicate(true)

func can_tournament() -> bool:
	return not is_fallen() and state.level >= arena().cap and not state.pending and not state.complete

func tournament_in_progress() -> bool:
	if state.is_empty() or is_fallen() or state.complete:
		return false
	return int(state.tournament) > 0 or (has_active_bout() and state.snapshot.get("tournament", false))

func scouted_bout(tournament: bool = false) -> Dictionary:
	var offer: Dictionary = state.get("scouted_tournament" if tournament else "scouted_bout", {})
	if offer.is_empty():
		return offer
	# The scout locks the rival and their loadout. Resolve gear stats from the current
	# balance profile until the player enters and the bout freezes those stats.
	var updated := offer.duplicate(true)
	var rival: Dictionary = updated.rival
	rival.merge(data.fighter(rival.name, rival.stats, rival.loadout, rival.style), true)
	return updated

func can_scout(tournament: bool) -> bool:
	return (not is_fallen() and not has_active_bout() and not state.pending
		and (can_tournament() if tournament else not tournament_in_progress()))

func win_gold(arena_number: int, tournament: bool = false) -> int:
	var venue: Dictionary = data.arenas[arena_number]
	var reward: float = venue.gold + state.stats.Charisma * data.rules.gold_per_charisma
	if not tournament and state.level >= venue.cap:
		reward *= data.rules.capped_gold_multiplier
	return roundi(reward)

func regular_win_xp() -> int:
	if state.level >= arena().cap:
		return 0
	return mini(int(arena().xp), maxi(0, _xp_cap() - int(state.xp)))

func _xp_cap() -> int:
	return int(data.rules.xp_levels[int(arena().cap) - 1])

func purchase(item: Dictionary, slot_index: int = -1) -> String:
	if is_fallen():
		return "This gladiator has fallen."
	if tournament_in_progress():
		return "Finish the tournament before shopping."
	var reason: String = data.lock_reason(state, item)
	if not reason.is_empty():
		return reason
	if has_active_bout():
		return "Finish the current bout before shopping."
	if item.kind in ["spell", "enchant"]:
		return _prepare_spell(item, slot_index)
	if item.id not in state.owned:
		if state.gold < item.price:
			return "Not enough gold."
		state.gold -= int(item.price)
		state.owned.append(item.id)
	match item.kind:
		"armor": state.loadout.armor[item.slot] = item.id
		"weapon": state.loadout.weapon = item.id
		"potion": state.loadout.draught = item.id
	save()
	return ""

func _prepare_spell(item: Dictionary, slot_index: int) -> String:
	if not data.is_prepared_spell(item):
		return "This spell is no longer stocked."
	var spells: Array = state.loadout.spells
	if item.id in spells:
		return ""
	var capacity: int = data.spell_slots(int(state.stats.Magic))
	if slot_index < 0:
		slot_index = spells.find("")
		if slot_index < 0:
			slot_index = spells.size()
	if slot_index >= capacity:
		return "Choose a prepared slot to replace."
	if state.gold < item.price:
		return "Not enough gold."
	var upgrades: Array = state.loadout.get("upgraded_spells", []).duplicate()
	spells = spells.duplicate()
	while spells.size() <= slot_index:
		spells.append("")
	upgrades.erase(spells[slot_index])
	spells[slot_index] = item.id
	return _save_spell_loadout(spells, upgrades, int(item.price))

static func spell_upgrade_price(item: Dictionary) -> int:
	return ceili(float(item.get("price", 0)) * 0.5)

func spell_is_upgraded(id: String) -> bool:
	return id in state.get("loadout", {}).get("upgraded_spells", [])

func upgrade_spell(id: String) -> String:
	if state.is_empty():
		return "Start a career before buying a second cast."
	if is_fallen() or tournament_in_progress() or has_active_bout():
		return "Finish the current bout or tournament before changing spells."
	var spells: Array = state.loadout.spells
	var item: Dictionary = data.items.get(id, {})
	if not data.is_prepared_spell(item) or id not in spells.slice(0, data.spell_slots(int(state.stats.Magic))):
		return "Prepare this spell before buying a second cast."
	if spell_is_upgraded(id):
		return ""
	var price := spell_upgrade_price(item)
	if state.gold < price:
		return "Not enough gold."
	return _save_spell_loadout(spells, state.loadout.get("upgraded_spells", []) + [id], price)

func clear_spell(slot_index: int) -> String:
	if is_fallen() or tournament_in_progress() or has_active_bout():
		return "Finish the current bout or tournament before changing spells."
	var spells: Array = state.loadout.spells
	if slot_index < 0 or slot_index >= spells.size():
		return ""
	var upgrades: Array = state.loadout.get("upgraded_spells", []).duplicate()
	spells = spells.duplicate()
	upgrades.erase(spells[slot_index])
	spells[slot_index] = ""
	return _save_spell_loadout(spells, upgrades, 0)

func _save_spell_loadout(spells: Array, upgrades: Array, price: int) -> String:
	var previous: Dictionary = state.loadout
	var gold: int = int(state.gold)
	state.loadout = previous.duplicate()
	state.loadout.spells = spells
	state.loadout.upgraded_spells = upgrades
	state.gold -= price
	save()
	if not save_error.is_empty():
		state.loadout = previous
		state.gold = gold
	return save_error

func scout_bout(tournament: bool, seed_value: int) -> Dictionary:
	if not can_scout(tournament):
		return {}
	var scout_key := "scouted_tournament" if tournament else "scouted_bout"
	var offer := scouted_bout(tournament)
	if not offer.is_empty():
		return offer.duplicate(true)
	var round_index := -1
	var round_count: int = arena().tournament.size()
	var previous_seed: String = state.get("tournament_seed", "")
	# Scout generation and turn resolution use different seeds.
	# Tournament opponents derive their seed from the saved tournament, arena, and round.
	var opponent_seed := seed_value ^ 0x5619b1e5
	if tournament:
		if previous_seed.is_empty():
			state.tournament_seed = str(seed_value)
		round_index = mini(int(state.tournament), round_count - 1)
		opponent_seed = int(state.tournament_seed) ^ ((arena_index() + 1) * 0x9e3779b9) ^ ((round_index + 1) * 0x85ebca6b)
	var rival: Dictionary = data.generate_opponent(int(state.level), arena_index(), opponent_seed, round_index)
	state[scout_key] = {
		"tournament": tournament, "round": round_index, "round_count": round_count,
		"seed": str(seed_value), "opponent_seed": str(opponent_seed), "rival": rival,
	}
	save()
	if not save_error.is_empty():
		state[scout_key] = {}
		state.tournament_seed = previous_seed
		return {}
	return scouted_bout(tournament).duplicate(true)

func start_bout(tournament: bool, fight_seed: int) -> Dictionary:
	var offer := scout_bout(tournament, fight_seed)
	if offer.is_empty():
		return {}
	var previous_snapshot: Dictionary = state.snapshot
	var previous_outcome: Dictionary = state.outcome
	var scout_key := "scouted_tournament" if tournament else "scouted_bout"
	var left: Dictionary = data.fighter(state.name, state.stats, state.loadout)
	var right: Dictionary = offer.rival
	state.snapshot = {"fighters": [left, right], "seed": offer.seed, "opponent_seed": offer.opponent_seed,
		"arena": arena_index(), "tournament": tournament, "opponent": right.name}
	_record_bout_conditions(state.snapshot)
	var lethal := tournament or is_hardcore()
	state.snapshot.combat.regular_bout = not lethal
	state.snapshot.rewards.tournament_size = offer.round_count
	state.snapshot.rewards.lethal_defeat = lethal
	state.outcome = {}
	state.active_bout = {"actions": []}
	state[scout_key] = {}
	save()
	if not save_error.is_empty():
		state.snapshot = previous_snapshot
		state.outcome = previous_outcome
		state.active_bout = {}
		state[scout_key] = offer
		return {}
	return state.snapshot.duplicate(true)

## Freeze rules, rewards, and equipment so balance edits apply to future bouts.
func _record_bout_conditions(snapshot: Dictionary) -> void:
	var event_arena: Dictionary = data.arenas[int(snapshot.arena)]
	snapshot.arena_name = event_arena.name
	snapshot.combat = {"rules": data.rules.duplicate(true), "moves": data.moves.duplicate(), "distances": data.distances.duplicate()}
	snapshot.rewards = {
		"win_gold": win_gold(int(snapshot.arena), snapshot.tournament), "win_xp": int(event_arena.xp),
		"loss_gold": int(data.rules.loss_gold),
		"tournament_size": event_arena.tournament.size(),
	}
	snapshot.equipment = {}
	for fighter in snapshot.fighters:
		var gear: Dictionary = fighter.loadout
		var ids: Array = gear.get("armor", {}).values()
		ids.append(gear.get("weapon", ""))
		ids.append_array(gear.get("spells", []))
		for id in ids:
			if data.items.has(id):
				snapshot.equipment[id] = data.items[id].duplicate()
		for kind in ["weapon", "spell", "reserve_spell"]:
			var item: Dictionary = fighter.get(kind, {})
			if not item.is_empty():
				snapshot.equipment[item.id] = item.duplicate()

func has_active_bout() -> bool:
	return not state.active_bout.is_empty()

## Rebuild the starting duel and play back its saved actions to restore its RNG state.
func open_bout(snapshot: Dictionary) -> RefCounted:
	var bout := Duel.new(data, snapshot.fighters[0], snapshot.fighters[1], int(snapshot.seed), -1, snapshot.combat)
	bout.defender_wins_ties = true
	return bout if bout.restore_history(state.active_bout.get("actions", [])) else null

func record_turn(action: String, winner: int) -> Dictionary:
	if winner != -2:
		return settle(winner)
	state.active_bout.actions.append(action)
	save()
	return {}

func points_to_allocate() -> int:
	return int(state.pending_points)

func allows_bonus_training() -> bool:
	return not state.is_empty() and not is_hardcore() and not is_speed_run()

func training_points() -> int:
	return int(state.get("training_points", 0)) if allows_bonus_training() else 0

func grant_training(points: int, gold: int) -> bool:
	if not allows_bonus_training() or is_fallen() or has_active_bout() or points < 1 or gold < 0:
		return false
	return _save_training(training_points() + points, int(state.gold) + gold, state.stats)

func train(allocation: Dictionary) -> bool:
	if state.is_empty() or is_fallen() or has_active_bout():
		return false
	var stats: Dictionary = state.stats.duplicate()
	var spent := 0
	for stat in data.STATS:
		var points := int(allocation.get(stat, 0))
		if points < 0:
			return false
		stats[stat] += points
		spent += points
	if spent < 1 or spent > training_points():
		return false
	return _save_training(training_points() - spent, int(state.gold), stats)

# Keep training separate from XP, including any pending points from a level-up.
func _save_training(points: int, gold: int, stats: Dictionary) -> bool:
	var previous := state
	state = state.duplicate()
	state.training_points = points
	state.gold = gold
	state.stats = stats
	save()
	if not save_error.is_empty():
		state = previous
		return false
	return true

func confirm_points(allocation: Dictionary) -> bool:
	if is_fallen() or not state.pending:
		return false
	var count := 0
	for stat in data.STATS:
		var points := int(allocation.get(stat, -1))
		if points < 0:
			return false
		count += points
	if count != points_to_allocate():
		return false
	for stat in data.STATS:
		state.stats[stat] += int(allocation[stat])
	state.level += 1
	state.pending = false
	consider_level_up()
	save()
	return true

func consider_level_up() -> void:
	var level := int(state.level)
	state.pending = not is_fallen() and level < int(arena().cap) and state.xp >= data.rules.xp_levels[level]
	state.pending_points = int(data.rules.points_per_level) if state.pending else 0

func settle(winner: int) -> Dictionary:
	if state.snapshot.is_empty():
		return {"winner": winner, "gold": 0, "xp": 0}
	# An already settled bout can be queried again without granting its rewards twice.
	if not has_active_bout():
		return state.outcome.duplicate(true)
	var snapshot: Dictionary = state.snapshot
	var previous_arena := int(snapshot.arena)
	var rewards: Dictionary = snapshot.rewards
	var winning := winner == 0
	# Use this session's practice policy even when the bout began in another build.
	var practice_defeat: bool = not winning and snapshot.tournament and _tournament_practice and not is_hardcore()
	var earned_gold := 0
	var earned_xp := 0
	if winning:
		earned_gold = int(rewards.win_gold)
		if state.level < arena().cap:
			earned_xp = int(rewards.win_xp)
		if snapshot.tournament:
			state.tournament += 1
			if state.tournament >= int(rewards.tournament_size):
				state.tournament = 0
				if previous_arena + 1 < data.arenas.size():
					state.arena += 1
					state.scouted_bout = {}
					var next_level_xp := int(data.rules.xp_levels[int(data.arenas[previous_arena].cap)])
					earned_xp = maxi(int(rewards.win_xp), next_level_xp - int(state.xp))
				else:
					state.complete = true
	elif not practice_defeat:
		if is_hardcore() or rewards.get("lethal_defeat", false):
			state.fallen = true
			state.scouted_bout = {}
			state.scouted_tournament = {}
		else:
			earned_gold = -mini(int(state.gold), int(rewards.loss_gold))
	if not snapshot.tournament:
		state.bouts += 1
	state.gold += earned_gold
	var previous_xp := int(state.xp)
	earned_xp = mini(earned_xp, maxi(0, _xp_cap() - previous_xp))
	state.xp += earned_xp
	consider_level_up()
	state.outcome = {"winner": winner, "gold": earned_gold, "xp": earned_xp,
		"unlocked": int(state.arena) > previous_arena, "complete": snapshot.tournament and state.complete,
		"fallen": is_fallen(), "practice_defeat": practice_defeat}
	state.active_bout = {}
	if winning and snapshot.tournament and (int(state.arena) > previous_arena or state.complete):
		_queue_journey("ending" if state.complete else Story.arena_id(arena_index()))
	if _continue_completed_campaign():
		state.outcome.unlocked = true
		state.outcome.complete = false
	if state.complete or (is_hardcore() and is_fallen()):
		_stop_clock()
	save()
	return state.outcome.duplicate(true)
