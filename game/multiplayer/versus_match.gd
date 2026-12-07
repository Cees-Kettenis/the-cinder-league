extends RefCounted
## Owns the lobby and duel state. A transport supplies the sender's seat, never the request.

const Data = preload("res://game/catalog/data.gd")
const Duel = preload("res://game/combat/duel.gd")
const VERSION := 5
const RANDOM_ARENA := -1
const PRESETS := {
	"weapon": "Weapon", "guard": "Guard", "mage": "Mage", "hybrid": "Hybrid",
	"fast_melee": "Skirmisher", "brute": "Brute", "charisma": "Taunter",
}
const BUILD_TIME := 120_000
const TOSS_TIME := 30_000
const REMATCH_TIME := 30_000

enum Phase { LOBBY, SETUP, TOSS, FIGHT, RESULT, CLOSED }

var data: Data
var league: int
var level_cap: int:
	get: return int(data.rules.arena_caps[league])
var phase := Phase.LOBBY
var names: Array[String] = ["", ""]
var builds: Array[Dictionary] = [{}, {}]
var ready: Array[bool] = [false, false]
var votes: Array[bool] = [false, false]
var bout: Duel
var match_id := ""
var deadline := 0
var turn_token := ""
var first_side := -1
var toss_winner := -1
var arena := -1
var _arena_preference: int
var compatibility: String
var _crypto := Crypto.new()
var _loaded: Array[bool] = [false, false]

func _init(catalog: Data, league_index: int = -1, arena_preference: int = RANDOM_ARENA) -> void:
	data = catalog
	league = data.arenas.size() - 1 if league_index == -1 else league_index
	_arena_preference = arena_preference
	compatibility = (str(VERSION) + ":" + Engine.get_version_info().string + ":" + JSON.stringify(data.profile)).sha256_text()

func budget() -> int:
	return int(data.rules.starting_points + (level_cap - 1) * data.rules.points_per_level)

func preset(style: String) -> Dictionary:
	var stats := data.build_stats(style, budget())
	return {"stats": stats, "gear": data.eligible_loadout(level_cap, stats, style)}

func open_lobby(host_name: String) -> void:
	names[0] = host_name
	builds[0] = preset("hybrid")
	_select_arena()

func admit_guest(guest_name: String) -> void:
	names[1] = guest_name
	_begin_setup()

static func whole(value: Variant, minimum: int, maximum: int) -> bool:
	return (value is int or value is float) and value >= minimum and value <= maximum and value == floorf(value)

static func short_text(value: Variant, limit: int) -> bool:
	if not value is String or value.is_empty() or value != value.strip_edges() or value.length() > limit:
		return false
	for index in value.length():
		var code: int = value.unicode_at(index)
		if code < 32 or code == 127:
			return false
	return true

func _eligible(id: Variant, kind: String, player: Dictionary, slot: String = "") -> bool:
	if not short_text(id, 64):
		return false
	var item: Dictionary = data.items.get(id, {})
	if item.is_empty() or item.get("retired", false):
		return false
	if kind == "spell":
		if not data.is_prepared_spell(item):
			return false
	elif item.kind != kind or (kind == "armor" and item.slot != slot):
		return false
	return data.lock_reason(player, item).is_empty()

