extends RefCounted
## Runs seeded matchups and full careers using the same rules as live play.

const Duel = preload("res://game/combat/duel.gd")
const Campaign = preload("res://game/campaign/campaign.gd")
const PlayerPolicy = preload("res://game/simulation/player_policy.gd")
const BENCHMARK_BUILDS := ["weapon", "guard", "mage", "skirmish", "charisma", "hybrid", "brute", "fast_melee"]
const STYLES: Array[String] = ["weapon", "guard", "mage", "skirmish", "charisma", "hybrid", "all_attack", "brute",
	"keepaway_mage", "melee_hunter", "adaptive_hybrid", "fast_melee"]
const BUILD_PRESETS := {"keepaway_mage": "mage", "melee_hunter": "weapon", "adaptive_hybrid": "hybrid"}
var data: RefCounted

func _init(rules_data: RefCounted) -> void:
	data = rules_data

func batch(left: String, right: String, level: int, start_seed: int, count: int, options: Dictionary = {}) -> Dictionary:
	var skill: String = options.get("skill", "classic")
	if skill not in PlayerPolicy.SKILLS:
		return {"error": "Unknown skill: " + skill}
	var points := int(data.rules.starting_points + (level - 1) * data.rules.points_per_level)
	var problem := _validate_scenario(options, level, points)
	if not problem.is_empty():
		return {"error": problem}
	var left_build: String = BUILD_PRESETS.get(left, left)
	var right_build: String = BUILD_PRESETS.get(right, right)
	var left_stats: Dictionary = options.get("left_stats", data.build_stats(left_build, points))
	var right_stats: Dictionary = options.get("right_stats", data.build_stats(right_build, points))
	var left_items: Dictionary = options.get("left_loadout", data.eligible_loadout(level, left_stats, left_build))
	var right_items: Dictionary = options.get("right_loadout", data.eligible_loadout(level, right_stats, right_build))
	for pair in [[left_stats, left_items], [right_stats, right_items]]:
		if pair[1].has("spells") and pair[1].spells.size() > data.spell_slots(int(pair[0].Magic)):
			return {"error": "Prepared loadout exceeds the Magic stat's slot capacity."}
	var regular_bout: bool = not options.get("death_match", false)
	var left_fighter: Dictionary = data.fighter(left.capitalize(), left_stats, left_items, left)
	var right_fighter: Dictionary = data.fighter(right.capitalize(), right_stats, right_items, right)
	var summary := {"mode": "duel", "left": left, "right": right, "seed": str(start_seed), "level": level,
		"bouts": count, "left_wins": 0, "right_wins": 0, "draws": 0, "turns": 0, "damage": 0, "blocks": 0, "misses": 0,
		"left_stats": left_stats, "right_stats": right_stats, "left_loadout": left_items, "right_loadout": right_items,
		"regular_bout": regular_bout, "skill": skill, "mistakes": 0, "trace": []}
	# Use consecutive seeds and retain the first full trace so a batch result is reproducible.
	for index in count:
		var match_seed := start_seed + index
		var bout := Duel.new(data, left_fighter, right_fighter, match_seed, int(options.get("distance", -1)), {"regular_bout": regular_bout})
		# Scenario actions can script the opening turns. AI takes over when they run out.
		var scripted: Array = options.get("actions", [])
		var policy := PlayerPolicy.new(match_seed)
		while bout.winner == -2:
			var action: String
			if bout.turn < scripted.size():
				action = str(scripted[bout.turn])
			elif bout.active == 0:
				action = policy.choose(bout, left, skill)
			else:
				action = bout.choose(right)
			var event := bout.act(action)
			if not event.valid:
				return {"error": "Seed %s, turn %d, %s: %s" % [match_seed, bout.turn + 1, action, event.message]}
			summary.damage += event.damage + event.armor_hit
			summary.blocks += int(event.blocked)
			summary.misses += int(event.miss)
		summary.mistakes += int(not policy.mistake.is_empty())
		summary.turns += bout.turn
		if bout.winner == 0:
			summary.left_wins += 1
		elif bout.winner == 1:
			summary.right_wins += 1
		else:
			summary.draws += 1
		if index == 0:
			summary.trace = bout.history
	return summary