func build_error(build: Variant) -> String:
	if not build is Dictionary or build.size() != 2 or not build.get("stats") is Dictionary or not build.get("gear") is Dictionary:
		return "Invalid build."
	var stats: Dictionary = build.stats
	var total := budget()
	if stats.size() != Data.STATS.size():
		return "Invalid attributes."
	for stat in Data.STATS:
		if not whole(stats.get(stat), 0, budget()):
			return "Invalid attribute points."
		total -= int(stats[stat])
	if total != 0:
		return "Spend all %d attribute points." % budget()
	var gear: Dictionary = build.gear
	var player := {"level": level_cap, "stats": stats}
	if gear.size() != 4 or not _eligible(gear.get("weapon"), "weapon", player):
		return "Choose an eligible weapon."
	var armor: Variant = gear.get("armor")
	if not armor is Dictionary or armor.size() > Data.SLOTS.size():
		return "Invalid armor."
	for slot in armor:
		if slot not in Data.SLOTS or not _eligible(armor[slot], "armor", player, slot):
			return "Invalid equipment for the %s armor slot." % slot
	var spells: Variant = gear.get("spells")
	if not spells is Array or spells.size() > data.spell_slots(int(stats.Magic)):
		return "Too many prepared spells."
	var seen := {}
	for id in spells:
		if not _eligible(id, "spell", player) or seen.has(id):
			return "Prepare only eligible spells, once each."
		seen[id] = true
	var potion: Variant = gear.get("draught")
	if potion != "" and not _eligible(potion, "potion", player):
		return "Choose one eligible potion."
	return ""

func snapshot(seat: int, now: int) -> Dictionary:
	return {"phase": phase, "names": names.duplicate(), "ready": ready.duplicate(), "votes": votes.duplicate(),
		"seat": seat, "match": match_id, "league": league, "arena": arena, "build": builds[seat].duplicate(true),
		"seconds": ceili(maxf(0, deadline - now) / 1000.0), "winner": bout.winner if bout != null else -2,
		"token": turn_token if phase == Phase.FIGHT and bout.active == seat else "", "first": first_side,
		"turn": bout.turn if bout != null else 0}

func tick(now: int) -> bool:
	if deadline == 0 or now < deadline:
		return false
	if phase == Phase.SETUP:
		_open_arena(now)
	elif phase == Phase.TOSS:
		_start_fight(toss_winner)
	elif phase == Phase.RESULT:
		phase = Phase.CLOSED
	return true

func _begin_setup() -> void:
	# The waiting lobby has already picked the first arena. Rematches pick before setup.
	if arena < 0 or phase == Phase.RESULT:
		_select_arena()
	match_id = _crypto.generate_random_bytes(16).hex_encode()
	bout = null
	deadline = 0
	first_side = -1
	toss_winner = -1
	_loaded.assign([false, false])
	ready.assign([false, false])
	votes.assign([false, false])
	for index in 2:
		if builds[index].is_empty():
			builds[index] = preset("hybrid")
	phase = Phase.SETUP

func _open_arena(now: int) -> void:
	# Recheck the complete loadouts even when Ready has already validated them.
	for build in builds:
		if not build_error(build).is_empty():
			phase = Phase.CLOSED
			return
	var left := data.fighter(names[0], builds[0].stats, builds[0].gear)
	var right := data.fighter(names[1], builds[1].stats, builds[1].gear)
	bout = Duel.new(data, left, right, 0)
	toss_winner = _crypto.generate_random_bytes(1)[0] & 1
	deadline = now + TOSS_TIME
	phase = Phase.TOSS

func _select_arena() -> void:
	if _arena_preference != RANDOM_ARENA:
		arena = _arena_preference
		return
	# Draw from the full catalog and avoid repeating a venue on random rematches.
	var arena_count := data.arenas.size()
	if arena >= 0 and arena_count > 1:
		var pick := randi_range(0, arena_count - 2)
		arena = pick + int(pick >= arena)
	else:
		arena = randi_range(0, arena_count - 1)

func _start_fight(starter: int) -> void:
	first_side = starter
	bout.active = starter
	turn_token = _crypto.generate_random_bytes(16).hex_encode()
	deadline = 0
	phase = Phase.FIGHT

func request(seat: int, command: Dictionary, now: int) -> Dictionary:
	if seat < 0 or seat >= names.size() or names[seat].is_empty():
		return {"error": "No seat assigned."}
	var type: Variant = command.get("type")
	if not type is String:
		return {"error": "Unknown request."}
	if type == "leave" and command.size() == 1:
		phase = Phase.CLOSED
		return {}
	if command.get("match") != match_id or match_id.is_empty():
		return {"error": "That match has ended."}
	if phase == Phase.SETUP and (deadline == 0 or now < deadline):
		match type:
			"loaded":
				if command.size() == 2 and not _loaded[seat]:
					_loaded[seat] = true
					if _loaded[0] and _loaded[1]:
						deadline = now + BUILD_TIME
					return {}
			"build", "ready":
				if command.size() == 3 and not ready[seat] and deadline > 0:
					var error := build_error(command.get("build"))
					if not error.is_empty():
						return {"error": error}
					builds[seat] = command.build.duplicate(true)
					if type == "ready":
						ready[seat] = true
						if ready[0] and ready[1]:
							_open_arena(now)
					return {}
	if phase == Phase.TOSS and type == "choose_first" and command.size() == 3 and now < deadline:
		if seat != toss_winner or not whole(command.get("first"), 0, 1):
			return {"error": "Only the coin toss winner can choose who starts."}
		_start_fight(int(command.first))
		return {}
	if phase == Phase.FIGHT and type == "turn" and command.size() == 4:
		if seat != bout.active or command.get("token") != turn_token:
			return {"error": "That turn is no longer available."}
		var action: Variant = command.get("action")
		if not short_text(action, 24) or action not in Duel.ACTIONS and action not in Duel.spell_actions(bout.fighters[seat]):
			return {"error": "Unknown combat action."}
		var reason := bout.reason(action)
		if not reason.is_empty():
			return {"error": reason}
		# Reveal the random seed only after resolving this move. The client replays it locally to animate the outcome.
		var seed_value := _crypto.generate_random_bytes(4).decode_u32(0)
		bout.random.seed = seed_value
		bout.act(action)
		turn_token = _crypto.generate_random_bytes(16).hex_encode()
		if bout.winner != -2:
			phase = Phase.RESULT
			deadline = now + REMATCH_TIME
			turn_token = ""
		return {"action": action, "seed": seed_value, "turn": bout.turn, "match": match_id, "check": turn_checksum(bout)}
	if phase == Phase.RESULT and type == "vote" and command.size() == 3 and now < deadline and command.get("yes") is bool:
		if not command.yes:
			phase = Phase.CLOSED
		elif not votes[seat]:
			votes[seat] = true
			if votes[0] and votes[1]:
				_begin_setup()
		return {}
	return {"error": "That request is unavailable right now."}

static func turn_checksum(duel: Duel) -> String:
	# Compare the replayed combat state without shipping fighter dictionaries from a peer.
	var result: Array = [duel.turn, duel.active, duel.winner, duel.positions]
	for fighter: Dictionary in duel.fighters:
		result.append([int(fighter.hp), int(fighter.armor), int(fighter.energy), int(fighter.potions),
			fighter.guarding, fighter.exposed, fighter.provoked, fighter.spent_slots,
			int(fighter.magic_shield), int(fighter.enchant_hits), int(fighter.enchant_damage)])
	return JSON.stringify(result).sha256_text()

func opening() -> Dictionary:
	return {"match": match_id, "names": names.duplicate(), "builds": builds.duplicate(true), "arena": arena, "toss": toss_winner}

func make_view(opening_state: Dictionary) -> Duel:
	if (opening_state.size() != 5 or not short_text(opening_state.get("match"), 32)
			or not whole(opening_state.get("arena"), 0, data.arenas.size() - 1) or not whole(opening_state.get("toss"), 0, 1)):
		return null
	var fighters: Array[Dictionary] = []
	var labels: Variant = opening_state.get("names")
	var loadouts: Variant = opening_state.get("builds")
	if not labels is Array or labels.size() != 2 or not loadouts is Array or loadouts.size() != 2:
		return null
	for index in 2:
		if not short_text(labels[index], 24) or not build_error(loadouts[index]).is_empty():
			return null
		fighters.append(data.fighter(labels[index], loadouts[index].stats, loadouts[index].gear))
	return Duel.new(data, fighters[0], fighters[1], 0)