# All branches start from the same saved duel. Only the primary result advances
# the campaign. Replays never buy gear, settle rewards or alter the rival AI.
func _play(run: Campaign, snapshot: Dictionary, style: String, skill: String,
		lapse: PlayerPolicy.Lapse = PlayerPolicy.Lapse.OCCASIONAL) -> Dictionary:
	var bout: Duel = run.open_bout(snapshot)
	var policy := PlayerPolicy.new(int(snapshot.seed), lapse)
	while bout.winner == -2:
		var action := policy.choose(bout, style, skill) if bout.active == 0 else bout.choose(bout.fighters[1].style)
		var event := bout.act(action)
		if not event.valid:
			return {"error": "Seed %s, turn %d, %s: %s" % [snapshot.seed, bout.turn + 1, action, event.message]}
	return {"winner": bout.winner, "turns": bout.turn, "history": bout.history, "mistake": policy.mistake}

func _compare(run: Campaign, snapshot: Dictionary, style: String, primary: Dictionary) -> Dictionary:
	var outcomes := {"competent": primary.winner}
	for skill in ["beginner", "expert"]:
		var replay := _play(run, snapshot, style, skill)
		if replay.has("error"):
			return replay
		outcomes[skill] = replay.winner
	# One of the paired outcomes is already available from the competent run.
	var clean: bool = primary.mistake.is_empty()
	var other := _play(run, snapshot, style, "competent", PlayerPolicy.Lapse.ONCE if clean else PlayerPolicy.Lapse.NEVER)
	if other.has("error"):
		return other
	var changed := other if clean else primary
	outcomes.clean = primary.winner if clean else other.winner
	if not changed.mistake.is_empty():
		outcomes.changed = changed.winner
		outcomes.mistake = changed.mistake
	return outcomes

func campaign(style: String, seed_value: int, limit: int, options: Dictionary = {}) -> Dictionary:
	var compare: bool = options.get("compare", false)
	var skill: String = options.get("skill", "competent" if compare else "classic")
	var retries: int = options.get("revivals", 0)
	if skill not in PlayerPolicy.SKILLS or retries < 0 or (compare and skill != "competent"):
		return {"error": "Choose a valid skill and retry limit. Comparisons require competent play."}
	# Campaign simulations measure the release rules even when run from the editor.
	var run := Campaign.new(data, false)
	var build: String = BUILD_PRESETS.get(style, style)
	# Use slot zero to exercise campaign logic in memory without touching player saves.
	run.create(0, style.capitalize(), 0, 0, data.build_stats(build, int(data.rules.starting_points)))
	var results: Array[Dictionary] = []
	var first_trace: Array[Dictionary] = []
	var retry := 0
	for step in limit:
		var snapshot: Dictionary
		if run.is_fallen():
			retry += 1
			snapshot = run.revive(seed_value + step)
		else:
			retry = 0
			_shop(run, build)
			snapshot = run.start_bout(run.can_tournament(), seed_value + step)
		if snapshot.is_empty():
			return {"error": "Could not start campaign bout %d." % (step + 1)}
		var bout := _play(run, snapshot, style, skill)
		if bout.has("error"):
			return bout
		var comparison := _compare(run, snapshot, style, bout) if compare else {}
		if comparison.has("error"):
			return comparison
		if step == 0:
			first_trace = bout.history
		var champion: bool = snapshot.tournament and run.state.tournament == snapshot.rewards.tournament_size - 1
		var result := run.settle(bout.winner)
		while run.state.pending:
			var invested := 0
			for points in run.state.stats.values():
				invested += int(points)
			# Continue the preset stat pattern where the earlier levels left off.
			if not run.confirm_points(data.build_stats(build, run.points_to_allocate(), invested)):
				return {"error": "Could not allocate the earned points."}
		results.append({"bout": step + 1, "seed": snapshot.seed, "opponent_seed": snapshot.opponent_seed,
			"opponent": snapshot.opponent, "opponent_level": snapshot.fighters[1].level, "winner": bout.winner,
			"arena": run.state.arena + 1, "tournament": snapshot.tournament, "level": run.state.level, "turns": bout.turns,
			"fight_arena": snapshot.arena + 1, "champion": champion, "retry": retry,
			"mistake": bout.mistake, "comparison": comparison, "gold": run.state.gold, "xp": run.state.xp, "result": result})
		if run.state.complete or (run.is_fallen() and retry >= retries):
			break
	return {"mode": "campaign", "style": style, "skill": skill, "revivals": run.state.revivals, "seed": str(seed_value), "complete": run.state.complete,
		"fallen": run.is_fallen(),
		"level": run.state.level, "arena": run.state.arena + 1, "gold": run.state.gold, "xp": run.state.xp,
		"bouts": results, "trace": first_trace}

func _shop(run: RefCounted, style: String) -> void:
	var candidate: Dictionary = data.eligible_loadout(int(run.state.level), run.state.stats, style)
	var desired: Array = candidate.get("spells", [])
	var choices: Array = [candidate.weapon]
	# Spend on a build's core weapon and spells before armor upgrades and a potion.
	choices.append_array(desired)
	choices.append_array(candidate.armor.values())
	choices.append(candidate.draught)
	for id in choices:
		if id.is_empty() or not data.items.has(id):
			continue
		var item: Dictionary = data.items[id]
		var replace := -1
		if id in desired:
			var equipped: Array = run.state.loadout.spells
			if id in equipped:
				continue
			if equipped.size() >= data.spell_slots(int(run.state.stats.Magic)) and "" not in equipped:
				# Replace only a spell that the target loadout no longer needs.
				for index in equipped.size():
					if equipped[index] not in desired:
						replace = index
						break
		run.purchase(item, replace)
	if style in ["mage", "hybrid", "skirmish"]:
		# Buy repeat damage casts once the base kit has been funded.
		for id in desired:
			if data.items[id].get("effect", "damage") == "damage":
				run.upgrade_spell(id)

func _validate_scenario(options: Dictionary, level: int, points: int) -> String:
	if options.has("death_match") and not options.death_match is bool:
		return "The death_match field must be true or false."
	if options.has("actions"):
		if not options.actions is Array:
			return "Scenario actions must be an array of action names."
		for action in options.actions:
			if not action is String or (action not in Duel.ACTIONS and not Duel.is_spell_action(action)):
				return "Unknown scripted action: " + str(action)
	if options.has("distance") and (not _whole_number(options.distance) or options.distance < 1 or options.distance > data.rules.arena_size):
		return "Scenario distance must be a whole number within the arena."
	for side in ["left", "right"]:
		var stats_key: String = side + "_stats"
		var loadout_key: String = side + "_loadout"
		if options.has(stats_key):
			if not options[stats_key] is Dictionary:
				return stats_key + " must be an object."
			var stats: Dictionary = options[stats_key]
			var spent := 0
			for name in data.STATS:
				if not stats.has(name) or not _whole_number(stats[name]):
					return "Provide a whole, non-negative value for " + stats_key + "." + name
				spent += int(stats[name])
			if spent > points:
				return "%s exceeds the %d-point budget at level %d." % [stats_key, points, level]
		if options.has(loadout_key):
			if not options[loadout_key] is Dictionary:
				return loadout_key + " must be an object."
			var loadout: Dictionary = options[loadout_key]
			for kind in ["weapon", "spell", "enchant"]:
				var id = loadout.get(kind, "")
				if not id is String or (not id.is_empty() and data.items.get(id, {}).get("kind") != kind):
					return "Unknown %s item in %s." % [kind, loadout_key]
			var reserve = loadout.get("reserve_spell", "")
			if not reserve is String or (not reserve.is_empty() and (data.items.get(reserve, {}).get("kind") != "spell"
					or reserve == loadout.get("spell", "") or str(loadout.get("spell", "")).is_empty())):
				return "Reserve spell in %s must differ from the equipped main spell." % loadout_key
			if loadout.has("spells"):
				if not loadout.spells is Array:
					return "%s.spells must be an array of prepared spell IDs." % loadout_key
				var seen := {}
				for id in loadout.spells:
					if not id is String or (not id.is_empty() and (seen.has(id) or not data.is_prepared_spell(data.items.get(id, {})))):
						return "%s.spells may only contain unique stocked spells and empty slots." % loadout_key
					seen[id] = true
			var upgrades: Variant = loadout.get("upgraded_spells", [])
			if not upgrades is Array:
				return "%s.upgraded_spells must be an array of prepared spell IDs." % loadout_key
			var upgraded := {}
			for id in upgrades:
				if not id is String or id.is_empty() or id not in loadout.get("spells", []) or upgraded.has(id):
					return "%s.upgraded_spells may only contain unique prepared spells." % loadout_key
				upgraded[id] = true
			if loadout.get("draught", "") not in ["", "potion", "armor_potion"]:
				return "%s.draught must be potion, armor_potion, or empty." % loadout_key
			if loadout.has("potion") and not loadout.potion is bool:
				return "The potion field must be true or false."
			if loadout.has("armor"):
				if not loadout.armor is Dictionary:
					return "The armor field must map slots to item IDs."
				for slot in loadout.armor:
					var item: Dictionary = data.items.get(loadout.armor[slot], {})
					if slot not in data.SLOTS or item.get("slot") != slot:
						return "Invalid armor slot or item in " + loadout_key
	return ""

func _whole_number(value: Variant) -> bool:
	return (value is int or value is float) and value >= 0 and value == floor(value)
