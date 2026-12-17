extends SceneTree

const Data = preload("res://game/catalog/data.gd")
const Content = preload("res://game/catalog/content_catalog.gd")
const FightScreen = preload("res://game/combat/fight_screen.tscn")
const Duel = preload("res://game/combat/duel.gd")
const Campaign = preload("res://game/campaign/campaign.gd")
const HallOfFame = preload("res://game/screens/hall_of_fame.gd")
const FighterInspector = preload("res://game/screens/fighter_inspector.gd")
const Simulator = preload("res://game/simulation/simulator.gd")
const Benchmark = preload("res://game/simulation/benchmark.gd")
const Game = preload("res://game/screens/cinder_league.tscn")
const Stage = preload("res://game/combat/stage.gd")
const Rig = preload("res://game/combat/fighter_rig.gd")
const Armor = preload("res://game/combat/armor_art.gd")

var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var data := Data.new()
	var error := data.load_profile()
	if not error.is_empty():
		printerr(error)
		quit(1)
		return
	_check_replay(data)
	_check_starter_weapon(data)
	_check_exhaustion(data)
	_check_movement(data)
	_check_lunge(data)
	_check_stamina_mobility(data)
	_check_tactical_presets(data)
	_check_simulation_skills(data)
	_check_fast_melee_rival(data)
	_check_legacy_lunge(data)
	_check_strength_damage(data)
	_check_early_damage(data)
	_check_vitality_health(data)
	_check_attack_styles(data)
	_check_first_blood(data)
	_check_arena_view(data)
	_check_fighter_rig()
	_check_presentation(data)
	_check_ambience(data)
	_check_skin_tones()
	_check_weapon_grips(data)
	_check_rival_weapon_art(data)
	_check_armor_sprites(data)
	_check_armor_fit()
	_check_hit_feedback()
	_check_damage_splash(data)
	_check_fatality_variants(data)
	_check_spell_damage(data)
	_check_yield_bout(data)
	_check_prepared_magic(data)
	_check_hollowroot_spells(data)
	_check_previous_save_version(data)
	_check_renamed_hammer(data)
	_check_saved_bout(data)
	_check_legacy_bout_replay(data)
	_check_scouting(data)
	_check_previous_arena_completion(data)
	_check_defeats(data)
	_check_hardcore(data)
	_check_career_clock(data)
	_check_custom_balance_time(data)
	await _check_save_replacement(data)
	_check_hall_of_fame_view()
	_check_saved_spell_faceoff(data)
	_check_shop_requirements()
	_check_equipped_shop_selection()
	_check_equipment_shop_controls()
	_check_game_buttons()
	_check_regular_loss_navigation()
	_check_tournament_navigation()
	_check_tournament_revival()
	_check_tournament_practice()
	_check_music_cues()
	_check_champion_presentation()
	_check_display_settings()
	_check_control_settings()
	await _check_fight_turn_flow()
	await process_frame
	await process_frame
	for failure in failures:
		printerr(failure)
	if failures.is_empty():
		print("Playtest regression checks passed.")
	quit(0 if failures.is_empty() else 1)

func _check_replay(data: RefCounted) -> void:
	var simulator := Simulator.new(data)
	var original := simulator.batch("guard", "guard", 4, 42, 1)
	if not _check(not original.has("error"), "The AI bout should complete"):
		return
	var actions: Array = original.trace.map(func(event: Dictionary) -> String: return event.action)
	for count in [3, actions.size()]:
		var replay := simulator.batch("guard", "guard", 4, 42, 1, {"actions": actions.slice(0, count)})
		_check(replay.get("trace", []) == original.trace, "Replaying %d recorded moves should preserve the trace" % count)

func _check_starter_weapon(data: RefCounted) -> void:
	var run := Campaign.new(data)
	var stats: Dictionary = data.build_stats("weapon", int(data.rules.starting_points))
	run.create(0, "Gladiator", 0, 0, stats)
	_check(run.state.loadout.weapon == "dagger" and run.state.owned == ["dagger"], "A new gladiator should own and equip the dagger")
	var snapshot := run.start_bout(false, 42)
	_check(snapshot.fighters[0].weapon.id == "dagger" and snapshot.fighters[0].weapon.damage < data.items.sword.damage,
		"The starter dagger should deal less damage than the short sword in a bout")
	_check(snapshot.fighters[1].weapon.id == "dagger", "Level-one rivals should use the starter weapon")
	run.settle(0)
	var gold := int(run.state.gold)
	_check(run.purchase(data.items.sword).is_empty() and run.state.loadout.weapon == "sword"
		and int(run.state.gold) == gold - int(data.items.sword.price), "The short sword should be available as a paid upgrade")
	var veteran: Dictionary = data.fighter("Veteran", stats, {"weapon": "sword"})
	_check(veteran.weapon.id == "sword", "A weapon explicitly saved as a short sword should stay a short sword")

func _check_exhaustion(data: RefCounted) -> void:
	var fighter: Dictionary = data.fighter("Gladiator", data.stats_empty(), {})
	var duel := Duel.new(data, fighter, fighter, 42)
	duel.fighters[0].energy = 0
	duel.fighters[0].provoked = true
	_check(duel.choose("weapon") == "sleep" and duel.reason("sleep").is_empty(), "An exhausted provoked fighter needs a legal recovery action")
	_check(duel.must_sleep(), "Exhaustion should force sleep when it is the only legal turn")
	var with_potion := Duel.new(data, fighter, fighter, 42)
	with_potion.fighters[0].energy = 0
	with_potion.fighters[0].potions = 1
	with_potion.fighters[0].hp -= 1
	_check(not with_potion.must_sleep(), "An exhausted fighter who can drink a potion should keep the choice")
	duel.act("sleep")
	_check(duel.fighters[0].energy > 0, "Sleep must restore stamina")
	var profile: Dictionary = data.profile.duplicate(true)
	profile.moves.sleep = 1
	var path := "user://playtest-%d.json" % Time.get_ticks_usec()
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not _check(file != null, "Could not write the temporary profile"):
		return
	file.store_string(JSON.stringify(profile))
	file.close()
	_check(not Data.new().load_profile(path).is_empty(), "A profile that charges stamina to sleep must be rejected")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _check_movement(data: RefCounted) -> void:
	var fighter: Dictionary = data.fighter("Gladiator", data.stats_empty(), {"weapon": "dagger"})
	var duel := Duel.new(data, fighter, fighter, 42)
	var opening := duel.positions.duplicate()
	_check(duel.distance() == 5, "New bouts should start five spaces apart")
	for action in ["attack", "quick", "power", "lunge", "rush"]:
		_check(not duel.act(action).valid and duel.turn == 0 and duel.positions == opening,
			"A melee attack from the opening distance must spend no turn and move neither fighter")
	var jump := duel.act("jump")
	_check(jump.valid and duel.distance() == 2 and duel.active == 1 and jump.damage == 0
		and duel.fighters[0].energy == fighter.energy - duel.cost("jump"),
		"A jump should spend stamina and a turn on movement alone")
	var retreat := duel.act("retreat")
	_check(retreat.valid and duel.distance() == 3, "A retreat should reopen the gap on the defender's turn")
	duel.fighters[0].energy = duel.cost("lunge") - 1
	_check(duel.choose("weapon") == "advance", "The AI should step when a jump would land in melee reach")
	var approach := Duel.new(data, fighter, fighter, 42)
	_check(approach.choose("weapon") == "jump", "The AI should leap across safe open ground")
	approach.act("guard")
	_check(approach.choose("weapon") == "jump" and approach.act("jump").damage == 0,
		"The opponent also has to spend a turn closing the gap")
	for action in Duel.MOVEMENT:
		var exhausted := Duel.new(data, fighter, fighter, 42)
		exhausted.fighters[0].energy = 0
		_check(not exhausted.act(action).valid and exhausted.positions == opening, "Movement must still cost stamina")
	var escape := Duel.new(data, fighter, fighter, 42, 1)
	escape.positions = [1, 2]
	var leap_back := escape.act("jump_back")
	_check(leap_back.valid and escape.positions == [0, 2] and leap_back.energy_cost == int(data.moves.jump),
		"A backward leap should create distance without crossing into a pit")
	escape.act("guard")
	_check(not escape.act("jump_back").valid, "A gladiator at the edge cannot leap back")
	var mirrored := Duel.new(data, fighter, fighter, 42, 1)
	mirrored.act("guard")
	var gap := mirrored.distance()
	_check(mirrored.act("jump_back").valid and mirrored.distance() == gap + int(data.distances.jump),
		"The right fighter's backward leap should move away too")

func _check_lunge(data: RefCounted) -> void:
	var fighter: Dictionary = data.fighter("Gladiator", data.stats_empty(), {"weapon": "dagger"})
	var duel := Duel.new(data, fighter, fighter, 42)
	duel.act("advance")
	_check(duel.distance() == 4 and duel.reason("lunge") == "Too far to lunge", "A lunge must close at most two spaces")
	duel.act("advance")
	var cost := int(fighter.weapon.energy) + 7 + 5 * 2
	_check(duel.in_lunge_range() and duel.cost("lunge") == cost and duel.chance("lunge") < duel.chance("attack"),
		"A short lunge should cost extra stamina and be less accurate than a normal attack")
	var starting_positions := duel.positions.duplicate()
	for stamina in [0, cost - 1]:
		duel.fighters[0].energy = stamina
		_check(not duel.act("lunge").valid and duel.positions == starting_positions and duel.turn == 2,
			"A lunge without enough stamina must spend no turn and move neither fighter")
	duel.fighters[0].energy = cost
	var lunge := duel.act("lunge")
	_check(lunge.valid and duel.positions[0] == starting_positions[0] + 2 and duel.distance() == fighter.weapon.reach
		and duel.fighters[0].energy == 0 and duel.active == 1, "A lunge should move into reach and spend the full cost")
	_check(duel.in_weapon_reach() and not duel.act("lunge").valid, "Within weapon reach the fighter should use a regular attack")

	var long_weapon: Dictionary = data.fighter("Gladiator", data.stats_empty(), {"weapon": "court_mace"})
	var nearer_opening := Duel.new(data, long_weapon, long_weapon, 42, 4)
	nearer_opening.act("guard")
	_check(nearer_opening.reason("lunge") == "Too far to lunge", "Even a long weapon needs a shorter gap than the opening")
	nearer_opening.act("advance")
	nearer_opening.act("advance")
	_check(nearer_opening.in_weapon_reach(), "Moving all the way into weapon reach should also allow an attack")

	var rival_lunge := Duel.new(data, fighter, fighter, 42)
	rival_lunge.act("jump")
	_check(rival_lunge.choose("weapon") == "lunge" and rival_lunge.act("lunge").valid and rival_lunge.distance() == 1,
		"A rival can take a short lunge after the gap closes")

func _check_stamina_mobility(data: RefCounted) -> void:
	var stats: Dictionary = data.stats_empty()
	stats.Stamina = 5
	var runner: Dictionary = data.fighter("Runner", stats, {"weapon": "dagger"})
	_check(runner.max_energy == 44 and Duel.recovery(data.rules, 5) == 24,
		"Five Stamina points should improve the stamina pool and sleep recovery")
	var chase := Duel.new(data, runner, runner, 42, 4)
	_check(chase.travel("advance") == 2 and chase.travel("retreat") == 2 and chase.travel("jump_back") == 3,
		"Five Stamina points should extend short moves in both directions")
	_check(not chase.in_lunge_range(), "Stamina should never allow lunging from untouched opening positions")
	chase.act("advance")
	chase.act("retreat")
	_check(chase.distance() == 4 and not chase.in_weapon_reach() and chase.in_lunge_range() and chase.cost("lunge") == 26,
		"A moving rival can be three spaces outside weapon reach and still in range of a costly lunge")
	var slower: Dictionary = data.fighter("Pursuer", data.stats_empty(), {"weapon": "dagger"})
	var escape := Duel.new(data, runner, slower, 42, 2)
	_check(escape.act("retreat").valid and escape.distance() == 4 and not escape.in_lunge_range(),
		"A quick retreat should take a fighter outside the lunge range of a slower opponent")

	stats.Stamina = 10
	var sprinter: Dictionary = data.fighter("Sprinter", stats, {"weapon": "dagger"})
	var duel := Duel.new(data, sprinter, sprinter, 42)
	_check(duel.travel("jump") == 4 and duel.travel("jump_back") == 4,
		"Ten Stamina points should extend leaps in both directions")
	var odds := chase.chance("lunge")
	var short_lunge_odds := chase.chance("attack") - float(data.rules.lunge_hit_penalty)
	_check(is_equal_approx(short_lunge_odds - odds, .08) and Duel.lunge_range(data.rules, 100) == 3,
		"The longest lunge should have capped travel and lower accuracy")
	for seed_value in 100:
		chase.random.seed = seed_value
		var roll := chase.random.randf()
		if roll < odds or roll >= short_lunge_odds:
			continue
		chase.random.seed = seed_value
		var long_lunge := chase.act("lunge")
		_check(long_lunge.valid and long_lunge.miss and chase.distance() == 1,
			"A long lunge should use the previewed starting-distance odds and move even on a miss")
		return
	_check(false, "The long lunge test needs a roll between the two hit chances")

func _check_tactical_presets(data: RefCounted) -> void:
	var stats: Dictionary = data.stats_empty()
	stats.Stamina = 10
	var mage: Dictionary = data.fighter("Caster", stats, {"weapon": "dagger", "spell": "fireball"})
	var rival: Dictionary = data.fighter("Pursuer", data.stats_empty(), {"weapon": "dagger"})
	var escape := Duel.new(data, mage, rival, 42, 1)
	_check(escape.choose("keepaway_mage") == "jump_back" and escape.act("jump_back").valid,
		"Keepaway should leap out when a slow pursuer cannot get back into range in one turn")
	escape.act("jump")
	_check(escape.distance() == 2 and escape.choose("keepaway_mage") == "cast",
		"Keepaway should cast from the space it bought")
	var chase := Duel.new(data, rival, mage, 42)
	chase.act("advance")
	chase.act("sleep")
	chase.act("advance")
	chase.act("sleep")
	chase.fighters[0].energy = chase.cost("lunge") + chase.cost("attack")
	_check(chase.choose("weapon") == "lunge" and chase.choose("melee_hunter") == "jump",
		"The hunter should save stamina on the approach if a lunge leaves only one swing")
	var waiting := Duel.new(data, rival, rival, 42)
	waiting.act("guard")
	_check(waiting.choose("duelist") == "taunt", "A duelist should taunt a fighter who opens by waiting")
	var simulator := Simulator.new(data)
	for variant in Simulator.BUILD_PRESETS:
		var sample := simulator.batch(variant, Simulator.BUILD_PRESETS[variant], 4, 42, 1)
		_check(not sample.has("error") and sample.left_stats == sample.right_stats and sample.left_loadout == sample.right_loadout,
			"The %s simulator preset should keep its original build and gear" % variant)

func _check_simulation_skills(data: RefCounted) -> void:
	var sim := Simulator.new(data)
	# Allow a full campaign so a win streak in the early arenas still exercises retries.
	const ATTEMPTS := 120
	var plain := sim.campaign("mage", 42, ATTEMPTS, {"skill": "competent", "revivals": 2})
	var paired := sim.campaign("mage", 42, ATTEMPTS, {"compare": true, "revivals": 2})
	if not _check(not paired.has("error") and plain.bouts.size() == paired.bouts.size(),
			"Paired replays should leave a competent career unchanged"):
		return
	_check(plain.trace == paired.trace and paired == sim.campaign("mage", 42, ATTEMPTS, {"compare": true, "revivals": 2}),
		"Comparisons and the first trace should be reproducible from the same seed")
	var tested := 0
	var retries := 0
	for i in paired.bouts.size():
		var entry: Dictionary = paired.bouts[i]
		var pair: Dictionary = entry.comparison
		var original: Dictionary = entry.duplicate()
		original.comparison = {}
		_check(original == plain.bouts[i] and pair.competent == entry.winner, "Replays must not alter rewards or opponents")
		if entry.retry > 0:
			retries += 1
			var last: Dictionary = paired.bouts[i - 1]
			_check(entry.tournament and entry.retry <= 2 and entry.opponent_seed == last.opponent_seed
				and entry.seed != last.seed and last.winner != 0, "Retry should reroll combat against the same rival")
		if pair.has("changed"):
			tested += 1
			_check(pair.mistake.actual != pair.mistake.planned and pair.mistake.turn % 2 == 1,
				"One legal player decision should differ in the paired replay")
			_check((pair.clean if entry.mistake.is_empty() else pair.changed) == entry.winner,
				"Competent result should match its side of the pair")
	var report := Benchmark.new_report()
	Benchmark.add_career(report, paired)
	_check(retries > 0 and report.first.all.fights == paired.bouts.size() - retries
		and report.retries.all.fights == retries and retries == paired.revivals,
		"Initial attempts and revivals should have separate denominators")
	_check(report.first.has("1/champion") and report.first["1/champion"].fights == 1,
		"The first champion should count once in its own arena, before promotion")
	var counted := 0
	for groups in [report.first, report.retries]:
		if groups.has("all"):
			var total: Dictionary = groups.all
			counted += total.kept + total.lost + total.gained + total.both_lost
			_check(total.tested == total.kept + total.lost + total.gained + total.both_lost,
				"Every tested choice should have exactly one paired outcome")
	_check(tested > 0 and counted == tested, "Skip bouts without a legal alternative in recovery statistics")
	_check(sim.campaign("guard", 42, 2, {"skill": "unknown"}).has("error"), "Unknown skills must not silently use a default")
	for skill in Simulator.PlayerPolicy.SKILLS:
		var sample := sim.batch("weapon", "mage", 4, 42, 2, {"skill": skill, "actions": ["guard"]})
		_check(not sample.has("error") and sample.trace[0].action == "guard", "Scripted actions should override every skill")
	var trace := sim.batch("mage", "guard", 8, 42, 1)
	_check(trace == sim.batch("mage", "guard", 8, 42, 1, {"skill": "classic"}), "Old command lines should retain classic AI")

func _check_fast_melee_rival(data: RefCounted) -> void:
	var weapon: Dictionary = data.build_stats("weapon", 40)
	var fast: Dictionary = data.build_stats("fast_melee", 40)
	weapon.Vitality -= 2
	weapon.Stamina += 2
	_check(fast == weapon and fast.Stamina == 10, "Fast Melee should trade two Vitality points for Stamina at level four")
	var caster_stats: Dictionary = data.stats_empty()
	caster_stats.Magic = 24
	caster_stats.Stamina = 10
	var caster: Dictionary = data.fighter("Caster", caster_stats, {"spell": "storm"})
	var found_fast := false
	var found_other := false
	for seed_value in range(40, 80):
		_check(data.generate_opponent(3, 0, seed_value).style != "fast_melee", "Fast melee rivals should start appearing at level four")
		var rival: Dictionary = data.generate_opponent(4, 0, seed_value)
		if rival.style != "fast_melee":
			found_other = true
			continue
		found_fast = true
		_check(rival.level == 4 and rival.stats.Stamina >= 10 and rival.spell.is_empty(),
			"The regular rival should have the four-space leap and a melee loadout")
		var duel := Duel.new(data, caster, rival, seed_value, -1, {"regular_bout": true})
		duel.act("guard")
		var action := duel.choose(rival.style)
		_check(action == "jump" and duel.act(action).valid and duel.distance() == 1 and duel.threatens_cast(duel.fighters[1]),
			"Fast melee rivals should leap into weapon reach against casters on their opening turn")
	_check(found_fast and found_other, "The seeded Amber Ring pool should mix fast pursuers with the other builds")

func _check_legacy_lunge(data: RefCounted) -> void:
	var fighter: Dictionary = data.fighter("Gladiator", data.stats_empty(), {"weapon": "dagger"})
	var legacy_rules: Dictionary = data.rules.duplicate()
	legacy_rules.lunge_base_cost = 7.0
	legacy_rules.lunge_cost_per_space = 5.0
	legacy_rules.lunge_hit_penalty = .2
	var resolved := Duel.new(data, fighter, fighter, 42, 4, {"rules": legacy_rules})
	_check(resolved.restore_history(["rush", "guard"]) and resolved.distance() == fighter.weapon.reach
		and resolved.history[0].energy_cost == 26 and resolved.turn == 2,
		"A saved lunge should restore its original cost, positions, and turn")
	_check(resolved.reason("rush") == "Unknown action", "Lunge must stay disabled after restoring a saved bout")
	legacy_rules.erase("lunge_base_cost")
	legacy_rules.erase("lunge_hit_penalty")
	legacy_rules.erase("lunge_cost_per_space")
	legacy_rules.erase("lunge_max_spaces")
	legacy_rules.erase("stamina_per_extra_space")
	legacy_rules.erase("stamina_per_extra_leap_space")
	legacy_rules.erase("max_stamina_move_bonus")
	legacy_rules.erase("lunge_hit_penalty_per_extra_space")
	var veteran := fighter.duplicate(true)
	veteran.stats.Stamina = 20
	var saved_movement := Duel.new(data, veteran, fighter, 42, 5, {"rules": legacy_rules})
	_check(saved_movement.restore_history(["advance", "guard", "jump_back"])
		and saved_movement.distance() == 7 and Duel.lunge_range(legacy_rules, 20) == 2,
		"Resuming a saved bout must retain its original movement even when the fighter has high Stamina")
	var free_moves: Dictionary = data.moves.duplicate()
	free_moves.jump = 0
	var free_weapon := fighter.duplicate(true)
	free_weapon.weapon.energy = 0
	free_weapon.energy = 0
	var oldest := Duel.new(data, free_weapon, fighter, 42, 2, {"rules": legacy_rules, "moves": free_moves})
	_check(oldest.restore_history(["rush"]) and oldest.fighters[0].energy == 0 and oldest.distance() == 1,
		"An already-recorded lunge from an older save should still replay with its saved cost")
	var continued := Duel.new(data, fighter, fighter, 42, 5, {"rules": legacy_rules})
	continued.act("advance")
	continued.act("advance")
	var new_lunge := continued.act("lunge")
	var reloaded := Duel.new(data, fighter, fighter, 42, 5, {"rules": legacy_rules})
	_check(new_lunge.valid and new_lunge.energy_cost == 21 and reloaded.restore_history(["advance", "advance", "lunge"])
		and reloaded.history == continued.history, "A new short lunge in an older bout should reload with the same cost and result")

func _check_strength_damage(data: RefCounted) -> void:
	var stats: Dictionary = data.stats_empty()
	stats.Strength = 28
	stats.Vitality = 52
	var fighter: Dictionary = data.fighter("Gladiator", stats, {"weapon": "warden_sword"})
	var base: float = fighter.weapon.damage
	var normal_rate: float = data.rules.damage_per_strength
	var extra_rate: float = data.rules.damage_per_excess_strength
	_check(is_equal_approx(Duel.strike_damage(data.rules, fighter, false), base + 20 * normal_rate + 8 * extra_rate),
		"Strength above a quarter of 80 assigned points should give less damage")
	fighter.stats.Vitality += 40
	_check(is_equal_approx(Duel.strike_damage(data.rules, fighter, false), base + 28 * normal_rate),
		"The full Strength damage bonus should apply up to 30 with 120 assigned points")
	fighter.stats.Strength = 16
	fighter.stats.Vitality = 24
	_check(is_equal_approx(Duel.strike_damage(data.rules, fighter, false), base + 12 * normal_rate + 4 * extra_rate),
		"The minimum Strength threshold should apply when fewer than 48 points are assigned")
	var legacy_rules: Dictionary = data.rules.duplicate()
	for field in ["strength_damage_floor", "strength_damage_point_fraction", "damage_per_excess_strength"]:
		legacy_rules.erase(field)
	fighter.stats.Strength = 40
	_check(is_equal_approx(Duel.strike_damage(legacy_rules, fighter, false), base + 40 * normal_rate),
		"Saved duel rules without the Strength threshold should preserve the original damage")

func _check_early_damage(data: RefCounted) -> void:
	var rules: Dictionary = data.rules
	var cutoff := int(rules.early_damage_points)
	var legacy := rules.duplicate()
	legacy.erase("early_damage_points")
	legacy.erase("early_damage_bonus")
	var stats: Dictionary = data.stats_empty()
	stats.Strength = 4
	var fighter: Dictionary = data.fighter("Newcomer", stats, {"weapon": "dagger"})
	var spell: Dictionary = data.items.fireball
	_check(Duel.strike_damage(rules, fighter, false) > Duel.strike_damage(legacy, fighter, false)
		and Data.spell_damage(rules, spell, 4) > Data.spell_damage(legacy, spell, 4)
		and Duel.taunt_damage(rules, 4) > Duel.taunt_damage(legacy, 4),
		"Early Strength, Magic and Charisma should each improve damage compared with old bouts")
	_check(is_equal_approx(Duel.strike_damage(legacy, fighter, false), fighter.weapon.damage + 4 * rules.damage_per_strength)
		and is_equal_approx(Data.spell_damage(legacy, spell, 4), spell.damage + 4 * rules.damage_per_magic)
		and Duel.taunt_damage(legacy, 4) == roundi(rules.taunt_base_damage + 4 * rules.taunt_per_charisma),
		"Saved bouts without early scaling should retain linear damage")
	_check(Data.damage_points(rules, 0) == 0, "Uninvested stats should gain no damage")
	for points in range(1, cutoff + 3):
		var effective := Data.damage_points(rules, points)
		_check(effective > Data.damage_points(rules, points - 1), "Another point should always increase unrounded damage")
		if points >= cutoff:
			_check(effective == points, "Early damage should converge to ordinary scaling at the cutoff")

func _check_vitality_health(data: RefCounted) -> void:
	var stats: Dictionary = data.stats_empty()
	stats.Strength = 136
	stats.Vitality = 24
	var rules: Dictionary = data.rules
	var full_health := int(rules.base_health + 24 * rules.health_per_vitality)
	_check(data.fighter("Gladiator", stats, {}).max_hp == full_health,
		"Vitality at 15% of an endgame point budget should give full max health")
	stats.Strength = 72
	stats.Vitality = 88
	var specialist: Dictionary = data.fighter("Gladiator", stats, {})
	_check(specialist.max_hp == int(full_health + 64 * rules.health_per_excess_vitality)
		and specialist.hp == specialist.max_hp,
		"Excess Vitality should still add max health at the lower rate")

func _check_attack_styles(data: RefCounted) -> void:
	var stats: Dictionary = data.stats_empty()
	var attacker: Dictionary = data.fighter("Gladiator", stats, {"weapon": "sword"})
	var target: Dictionary = attacker.duplicate(true)
	target.max_hp = 500
	target.hp = 500
	var comparison := Duel.new(data, attacker, target, 42, 1)
	_check(comparison.chance("power") < comparison.chance("attack") and comparison.chance("attack") < comparison.chance("quick")
		and comparison.cost("quick") < comparison.cost("attack") and comparison.cost("attack") < comparison.cost("power"),
		"Quick and Power should trade accuracy and stamina around Normal")
	comparison.fighters[0].energy = comparison.cost("quick")
	_check(comparison.threatens_cast(comparison.fighters[0]) and not comparison.reason("attack").is_empty(),
		"A close opponent who can still use Quick should pressure a caster")

	var rules: Dictionary = data.rules.duplicate()
	rules.base_hit = 1.0
	rules.maximum_hit = 1.0
	rules.power_hit_penalty = 0.0
	rules.base_crit = 0.0
	rules.base_block = 0.0
	var damage: Array[int] = []
	for action in ["quick", "attack", "power"]:
		var duel := Duel.new(data, attacker, target, 42, 1, {"rules": rules})
		var opening_positions := duel.positions.duplicate()
		var event := duel.act(action)
		damage.append(event.get("damage", 0))
		_check(duel.positions[1] == opening_positions[1] + (1 if action == "power" else 0),
			"Only a Power hit should move a surviving defender")
	_check(damage[0] > 0 and damage[0] < damage[1] and damage[1] < damage[2],
		"Quick, Normal, and Power should deal increasing damage")

	attacker.stats.Strength = 24
	var strong := Duel.new(data, attacker, target, 42, 1, {"rules": rules})
	var start := strong.positions[1]
	strong.act("power")
	_check(strong.positions[1] == start + 3, "Strength should increase Power knockback")

	var edge := int(rules.arena_size)
	for side in [0, 1]:
		var duel := Duel.new(data, attacker, attacker, 42, 1, {"rules": rules})
		duel.fighters[1 - side].hp = 500
		duel.active = side
		duel.positions[0] = edge - 2 if side == 0 else 1
		duel.positions[1] = edge - 1 if side == 0 else 2
		var event := duel.act("power")
		_check(event.get("ring_out", false) and duel.winner == side and duel.fighters[1 - side].hp == 0
			and duel.positions[1 - side] == (edge + 1 if side == 0 else -1),
			"A Power hit past either edge must immediately end the bout")

	rules.base_block = 1.0
	rules.block_cap = 1.0
	var blocked := Duel.new(data, attacker, target, 42, 1, {"rules": rules})
	var before := blocked.positions.duplicate()
	_check(blocked.act("power").get("blocked", false) and blocked.positions == before, "A block should prevent knockback")
	rules.power_hit_penalty = 1.0
	var missed := Duel.new(data, attacker, target, 42, 1, {"rules": rules})
	_check(missed.act("power").get("miss", false) and missed.positions == before, "A miss should prevent knockback")
	rules.erase("power_damage_multiplier")
	var legacy := Duel.new(data, attacker, target, 42, 1, {"rules": rules})
	_check(not legacy.act("power").valid and legacy.act("attack").valid, "Older snapshots should retain Normal without the new styles")

func _check_first_blood(data: RefCounted) -> void:
	var stats: Dictionary = data.stats_empty()
	var attacker: Dictionary = data.fighter("Attacker", stats, {"weapon": "sword", "spell": "fireball"})
	var defender: Dictionary = data.fighter("Defender", stats, {"weapon": "sword", "potion": true})
	var rules: Dictionary = data.rules.duplicate()
	rules.minimum_hit = 1.0
	rules.maximum_hit = 1.0
	rules.power_hit_penalty = 0.0
	rules.base_crit = 0.0
	rules.block_cap = 0.0
	rules.taunt_provoke = 0.0
	var mode := {"rules": rules, "first_blood": true}
	defender.armor = int(attacker.weapon.damage)
	var duel := Duel.new(data, attacker, defender, 42, 1, mode)
	var absorbed := duel.act("attack")
	_check(absorbed.damage == 0 and absorbed.armor[1] == 0 and not absorbed.has("yielded") and duel.winner == -2,
		"Removing the last armor point should leave a first-blood bout running")
	duel.act("guard")
	var blood := duel.act("attack")
	_check(blood.damage > 0 and blood.health[1] > 0 and blood.first_blood and blood.yielded == 1
		and duel.winner == 0 and not duel.act("guard").valid, "The first health damage should end the bout and make the opponent yield")

	var reply := Duel.new(data, attacker, defender, 42, 1, mode)
	reply.act("guard")
	var lost := reply.act("attack")
	_check(lost.get("yielded", -1) == 0 and reply.winner == 1, "An opponent should win by first blood on the same terms")
	var heavy_hit := Duel.new(data, attacker, attacker, 42, 1, mode)
	heavy_hit.fighters[1].hp = 3
	var cut := heavy_hit.act("power")
	_check(cut.get("first_blood", false) and cut.health[1] == 1 and heavy_hit.winner == 0,
		"A finishing hit should leave the yielding fighter alive even if the blow would otherwise be fatal")
	for action in ["cast", "taunt"]:
		var special := Duel.new(data, attacker, attacker, 42, 1, mode)
		var event := special.act(action)
		_check(event.damage > 0 and event.get("yielded", -1) == 1, "%s should win by dealing health damage" % action)

	defender.armor = 100
	var protected := Duel.new(data, attacker, defender, 42, 1, mode)
	var edge := int(rules.arena_size)
	protected.positions = [edge - 1, edge]
	var shove := protected.act("power")
	_check(shove.damage == 0 and not shove.has("ring_out") and protected.winner == -2 and protected.positions[1] == edge,
		"An armored fighter should stop at the edge in a first-blood bout")

	var lethal := Duel.new(data, attacker, attacker, 42, 1, {"rules": rules})
	var wound := lethal.act("attack")
	_check(wound.damage > 0 and wound.health[1] > 0 and not wound.has("yielded") and lethal.winner == -2,
		"A death match should continue after a non-fatal hit")

func _check_arena_view(data: RefCounted) -> void:
	var edge := int(data.rules.arena_size)
	_check(edge == 30, "New bouts should use a 30-space arena")
	var stage := Stage.new()
	stage.full_arena = true
	stage.arena_width = edge
	for viewport in [Vector2(1200, 800), Vector2(1920, 800)]:
		stage.size = viewport
		stage.positions = [13, 17]
		var gap := stage.fighter_feet(1).x - stage.fighter_feet(0).x
		_check(is_equal_approx(gap / stage.fighter_height(), 4.0 * Stage.SPACE_PER_FIGHTER_HEIGHT),
			"A combat space should stay the same size relative to the fighters when the viewport changes")
		stage.positions = [0, edge]
		var view := stage._battle_view(stage.positions)
		_check((view * Vector2(-1, 0)).x > 0 and (view * Vector2(edge + 1, 0)).x < viewport.x,
			"The view should fit both fighters and their nearby pits at maximum separation")
		stage.positions = [0, 1]
		view = stage._battle_view(stage.positions)
		_check(stage.fighter_feet(0).is_equal_approx(view.origin)
			and stage.fighter_feet(1).x - stage.fighter_feet(0).x > stage.fighter_height() * .5,
			"At one space, keep the fighter at the edge in place and leave room for both grips")
		_check((view * Vector2(-1, 0)).x > 0 and (view * Vector2(edge + 1, 0)).x > viewport.x,
			"The camera should show the left pit when the fighters are near it")
		stage.positions = [edge - 1, edge]
		view = stage._battle_view(stage.positions)
		_check((view * Vector2(-1, 0)).x < 0 and (view * Vector2(edge + 1, 0)).x < viewport.x,
			"The camera should show the right pit when the fighters are near it")
	stage.free()

func _check_armor_sprites(data: RefCounted) -> void:
	var player_sets := {}
	for item in data.items.values():
		if item.kind != "armor":
			continue
		var sprite := Armor.equipped(item)
		var texture: Texture2D = sprite.get("texture")
		var family: String = item.id.get_slice("_", 0)
		player_sets[family] = true
		var path := "res://content/gear/armor/%s/%s.webp" % [family, item.slot]
		_check(texture != null and texture.resource_path == path, "%s should use its own sprite" % item.name)
		_check(sprite.has("mesh") == (item.slot in ["pants", "shoes"]),
			"Only the lower-body pieces should use a bending mesh")
		if item.slot == "shoes":
			_check(Armor.boot_cuffs(sprite).size() == 2, "%s should fit both trouser legs" % item.name)
		if item.slot == "chest":
			var pieces: Array = sprite.get("weapon_arm", [])
			var plated := family in ["court", "glassguard", "bastion", "crimson", "briarplate"]
			_check(pieces.size() == (3 if plated else 0), "%s should have its intended arm coverage" % item.name)
			if plated and pieces.size() == 3:
				_check(sprite.get("shield_arm", []).size() >= 2, "%s should cover the off arm" % item.name)
				_check(pieces[0].joint == Rig.WEAPON_SHOULDER and pieces[1].joint == Rig.WEAPON_ELBOW
					and pieces[2].joint == Rig.WEAPON_WRIST, "Arm plates must follow the shoulder, elbow, and weapon grip")
				_check(pieces[0].under_pauldron and not pieces[1].get("under_pauldron", false)
					and not pieces[2].get("under_pauldron", false), "Only the upper sleeve should tuck under the pauldron")
	_check(Armor.ANCHORS.helmet == Rig.HEAD and Armor.ANCHORS.shield == Rig.OFF_WRIST,
		"Helmets and shields should move with their respective joints")
	_check(Content.rival_armor_levels().size() >= player_sets.size(), "Rivals should have at least as many sets as the player")
	var rival_textures := {}
	for family in Content.rival_armor_levels():
		for slot in data.SLOTS:
			var piece := Armor.rival_piece(slot, family)
			if slot == "shoes":
				_check(Armor.boot_cuffs(piece).size() == 2, "%s rival boots should fit both trouser legs" % family)
			var texture: Texture2D = piece.get("texture")
			_check(texture != null and not rival_textures.has(texture), "Each rival set should have its own art in every slot")
			rival_textures[texture] = true
	var stage := Stage.new()
	stage.data = data
	for family in ["court", "glassguard", "bastion"]:
		var armor := {"helmet": family + "_helmet"}
		_check(stage._closed_helmet(armor, {}), "A closed %s helmet should cover the base head" % family)
		_check(not stage._closed_helmet(armor, {"armor": {"helmet": "rival_1"}}),
			"An open rival helmet must retain its visible face")
	var outfit := {"armor": {"chest": "riveted", "helmet": "blackened", "shield": "blackened",
		"pants": "riveted", "shoes": "riveted"}}
	var equipment := {}
	for slot in data.SLOTS:
		equipment[slot] = "bastion_" + slot
		_check(stage._armor_piece(equipment, outfit, slot) == Armor.rival_piece(slot, outfit.armor[slot]),
			"Every equipped rival slot should draw its own artwork")
		_check(stage._armor_piece({}, outfit, slot).is_empty(), "An empty armor slot should stay visible as cloth or skin")
	_check(stage._closed_helmet(equipment, outfit), "A closed rival helmet must hide the covered face")
	_check(not stage._closed_helmet({"helmet": "leather_helmet"}, {}), "An open helmet must retain the visible face")
	stage.free()

func _check_armor_fit() -> void:
	var lunge := Rig.Pose.new()
	lunge.spine = .40
	lunge.rear_leg = Rig.walk_leg(0, Vector2(-75, -95), .31)
	lunge.lead_leg = Rig.walk_leg(1, Vector2(86, -50), -.20)
	var bones := Rig.transforms(lunge)
	var hem := Rig.local(Vector2(676, 825))
	var shoulder := Rig.local(Rig.PIVOTS[Rig.OFF_SHOULDER])
	_check(Rig.bend_torso(hem, bones).is_equal_approx(bones[Rig.PELVIS] * hem)
		and Rig.bend_torso(shoulder, bones).is_equal_approx(bones[Rig.SPINE] * shoulder),
		"The breastplate should meet the belt while its shoulders follow a lean")
	_check_kneeling_boot({}, "starter")
	var leather := Armor.boot_cuffs(Armor.rival_piece("shoes", "leather"), true)
	for family in DirAccess.get_directories_at(Content.ARMOR_DIR):
		if family == "rival":
			continue
		var helmet := Armor.rival_piece("helmet", family)
		if helmet.get("closed", false) and family != "quarry-watch":
			_check(helmet.has("visor") and helmet.visor.w > 0, "%s should show the eye through its visor" % family)
		var chest := Armor.rival_piece("chest", family)
		if chest.has("weapon_arm"):
			_check_arm_fit(chest, family)
		for sleeve in chest.get("shield_arm", []):
			if sleeve.joint == Rig.OFF_ELBOW:
				_check(not sleeve.indices.is_empty() and sleeve.vertices.size() == sleeve.uv.size(),
					"%s should expose the hand inside its bracer" % family)
				_check_mesh_winding(sleeve.vertices, sleeve.indices, family + " off-arm bracer")
				_check_off_arm(sleeve, family)
		var boots := Armor.rival_piece("shoes", family)
		var kneel := _check_kneeling_boot(boots, family)
		var cuffs := Armor.boot_cuffs(boots)
		for part in boots.mesh:
			for sample in part.rim:
				_check(sample.uv.y < part.rows[1][0].z, "%s boot rim must sit above its next mesh row" % family)
			var cuff: Vector2 = cuffs[part.leg]
			_check(cuff.y > 0 and absf(cuff.x - Rig.ANKLES[part.leg].x) < cuff.y * .5,
				"%s opening should surround its ankle" % family)
		var pants := Armor.rival_piece("pants", family)
		for pose in [lunge, kneel]:
			var legs := []
			for part in pants.mesh:
				var transforms := Rig.transforms(pose)
				var boots_at_ankle := cuffs if pose == lunge else leather
				var vertices := Armor.leg_vertices(part, transforms, true, boots_at_ankle,
					pants.get("knee_blend", 46), part.leg)
				legs.append(vertices)
				_check_mesh_winding(vertices, part.indices, "%s leg %d" % [family, part.leg])
				var tucked := Armor.leg_vertices(part, transforms, true, boots_at_ankle,
					pants.get("knee_blend", 46), part.leg, true)
				_check_mesh_winding(tucked, part.indices, "%s tucked trousers" % family)
				for i in part.rim.size():
					_check(tucked[i].y < vertices[i].y - 10, "%s waistband should rise under the chest" % family)
				_check(tucked[-1].is_equal_approx(vertices[-1]), "%s ankle should stay in the boot" % family)
			var columns: int = pants.mesh[0].rim.size()
			for row in pants.mesh[0].joined_rows:
				_check(legs[0][row * columns + columns - 1].is_equal_approx(legs[1][row * columns]),
					"%s waist and crotch should stay joined when the legs move" % family)

func _check_kneeling_boot(boots: Dictionary, family: String) -> Rig.Pose:
	var toe := Armor.profile_toe(boots)
	var floor_y := Rig.local(Vector2(0, Rig.SOLE_Y)).y
	var front := Rig.local(Rig.ANKLES[1])
	var pose: Rig.Pose
	for frame in 11:
		pose = Rig.Pose.new()
		Rig.kneel_legs(pose, frame / 10.0, toe)
		var bones := Rig.transforms(pose)
		var lead := bones[Rig.LEAD_ANKLE]
		_check((lead * front).distance_to(front) < .1 and absf(lead.get_rotation()) < .001,
			"%s should keep the lead foot planted while yielding" % family)
		var tip: Vector2 = bones[Rig.REAR_ANKLE] * Rig.local(Rig.ANKLES[0] + toe)
		_check(tip.y <= floor_y + .1, "%s rear toe should clear the floor while turning" % family)
		if frame == 10:
			_check(pose.rear_profile and absf(tip.y - floor_y) < .1,
				"%s should land on the profile toe when kneeling" % family)
	return pose

func _check_off_arm(sleeve: Dictionary, family: String) -> void:
	var image: Image = sleeve.texture.get_image()
	if image.is_compressed():
		image.decompress()
	var elbow: Vector2 = Rig.PIVOTS[Rig.OFF_ELBOW]
	var wrist: Vector2 = Rig.PIVOTS[Rig.OFF_WRIST]
	var span := Vector2(INF, -INF)
	for i in sleeve.vertices.size():
		var uv: Vector2 = sleeve.uv[i]
		if uv.x >= 1 or uv.y >= 1 or image.get_pixelv(uv * Vector2(image.get_size())).a < .5:
			continue
		var point: Vector2 = (sleeve.fit * sleeve.vertices[i] - Rig.ORIGIN) / Rig.PIXEL_SCALE
		var depth := inverse_lerp(elbow.y, wrist.y, point.y)
		if depth > .30 and depth < .55:
			var offset := point.x - lerpf(elbow.x, wrist.x, depth)
			span.x = minf(span.x, offset)
			span.y = maxf(span.y, offset)
	_check(span.x < 0 and span.y > 0 and absf(span.x + span.y) * .5 < 14,
		"%s bracer should follow the bare arm between elbow and wrist" % family)

func _check_mesh_winding(vertices: PackedVector2Array, indices: PackedInt32Array, label: String) -> void:
	for i in range(0, indices.size(), 3):
		var a := vertices[indices[i]]
		var b := vertices[indices[i + 1]]
		var c := vertices[indices[i + 2]]
		if (b - a).cross(c - a) <= 0:
			_check(false, "%s folded over at triangle %d" % [label, i / 3])
			break

func _check_arm_fit(chest: Dictionary, family: String) -> void:
	var bracer: Dictionary = chest.weapon_arm[1]
	_check_mesh_winding(bracer.vertices, bracer.indices, family + " weapon-arm bracer")
	var glove: Dictionary = chest.weapon_arm[2]
	var image: Image = glove.texture.get_image()
	if image.is_compressed():
		image.decompress()
	# The centre can be hidden while a flared corner pokes through. Sample
	# the painted part of the whole cut, including the ends beyond the lip.
	var plate: Image = bracer.texture.get_image()
	if plate.is_compressed():
		plate.decompress()
	var edge := PackedVector2Array()
	var stride: int = bracer.columns
	for i in range(stride * 2 - 1, bracer.vertices.size(), stride):
		var a: Vector2 = bracer.uv[i - stride] * Vector2(plate.get_size())
		var b: Vector2 = bracer.uv[i] * Vector2(plate.get_size())
		var steps := ceili(a.distance_to(b))
		for j in steps:
			var t := float(j) / steps
			if plate.get_pixelv(a.lerp(b, t)).a > .15:
				edge.append(bracer.vertices[i - stride].lerp(bracer.vertices[i], t))
	_check(not edge.is_empty(), "%s should have a painted wrist edge" % family)
	if edge.is_empty():
		return
	# Measure the painted outline on each side of the elbow-to-wrist axis.
	# A sleeve can meet both joints and still sit behind the bare forearm.
	var elbow := Rig.local(Rig.PIVOTS[Rig.WEAPON_ELBOW])
	var arm: Vector2 = bracer.fit * bracer.socket - elbow
	var axis := arm.normalized()
	var cap := Vector2(INF, -INF)
	var middle := Vector2(INF, -INF)
	for i in bracer.vertices.size():
		var source: Vector2 = bracer.uv[i] * Vector2(plate.get_size())
		if source.y >= plate.get_height() or source.x > bracer.socket.x * .75 or plate.get_pixelv(source).a < .5:
			continue
		var original: Vector2 = bracer.fit * source
		var fitted: Vector2 = bracer.fit * bracer.vertices[i]
		var along := axis.dot(original - elbow)
		var across := axis.cross(fitted - elbow) / Rig.PIXEL_SCALE
		if absf(along) < 20 * Rig.PIXEL_SCALE:
			cap.x = minf(cap.x, across)
			cap.y = maxf(cap.y, across)
		elif absf(along / arm.length() - .48) < .12:
			middle.x = minf(middle.x, across)
			middle.y = maxf(middle.y, across)
			_check(axis.dot(fitted - original) > 0, "%s bracer should extend toward the hand" % family)
	_check(cap.y - cap.x > 55 and cap.y - cap.x < 120, "%s elbow cap should follow the arm width" % family)
	_check(middle.x < -35 and middle.y > 50 and middle.y - middle.x < 140,
		"%s plate should span the bare forearm on both sides of the joint line" % family)
	var palm: Vector3 = glove.get("palm", Armor.DEFAULT_PALM)
	var anchor: Vector2 = glove.fit * Vector2(palm.x, palm.y)
	_check(anchor.distance_to(Rig.local(Rig.GRIP)) < .01 and is_equal_approx(glove.fit.get_rotation(), palm.z),
		"%s knuckles should line up with the bare hand's grip" % family)
	var finger: int = glove.weights.find(0.0)
	_check(finger >= 0, "%s fingers should stay rigid when the cuff bends" % family)
	var pose := Rig.Pose.new()
	for step in 72:
		var turn := TAU * step / 72.0
		pose.weapon_arm = Vector3(-.68, .42, turn)
		var bones := Rig.transforms(pose)
		var forearm := Armor.forearm_transform(bracer, bones)
		var hinge: Vector2 = bracer.fit.affine_inverse() * elbow
		_check((forearm * hinge).distance_to(bones[Rig.WEAPON_ELBOW] * elbow) < .01,
			"%s forearm should stay at the elbow when the wrist turns" % family)
		for angle in [Stage.BLADE_GRIP_ANGLE, Stage.BLUNT_GRIP_ANGLE]:
			var grip_turn: float = angle - Stage.BLADE_GRIP_ANGLE
			var points := Armor.glove_vertices(glove, bones, grip_turn)
			var knuckle: Vector2 = anchor + (glove.vertices[finger] - anchor).rotated(grip_turn)
			_check(points[finger].distance_to(bones[Rig.WEAPON_WRIST] * knuckle) < .01,
				"%s fingers should turn with the handle around the grip" % family)
			_check(_glove_covers_edge(glove, points, image, forearm * edge),
				"%s gauntlet should cover the bracer at wrist %.2f and grip %.2f" % [family, turn, angle])

# Invert just the triangles touching the cut to sample the rendered
# glove. A rigid palm transform misses the flexing part of the cuff.
func _glove_covers_edge(glove: Dictionary, points: PackedVector2Array, image: Image,
		edge: PackedVector2Array) -> bool:
	var indices: PackedInt32Array = glove.indices
	var uv: PackedVector2Array = glove.uv
	var bounds := Rect2(edge[0], Vector2.ZERO)
	for point in edge:
		bounds = bounds.expand(point)
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		var triangle := Rect2(points[a], Vector2.ZERO).expand(points[b]).expand(points[c])
		if not triangle.intersects(bounds, true):
			continue
		var basis := Transform2D(points[b] - points[a], points[c] - points[a], points[a])
		if basis.determinant() <= 0:
			return false
		var to_uv := Transform2D(uv[b] - uv[a], uv[c] - uv[a], uv[a]) * basis.affine_inverse()
		for j in range(edge.size() - 1, -1, -1):
			if Geometry2D.point_is_inside_triangle(edge[j], points[a], points[b], points[c]):
				var pixel := (to_uv * edge[j]) * Vector2(image.get_size())
				if image.get_pixelv(pixel).a > .9:
					edge.remove_at(j)
		if edge.is_empty():
			return true
	return false

func _check_fighter_rig() -> void:
	var pose := Rig.Pose.new()
	var rest := Rig.transforms(pose)
	pose.weapon_arm.z = .45
	pose.head = -.30
	var posed := Rig.transforms(pose)
	_check(posed[Rig.WEAPON_ELBOW] == rest[Rig.WEAPON_ELBOW] and posed[Rig.OFF_WRIST] == rest[Rig.OFF_WRIST]
		and not (posed[Rig.WEAPON_WRIST] * Rig.local(Rig.GRIP)).is_equal_approx(Rig.local(Rig.GRIP)),
		"The weapon wrist should turn the grip without moving either elbow or the off hand")
	_check(posed[Rig.HEAD] != rest[Rig.HEAD] and posed[Rig.SPINE] == rest[Rig.SPINE],
		"The head should move independently of the spine")
	var strike_wrist := Vector2(882, 564)
	pose.spine = .14
	pose.weapon_arm = Rig.aim_weapon_arm(strike_wrist, .92)
	posed = Rig.transforms(pose)
	_check((posed[Rig.WEAPON_WRIST] * Rig.local(Rig.PIVOTS[Rig.WEAPON_WRIST])).is_equal_approx(
		posed[Rig.SPINE] * Rig.local(strike_wrist)) and is_equal_approx(posed[Rig.WEAPON_WRIST].get_rotation(), 1.06),
		"A strike should reach its authored wrist pose as the torso turns")
	pose.spine = 0.0
	var lift := Vector2(42, -92)
	pose.rear_leg = Rig.walk_leg(0, lift, .16)
	pose.lead_leg = Rig.walk_leg(1, -lift * Vector2(.5, -.8), -.12)
	posed = Rig.transforms(pose)
	var rear_target := Rig.local(Rig.ANKLES[0] + lift)
	var lead_target := Rig.local(Rig.ANKLES[1] - lift * Vector2(.5, -.8))
	_check((posed[Rig.REAR_ANKLE] * Rig.local(Rig.ANKLES[0])).is_equal_approx(rear_target)
		and (posed[Rig.LEAD_ANKLE] * Rig.local(Rig.ANKLES[1])).is_equal_approx(lead_target),
		"The two ankles should reach their own walking targets")
	_check(is_equal_approx(posed[Rig.REAR_ANKLE].get_rotation(), .16)
		and is_equal_approx(posed[Rig.LEAD_ANKLE].get_rotation(), -.12), "Each foot should keep its own angle")
	pose.rear_leg = Rig.walk_leg(0, Vector2(-300, -30), 0.0)
	posed = Rig.transforms(pose)
	_check(is_equal_approx((posed[Rig.REAR_ANKLE] * Rig.local(Rig.ANKLES[0])).y, Rig.local(Rig.ANKLES[0] - Vector2(0, 30)).y),
		"A stride beyond the leg's reach should still keep the planted foot at its floor height")

func _check_empty_hands(stage: Control, data: RefCounted) -> void:
	for arena in data.arenas.size():
		var town := Stage.TownAmbience.new(data, 1729) if arena == 0 else Stage.VenueTownAmbience.new(data, arena)
		town._walks.resize(2)
		for i in 2:
			var start := Vector2(470, 730)
			var end := Vector2(1070, 730)
			town._walks[i].merge({"start": 0.0, "scene": "walk", "duration": 8.0, "stop": 5.0,
				"pause": 0.0, "period": 1.0, "route": 0, "from": start if i == 0 else end,
				"to": end if i == 0 else start, "loadout": {} if i == 0 else {"armor": {"shield": "court_shield"}}}, true)
		var crossing := town.pedestrians(4.0)
		_check(crossing.size() == 2 and crossing[0].feet.distance_to(crossing[1].feet) < 1,
			"Two walkers should pass each other in town %d" % arena)
		for actor in crossing:
			_check(not actor.has("greeting") and actor.pace == 1, "Passing a stranger should leave the walk uninterrupted")
			var contacts := Stage._street_contacts(actor, 205)
			var forward := Rig.Pose.new()
			var back := Rig.Pose.new()
			stage._street_step(forward, 0, contacts, 1, actor.loadout)
			stage._street_step(back, .5, contacts, 1, actor.loadout)
			_check(forward.weapon_arm.x < back.weapon_arm.x and forward.off_arm.x > back.off_arm.x,
				"Empty hands swing opposite the matching leg on consecutive strides")

func _check_street_walk(stage: Control, data: RefCounted) -> void:
	var town := Stage.TownAmbience.new(data, 1729)
	var walk: Dictionary = town._walks[0]
	var route: Array = Stage.TownAmbience.WALK_ROUTES[0]
	walk.merge({"start": 0.0, "duration": 10.0, "stop": 4.0, "pause": 2.0, "period": 1.0,
		"route": 0, "from": route[0], "to": route[1]}, true)
	for direction in 2:
		var previous := [Vector2.ZERO, Vector2.ZERO]
		var planted := [-1, -1]
		var heel_strike := false
		var push_off := false
		var lead := [0.0, 0.0]
		var drift := 0.0
		for frame in range(30, 240):
			var actor: Dictionary = town.pedestrians(frame / 30.0)[0]
			var height: float = (actor.feet.y - Stage.TOWN_GROUND_HORIZON) * actor.stature
			var width: float = actor.look.build * .01 * (-1 if actor.facing_left else 1)
			var pose := Rig.Pose.new()
			var contacts := Stage._street_contacts(actor, height)
			var sink: float = stage._street_step(pose, actor.phase, contacts, actor.pace, actor.loadout)
			var bones := Rig.transforms(pose)
			var feet := PackedVector2Array()
			for side in 2:
				var bone := bones[Rig.REAR_ANKLE if side == 0 else Rig.LEAD_ANKLE]
				var cycle := fposmod(actor.phase + side * .5, 1)
				var world := Transform2D(0, actor.feet + Vector2.DOWN * height * sink)
				world = world.scaled_local(Vector2(width, 1) * height / 1024) * bone
				feet.append(world * Rig.local(Rig.ANKLES[side]))
				if cycle > Stage.TownAmbience.SUPPORT:
					planted[side] = -1
					continue
				# The heel stays put as the shoe settles. After mid-stance
				# the toe is the fixed point while the heel rolls up.
				var pivot := int(cycle > .25)
				var point := Stage.STREET_HEEL if pivot == 0 else Stage.STREET_TOE
				var contact := world * Rig.local(Rig.ANKLES[side] + point)
				if planted[side] == pivot:
					drift = maxf(drift, previous[side].distance_to(contact))
				else:
					previous[side] = contact
					planted[side] = pivot
				heel_strike = heel_strike or (cycle < .05 and bone.get_rotation() < -.12)
				push_off = push_off or (cycle > .5 and bone.get_rotation() > .32)
			var gap := (feet[0].x - feet[1].x) / (height * width)
			lead[0] = maxf(lead[0], gap)
			lead[1] = maxf(lead[1], -gap)
		_check(heel_strike and push_off, "A town step should land heel first and push off the toe")
		_check(drift < 1.0, "Heel and toe pivots should stay on their cobblestone through bends and stops")
		_check(minf(lead[0], lead[1]) > .09, "Both feet should pass each other during a town stride")
		var start: Vector2 = walk.from
		walk.from = walk.to
		walk.to = start

func _check_presentation(data: RefCounted) -> void:
	var stage := Stage.new()
	stage.data = data
	_check_street_walk(stage, data)
	_check_empty_hands(stage, data)
	stage.full_arena = true
	stage.kind = "battle"
	stage.positions = [12, 17]
	stage.left_loadout = {"armor": {"shoes": "court_shoes"}, "weapon": "dagger"}
	var steps: Array[bool] = []
	stage.foot_planted.connect(func(armored: bool) -> void: steps.append(armored))
	var change := {"action": "advance", "side": 0, "positions": [14, 17], "damage": 0, "armor_hit": 0, "critical": false}
	stage.animate(change)
	stage._process(1.0)
	_check(steps == [true, true, true, true], "A two-space advance should sound four boot plants even on a long frame")
	change.action = "attack"
	stage.animate(change)
	var dagger_time := stage.impact_time
	stage.left_loadout.weapon = "kilnfall"
	stage.animate(change)
	_check(stage.impact_time > dagger_time, "Kilnfall should take longer to swing than a dagger")
	change.action = "cast"
	change.utility = "shield"
	change.spell_id = "holdfast"
	stage.animate(change)
	_check(stage.crimson_wards == [true, false], "Holdfast should color only the caster's ward")
	change.spell_id = "magic_shield"
	stage.animate(change)
	_check(not stage.crimson_wards[0], "Magic Shield should replace the Holdfast effect")
	stage.free()

func _check_ambience(data: RefCounted) -> void:
	var town := Stage.TownAmbience.new(data, 1729)
	var smith_beats := [0]
	town.sound_requested.connect(func(cue: String) -> void:
		if cue == "smith":
			smith_beats[0] += 1)
	for tick in 118:
		town.advance(tick * .1)
	_check(smith_beats[0] == Stage.TownAmbience.SMITH_BEATS.size(),
		"The smith should sound once per strike even when the frame crosses a beat")
	town.daylight = 3
	town.advance(13.2)
	_check(smith_beats[0] == Stage.TownAmbience.SMITH_BEATS.size(), "The smith should be quiet after dark")
	var scenes := {}
	for tick in range(54, 1800):
		var time := tick * .25
		town.advance(time)
		for walker in town.pedestrians(time):
			scenes[walker.scene] = true
			_check(walker.feet.y > Stage.TOWN_GROUND_HORIZON and walker.feet.is_finite() and walker.pace >= 0 and walker.pace <= 1,
				"A pedestrian should stay inside the street perspective and ease to a stop")
	_check(scenes.size() >= 3, "Long visits should include encounters beyond ordinary foot traffic")
	var stage := Stage.new()
	stage.data = data
	stage.kind = "battle"
	stage.full_arena = true
	stage.ambience = Stage.Ambience.OFF
	var impacts := [0]
	stage.impact_reached.connect(func() -> void: impacts[0] += 1)
	stage.animate({"action": "advance", "side": 0, "positions": [4, 7], "damage": 0, "armor_hit": 0})
	stage._process(1)
	_check(impacts[0] == 1 and stage.elapsed == stage.action_time and stage._scuffs.is_empty(),
		"Turning off ambience should keep turn cues and skip footprints")
	stage.ambience = Stage.Ambience.FULL
	for i in 20:
		stage.animate({"action": "advance", "side": 0, "positions": [3 + i % 2, 7], "damage": 0, "armor_hit": 0})
		stage._process(1)
	_check(stage._scuffs.size() == 32, "Long fights should retain only the most recent footprints")
	stage.free()

func _check_skin_tones() -> void:
	var original := Rig._skin_texture(0).get_image()
	var deep := Rig._skin_texture(3).get_image()
	for spot in [Vector2i(558, 169), Vector2i(190, 525), Vector2i(740, 595), Vector2i(859, 643)]:
		var before := original.get_pixelv(spot)
		var after := deep.get_pixelv(spot)
		_check(after.r < before.r - .1 and is_equal_approx(after.a, before.a),
			"Deep skin should shade the face, both arms, and the weapon hand without changing opacity")
	for spot in [Vector2i(490, 540), Vector2i(325, 1080)]:
		_check(original.get_pixelv(spot) == deep.get_pixelv(spot), "Skin tones should leave clothing colors intact")
	for index in range(1, Rig.Appearance.SKIN.size()):
		var variant := Rig._skin_texture(index).get_image()
		for spot in [Vector2i(740, 595), Vector2i(465, 170), Vector2i(517, 237), Vector2i(511, 270)]:
			_check(variant.get_pixelv(spot) != original.get_pixelv(spot),
				"Skin tones should cover the forearm, ear, and shaded neck")
		for spot in [Vector2i(490, 540), Vector2i(560, 143), Vector2i(580, 202)]:
			_check(variant.get_pixelv(spot) == original.get_pixelv(spot),
				"Skin tones should leave the shirt, eye white, and teeth untouched")
	var original_hair := Rig._hair_texture(0).get_image()
	var hair_sample := Vector2i(155, 76)
	for index in range(1, Rig.Appearance.HAIR.size()):
		var variant := Rig._hair_texture(index).get_image()
		_check(variant.get_pixelv(hair_sample) != original_hair.get_pixelv(hair_sample),
			"Hair shades should produce distinct hair colors")
		for face in [Vector2i(218, 115), Vector2i(222, 167), Vector2i(116, 173)]:
			_check(variant.get_pixelv(face).a == 0.0, "Hair color should leave the forehead, cheek, and ear untouched")

func _check_weapon_grips(data: RefCounted) -> void:
	var stage := Stage.new()
	stage.data = data
	var pose := stage._rest_pose({"weapon": "glass_sabre"})
	var bones := Rig.transforms(pose)
	var sprite := Content.weapon_art("glass_sabre")
	var grip_angle := stage._weapon_rotation({"weapon": "glass_sabre"})
	var blade_lean := deg_to_rad(10.0)
	var blade: Vector2 = bones[Rig.WEAPON_WRIST].basis_xform(((sprite.tip - sprite.grip) * sprite.scale).rotated(grip_angle))
	var fist := bones[Rig.WEAPON_WRIST].basis_xform(Vector2.RIGHT)
	var sabre_shaft := bones[Rig.WEAPON_WRIST].basis_xform(Stage._grip_axis(sprite).rotated(grip_angle))
	_check(is_equal_approx(sabre_shaft.angle() - fist.angle(), deg_to_rad(-72.0)),
		"The Glass sabre's handle should follow the painted fist")
	var upright_arm := Rig.aim_weapon_arm(Vector2(815, 515), 0.0)
	_check(is_equal_approx(fist.angle(), blade_lean)
		and absf(pose.weapon_arm.y - upright_arm.y - blade_lean) < .01
		and absf(pose.weapon_arm.z - upright_arm.z) < .01,
		"The forearm and fist should turn forward together with the blade")
	stage.size = Vector2(680, 760)
	stage.left_loadout = {"weapon": "glass_sabre"}
	var tip: Vector2 = bones[Rig.WEAPON_WRIST] * Rig.local(Rig.GRIP) + blade
	_check(stage.size.y * .96 + tip.y * stage._portrait_height() / 1024.0 >= stage.size.y * .04,
		"The portrait should show the entire sabre")
	for recovery in [0.0, 1.0]:
		var arm := stage._swing_arm(Vector3(752, 516, -1.31), Vector3(891, 568, .94),
			Vector3(825, 672, 1.48), Vector3(63, -61, 0), recovery, recovery, recovery,
			stage._rest_hand({"weapon": "glass_sabre"}), grip_angle)
		_check(arm.is_equal_approx(pose.weapon_arm), "The swing should start and finish at the sabre's resting grip")
	for weapon in data.items.values():
		if weapon.kind != "weapon":
			continue
		var gear := {"weapon": weapon.id}
		var arm := stage._rest_pose(gear)
		var rotation := stage._weapon_rotation(gear)
		var handle := Stage._grip_axis(Content.weapon_art(weapon.id)).normalized().rotated(rotation)
		var hand := Rig.transforms(arm)[Rig.WEAPON_WRIST]
		var angle := (hand.basis_xform(handle)).angle()
		if int(weapon.art) == 1:
			_check(stage._rest_hand(gear).y > Stage.BLADE_REST_HAND.y and absf(arm.weapon_arm.z) < .03
				and angle < -.55 and angle > -.90, "%s should sit low with a straight wrist and slanted shaft" % weapon.name)
		else:
			_check(arm.weapon_arm.is_equal_approx(pose.weapon_arm) and is_equal_approx(angle, deg_to_rad(-62.0)),
				"%s should carry its handle at the same forward angle through the fist" % weapon.name)
	stage.free()

func _check_rival_weapon_art(data: RefCounted) -> void:
	var textures := {}
	for item in data.items.values():
		if item.kind != "weapon":
			continue
		var sprite := Content.weapon_art(item.id, true)
		if not _check(not sprite.is_empty(), "%s should have rival weapon art" % item.name):
			continue
		var texture: Texture2D = load(sprite.texture)
		var bounds := Rect2(Vector2.ZERO, texture.get_size())
		_check(texture != Stage.weapon_icon(item).atlas and not textures.has(texture.resource_path),
			"%s should use its own rival sprite" % item.name)
		_check(bounds.has_point(sprite.grip) and bounds.has_point(sprite.tip) and sprite.grip != sprite.tip,
			"%s should have distinct grip and contact points inside its texture" % item.name)
		textures[texture.resource_path] = true

func _check_damage_splash(data: RefCounted) -> void:
	var rules: Dictionary = data.rules.duplicate()
	rules.minimum_hit = 1.0
	rules.maximum_hit = 1.0
	rules.base_crit = 1.0
	rules.crit_chance_cap = 1.0
	rules.crit_power = 2.0
	rules.block_cap = 0.0
	var attacker: Dictionary = data.fighter("Striker", data.stats_empty(), {"weapon": "sword"})
	attacker.weapon = attacker.weapon.duplicate()
	attacker.weapon.damage = 150
	var target: Dictionary = data.fighter("Target", data.stats_empty(), {})
	target.max_hp = 200
	target.hp = 200
	var bout := Duel.new(data, attacker, target, 42, 1, {"rules": rules})
	var hit := bout.act("attack")
	var stage := Stage.new()
	stage.kind = "battle"
	stage.full_arena = true
	stage.animate(hit)
	stage._process(stage.impact_time * .5)
	_check(stage.damage_splashes[1].amount == 0, "Damage should stay hidden during windup")
	stage._process(stage.impact_time * .5)
	_check(hit.critical and stage.damage_splashes[1].amount == 300 and hit.damage == 200 and hit.health[1] == 0
		and bout.winner == 0, "A lethal critical should show the full 300 while removing only the remaining 200 HP")
	_check(stage.damage_splashes[1].bloodied, "A critical hit to health should draw the blood splat")
	var first := stage.damage_splashes[1]
	_check(first.opacity_at(stage.idle_time + 1.5) == 1 and first.opacity_at(stage.idle_time + 2.1) == 0,
		"Critical damage should hold at full opacity before fading")
	var reply := hit.duplicate()
	reply.merge({"side": 1, "blocked": true, "critical": false, "hit_damage": 26}, true)
	stage.animate(reply)
	stage._process(stage.impact_time)
	var guard := stage.damage_splashes[0]
	_check(guard.guarded and not guard.bloodied and guard.amount == 26 and first.amount == 300
		and first.opacity_at(stage.idle_time) == 1 and guard.opacity_at(stage.idle_time + 1.2) == 1,
		"A guarded reply should show a shield while the opposing critical remains visible")
	target.armor = 350
	var protected := Duel.new(data, attacker, target, 42, 1, {"rules": rules})
	stage.animate(protected.act("attack"))
	stage._process(stage.impact_time)
	_check(stage.damage_splashes[1].amount == 300 and not stage.damage_splashes[1].bloodied,
		"A critical absorbed by armor should clear the previous splat and still show its damage")
	stage.free()
	target.armor = 30
	target.magic_shield = 15
	var armored := Duel.new(data, attacker, target, 42, 1, {"rules": rules, "regular_bout": true})
	var blow := armored.act("attack")
	_check(blow.hit_damage == 285 and blow.shield_absorbed == 15 and blow.armor_hit == 30 and blow.damage == 199
		and blow.health[1] == 1, "Count armor in the hit, exclude the ward and preserve the yield floor")

func _check_hit_feedback() -> void:
	var stage := Stage.new()
	var guard_pose := Rig.Pose.new()
	stage._brace(guard_pose, 1.0, true)
	var guard_bones := Rig.transforms(guard_pose)
	var raised_shield := guard_bones[Rig.OFF_WRIST] * Stage.SHIELD_CENTER
	_check(raised_shield.x > Stage.SHIELD_CENTER.x and raised_shield.y < Stage.SHIELD_CENTER.y,
		"A shielded block should lift the shield toward the incoming blow")
	var strike := {"action": "attack", "side": 0, "critical": false, "blocked": false, "damage": 0, "armor_hit": 5,
		"positions": [14, 15], "health": [44, 44]}
	stage.animate(strike)
	var strike_time := stage.action_time
	var armor_recoil := stage._hit_recoil(.13)
	_check(not stage._bloodied_hit() and not stage._knockout(), "A hit absorbed by armor should not draw blood or topple the fighter")
	strike.damage = 5
	strike.armor_hit = 0
	strike.health = [44, 39]
	stage.animate(strike)
	_check(stage._bloodied_hit() and stage._hit_recoil(.13) > armor_recoil, "A health hit should add blood and a stronger flinch")
	stage.full_arena = true
	stage.kind = "battle"
	var impacts := [0]
	var finished := [0]
	stage.impact_reached.connect(func() -> void: impacts[0] += 1)
	stage.turn_animation_finished.connect(func() -> void: finished[0] += 1)
	stage._process(stage.impact_time + .01)
	stage._process(.02)
	_check(impacts[0] == 1 and is_equal_approx(stage.elapsed, stage.impact_time) and stage.contact_hold_elapsed > 0.0,
		"Landed strikes should signal impact once and hold the pose while the particles move")
	stage._process(.10)
	_check(impacts[0] == 1 and stage.elapsed > stage.impact_time, "The strike should recover after the hold")
	var miss := strike.duplicate()
	miss.miss = true
	miss.damage = 0
	stage.animate(miss)
	stage._process(stage.impact_time + .01)
	_check(impacts[0] == 2 and stage.damage_splashes[1].amount == 5 and stage.contact_hold_left == 0.0 and stage.elapsed > stage.impact_time,
		"A missed swing should follow through without erasing the previous hit")
	strike.health = [44, 0]
	strike.action = "quick"
	stage.animate(strike)
	_check(stage._knockout() and stage.action_time > strike_time, "A standard knockout should leave time for the full collapse")
	stage._process(stage.impact_time + .01)
	# This frame time used to round elapsed below the impact threshold during hit-stop.
	for frame in 400:
		stage._process(.005037)
	_check(impacts[0] == 3 and finished[0] == 1 and is_equal_approx(stage.elapsed, stage.action_time),
		"A knockout must play its impact and finish once even when hit-stop crosses a floating-point boundary")
	strike.action = "attack"
	strike.ring_out = true
	strike.positions = [29, 31]
	stage.animate(strike)
	_check(not stage._knockout() and not stage._bloodied_hit(), "A ring-out should use the fall into the pit")
	stage.free()

func _check_fatality_variants(data: RefCounted) -> void:
	var stage := Stage.new()
	stage.data = data
	stage.lethal_bout = true
	var fatal := {"action": "cast", "side": 0, "critical": false, "blocked": false, "miss": false, "damage": 5, "armor_hit": 0,
		"positions": [14, 15], "health": [44, 0]}
	for spell in ["fireball", "lightning", "meteor", "hellfire", "storm", "arc", "verdigris_bolt", "sunseal"]:
		stage.left_loadout = {"spell": spell}
		stage.animate(fatal)
		var art := int(data.items[spell].art)
		_check(stage.finisher == ("ash" if art in [1, 7] else "burn") and stage.finishing_spell_art == art,
			"%s should choose its own fatal effect" % spell)
	var survived := fatal.duplicate()
	survived.health = [44, 1]
	stage.animate(survived)
	_check(stage.finisher.is_empty() and stage.finishing_spell_art == -1, "An ordinary spell hit should clear any previous fatal effect")
	var yielded := survived.duplicate()
	yielded.yielded = 1
	stage.lethal_bout = false
	stage.animate(yielded)
	_check(stage.finisher.is_empty(), "A first-blood spell hit should still finish with a yield")
	stage.lethal_bout = true
	fatal.action = "power"
	stage.right_loadout = {"weapon": "sword"}
	fatal.side = 1
	fatal.health = [0, 44]
	stage.animate(fatal)
	_check(stage.finisher == "arm", "Fatal blade power attacks should detach the weapon arm on either side")
	fatal.action = "attack"
	stage.animate(fatal)
	_check(stage.finisher == "decapitation", "Normal fatal blade attacks should still decapitate")
	stage.right_loadout.weapon = "mace"
	stage.animate(fatal)
	_check(stage.finisher == "heart", "Blunt weapons should retain their existing finisher")
	stage.free()

func _check_spell_damage(data: RefCounted) -> void:
	var mage: Dictionary = data.fighter("Mage", data.build_stats("mage", 40), {"spell": "storm"})
	var rival: Dictionary = data.fighter("Rival", data.stats_empty(), {})
	rival.stats.Magic = 10
	rival.armor = 4
	var rules: Dictionary = data.rules.duplicate()
	rules.minimum_hit = 1.0
	rules.maximum_hit = 1.0
	rules.block_cap = 0.0
	var regular := Duel.new(data, mage, rival, 42, 5, {"rules": rules, "regular_bout": true})
	var lethal := Duel.new(data, mage, rival, 42, 5, {"rules": rules})
	var raw := regular.action_damage("cast", mage)
	var resisted := regular.action_damage("cast", mage, rival)
	var combat_damage := roundi(resisted) - int(rival.armor)
	_check(is_equal_approx(raw - resisted, 10 * float(rules.spell_resistance_per_magic)),
		"Defender Magic should subtract damage before armor")
	_check(regular.act("cast").damage == combat_damage and lethal.act("cast").damage == combat_damage,
		"Both fight types should use the same spell damage and agree with the preview")
	_check(is_equal_approx(regular.action_damage("attack", mage), regular.action_damage("attack", mage, rival)),
		"Magic resistance should only affect spells")

	var veteran := mage.duplicate(true)
	veteran.stats.Magic += 1
	var bonus := regular.action_damage("cast", veteran, rival) - resisted
	_check(is_equal_approx(bonus, float(rules.damage_per_magic)), "One Magic point should increase spell damage by the configured amount")
	_check(regular.cost("cast", 0) == int(mage.spell.energy) and lethal.cost("cast", 0) == int(mage.spell.energy),
		"Spell stamina cost should be the same in both fight types")

	var previous_rules := rules.duplicate()
	previous_rules.bout_spell_base_multiplier = 0.5
	previous_rules.damage_per_magic = 0.72
	previous_rules.erase("spell_resistance_per_magic")
	var legacy_mage := mage.duplicate(true)
	legacy_mage.spell.damage = 29
	var saved := Duel.new(data, legacy_mage, rival, 42, 5, {"rules": previous_rules, "first_blood": true})
	_check(saved.act("cast").damage == roundi(14.5 + mage.stats.Magic * 0.72) - 4 and saved.winner == 0,
		"An old bout should retain its half base damage and ignore the new resistance")
	rival.armor = 2
	var legacy_rules := rules.duplicate()
	legacy_rules.bout_ranged_spells_armor_only = true
	var mode := {"rules": legacy_rules, "first_blood": true}
	var edge_hit := Duel.new(data, mage, rival, 42, 3, mode)
	var chip := edge_hit.act("cast")
	_check(chip.hit_damage == 2 and chip.armor_hit == 2 and chip.damage == 0 and edge_hit.winner == -2,
		"A saved armor-only ranged spell should stop at the last armor point")
	rival.armor = 0
	var opener := Duel.new(data, mage, rival, 42, 5, mode)
	_check(not opener.act("cast").valid and opener.fighters[0].casts == mage.casts,
		"A ranged cast against an unarmored rival should be unavailable and preserve the charge")
	rival.weapon = data.items.court_mace
	var inside_reach := Duel.new(data, mage, rival, 42, 2, mode)
	_check(inside_reach.act("cast").damage > 0 and inside_reach.winner == 0,
		"An old first-blood spell inside the rival's weapon reach can still win immediately")

func _check_yield_bout(data: RefCounted) -> void:
	var stats: Dictionary = data.stats_empty()
	stats.Magic = 80
	stats.Charisma = 80
	var mage: Dictionary = data.fighter("Mage", stats, {"spell": "lightning"})
	mage.spell = mage.spell.duplicate()
	mage.spell.damage = 80
	var rival: Dictionary = data.fighter("Rival", data.stats_empty(), {})
	rival.hp = 50
	rival.max_hp = 50
	rival.armor = 2
	var rules: Dictionary = data.rules.duplicate()
	rules.minimum_hit = 1.0
	rules.maximum_hit = 1.0
	rules.block_cap = 0.0
	rules.taunt_provoke = 0.0
	rules.taunt_provoke_per_charisma = 0.0
	for regular in [true, false]:
		for distance in [1, 5]:
			for action in ["cast", "taunt"]:
				var bout := Duel.new(data, mage, rival, 42, distance, {"rules": rules, "regular_bout": regular})
				var damage := Duel.taunt_damage(rules, stats.Charisma) if action == "taunt" else roundi(bout.action_damage(action, mage, rival))
				var preview_damage := bout.health_damage(action, damage, rival)
				var opening := bout.act(action)
				_check(opening.hit_damage == damage and opening.armor_hit == 2 and opening.damage == preview_damage and opening.health[1] == (1 if regular else 0)
					and bout.winner == 0 and opening.get("yielded", -1) == (1 if regular else -1),
					"An overwhelming %s should resolve normally at distance %d in either fight type" % [action, distance])
	mage.weapon = mage.weapon.duplicate()
	mage.weapon.damage = 120
	var melee := Duel.new(data, mage, rival, 42, 1, {"rules": rules})
	_check(melee.act("attack").health[1] == 0 and melee.winner == 0,
		"A tournament melee hit can still be decisive")
	var capped_rules := rules.duplicate()
	capped_rules.opening_spell_taunt_health_percent = 25.0
	var capped_death_match := Duel.new(data, mage, rival, 42, 5, {"rules": capped_rules})
	_check(capped_death_match.act("cast").health[1] == 13 and capped_death_match.winner == -2,
		"A saved fight with a configured opening floor should retain it")
	capped_death_match.act("guard")
	_check(capped_death_match.act("cast").health[1] == 0 and capped_death_match.winner == 0,
		"The old opening floor should still allow a decisive follow-up")
	var legacy_rules := rules.duplicate()
	legacy_rules.erase("opening_spell_taunt_health_percent")
	var legacy_bout := Duel.new(data, mage, rival, 42, 5, {"rules": legacy_rules, "regular_bout": true})
	_check(legacy_bout.act("cast").health[1] == 10 and legacy_bout.winner == -2,
		"An older regular fight should still cap its first ranged hit at the yield line")
	var legacy_death_match := Duel.new(data, mage, rival, 42, 5, {"rules": legacy_rules})
	_check(legacy_death_match.act("cast").health[1] == 0 and legacy_death_match.winner == 0,
		"An older death match should still replay its lethal opening spell")

func _check_prepared_magic(data: RefCounted) -> void:
	var stats: Dictionary = data.stats_empty()
	stats.Magic = 16
	stats.Vitality = 8
	var run := Campaign.new(data)
	var slot := int(Time.get_unix_time_from_system() * 1000000)
	run.create(slot, "Caster", 0, 0, stats)
	run.state.level = 13
	run.state.gold = 500
	var fireball: Dictionary = data.items.fireball
	var shield: Dictionary = data.items.magic_shield
	_check(data.spell_slots(0) == 2 and data.spell_slots(9) == 2 and data.spell_slots(10) == 3
		and data.spell_slots(20) == 4 and data.spell_slots(60) == 8 and data.spell_slots(200) == 8,
		"Prepared capacity should increase at ten-point Magic thresholds up to eight")
	_check(run.purchase(fireball).is_empty() and run.purchase(shield).is_empty(), "Spells should be bought directly into free slots")
	var gold := int(run.state.gold)
	run.purchase(fireball, 2)
	_check(run.state.loadout.spells == ["fireball", "magic_shield"] and run.state.gold == gold, "Preparing a duplicate must not charge gold or waste a slot")
	_check(run.upgrade_spell("push") != "" and run.upgrade_spell(fireball.id).is_empty()
		and run.upgrade_spell(fireball.id).is_empty() and run.state.gold == gold - ceili(float(fireball.price) * .5),
		"A prepared spell's second cast should cost half its price rounded up and charge once")
	gold = int(run.state.gold)
	run.purchase(data.items.push, 0)
	_check(run.state.loadout.spells[0] == "push" and run.state.gold == gold - int(data.items.push.price)
		and not run.spell_is_upgraded(fireball.id), "A replacement should remove the old spell's second cast")
	run.clear_spell(0)
	gold = int(run.state.gold)
	run.purchase(fireball, 0)
	_check(run.state.gold == gold - int(fireball.price), "Buying a previously replaced spell should charge again")
	_check(run.upgrade_spell(shield.id).is_empty(), "A prepared utility spell should support a second cast")
	run.purchase(data.items.potion)
	run.purchase(data.items.armor_potion)
	_check(run.state.loadout.draught == "armor_potion" and run.state.loadout.spells.size() == 2, "A potion should occupy its own single pouch")
	var snapshot := run.start_bout(false, 42)
	var saved := run.open_bout(snapshot) as Duel
	var ward_action := Duel.slot_action(1)
	var ward := saved.act(ward_action)
	run.record_turn(ward_action, -2)
	var reopened := Campaign.new(data)
	_check(reopened.resume(slot), "The new-format save should reopen mid-bout")
	var resumed := reopened.open_bout(reopened.state.snapshot) as Duel
	DirAccess.remove_absolute(ProjectSettings.globalize_path(run.path(slot)))
	_check(resumed != null and ward.get("utility") == "shield" and resumed.history.size() == 1
		and resumed.history[0].action == ward_action and resumed.history[0].positions == ward.positions
		and int(resumed.history[0].energy[0]) == int(ward.energy[0])
		and Duel.spell_charges(resumed.fighters[0], ward_action) == 1
		and resumed.fighters[0].magic_shield == shield.power, "A recorded slot cast should replay its exact ward and charge")

	var enemy: Dictionary = data.fighter("Rival", data.stats_empty(), {"weapon": "sword"})
	var kit := {"weapon": "sword", "armor": {}, "spells": ["magic_shield", "push", "pull"], "draught": "armor_potion"}
	var caster: Dictionary = data.fighter("Caster", stats, kit)
	caster.max_armor = 41
	caster.armor = 41
	var rules: Dictionary = data.rules.duplicate()
	rules.minimum_hit = 1.0
	rules.maximum_hit = 1.0
	rules.regen_per_vitality = 0.0
	var duel := Duel.new(data, caster, enemy, 42, 1, {"rules": rules, "regular_bout": true})
	var plain := Duel.new(data, caster, enemy, 42, 1, {"rules": rules, "regular_bout": true})
	duel.act(Duel.slot_action(0))
	plain.act("guard")
	plain.fighters[0].guarding = false
	var strike := duel.act("attack")
	var reference := plain.act("attack")
	_check(strike.get("shield_absorbed", 0) > 0 and strike.armor_hit == reference.armor_hit - strike.shield_absorbed
		and duel.fighters[0].magic_shield == 0, "A ward should absorb the next hit before armor and then expire")
	duel.fighters[0].armor = 23
	var potion := duel.act("potion")
	_check(potion.valid and potion.armor[0] == 36 and duel.fighters[0].potions == 0, "An Armor Potion should restore 30 percent of starting armor rounded up in a regular bout")
	var naked := Duel.new(data, data.fighter("Caster", stats, kit), enemy, 42)
	_check(not naked.act("potion").valid and naked.fighters[0].potions == 1, "A fighter without armor should keep an unusable Armor Potion")
	var health: Dictionary = caster.duplicate(true)
	health.draught = "potion"
	var health_duel := Duel.new(data, health, enemy, 42, 1, {"rules": rules})
	health_duel.fighters[0].hp -= 4
	_check(health_duel.act("potion").health[0] == health.max_hp and Duel.potion_amount(rules, health) == 16,
		"A Health Potion should scale with Vitality and stop at max health")

	var movement := Duel.new(data, caster, enemy, 42, 2)
	var push := Duel.slot_action(1)
	var pull := Duel.slot_action(2)
	var hellfire_damage := Data.spell_damage(rules, data.items.hellfire, caster.stats.Magic)
	_check(is_equal_approx(Duel.strike_damage(rules, caster, true, false, push), .5 * hellfire_damage),
		"Push should deal half of Blue Hellfire's damage before resistance")
	for side in [0, 1]:
		var pair := [caster, enemy] if side == 0 else [enemy, caster]
		for gap in [1, 3, int(data.items.push.reach)]:
			var pushed_at_range := Duel.new(data, pair[0], pair[1], 42, gap)
			pushed_at_range.active = side
			var start := pushed_at_range.positions[side]
			_check(pushed_at_range.act(push).valid and pushed_at_range.distance() == gap + maxi(gap, 5)
				and pushed_at_range.positions[side] == start, "Push should move the rival at least five spaces on either side")
		var pulled_at_range := Duel.new(data, pair[0], pair[1], 42, int(data.items.pull.reach))
		pulled_at_range.active = side
		var start := pulled_at_range.positions[side]
		_check(pulled_at_range.act(pull).valid and pulled_at_range.distance() == 1
			and pulled_at_range.positions[side] == start, "Pull should bring the rival directly in front at maximum range")
		var edge := int(data.rules.arena_size)
		var near_edge := Duel.new(data, pair[0], pair[1], 42, 2)
		near_edge.active = side
		near_edge.positions.assign([edge - 3, edge - 1] if side == 0 else [1, 3])
		var capped := near_edge.act(push)
		_check(capped.valid and near_edge.positions[1 - side] == (edge if side == 0 else 0)
			and not capped.get("ring_out", false), "Push should stop at either edge without causing a ring-out")
	var at_edge := Duel.new(data, caster, enemy, 42, 1, {"rules": rules})
	at_edge.positions = [int(data.rules.arena_size) - 1, int(data.rules.arena_size)]
	var edge_hit := at_edge.act(push)
	_check(edge_hit.valid and edge_hit.damage > 0 and at_edge.distance() == 1,
		"Push should still deal damage if the rival has no room to move")
	movement.positions = [int(data.rules.arena_size) - 3, int(data.rules.arena_size) - 1]
	var pushed := movement.act(push)
	_check(pushed.get("utility") == "push" and movement.positions[1] == data.rules.arena_size,
		"Push should stop at the edge, even next to the pit")
	movement.act("guard")
	var pulled := movement.act(pull)
	_check(pulled.get("utility") == "pull" and movement.distance() == 1, "Pull should stop at adjacent")
	var adjacent := Duel.new(data, caster, enemy, 42, 1)
	_check(not adjacent.act(pull).valid and Duel.spell_charges(adjacent.fighters[0], pull) == 1,
		"An impossible pull should spend neither the turn nor the prepared slot")
	var far := Duel.new(data, caster, enemy, 42, int(data.items.pull.reach) + 1)
	_check(not far.act(pull).valid and not far.act(push).valid and far.turn == 0,
		"Neither movement spell should spend a turn outside its casting range")
	var legacy_rules := rules.duplicate()
	legacy_rules.erase("distance_based_spell_movement")
	var old_caster := caster.duplicate(true)
	old_caster.prepared[1].damage = 0.0
	old_caster.prepared[1].power = 2.0
	old_caster.prepared[1].erase("damage_multiplier")
	var legacy := Duel.new(data, old_caster, enemy, 42, 5, {"rules": legacy_rules})
	_check(legacy.restore_history([push]) and legacy.distance() == 7,
		"An unfinished bout without the new rule should replay its original two-space Push")
	var old_push := Duel.new(data, old_caster, enemy, 42, 1, {"rules": rules})
	var old_rng := old_push.random.state
	_check(old_push.restore_history([push]) and old_push.distance() == 2 and old_push.history[0].damage == 0
		and old_push.random.state == old_rng, "A saved utility Push should preserve its short shove and combat RNG")
	var legacy_pull := Duel.new(data, caster, enemy, 42, 5, {"rules": legacy_rules})
	_check(legacy_pull.restore_history([pull]) and legacy_pull.distance() == 3,
		"An unfinished bout without the new rule should replay its original two-space Pull")

	var etching: Dictionary = data.items.ember_etching
	var enchanted: Dictionary = data.fighter("Enchanter", stats, {"weapon": "sword", "spells": ["ember_etching"]})
	var training: Dictionary = enemy.duplicate(true)
	training.max_hp = 999
	training.hp = 999
	var weapon := Duel.new(data, enchanted, training, 42, 1, {"rules": rules})
	_check(weapon.act(Duel.slot_action(0)).get("utility") == "enchant" and weapon.fighters[0].enchant_damage == etching.power,
		"Ember Etching should grant its starting bonus when cast")
	var ranks := {"stats": {"Magic": int(etching.minimum) + 20}}
	_check(Duel.enchant_bonus(etching, ranks) == etching.power + 2, "Ember Etching should improve across three ranks")
	for remaining in [2, 1, 0]:
		weapon.act("guard")
		var hit := weapon.act("quick")
		_check(hit.get("enchant_used", false) and weapon.fighters[0].enchant_hits == remaining, "A weapon hit should spend one enchantment hit")
	_check(weapon.fighters[0].enchant_damage == 0, "The enchantment bonus should expire after the third weapon hit")
	var miss_rules := rules.duplicate()
	miss_rules.minimum_hit = 0.0
	miss_rules.maximum_hit = 0.0
	var fire: Dictionary = data.fighter("Caster", stats, {"spells": ["fireball"]})
	var miss := Duel.new(data, fire, enemy, 42, 3, {"rules": miss_rules})
	_check(miss.act(Duel.slot_action(0)).miss and Duel.spell_charges(miss.fighters[0], Duel.slot_action(0)) == 0,
		"A missed damage cast should still spend its slot")
	var fresh := Duel.new(data, fire, enemy, 42, 3)
	_check(Duel.spell_charges(fresh.fighters[0], Duel.slot_action(0)) == 1, "A new fight should refresh all prepared slots")
	var upgraded: Dictionary = data.fighter("Caster", stats, {"spells": ["fireball"], "upgraded_spells": ["fireball"]})
	var two_casts := Duel.new(data, upgraded, enemy, 42, 3, {"rules": miss_rules})
	var cast := Duel.slot_action(0)
	_check(two_casts.act("jump_back").valid, "The caster should be able to leap back into Fireball range")
	two_casts.act("guard")
	for charges_left in [1, 0]:
		_check(two_casts.act(cast).miss and Duel.spell_charges(two_casts.fighters[0], cast) == charges_left,
			"An upgraded spell should spend one cast per attempt, even when it misses")
		two_casts.act("guard")
	_check(not two_casts.act(cast).valid and Duel.spell_charges(upgraded, cast) == 2,
		"The third cast should be unavailable and the starting fighter should keep both charges for the next fight")
	var old_save := Campaign.new(data)
	old_save.create(slot, "Veteran Mage", 0, 0, data.build_stats("mage", 300))
	old_save.state.loadout.spells = ["fireball", "hellfire", "arc", "pocket_anvil", "red_rupture",
		"magic_shield", "push", "pull", "sporefall"]
	old_save.save()
	var refund := int(old_save.state.gold) + int(data.items.sporefall.price)
	_check(old_save.resume(slot) and old_save.state.loadout.spells.size() == 8 and old_save.state.gold == refund,
		"An older ninth slot should be removed and its spell refunded")
	_check(old_save.resume(slot) and old_save.state.gold == refund, "A removed spell should only be refunded once")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(old_save.path(slot)))

func _check_hollowroot_spells(data: RefCounted) -> void:
	var stats: Dictionary = data.build_stats("hybrid", 200)
	var caster: Dictionary = data.fighter("Caster", stats, {"spells": ["sporefall", "root_snare"]})
	var rival: Dictionary = data.fighter("Rival", stats, {})
	var spores := Duel.new(data, caster, rival, 42, 5)
	var cast := spores.act("cast_slot_0")
	_check(cast.valid and cast.spell_art == Content.SPOREFALL_ART
		and data.is_prepared_spell(data.items.sporefall) and Duel.spell_charges(spores.fighters[0], "cast_slot_0") == 0,
		"Sporefall should spend a normal damage spell slot and select its own projectile art")
	var hit_rules: Dictionary = data.rules.duplicate()
	hit_rules.minimum_hit = 1.0
	hit_rules.maximum_hit = 1.0
	var wave := Duel.new(data, caster, rival, 42, 1, {"rules": hit_rules})
	var wave_action := Duel.slot_action(1)
	var spore_damage := Duel.strike_damage(wave.rules, caster, true, false, Duel.slot_action(0))
	var wave_damage := Duel.strike_damage(wave.rules, caster, true, false, wave_action)
	_check(is_equal_approx(wave_damage, spore_damage * .5), "Murk Wave should do half of Sporefall's scaled damage")
	cast = wave.act(wave_action)
	_check(cast.valid and cast.spell_art == Content.MURK_WAVE_ART and cast.damage > 0 and wave.distance() == 6
		and Duel.spell_charges(wave.fighters[0], wave_action) == 0 and wave.fighters[0].guarding,
		"Murk Wave should spend one cast, damage the rival, shove them back five spaces, and raise Guard")
	wave.act("guard")
	_check(wave.fighters[0].guarding, "Murk Wave should protect the caster through the rival's reply")
	wave.act("sleep")
	_check(not wave.fighters[0].guarding, "Murk Wave's guard must expire when the caster acts again")
	var miss_rules: Dictionary = data.rules.duplicate()
	miss_rules.minimum_hit = 0.0
	miss_rules.maximum_hit = 0.0
	var miss := Duel.new(data, caster, rival, 42, 5, {"rules": miss_rules})
	_check(miss.act(wave_action).miss and miss.distance() == 10 and miss.fighters[0].guarding,
		"Murk Wave should still push and grant Guard if the damage misses")
	var legacy: Dictionary = caster.duplicate(true)
	legacy.prepared[1].effect = "damage"
	legacy.prepared[1].damage_multiplier = .3
	var old_wave := Duel.new(data, legacy, rival, 42, 5, {"rules": hit_rules})
	_check(old_wave.restore_history([wave_action]) and old_wave.distance() == 5 and old_wave.fighters[0].guarding,
		"A saved Murk Wave should replay its original damage and Guard with no shove")
	legacy.prepared[1] = {"id": "root_snare", "name": "Root Snare", "kind": "spell", "effect": "pull",
		"art": Content.ROOT_SNARE_ART, "energy": 5.0, "reach": 8.0, "power": 2.0, "uses": 1.0}
	var vines := Duel.new(data, legacy, rival, 42, 5)
	cast = vines.act(wave_action)
	_check(cast.valid and cast.utility == "pull" and cast.spell_art == Content.ROOT_SNARE_ART and vines.distance() == 1,
		"An in-progress fight should preserve its saved Root Snare")

func _check_previous_save_version(data: RefCounted) -> void:
	var run := Campaign.new(data)
	var slot := int(Time.get_unix_time_from_system() * 1000000)
	run.create(slot, "Earlier alpha", 0, 0, data.stats_empty())
	run.state.version = Campaign.SAVE_VERSION - 1
	run.save()
	var revision := run.slot_revision(slot)
	var next := Campaign.new(data)
	_check(next.read_slot(slot).get("incompatible", false) and not next.resume(slot)
		and next.slot_revision(slot) == revision, "An earlier alpha save should be flagged without rewriting it")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(run.path(slot)))

func _check_renamed_hammer(data: RefCounted) -> void:
	var run := Campaign.new(data)
	var slot := int(Time.get_unix_time_from_system() * 1000000)
	run.create(slot, "Foundry", 0, 0, data.build_stats("weapon", 10))
	run.state.owned.append(Campaign.LEGACY_HAMMER_ID)
	run.state.loadout.weapon = Campaign.LEGACY_HAMMER_ID
	run.start_bout(false, 42)
	var snapshot: Dictionary = run.state.snapshot
	var hammer: Dictionary = data.items.kilnfall.duplicate()
	hammer.id = Campaign.LEGACY_HAMMER_ID
	hammer.damage = 37
	snapshot.equipment[hammer.id] = hammer
	snapshot.fighters[0].weapon = hammer
	run.save()
	var loaded := Campaign.new(data)
	_check(loaded.resume(slot) and "kilnfall" in loaded.state.owned and loaded.state.loadout.weapon == "kilnfall",
		"Existing players keep their equipped hammer")
	_check(loaded.state.snapshot.equipment.kilnfall.damage == 37 and loaded.state.snapshot.fighters[0].weapon.name == "Kilnfall"
		and loaded.state.snapshot.fighters[0].loadout.weapon == "kilnfall",
		"Renaming the hammer preserves an unfinished bout's original damage")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(run.path(slot)))

func _check_saved_bout(data: RefCounted) -> void:
	var campaign := Campaign.new(data)
	campaign.create(0, "Gladiator", 0, 0, data.build_stats("weapon", 10))
	var snapshot := campaign.start_bout(false, 42)
	_check(campaign.open_bout(snapshot).regular_bout and not campaign.open_bout(snapshot).first_blood,
		"New regular bouts should save the yield rules")
	var legacy_snapshot := snapshot.duplicate(true)
	legacy_snapshot.combat.erase("regular_bout")
	_check(not campaign.open_bout(legacy_snapshot).regular_bout, "A bout saved before nonlethal rules should retain its original win condition")
	var tie_snapshot := snapshot.duplicate(true)
	tie_snapshot.combat.rules.turn_limit = 2
	var tied: RefCounted = campaign.open_bout(tie_snapshot)
	tied.act("guard")
	tied.act("guard")
	_check(tied.winner == 1, "An equal-health campaign bout should end in defeat at the turn limit")
	var dynamic := snapshot.duplicate(true)
	dynamic.combat.rules.starting_distance = 0
	dynamic.fighters[0].stats.Stamina = 10
	dynamic.fighters[1].stats.Stamina = 0
	_check(campaign.open_bout(dynamic).distance() == 8, "An unfinished bout should retain its Stamina-based opening")
	dynamic.combat.rules.max_stamina_move_bonus = 0
	dynamic.combat.rules.lunge_max_distance = 3
	dynamic.combat.distances.jump = 2
	dynamic.fighters[1].weapon.reach = 2
	var capped := campaign.open_bout(dynamic) as Duel
	_check(capped.distance() == 5 and capped.act("advance").valid and not capped.in_lunge_range(),
		"An unfinished bout with two-space leaps should retain its saved lunge cap")
	var narrow_snapshot := snapshot.duplicate(true)
	narrow_snapshot.combat.rules.arena_size = 10
	narrow_snapshot.combat.rules.starting_distance = 4
	_check(campaign.open_bout(narrow_snapshot).positions == [3, 7], "An older bout should keep its narrower arena")
	var opening: RefCounted = campaign.open_bout(snapshot)
	opening.act("jump")
	campaign.record_turn("jump", opening.winner)
	_check(campaign.open_bout(snapshot).history == opening.history, "Continuing a save should replay its accepted moves")
	_check(campaign.start_bout(false, 99).is_empty(), "Entering a new bout must not overwrite an ongoing one")
	var changed := Data.new()
	changed.load_profile()
	changed.rules.starting_distance = 1
	changed.rules.arena_size = 10
	changed.rules.loss_gold += 4
	changed.arenas[0].gold += 100
	changed.rules.points_per_level = 12
	campaign.data = changed
	var reopened: RefCounted = campaign.open_bout(snapshot)
	_check(reopened.history == opening.history, "A resumed bout should keep its original combat rules")
	var loss := campaign.settle(1)
	_check(loss.gold == -int(data.rules.loss_gold) and loss.xp == 0, "A regular loss should charge gold and give no XP")
	var gold_left := int(campaign.state.gold)
	campaign.settle(1)
	_check(campaign.state.gold == gold_left, "Settling the same loss twice must not repeat the fee")
	campaign.state.xp = int(changed.rules.xp_levels[1]) - 1
	var next := campaign.start_bout(false, 43)
	_check(next.seed == "43" and campaign.open_bout(next).distance() == 1,
		"A new bout after a loss should use a new seed and the active profile")
	campaign.settle(0)
	changed.rules.points_per_level = 14
	_check(campaign.state.pending and campaign.points_to_allocate() == 12, "Balance edits must not change an earned allocation")

func _check_legacy_bout_replay(data: RefCounted) -> void:
	var campaign := Campaign.new(data)
	var slot := int(Time.get_unix_time_from_system() * 1000000)
	campaign.create(slot, "Older save", 0, 0, data.build_stats("weapon", 10))
	for winner in [1, 0]:
		campaign.start_bout(false, 42 + winner)
		campaign.settle(winner)
		campaign.state.active_bout = {"actions": ["guard"], "practice": winner == 0}
		campaign.save()
		# Capture the time of the last save, including the obsolete replay.
		var settled := campaign.read_slot(slot)
		settled.active_bout = {}
		var resumed := Campaign.new(data)
		if _check(resumed.resume(slot), "Older saves with an active replay should open"):
			_check(resumed.state == settled and resumed.read_slot(slot) == settled and resumed.can_scout(false),
				"Discard an old replay and keep the original result, rewards, and career progress")
			campaign = resumed
	DirAccess.remove_absolute(ProjectSettings.globalize_path(campaign.path(slot)))

func _check_scouting(data: RefCounted) -> void:
	var styles := {}
	var names := {}
	var outfits := {}
	for seed_value in range(40, 64):
		var rival: Dictionary = data.generate_opponent(6, 1, seed_value)
		_check(rival == data.generate_opponent(6, 1, seed_value), "A seed should reproduce the same rival")
		_check(rival.level in [5, 6, 7], "Regular rivals should stay within one level of the player and inside the arena")
		_check(rival.look == Data.rival_look(seed_value, 6), "The outfit should use the player's level even when the rival is stronger")
		styles[rival.style] = true
		names[rival.name] = true
		outfits[JSON.stringify(rival.look.armor) + str(rival.look.palette)] = true
	_check(styles.size() > 1 and names.size() > 1, "Different seeds should generate varied regular rivals")
	_check(outfits.size() >= 12, "Regular rivals should mix many visible cosmetic outfits")
	for player_level in range(1, data.max_level() + 1):
		var expected := Content.rival_armor_levels().keys().filter(func(family: String) -> bool:
			return Content.rival_armor_levels()[family] <= player_level)
		var seen := {}
		var mixed := 0
		for seed_value in range(96):
			var pieces: Array = Data.rival_look(seed_value, player_level).armor.values()
			var used := {}
			for family in pieces:
				used[family] = true
				seen[family] = true
			mixed += int(used.size() > 1)
		_check(seen.keys().all(func(family: String) -> bool: return family in expected) and seen.size() == expected.size(),
			"Level %d should use every available armor set and respect the unlocks" % player_level)
		_check(mixed >= 80, "Most outfits at level %d should mix pieces from different sets" % player_level)
	for index in data.arenas.size():
		var level: int = data.arenas[index].cap
		for seed_value in range(40, 64):
			var rival: Dictionary = data.generate_opponent(level, index, seed_value)
			var points := 0
			for item_id in rival.loadout.armor.values():
				points += int(data.items[item_id].armor)
			_check(rival.max_armor == points, "Rival cosmetics must leave the equipment's armor total intact")
	var campaign := Campaign.new(data)
	campaign.create(0, "Gladiator", 0, 0, data.build_stats("weapon", 10))
	campaign.state.level = 4
	campaign.state.xp = data.rules.xp_levels[3]
	var full_gold := campaign.win_gold(0, true)
	var offer := campaign.scout_bout(false, 42)
	_check(campaign.scout_bout(false, 99) == offer, "Returning to a scout should not reroll it")
	var first := campaign.scout_bout(true, 99)
	_check(not first.is_empty() and campaign.scouted_bout() == offer, "Scouting a tournament should preserve the regular rival")
	campaign.purchase(data.items.leather_chest)
	var snapshot := campaign.start_bout(false, 99)
	_check(snapshot.seed == "42" and snapshot.fighters[1] == offer.rival, "The fight should use the scouted rival and seed")
	_check(snapshot.fighters[0].loadout.armor.get("chest") == "leather_chest", "Gear bought before the fight should be equipped")
	var training := campaign.settle(0)
	_check(training.gold == roundi(full_gold * data.rules.capped_gold_multiplier)
		and training.xp == 0 and campaign.state.xp == data.rules.xp_levels[3], "Capped training wins should award reduced gold and no XP")
	_check(campaign.scouted_bout().is_empty(), "Finishing a bout should make the next scout available")
	_check(campaign.scout_bout(true, 20) == first, "Training should preserve the scouted tournament opponent")
	campaign.start_bout(true, 19)
	var preliminary := campaign.settle(0)
	_check(preliminary.xp == 0 and preliminary.gold == full_gold, "A capped preliminary should still pay full tournament gold")
	campaign.start_bout(true, 20)
	campaign.settle(0)
	_check(campaign.state.arena == 1 and campaign.state.pending and campaign.state.xp >= data.rules.xp_levels[4],
		"The Amber champion should open Iron Court and grant level 5 eligibility")
	campaign.state.level = 8
	campaign.state.xp = data.rules.xp_levels[7]
	campaign.state.pending = false
	var round_count: int = data.arenas[1].tournament.size()
	_check(round_count == int(data.arenas[0].tournament.size()) + 1, "Iron Court should add a preliminary fight")
	for round_index in round_count:
		var round_snapshot := campaign.start_bout(true, 20 + round_index)
		_check(not round_snapshot.is_empty(), "Each tournament round should be available in order")
		campaign.settle(0)
		_check(campaign.arena_index() == (1 if round_index < round_count - 1 else 2) and not campaign.state.complete,
			"Only the Iron Court champion should open the Glass Crucible")
	var champion: Dictionary = data.generate_opponent(8, 1, 20, round_count - 1)
	_check(champion == data.generate_opponent(8, 1, 99, round_count - 1), "Changing the seed should not change the champion")
	_check(campaign.state.pending and campaign.state.xp >= data.rules.xp_levels[8], "The Glass Crucible should grant level 9 eligibility")
	campaign.state.level = 12
	campaign.state.xp = data.rules.xp_levels[11]
	campaign.state.pending = false
	var glass_rounds: int = campaign.arena().tournament.size()
	_check(glass_rounds == round_count + 1, "The Glass Crucible should add a third preliminary bout")
	for round_index in glass_rounds:
		var snapshot_glass := campaign.start_bout(true, 120 + round_index)
		_check(not snapshot_glass.is_empty(), "Every Glass Crucible round should open in order")
		var duel := campaign.open_bout(snapshot_glass) as Duel
		_check(duel.distance() == 5, "The Glass Crucible should use the shared opening distance")
		campaign.settle(0)
		_check(campaign.arena_index() == (2 if round_index < glass_rounds - 1 else 3) and not campaign.state.complete,
			"Only the Crucible champion should open the Bastion")
	var crucible_champion: Dictionary = data.generate_opponent(12, 2, 20, glass_rounds - 1)
	_check(crucible_champion == data.generate_opponent(12, 2, 99, glass_rounds - 1)
		and not Duel.spell_actions(crucible_champion).is_empty(), "The mage champion should have a fixed build and a spell")
	_check(campaign.state.pending and campaign.state.xp >= data.rules.xp_levels[12], "The Bastion should grant level 13 eligibility")
	campaign.state.level = 16
	campaign.state.xp = data.rules.xp_levels[15]
	campaign.state.pending = false
	var bastion_rounds: int = campaign.arena().tournament.size()
	_check(bastion_rounds == glass_rounds + 1, "The Bastion should add a fourth preliminary bout")
	for round_index in bastion_rounds:
		var snapshot_bastion := campaign.start_bout(true, 230 + round_index)
		_check(not snapshot_bastion.is_empty() and snapshot_bastion.arena == 3, "Bastion rounds should use the new arena")
		campaign.settle(0)
		_check(campaign.arena_index() == (3 if round_index < bastion_rounds - 1 else 4) and not campaign.state.complete,
			"Only the Bastion champion should open the Crimson Reliquary")
	var stoneward: Dictionary = data.generate_opponent(16, 3, 42, bastion_rounds - 1)
	_check(stoneward == data.generate_opponent(16, 3, 99, bastion_rounds - 1)
		and Content.rival_armor_levels().has(stoneward.look.armor.chest) and stoneward.loadout.armor.chest == "bastion_chest",
		"Stoneward should have a fixed rival outfit and keep the Bastion armor stats")
	_check(campaign.state.pending and campaign.state.xp >= data.rules.xp_levels[16],
		"The Reliquary should grant level 17 eligibility")
	campaign.state.level = 20
	campaign.state.xp = data.rules.xp_levels[19]
	campaign.state.pending = false
	var reliquary_rounds: int = campaign.arena().tournament.size()
	for round_index in reliquary_rounds:
		var snapshot_reliquary := campaign.start_bout(true, 330 + round_index)
		_check(not snapshot_reliquary.is_empty() and snapshot_reliquary.arena == 4, "Reliquary rounds should use the new arena")
		campaign.settle(0)
		_check(campaign.arena_index() == (4 if round_index < reliquary_rounds - 1 else 5) and not campaign.state.complete,
			"Only Maera should open the Hollowroot Vault")
	var maera: Dictionary = data.generate_opponent(20, 4, 42, reliquary_rounds - 1)
	var standard_gear: Dictionary = data.eligible_loadout(20, maera.stats, "weapon")
	_check(maera.loadout.weapon == "vowblade" and maera.loadout.weapon == standard_gear.weapon
		and maera.loadout.armor.size() == data.SLOTS.size(),
		"Maera should receive the reach weapon and armor through the standard loadout selection")
	_check(campaign.state.pending and campaign.state.xp == data.rules.xp_levels[20],
		"The Vault should grant level 21 eligibility")
	campaign.state.level = 24
	campaign.state.xp = data.rules.xp_levels[23]
	campaign.state.pending = false
	var hollowroot_rounds: int = campaign.arena().tournament.size()
	for round_index in hollowroot_rounds:
		var snapshot_hollowroot := campaign.start_bout(true, 430 + round_index)
		_check(not snapshot_hollowroot.is_empty() and snapshot_hollowroot.arena == 5, "Hollowroot rounds should open in their own arena")
		campaign.settle(0)
		_check(campaign.state.complete == (round_index == hollowroot_rounds - 1), "Only Sera should complete the campaign")
	var sera: Dictionary = data.generate_opponent(24, 5, 42, hollowroot_rounds - 1)
	_check(sera.loadout.weapon == "fenblade" and sera.loadout.armor.size() == data.SLOTS.size(),
		"Sera should receive the reach blade and full armor through the standard loadout selection")

func _check_previous_arena_completion(data: RefCounted) -> void:
	var legacy: Dictionary = data.profile.duplicate(true)
	legacy.arenas = legacy.arenas.slice(0, 2)
	legacy.rules.arena_caps = legacy.rules.arena_caps.slice(0, 2)
	legacy.rules.xp_levels = legacy.rules.xp_levels.slice(0, 8)
	legacy.rules.xp_levels[7] = 410
	legacy.rules.erase("health_vitality_point_fraction")
	legacy.rules.erase("health_per_excess_vitality")
	legacy.rules.erase("early_damage_points")
	legacy.rules.erase("early_damage_bonus")
	legacy.items = legacy.items.filter(func(item: Dictionary) -> bool: return item.level <= 8)
	var path := "user://legacy-iron-profile.json"
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not _check(file != null, "The test should be able to write the legacy profile"):
		return
	file.store_string(JSON.stringify(legacy))
	file.close()
	var extended := Data.new()
	_check(extended.load_profile(path).is_empty() and extended.max_level() == 24
		and extended.rules.xp_levels[7] == 410 and extended.rules.xp_levels[8] > 410
		and extended.rules.health_vitality_point_fraction == 1.0
		and extended.rules.health_per_excess_vitality == legacy.rules.health_per_vitality
		and extended.rules.early_damage_points == data.rules.early_damage_points
		and extended.rules.early_damage_bonus == data.rules.early_damage_bonus
		and extended.items.has("pocket_anvil") and extended.items.has("root_snare"),
		"Earlier balance profiles should keep their XP thresholds and health scaling and gain the new arena and stock")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var campaign := Campaign.new(data)
	campaign.create(0, "Iron winner", 0, 0, data.build_stats("weapon", 80))
	campaign.slot = 2
	campaign.state.arena = 1
	campaign.state.level = 8
	campaign.state.xp = data.rules.xp_levels[7]
	campaign.state.complete = true
	campaign.save()
	var continued := Campaign.new(data)
	if not _check(continued.resume(2), "The completed Iron Court save should reopen"):
		return
	_check(continued.arena_index() == 2 and not continued.state.complete
		and continued.state.pending and continued.points_to_allocate() == int(data.rules.points_per_level)
		and continued.state.gold == campaign.state.gold,
		"A completed Iron Court save should continue to level 9 without changing gold")
	for stat in data.STATS:
		_check(continued.state.stats[stat] == campaign.state.stats[stat], "The continuation should preserve %s" % stat)
	_check(continued.resume(2) and continued.arena_index() == 2 and continued.state.xp == data.rules.xp_levels[8],
		"The Iron Court continuation should only grant its new level once")
	campaign.state.arena = 2
	campaign.state.level = 12
	campaign.state.xp = data.rules.xp_levels[11]
	campaign.save()
	_check(continued.resume(2) and continued.arena_index() == 3 and not continued.state.complete
		and continued.state.pending and continued.points_to_allocate() == int(data.rules.points_per_level)
		and continued.state.xp == data.rules.xp_levels[12] and continued.state.gold == campaign.state.gold,
		"A completed Crucible save should reopen at the Bastion's level-up gate with its gold")
	campaign.state.arena = 3
	campaign.state.level = 16
	campaign.state.xp = data.rules.xp_levels[15]
	campaign.save()
	_check(continued.resume(2) and continued.arena_index() == 4 and not continued.state.complete
		and continued.state.pending and continued.points_to_allocate() == int(data.rules.points_per_level)
		and continued.state.xp == data.rules.xp_levels[16] and continued.state.gold == campaign.state.gold,
		"A completed Bastion save should reopen at level 17 eligibility with its gold")
	campaign.state.arena = 4
	campaign.state.level = 20
	campaign.state.xp = data.rules.xp_levels[19]
	campaign.save()
	_check(continued.resume(2) and continued.arena_index() == 5 and not continued.state.complete
		and continued.state.pending and continued.points_to_allocate() == int(data.rules.points_per_level)
		and continued.state.xp == data.rules.xp_levels[20] and continued.state.gold == campaign.state.gold,
		"A completed Crimson save should reopen at level 21 eligibility with its gold")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(campaign.path(2)))

func _check_defeats(data: RefCounted) -> void:
	var campaign := Campaign.new(data)
	var stats: Dictionary = data.build_stats("weapon", 10)
	var slot := int(Time.get_unix_time_from_system() * 1000000)
	if not _check(campaign.create(slot, "Gladiator", 0, 0, stats), "The revival fixture should save"):
		return
	campaign.state.gold = 3
	campaign.start_bout(false, 42)
	_check(campaign.settle(1).gold == -3 and campaign.state.gold == 0 and campaign.can_scout(false),
		"A broke gladiator should lose the remaining gold and still be able to fight")
	_check(campaign.revive(45).is_empty(), "A regular loss should not offer a revival")
	campaign.state.level = 4
	campaign.state.xp = data.rules.xp_levels[3]
	campaign.start_bout(true, 43)
	campaign.settle(0)
	campaign.start_bout(true, 44)
	campaign.state.erase("revivals")
	var defeat := campaign.settle(1)
	_check(defeat.fallen and campaign.is_fallen() and not campaign.has_active_bout(),
		"A tournament loss should save the gladiator as fallen")
	_check(not campaign.can_scout(false) and not campaign.can_tournament()
		and not campaign.purchase(data.items.leather_chest).is_empty(), "A fallen gladiator should be locked out of play")
	var gold: int = campaign.state.gold
	_check(campaign.resume(slot) and Campaign.can_revive(campaign.state), "An older fallen save should offer revival")
	var failed_match: Dictionary = campaign.state.snapshot
	var retry := campaign.revive(45)
	_check(retry.get("opponent_seed") == failed_match.opponent_seed and retry.get("fighters") == failed_match.fighters
		and retry.get("seed") == "45" and campaign.state.gold == gold and campaign.state.tournament == 1,
		"Revival should preserve the round, gold, and gear while rolling a new fight seed")
	_check(campaign.resume(slot) and campaign.state.revivals == 1 and campaign.has_active_bout()
		and not campaign.is_fallen() and campaign.state.active_bout.actions.is_empty() and campaign.revive(46).is_empty(),
		"Reloading a retry should preserve one revival and start with no previous turns")
	campaign.settle(1)
	_check(not campaign.revive(46).is_empty() and campaign.state.revivals == 2,
		"Each new revival should count once")
	campaign.settle(0)
	_check(campaign.state.revivals == 2 and campaign.arena_index() == 1,
		"Winning the retried round should carry the revival count to the next arena")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(campaign.path(slot)))

	campaign.create(0, "Legacy", 0, 0, stats)
	campaign.state.level = 4
	campaign.start_bout(true, 44)
	campaign.state.snapshot.rewards.erase("lethal_defeat")
	campaign.settle(1)
	_check(not campaign.is_fallen() and campaign.can_scout(false),
		"A tournament fight started before lethal rules should finish without a surprise death")

func _check_hardcore(data: RefCounted) -> void:
	var campaign := Campaign.new(data, true)
	var slot := int(Time.get_unix_time_from_system() * 1000000)
	var stats: Dictionary = data.build_stats("weapon", 10)
	var title := "Hardcore fixture %d" % slot
	for variant: String in ["alpha test", "standard", "hardcore"]:
		var hardcore: bool = variant == "hardcore"
		var name := title + " " + variant
		if not _check(campaign.create(slot, name, 6, 7, stats, campaign.slot_revision(slot), hardcore, hardcore),
				"The Hardcore fixture should save"):
			return
		campaign.leave_career()
		campaign.state.elapsed_ms = 3600001 if hardcore else 3600000
		if variant == "alpha test":
			campaign.state.erase("speed_run")
			campaign.state.erase("elapsed_ms")
			campaign.state.xp += 10
		campaign.state.complete = true
		campaign.state.arena = data.arenas.size() - 1
		campaign.state.level = int(campaign.arena().cap)
		campaign.save()
	_check(campaign.resume(slot) and campaign.is_hardcore() and campaign.state.skin == 6 and campaign.state.hair == 7,
		"Hardcore and the new appearance options should survive a reload")
	_check(campaign.create(slot, title + " contender", 0, 0, stats, campaign.slot_revision(slot), true),
		"A new Hardcore career should archive the previous one")
	var records := campaign.hall_of_fame().filter(func(entry: Dictionary) -> bool: return entry.name.begins_with(title))
	_check(records.size() == 3 and records[0].hardcore and records[0].status == "Champion" and not records[1].hardcore,
		"A Hardcore champion should outrank a standard champion")
	_check(records.size() == 3 and records[1].name == title + " standard" and records[2].elapsed_ms < 0,
		"A timed champion should win a career tie against an untimed champion even with less XP and a later name")
	var fastest := Campaign.fastest_times(records)
	_check(fastest.size() == 2 and not fastest[0].hardcore and fastest[1].hardcore and records[0].hardcore,
		"Hidden clocks count for finish times, down to one millisecond, without changing career rank")
	var gold: int = campaign.state.gold
	_check(not campaign.grant_training(200, 10000) and campaign.state.gold == gold and campaign.training_points() == 0,
		"Hardcore should reject bonus training and gold")
	var bout := campaign.start_bout(false, 46)
	_check(bout.rewards.lethal_defeat and not campaign.open_bout(bout).regular_bout,
		"Hardcore should use lethal combat rules in regular bouts")
	campaign.settle(1)
	_check(campaign.resume(slot) and campaign.is_fallen() and not Campaign.can_revive(campaign.state),
		"A Hardcore regular bout death should remain final after reopening the save")
	campaign.create(0, "Hardcore finalist", 0, 0, stats, "", true)
	campaign.state.level = int(campaign.arena().cap)
	campaign.start_bout(true, 48)
	var outcome := campaign.settle(1)
	_check(outcome.fallen and not outcome.practice_defeat and campaign.revive(49).is_empty(),
		"Hardcore tournament death should remain final even with debug practice enabled")
	for archive in DirAccess.get_files_at(Campaign.RETIRED_DIR):
		if archive.begins_with("gladiator_%d_" % slot):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Campaign.RETIRED_DIR.path_join(archive)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(campaign.path(slot)))

func _check_career_clock(data: RefCounted) -> void:
	_check(Campaign.format_time(360062003) == "100:01:02.003", "Run times should keep hours and milliseconds")
	var ui = Game.instantiate()
	root.add_child(ui)
	var slot := int(Time.get_unix_time_from_system() * 1000000)
	var career: Campaign = ui.game
	ui._create_character(slot)
	ui.draft = data.build_stats("weapon", 10)
	var roll := _find_button(ui, "Generate name")
	roll.pressed.emit()
	var suggested: String = ui.name_input.text
	roll.pressed.emit()
	_check(not suggested.is_empty() and suggested != ui.name_input.text and ui.name_input.editable
		and not _find_button(ui, "Begin career").disabled, "Rolling a name should refresh creation and allow editing")
	var speed_run := _find_button(ui, "Speed run")
	if not _check(speed_run != null and not speed_run.button_pressed, "The run clock should be opt-in"):
		ui.free()
		return
	speed_run.button_pressed = true
	_check(ui.draft_speed_run and not ui.draft_hardcore and career.elapsed_ms() == 0,
		"Setting up a speed run should neither count creation time nor enable Hardcore")
	ui.name_input.text = "Runner"
	ui._confirm_character()
	_check(ui.current_screen == "journey" and ui.journey_view.has_node("RunClock"),
		"The opening passage should display the clock")
	ui._show_settings()
	career._clock_origin_ms -= 65000
	_check(career.elapsed_ms() >= 65000 and ui.journey_view.get_node("RunClock").can_process(),
		"The clock should keep ticking under settings")
	ui.settings_popup.hide()
	ui.key_bindings.next = KEY_SPACE
	ui._refresh_control_settings()
	var advance := _find_button(ui.journey_view, "Continue")
	var pause := _find_button(ui.journey_view, "Pause reading")
	_check(advance.find_children("*", "Label", true, false).any(func(label): return label.text == "Space")
		and pause.find_children("*", "Label", true, false).any(func(label): return label.text == "P"),
		"Story buttons should show distinct shortcuts after rebinding Next to Space")
	_press_key(KEY_P)
	_check(ui.journey_view.reading_paused and _find_button(ui.journey_view, "Resume reading") == pause,
		"The displayed pause shortcut should pause the story and change the caption")
	_press_key(KEY_SPACE)
	_press_key(KEY_SPACE)
	_check(ui.journey_view.section == 2 and _find_button(ui.journey_view, "Arrive") == advance,
		"The advance shortcut should work while paused and offer arrival on the last passage")
	ui.key_bindings.next = KEY_N
	ui._advance_journey(true)
	_check(ui.shell.has_node("StatusBar/RunClock"), "The town status bar should show the clock")
	ui.show_menu()
	var stopped := career.elapsed_ms()
	_check(stopped >= 65000 and career.read_slot(slot).elapsed_ms == stopped and not career._clock_running,
		"Returning to the title should save the time and stop the clock")
	ui._resume(slot)
	_check(career.elapsed_ms() >= stopped and career._clock_running and ui.shell.has_node("StatusBar/RunClock"),
		"Continue should restore this character's clock")
	var gold: int = career.state.gold
	_check(not career.grant_training(200, 10000) and career.state.gold == gold and not career.state.has("training_points"),
		"A resumed speed run should reject bonus gold and training without changing the career")
	career.state.training_points = 2
	ui.show_character()
	_press_key(KEY_Z)
	_check(ui.current_screen == "character" and ui._character_keys.is_empty()
		and _find_button(ui, "Spend 2 training points") == null and career.training_points() == 0
		and not career.train({"Attack": 1}), "Speed runs should ignore the code and block previously saved training points")
	career.state.erase("training_points")
	ui._close_character()
	ui._open_bout(career.start_bout(false, 71))
	_check(ui.fight.has_node("RunClock"), "The campaign clock should remain visible in combat")
	_check(ui._slot_location(career.read_slot(slot)).ends_with("In battle"),
		"Save slots should identify an unfinished regular bout")
	ui.show_menu()
	ui._create_character(slot, career.slot_revision(slot))
	_check(not _find_button(ui, "Speed run").button_pressed, "A new career should reset the speed run option")
	ui.name_input.text = "Untimed display"
	ui.draft = data.build_stats("guard", 10)
	ui._confirm_character()
	career._clock_origin_ms -= 9000
	_check(not ui.journey_view.has_node("RunClock"), "Standard careers should hide the clock")
	ui._advance_journey(true)
	_check(not ui.shell.has_node("StatusBar/RunClock") and career.read_slot(slot).elapsed_ms >= 9000,
		"Standard careers should still record elapsed time")
	ui.show_character()
	_press_key(KEY_Z)
	_check(ui._character_keys == "z" and career.grant_training(1, 10000) and career.train({"Attack": 1})
		and career.training_points() == 0, "Standard careers should still allow bonus training")
	ui.show_menu()
	career.state.complete = true
	career.save()
	var assisted: Array[Dictionary] = []
	career._add_record(career.path(slot), false, {}, assisted)
	_check(assisted.size() == 1 and assisted[0].elapsed_ms >= 9000 and Campaign.fastest_times(assisted).is_empty(),
		"Spending all bonus points should keep the career time without qualifying for Fastest times")
	career.state.complete = false
	career.state.erase("elapsed_ms")
	career.state.erase("speed_run")
	career.save()
	ui._resume(slot)
	_check(ui.current_screen == "town" and not ui.shell.has_node("StatusBar/RunClock"),
		"Older saves should continue without a visible timer")
	career._clock_origin_ms -= 3000
	ui.show_menu()
	_check(career.read_slot(slot).elapsed_ms >= 3000, "Older saves should start tracking on their first resume")
	var legacy: Array[Dictionary] = []
	career._add_record(career.path(slot), false, {}, legacy)
	_check(legacy.size() == 1 and legacy[0].elapsed_ms < 0,
		"Time accrued after upgrading an older career is not a full playthrough time")
	ui.free()
	for archive in DirAccess.get_files_at(Campaign.RETIRED_DIR):
		if archive.begins_with("gladiator_%d_" % slot):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Campaign.RETIRED_DIR.path_join(archive)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(career.path(slot)))

func _check_custom_balance_time(data: RefCounted) -> void:
	var slot := int(Time.get_unix_time_from_system() * 1000000)
	var path := "user://balance-%d.json" % slot
	var custom := Data.new()
	var draft := Content.bundled_profile()
	for extra_gold in [0, 500]:
		draft.rules.starting_gold += extra_gold
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(JSON.stringify(draft))
		file.close()
		_check(custom.load_profile(path).is_empty() and custom.custom_balance == (extra_gold > 0),
			"Only a changed balance draft should disqualify runs")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var career := Campaign.new(custom)
	career.create(slot, "Playtester", 0, 0, data.build_stats("weapon", 10))
	career.leave_career()
	career = Campaign.new(data)
	_check(career.resume(slot), "A custom career should resume with bundled rules")
	career._clock_origin_ms -= 1000
	career.state.complete = true
	career.leave_career()
	var records: Array[Dictionary] = []
	career._add_record(career.path(slot), false, {}, records)
	_check(records.size() == 1 and records[0].elapsed_ms > 0 and Campaign.fastest_times(records).is_empty(),
		"Restoring bundled rules should keep the custom career on Careers only")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(career.path(slot)))

func _check_save_replacement(data: RefCounted) -> void:
	var campaign := Campaign.new(data)
	var number := int(Time.get_unix_time_from_system() * 1000000)
	var gladiator := "Retired %d" % number
	var stats: Dictionary = data.build_stats("weapon", 10)
	if not _check(campaign.create(number, gladiator, 6, 7, stats), "The replacement fixture should save"):
		return
	campaign.state.loadout.weapon = "sword"
	campaign.state.level = 5
	campaign.state.arena = 1
	campaign.state.revivals = 2
	campaign.save()
	var previous := campaign.slot_revision(number)
	_check(not campaign.create(number, "Newcomer", 0, 0, stats), "An occupied slot needs confirmation before replacement")
	campaign.state.xp += 1
	campaign.save()
	_check(not campaign.create(number, "Newcomer", 0, 0, stats, previous), "A changed save must be confirmed again")
	var current := campaign.slot_revision(number)
	var archive := Campaign.RETIRED_DIR.path_join("gladiator_%d_%s.json" % [number, current])
	_check(campaign.create(number, "Newcomer", 0, 0, stats, current), "A confirmed replacement should start a new career")
	_check(campaign.read_slot(number).name == "Newcomer" and FileAccess.get_sha256(archive) == current,
		"Replacing a save should keep an exact copy of the previous career")
	var records := campaign.hall_of_fame().filter(func(entry: Dictionary) -> bool: return entry.name == gladiator)
	_check(records.size() == 1 and records[0].crowns == 1 and records[0].revivals == 2 and records[0].status == "Retired",
		"The retired career should retain its tournament win and revival count in the Hall of Fame")
	var ui = Game.instantiate()
	root.add_child(ui)
	ui.game.create(0, "Another gladiator", 0, 0, stats)
	var before: Dictionary = ui.game.state.duplicate(true)
	ui.show_hall_of_fame()
	var inspect := _find_button(ui, "Inspect " + gladiator)
	if _check(inspect != null, "Retired careers should have an Inspect button"):
		inspect.pressed.emit()
		var portraits: Array = ui.hall.find_children("*", "Control", true, false).filter(
			func(node): return node is Stage and node.is_visible_in_tree())
		_check(portraits.size() == 1 and portraits[0].skin == 6 and portraits[0].hair == 7
			and portraits[0].left_loadout.weapon == "sword", "Inspect should show the saved gladiator and equipment")
		_press_escape()
		_check(ui.current_screen == "hall" and inspect.is_visible_in_tree() and ui.game.state == before
			and ui.game.slot == 0 and FileAccess.get_sha256(archive) == current,
			"Leaving inspection should restore the rankings without resuming a career or rewriting the archive")
	ui._show_title(true)
	var revision := campaign.slot_revision(number)
	for confirm in [false, true]:
		ui._confirm_replace(number)
		await process_frame
		var dialog: ConfirmationDialog = ui.find_children("*", "ConfirmationDialog", true, false).back()
		_check(ui.modal_shade.visible and dialog.get_cancel_button().has_focus()
			and dialog.find_children("*", "Label", true, false).any(func(label): return label.text == "Newcomer"),
			"Replace save should identify the current hero and focus Cancel")
		var button := dialog.get_ok_button() if confirm else dialog.get_cancel_button()
		button.pressed.emit()
		await process_frame
		_check(not ui.modal_shade.visible and campaign.slot_revision(number) == revision,
			"Closing the replacement dialog should leave the existing save intact")
		_check((ui.current_screen == "create" and ui.replace_revision == revision) if confirm else ui.current_screen == "slots",
			"Only confirming should open character creation with the original save revision")
	ui.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(archive))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(campaign.path(number)))

func _check_hall_of_fame_view() -> void:
	var hall := HallOfFame.new()
	root.add_child(hall)
	hall.build([
		{"name": "Undefeated", "level": 24, "crowns": 6, "revivals": 0, "status": "Champion", "hardcore": true},
		{"name": "Finisher", "level": 24, "crowns": 6, "revivals": 1, "status": "Champion", "elapsed_ms": 61002},
		{"name": "Returning challenger", "level": 16, "crowns": 3, "revivals": 2, "status": "Active", "elapsed_ms": 5000},
		{"name": "Veteran", "level": 8, "crowns": 1, "revivals": 2, "status": "Retired", "elapsed_ms": -1},
	], SystemFont.new())
	var steps := hall.find_children("Place*", "VBoxContainer", true, false)
	_check(steps.size() == 3 and _find_button(steps[0], "Inspect Returning challenger") != null
		and _find_button(steps[1], "Inspect Undefeated") != null and _find_button(steps[2], "Inspect Finisher") != null,
		"The podium should show third, first and second from left to right")
	var labels := hall.find_children("*", "Label", true, false)
	var captions := labels.map(func(label: Label) -> String: return label.text)
	_check(captions.count("Undefeated") == 1 and captions.count("Returning challenger") == 1
		and "Active" in captions and "Revivals" in captions and "2" in captions,
		"The Hall of Fame should display the podium and remaining career rows")
	_check(captions.count("--:--:---") == 2, "Untimed careers should show a placeholder on the podium and in the table")
	var help := _find_button(hall, "How rankings work")
	help.button_pressed = true
	_check(labels.any(func(label): return label.is_visible_in_tree() and "tournament wins" in label.text),
		"Ranking help should explain the current board")
	_find_button(hall, "Inspect Undefeated").pressed.emit()
	captions = hall._sheet.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	_check("Hardcore" in captions and "Revivals" in captions and "Finish time" in captions and "--:--:---" in captions,
		"Older champions should show their mode, revivals and a placeholder finish time")
	hall.close_inspection()
	_find_button(hall, "Fastest times").button_pressed = true
	captions = hall.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	_check(labels.any(func(label): return label.is_visible_in_tree() and "fastest finish" in label.text),
		"Open help should follow the selected board")
	_check(not captions.any(func(text): return "training" in text.to_lower()), "Ranking help should keep secrets hidden")
	_check("Finisher" in captions and "00:01:01.002" in captions and "Undefeated" not in captions
		and "Returning challenger" not in captions, "Only timed finishes belong on the fastest board")
	_find_button(hall, "Inspect Finisher").pressed.emit()
	captions = hall._sheet.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	_check("Standard" in captions and "00:01:01.002" in captions and "Personal best" in captions and "Revivals" in captions,
		"New champions should show their mode, revivals and exact finish time")
	_find_button(hall, "Back to rankings").pressed.emit()
	_check(_find_button(hall, "Fastest times").button_pressed and _find_button(hall, "Inspect Finisher").is_visible_in_tree(),
		"Inspecting a champion should preserve the selected board")
	hall.free()

func _check_saved_spell_faceoff(data: RefCounted) -> void:
	var number := int(Time.get_unix_time_from_system() * 1000000)
	var save := Campaign.new(data)
	if not _check(save.create(number, "Caster", 0, 0, data.build_stats("mage", 10)), "The caster fixture should save"):
		return
	save.state.journey = {}
	_check(save.purchase(data.items.fireball).is_empty(), "The caster should equip a spell")
	var offer := save.scout_bout(false, 42)
	_check(Duel.spell_actions(offer.rival).is_empty(), "The face-off fixture should have a rival without a spell")
	var ui = Game.instantiate()
	root.add_child(ui)
	ui.sound.enabled = false
	ui._resume(number)
	_find_button(ui, "Arena").pressed.emit()
	_find_button(ui, offer.rival.name).pressed.emit()
	var fight := _find_button(ui, "Fight")
	if _check(fight != null, "A reloaded caster should be able to open a face-off against a rival without a spell"):
		_check(fight.tooltip_text.is_empty(), "A visible Fight keycap should not repeat its shortcut on hover")
		fight.pressed.emit()
		_check(ui.current_screen == "battle" and Duel.spell_for_action(ui.fight.bout.fighters[0], Duel.slot_action(0)).get("id") == "fireball"
			and ui.fight.hud.pack.visible and ui.fight.hud.charges[Duel.slot_action(0)].text == "1",
			"Starting the reloaded bout should keep the player's equipped spell")
	ui.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save.path(number)))

func _check_shop_requirements() -> void:
	var ui = Game.instantiate()
	root.add_child(ui)
	ui.sound.enabled = false
	ui.game.create(0, "Gladiator", 0, 0, ui.data.stats_empty())
	ui.game.state.journey = {}
	var regions := {}
	for item in ui.data.items.values():
		if item.kind != "armor":
			continue
		var icon: AtlasTexture = ui._item_icon(item)
		_check(icon.atlas == ui.ARMOR_ICONS and Rect2(Vector2.ZERO, icon.atlas.get_size()).encloses(icon.region)
			and not regions.has(icon.region), "Missing or duplicate armor thumbnail for " + item.id)
		regions[icon.region] = true
	var warden_price: int = ui.data.items.warden_sword.price
	ui.game.state.gold = warden_price
	for entry in [[5, 5], [5, 11], [8, 5], [8, 11]]:
		ui.game.state.level = entry[0]
		ui.game.state.stats.Strength = entry[1]
		ui._enter_shop("weapon")
		var unlocked: bool = entry[0] == 8 and entry[1] == 11
		_check((ui.shop_entries.warden_sword.modulate == Color.WHITE) == unlocked,
			"Only locked stock should be muted")
		ui.shop_entries.warden_sword.pressed.emit()
		_check(ui.shop_entries.warden_sword.modulate == Color.WHITE, "Selected stock keeps the full highlight")
		var shown := {}
		for label in ui.shop_requirements.find_children("*", "Label", true, false):
			shown[label.text] = label.accessibility_name
		var level_met: bool = entry[0] == 8
		var strength_met: bool = entry[1] == 11
		var level_label := "Level 8" if level_met else "Level 5 / 8"
		var strength_label := "Strength 11" if strength_met else "Strength 5 / 11"
		_check(ui.shop_requirements.visible and shown.get(level_label) == "Level. You have %d. Requires 8. %s" % [entry[0], "Met" if level_met else "Locked"]
			and shown.get(strength_label) == "Strength. You have %d. Requires 11. %s" % [entry[1], "Met" if strength_met else "Locked"],
			"The Warden blade should shorten met requirements and show both values for unmet requirements")
		_check(ui.shop_buy.accessibility_name.begins_with("Buy & equip" if unlocked else "Locked") and ui.shop_buy.disabled != unlocked,
			"The Buy button should unlock when both requirements are met")
	ui.game.state.gold = warden_price - 1
	ui._preview_item("warden_sword")
	_check(ui.shop_buy.disabled and ui.shop_buy.accessibility_name == "1 gold short" and not ui.spell_slot_notice.visible,
		"The disabled button should show the exact shortfall once")
	ui.shop_entries.sword.pressed.emit()
	_check(not ui.shop_requirements.visible and not ui.shop_buy.disabled, "The starter sword should hide the requirements row")
	ui.queue_free()

func _check_equipped_shop_selection() -> void:
	var ui = Game.instantiate()
	root.add_child(ui)
	ui.sound.enabled = false
	ui.game.create(0, "Gladiator", 0, 0, ui.data.build_stats("weapon", 10))
	ui.game.state.journey = {}
	for i in 5:
		ui.game.state.bouts = i
		_check(ui._time_of_day() == i % 4, "Each completed regular bout should advance the town clock")
	ui.game.state.bouts = 0
	for id in ["sword", "leather_chest", "leather_pants"]:
		ui.game.purchase(ui.data.items[id])

	ui._enter_shop("weapon")
	_check(ui.shop_stage.room.kind == "weapon", "The Weaponsmith should use the forge")
	var sword: Button = ui.shop_entries.sword
	var highlight: StyleBoxFlat = sword.get_theme_stylebox("normal")
	_check(ui.selected_item == "sword" and highlight.border_color == ui.shop_view.GOLD and ui.shop_buy.disabled,
		"The Weaponsmith should open with the equipped weapon highlighted")
	ui.shop_entries.mace.pressed.emit()
	_check(ui.selected_item == "mace" and sword.accessibility_description == "Equipped"
		and sword.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.text == "Equipped"),
		"Browsing weapons should keep the equipped weapon marked")
	_check(_find_button(ui.shop_view.kit, "Short sword") != null and ui.shop_stage.left_loadout.weapon == "mace",
		"The Weaponsmith should keep the equipped weapon in the comparison panel when trying another weapon")
	_find_button(ui.shop_view.preview, "Preview swing").pressed.emit()
	_check(ui.shop_stage.event.get("action") == "attack" and ui.game.state.loadout.weapon == "sword",
		"Previewing the highlighted mace should leave the sword equipped")
	ui.shop_entries.dagger.pressed.emit()
	_check(ui.shop_stage.event.is_empty(), "Changing the preview should cancel the previous swing")
	_press_key(KEY_P)
	_check(ui.selected_item == "dagger" and ui.shop_entries.dagger.accessibility_description == "Equipped"
		and ui.shop_entries.sword.accessibility_description.is_empty() and _find_button(ui.shop_view.kit, "Dagger") != null,
		"Equipping another weapon should move the equipped marker")

	ui._enter_shop("armor")
	_check(ui.shop_stage.room.kind == "armor", "The Armory should use the fitting room")
	_check(ui.selected_item == "leather_chest" and ui.shop_entries.leather_chest.accessibility_description == "Equipped",
		"The Armory should open with the equipped chest plate selected and marked")
	ui._select_armor("pants")
	_check(ui.selected_item == "leather_pants" and ui.shop_buy.text == "Equipped",
		"Each armor tab should select the gear equipped in that slot")
	ui._select_armor("helmet")
	_check(ui.selected_item == "leather_helmet" and ui.shop_entries.leather_helmet.accessibility_description.is_empty(),
		"An empty armor slot should show the first item without an equipped marker")
	ui.queue_free()

func _check_equipment_shop_controls() -> void:
	var ui = Game.instantiate()
	root.add_child(ui)
	ui.sound.enabled = false
	ui.game.create(0, "Shop test", 0, 0, ui.data.build_stats("weapon", 10))
	ui.game.state.journey = {}
	ui.game.state.level = 16
	ui.game.state.gold = 300
	ui.game.state.stats.Magic = 17
	ui.show_town()
	_press_key(KEY_A)
	_press_key(KEY_4)
	_check(ui.current_screen == "shop" and ui.armor_slot == "shoes" and ui.shop_entries.has("leather_shoes"),
		"Town and armor category shortcuts should open the requested stock")
	_press_key(KEY_C)
	_check(ui.current_screen == "character" and ui.find_children("*", "Label", true, false).any(
		func(label: Label) -> bool: return label.text == "Shop test"), "Character should show the current gladiator")
	_press_escape()
	_check(ui.current_screen == "shop" and ui.shop_type == "armor" and ui.armor_slot == "shoes",
		"Closing Character should return to the same armor category")
	_press_key(KEY_M)
	_press_key(KEY_2)
	_check(ui.magic_category == "Utility" and ui.shop_entries.has("magic_shield"),
		"Magic should use its own numbered tabs")
	ui.shop_entries.magic_shield.pressed.emit()
	var preview: Control = ui.shop_stage
	_check(preview._spell_preview_casting(), "Selecting a spell should start its preview automatically")
	preview._process(4.99)
	_check(not preview._spell_preview_casting(), "The preview should rest before the next cast")
	preview._process(.02)
	_check(preview._spell_preview_casting() and is_equal_approx(preview.elapsed, .01),
		"The preview should cast again five seconds after the first cast started")
	_press_key(KEY_P)
	_check(ui._spell_at(0) == "magic_shield", "Buying a spell should use the first open slot")
	var slot_tile: Button = ui.shop_view.kit.get_child(0)
	var slot_labels: Array[Node] = slot_tile.find_children("*", "Label", true, false)
	_check(slot_tile.accessibility_name == "Slot 1, Magic Shield" and slot_labels.size() == 2
		and slot_labels[0].text == "1" and slot_labels[1].text == "Magic Shield",
		"A prepared spell tile should show its number and name without repeating its stats")
	ui._select_spell_slot(2)
	_press_key(KEY_1)
	ui.shop_entries.fireball.pressed.emit()
	_check(ui.shop_spell_slot == 2, "A chosen empty spell slot should stay selected while browsing")
	ui._select_spell_slot(0)
	var gold: int = ui.game.state.gold
	_press_key(KEY_P)
	_check(ui.spell_checkout == ui.SpellCheckout.PICK_SLOT and ui.game.state.gold == gold and ui._spell_at(0) == "magic_shield",
		"An occupied spell slot should open the loadout picker before spending gold")
	_press_key(KEY_DOWN)
	_check(ui.spell_checkout_slot == 1 and _find_button(ui.shop_view.kit_footer, "Prepare") != null,
		"The picker should offer a free slot as an alternative to replacement")
	_press_escape()
	_check(ui.spell_checkout == ui.SpellCheckout.CLOSED and ui.current_screen == "shop" and ui.selected_item == "fireball"
		and ui._spell_at(0) == "magic_shield" and ui.game.state.gold == gold, "Back should cancel checkout and keep the current shop selection")
	_press_key(KEY_P)
	_press_key(KEY_DOWN)
	_press_key(KEY_P)
	_check(ui._spell_at(0) == "magic_shield" and ui._spell_at(1) == "fireball"
		and ui.game.state.gold == gold - int(ui.data.items.fireball.price), "Preparing in the alternative slot should preserve other spells")

	_check(ui.game.purchase(ui.data.items.push, 2).is_empty(), "The replacement fixture should fill the remaining slot")
	ui.show_shop()
	ui.shop_entries.pocket_anvil.pressed.emit()
	gold = int(ui.game.state.gold)
	_press_key(KEY_P)
	_press_key(KEY_DOWN)
	_press_key(KEY_DOWN)
	_press_key(KEY_UP)
	_check(ui.spell_checkout_slot == 1 and _find_button(ui.shop_view.kit_footer, "Replace") != null,
		"Both arrows should move the replacement target within the prepared loadout")
	_press_key(KEY_P)
	_check(ui._spell_at(0) == "magic_shield" and ui._spell_at(1) == "pocket_anvil" and ui._spell_at(2) == "push"
		and ui.game.state.gold == gold - int(ui.data.items.pocket_anvil.price), "Confirming should replace only the highlighted spell and charge once")
	gold = int(ui.game.state.gold)
	_check(ui.shop_buy.visible and ui.shop_buy.accessibility_name.begins_with("Buy second cast"),
		"A prepared spell should offer its second cast in the shop")
	ui.game.state.gold = Campaign.spell_upgrade_price(ui.data.items.pocket_anvil) - 7
	ui._preview_item("pocket_anvil")
	_check(ui.shop_buy.disabled and ui.shop_buy.accessibility_name == "7 gold short",
		"The shortage for a second cast should use its discounted cost")
	ui.game.state.gold = gold
	ui._preview_item("pocket_anvil")
	_press_key(KEY_P)
	_check(ui.game.spell_is_upgraded("pocket_anvil") and ui.game.state.gold == gold - Campaign.spell_upgrade_price(ui.data.items.pocket_anvil)
		and ui.spell_checkout == ui.SpellCheckout.CLOSED, "The buy shortcut should add a cast without preparing a duplicate spell")
	_press_key(KEY_DELETE)
	_check(ui.spell_checkout == ui.SpellCheckout.CLEAR and ui._spell_at(1) == "pocket_anvil",
		"Clearing a prepared spell should wait for in-panel confirmation")
	_find_button(ui.shop_view.kit_footer, "Cancel").pressed.emit()
	_check(ui.spell_checkout == ui.SpellCheckout.CLOSED and ui._spell_at(1) == "pocket_anvil", "Cancel should preserve the prepared spell")
	_press_key(KEY_DELETE)
	_press_key(KEY_P)
	_check(ui._spell_at(1).is_empty() and not ui.game.spell_is_upgraded("pocket_anvil"),
		"Confirming Clear slot should remove both the prepared spell and its second cast")
	_press_key(KEY_3)
	ui.shop_entries.armor_potion.pressed.emit()
	_press_key(KEY_P)
	_check(ui.game.state.loadout.draught == "armor_potion" and ui._spell_at(1).is_empty(),
		"Potions should equip in the pouch without taking a spell slot")
	ui.free()

func _check_game_buttons() -> void:
	var ui = Game.instantiate()
	root.add_child(ui)
	ui.sound.enabled = false
	ui.game.create(0, "Gladiator", 0, 0, ui.data.build_stats("weapon", 10))
	ui.game.state.journey = {}
	var before_sim: Dictionary = ui.game.state.duplicate(true)
	ui.show_simulator()
	_find_button(ui, "Compare skills").pressed.emit()
	_check("First attempts" in ui.sim_output.text and "One mistake" in ui.sim_output.text
		and before_sim == ui.game.state, "Comparisons should show recovery without touching the player save")
	_find_button(ui, "Run regular bout").pressed.emit()
	_check("Competent play" in ui.sim_output.text, "Duel controls should use the selected player skill")
	ui.show_menu()
	var inspector_button := _find_button(ui, "Fighter Inspector")
	_check((inspector_button != null) == OS.is_debug_build(), "Only debug builds should offer the Fighter Inspector")
	if inspector_button != null:
		_check(inspector_button.get_index() == _find_button(ui, "Hall of Fame").get_index() + 1,
			"The Fighter Inspector should follow the Hall of Fame")
		var before: Dictionary = ui.game.state.duplicate(true)
		inspector_button.pressed.emit()
		var inspector = ui.content.get_child(0)
		if _check(inspector is FighterInspector, "The menu should open the inspector"):
			var preview = inspector.stage
			_check(preview.solo and not preview.walk and preview.positions[1] - preview.positions[0] == ui.data.rules.starting_distance,
				"Idle should show the selected fighter in the normal opening stance")
			_find_button(inspector, "Next").pressed.emit()
			var paused_at: float = preview.elapsed
			inspector.visible_parts.chest.button_pressed = false
			_check(not preview.left_loadout.armor.has("chest") and not inspector.playing and preview.elapsed == paused_at,
				"Removing armour should preserve the paused frame")
			inspector.visible_parts.chest.button_pressed = true
			for label in ["Opening", "Long reach"]:
				var start := FighterInspector.MOTIONS.find(label)
				inspector.motion.select(start)
				inspector.motion.item_selected.emit(start)
				_check(not preview.solo and preview.event.is_empty()
					and preview.positions[1] - preview.positions[0] == (5 if label == "Opening" else 2),
					"The inspector should show opening and long reach without playing an attack")
			var close := FighterInspector.MOTIONS.find("Close range")
			inspector.motion.select(close)
			inspector.motion.item_selected.emit(close)
			_check(not preview.solo and preview.event.is_empty() and preview.positions[1] - preview.positions[0] == 1,
				"Close range should show the adjacent fighters without starting an attack")
			inspector.motion.select(1)
			inspector.motion.item_selected.emit(1)
			_find_button(inspector, "Next").pressed.emit()
			_check(inspector.stage.walk and not inspector.playing and inspector.stage.elapsed > 0,
				"The inspector should step through a town walk")
		_press_key(KEY_ESCAPE)
		_check(ui.current_screen == "menu" and ui.game.state == before,
			"Leaving the inspector should restore the title menu without changing the campaign")
	_find_button(ui, "Play").pressed.emit()
	_check(ui.current_screen == "slots" and _find_button(ui, "Create gladiator") != null, "Play should open the save slots")
	ui.show_town()
	var button := _find_button(ui, "Magic shop")
	if _check(button != null, "Town should have a Magic shop button"):
		button.pressed.emit()
		_check(ui.current_screen == "shop" and ui.shop_entries.has("fireball"), "Town's Magic shop button should open spell stock")
	_find_button(ui, "Weaponsmith").pressed.emit()
	_find_button(ui, "Iron mace").pressed.emit()
	_check(ui.shop_stage.left_loadout.weapon == "mace" and ui.game.state.loadout.weapon == ui.data.rules.starter_weapon,
		"The locked mace should appear in the preview without changing the equipped weapon")
	_check(ui.shop_buy.disabled and ui.shop_buy.accessibility_name.begins_with("Locked") and ui.shop_requirements.visible,
		"The mace's unlock requirement should be visible")
	_press_escape()
	_check(ui.current_screen == "town", "Escape should return from a shop to town")
	_press_escape()
	if _check(is_instance_valid(ui.settings_popup), "Escape in town should open the pause menu"):
		_check(_find_button(ui.settings_popup, "Settings") != null and _find_button(ui.settings_popup, "Audio") == null
			and _find_button(ui.settings_popup, "Quit") != null, "Pause should offer Settings and Quit, with Audio inside Settings")
		_find_button(ui.settings_popup, "Resume").pressed.emit()
	ui.game.state.xp = int(ui.data.rules.xp_levels[1]) - 1
	ui.show_arena()
	_press_key(KEY_U)
	_check(ui.current_screen == "arena" and ui.game.scouted_bout(true).is_empty(),
		"The tournament shortcut should respect the level requirement")
	_press_key(KEY_R)
	_check(ui.current_screen == "scout" and not ui.game.has_active_bout(), "Scouting should open the face-off before combat")
	var offer: Dictionary = ui.game.scouted_bout().duplicate(true)
	_find_button(ui, "Back").pressed.emit()
	_check(ui.current_screen == "arena", "Players should be able to leave the face-off")
	_find_button(ui, offer.rival.name).pressed.emit()
	_check(ui.game.scouted_bout() == offer, "Reopening the face-off should keep its opponent")
	_press_key(KEY_F)
	_check(ui.current_screen == "battle" and not ui.shell.visible and _find_button(ui, "Leave bout") == null,
		"Combat must occupy the game view and offer no way back during the bout")
	_press_escape()
	_check(ui.current_screen == "battle" and not is_instance_valid(ui.settings_popup), "Escape should keep the player in the bout")
	var attack: Button = ui.fight.hud.action_buttons.attack
	_check(not ui.fight.hud.pack.visible, "A starter fight should only show Pack when something is equipped")
	_check(not ui.fight.hud.action_buttons.has("lunge") and attack.disabled
		and attack.accessibility_description.contains("Out of weapon reach"), "The HUD should require movement from the starting gap")
	attack.pressed.emit()
	_check(ui.fight.bout.turn == 0, "Pressing Attack out of range must not spend a turn")
	_check(not ui.fight.hud.action_buttons.quick.visible and not ui.fight.hud.action_buttons.power.visible,
		"Quick and Power should be hidden outside weapon reach")
	_check(ui.fight.hud.action_buttons.jump.accessibility_description.contains("3 spaces toward") and not ui.fight.hud.action_buttons.jump.disabled,
		"The leap button should show the available movement distance")
	_check(ui.fight.hud.action_buttons.jump_back.accessibility_description.contains("3 spaces away") and not ui.fight.hud.action_buttons.jump_back.disabled,
		"The backward leap should be available at the starting position")
	var player: Dictionary = ui.fight.bout.fighters[0]
	var card: Dictionary = ui.fight.hud.fighter_cards[0]
	player.exposed = true
	ui.fight.refresh()
	_check(not card.status.visible, "Sleeping alone should not show an effect")
	player.exposed = false
	player.guarding = true
	player.magic_shield = 8
	player.enchant_hits = 2
	ui.fight.refresh()
	_check(card.status.visible and card.guard.is_visible_in_tree() and card.ward.text == "Ward 8"
		and card.etching.text == "Etching 2", "Guard and both spell counters should coexist")
	player.guarding = false
	player.magic_shield = 0
	player.enchant_hits = 0
	ui.fight.refresh()
	_check(not card.status.visible, "Expired effects should leave no empty row")
	var rival_start: int = ui.fight.bout.positions[1]
	var original_stamina := int(player.stats.Stamina)
	player.stats.Stamina = 10
	ui.fight.bout.positions[1] = rival_start - 1
	ui.fight.refresh()
	_check(attack.accessibility_name == "Lunge" and not attack.disabled
		and attack.accessibility_description.contains("26 stamina · Moves 3 spaces")
		and ui.fight.hud.action_buttons.jump_back.accessibility_description.contains("4 spaces away"),
		"The battle HUD should preview the longer lunge and leap at ten Stamina")
	player.stats.Stamina = original_stamina
	ui.fight.bout.positions[1] = ui.fight.bout.positions[0] + 2
	ui.fight.refresh()
	_check(attack.accessibility_name == "Lunge" and not attack.disabled and attack.accessibility_description.contains("16 stamina"),
		"The sword button should become Lunge in short range and show the stamina cost")
	ui.fight.bout.positions[1] = ui.fight.bout.positions[0] + 1
	ui.fight.refresh()
	_check(ui.fight.hud.action_buttons.quick.visible and ui.fight.hud.action_buttons.power.visible
		and not attack.disabled and attack.accessibility_name == "Normal attack", "Close range should expose all three attack styles")
	var rival: Dictionary = ui.fight.bout.fighters[1]
	rival.armor = 2
	rival.max_armor = 6
	rival.guarding = true
	ui.fight.refresh()
	var power = ui.fight.hud.action_buttons.power
	var hit := roundi(ui.fight.bout.chance("power") * 100.0)
	var block := roundi(Duel.block_chance(ui.fight.bout.rules, rival.stats.Defence, true) * 100.0)
	_check(power.summary.text.ends_with("%d%%" % hit) and power.accessibility_description.contains("%d%% block" % block)
		and power.accessibility_description.contains("2 armor and"), "Power should show its live hit chance, block chance, and armor absorption")
	rival.exposed = true
	ui.fight.refresh()
	_check(power.accessibility_description.contains("0% block"), "An exposed rival cannot block")
	var starting_stamina: int = ui.fight.bout.fighters[0].energy
	ui.fight.bout.fighters[0].energy = 0
	ui.fight.refresh()
	_check(attack.disabled and attack.accessibility_description.contains("Requires 4 stamina"), "The HUD should explain why an exhausted attack is disabled")
	_check(ui.fight.hud.fighter_cards[0].bars[2].readout.text == "0/%d" % player.max_energy,
		"Depleted stamina should show zero and the full capacity")
	_check(ui.fight.hud.fighter_cards[1].bars[1].readout.text == "2/6", "Armor readouts should show the rival's current and maximum points")
	attack.pressed.emit()
	_check(ui.fight.bout.turn == 0, "The fight must reject an exhausted attack even if the button signal fires")
	ui.fight.bout.fighters[0].energy = starting_stamina
	ui.fight.bout.positions[1] = rival_start
	ui.fight.refresh()
	for action_button in ui.fight.hud.action_buttons.values():
		_check(not action_button.keycap.text.is_empty() and not action_button.accessibility_name.is_empty(),
			"Combat actions should show their keycap and have an accessible name")
	ui.fight.hud.settings_button.pressed.emit()
	if _check(is_instance_valid(ui.settings_popup), "Settings should open from combat"):
		_check(_find_button(ui.settings_popup, "Simulator") == null, "Combat settings should keep the player in the bout")
		var turn: int = ui.fight.bout.turn
		ui.fight.play_action("advance")
		_check(ui.fight.bout.turn == turn, "Settings should block combat actions while open")
		ui.settings_popup.hide()
	ui.fight.bout.winner = 0
	var outcome: Dictionary = ui.game.record_turn("attack", 0)
	var arena_layer: Control = ui.fight
	var arena_stage: Control = ui.fight.stage
	ui.fight.finished.emit(outcome)
	_check(ui.current_screen == "result" and ui.fight == arena_layer and ui.fight.stage == arena_stage
		and not ui.shell.visible and arena_stage.result_winner == 0 and not ui.fight.hud.action_layer.visible,
		"The result should celebrate the winner in the original arena and hide the combat controls")
	var result_panel := arena_layer.get_node_or_null("BoutResults")
	_check(result_panel != null and _find_button(result_panel, "Spend level-up points") != null,
		"The results bar should show the required allocation")
	_press_escape()
	_check(ui.current_screen == "allocate", "Escape from results should respect a pending level-up")
	_check(ui.stat_labels.Stamina.tooltip_text.contains("Leap 3 spaces"), "The Stamina tooltip should show the current leap")
	var stamina_button: Button = ui.allocation_controls.Stamina.buttons[1]
	for point in 8:
		ui._change_point("Stamina", 1)
	_check(ui.stat_labels.Stamina.tooltip_text.contains("Leap 4 spaces"), "The Stamina tooltip should update after reaching the threshold")
	_check(ui.allocation_controls.Stamina.buttons[1] == stamina_button and ui.allocation_metrics.energy.text.contains("→"),
		"Level-up should update the Stamina projection without replacing its controls")
	ui.queue_free()

func _check_regular_loss_navigation() -> void:
	var ui = Game.instantiate()
	root.add_child(ui)
	ui.game.create(0, "After a loss", 0, 0, ui.data.build_stats("weapon", 10))
	ui.game.state.journey = {}
	ui.game.state.xp = int(ui.data.rules.xp_levels[1]) - 1
	ui._open_bout(ui.game.start_bout(false, 42))
	ui.fight.bout.winner = 1
	ui.fight.bout.history.append({"yield_threshold_reached": true})
	var outcome: Dictionary = ui.game.record_turn("attack", 1)
	ui.fight.finished.emit(outcome)
	var result_panel: Node = ui.fight.get_node("BoutResults")
	var meters := result_panel.find_children("*", "ProgressBar", true, false)
	var labels := result_panel.find_children("*", "Label", true, false)
	var announcement: Node = ui.fight.get_node("BoutAnnouncement")
	var announcement_labels := announcement.find_children("*", "Label", true, false)
	_check(meters.size() == 1 and is_equal_approx(meters[0].value, float(ui.game.state.xp)),
		"A regular loss should keep the current XP visible")
	_check(announcement_labels.size() == 1 and announcement_labels[0].text == "DEFEAT",
		"A yield should have a plain defeat announcement")
	_check(labels.any(func(label: Label) -> bool: return label.text == "%+d gold" % outcome.gold),
		"A regular loss should show the gold penalty in the reward bar")
	_check(_find_button(ui.fight, "Retry bout") == null and _find_button(ui.fight, "Return to town") != null
		and _find_button(ui.fight, "Next Bout") != null, "Results after a loss should offer town and the next bout")
	ui.show_arena()
	_check(ui.current_screen == "arena" and _find_button(ui, "Retry last bout") == null,
		"The arena should offer scouting without a retry")
	var scout := _find_button(ui, "Scout rival")
	if _check(scout != null and not scout.disabled, "Scouting should be available after defeat"):
		scout.pressed.emit()
		_check(ui.current_screen == "scout" and not ui.game.scouted_bout().is_empty() and not ui.game.has_active_bout(),
			"Scouting should open a fresh face-off after defeat")
	ui.queue_free()

func _press_escape() -> void:
	_press_key(KEY_ESCAPE)

func _press_key(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	root.push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event, true)

func _check_tournament_navigation() -> void:
	var ui = Game.instantiate()
	root.add_child(ui)
	ui.game.create(3, "Contender", 0, 0, ui.data.build_stats("weapon", 10))
	ui.game.state.journey = {}
	ui.game.state.level = 4
	ui.game.state.xp = ui.data.rules.xp_levels[3]
	ui.show_arena()
	_press_key(KEY_U)
	_check(_find_button(ui, "Back") != null and not ui.game.tournament_in_progress(), "Scouting should leave the first tournament optional")
	_find_button(ui, "Fight to the death").pressed.emit()
	_check(ui.current_screen == "battle" and ui.game.tournament_in_progress(), "Entering the first round should lock the tournament")
	var saved: Dictionary = ui.game.read_slot(3)
	_check(ui._slot_location(saved).ends_with("Round 1 of 2"), "Save slots should show the first committed round")
	saved.erase("active_bout")
	_check(ui._slot_location(saved).ends_with("Round 1 of 2"), "Older slots should use the tournament snapshot")
	ui.fight.bout.winner = 0
	var outcome: Dictionary = ui.game.record_turn("attack", 0)
	ui.fight.finished.emit(outcome)
	_check(ui._slot_location(ui.game.read_slot(3)).ends_with("Round 2 of 2")
		and ui.fight.find_child("TournamentCup", true, false) == null,
		"Winning an early round should show the next round in the slot without awarding a cup")
	_check(_find_button(ui.fight, "Next Match") != null and _find_button(ui.fight, "Return to town") == null
		and not ui.game.can_scout(false), "Between rounds the only destination should be the next tournament match")
	_press_key(KEY_T)
	_press_escape()
	_check(ui.current_screen == "result", "Town and Back shortcuts should respect the tournament lock")
	_press_key(KEY_N)
	_check(ui.current_screen == "scout" and _find_button(ui, "Back") == null and _find_button(ui, "Title screen") == null,
		"Next Match should open a locked face-off")
	var next_offer: Dictionary = ui.game.scouted_bout(true)
	_press_key(KEY_C)
	_check(ui.current_screen == "character" and _find_button(ui, "Title screen") == null,
		"The shared header should offer read-only character access during a tournament")
	_press_key(KEY_A)
	_check(ui.current_screen == "character", "A locked character sheet should block shop navigation")
	_press_escape()
	_check(ui.current_screen == "scout" and ui.game.scouted_bout(true) == next_offer,
		"Leaving Character should return to the same locked face-off")
	ui._resume(3)
	var restored_offer: Dictionary = ui.game.scouted_bout(true)
	_check(ui.current_screen == "scout" and not restored_offer.is_empty()
		and restored_offer.opponent_seed == next_offer.opponent_seed and restored_offer.rival.name == next_offer.rival.name,
		"Reloading between rounds should return to the same face-off")
	_press_escape()
	_check(ui.current_screen == "scout", "Back must keep the player in the tournament face-off")
	_find_button(ui, "Fight to the death").pressed.emit()
	ui.fight.bout.winner = 0
	outcome = ui.game.record_turn("attack", 0)
	ui.fight.finished.emit(outcome)
	_check(not ui.game.tournament_in_progress() and _find_button(ui.fight, "Continue your journey") != null,
		"Beating the champion should release the lock and offer the saved journey before level-up")
	var cup = ui.fight.find_child("TournamentCup", true, false)
	_check(cup != null and cup._venue == 0 and ui._slot_location(ui.game.read_slot(3)) == ui.data.arenas[1].name,
		"The victory cup belongs to the beaten champion while the slot shows the new arena")
	_press_key(KEY_N)
	_check(ui.current_screen == "journey" and ui.journey_view.chapter.id == "iron-court",
		"The results shortcut should start the journey to Oren")
	ui.journey_view.request_advance(true)
	_check(ui.current_screen == "allocate", "Arrival keeps the earned level-up")
	ui.free()

func _check_tournament_revival() -> void:
	var ui = Game.instantiate()
	root.add_child(ui)
	ui.game.create(0, "Revival contender", 0, 0, ui.data.build_stats("weapon", 40))
	ui.game.state.journey = {}
	ui.game.state.level = 4
	ui.game.state.xp = ui.data.rules.xp_levels[3]
	ui._open_bout(ui.game.start_bout(true, 42))
	ui.fight.bout.winner = 1
	ui.fight.finished.emit(ui.game.record_turn("attack", 1))
	var retry := _find_button(ui.fight, "Revive & retry")
	if _check(ui.game.is_fallen() and retry != null and _find_button(ui.fight, "Title screen") != null,
			"Tournament results should let a fallen gladiator revive or leave"):
		retry.pressed.emit()
		_check(ui.current_screen == "battle" and ui.fight.bout.turn == 0 and ui.game.state.revivals == 1,
			"The results button should reopen the match and count the revival")
	ui.free()

func _check_tournament_practice() -> void:
	var ui = Game.instantiate()
	root.add_child(ui)
	ui.game = Campaign.new(ui.data, true)
	ui.game.create(0, "Practice contender", 0, 0, ui.data.build_stats("weapon", 40))
	ui.game.state.journey = {}
	ui.game.state.level = 4
	ui.game.state.xp = ui.data.rules.xp_levels[3]
	var snapshot: Dictionary = ui.game.start_bout(true, 42)
	var gold: int = ui.game.state.gold
	ui._open_bout(snapshot)
	_check(snapshot.rewards.lethal_defeat and not ui.fight.bout.regular_bout,
		"Practice should keep tournament combat rules and the saved bout's original conditions")
	ui.fight.bout.winner = 1
	var outcome: Dictionary = ui.game.record_turn("attack", 1)
	ui.fight.finished.emit(outcome)
	if not OS.is_debug_build():
		_check(outcome.fallen and not outcome.practice_defeat, "Release defeats should end the career")
		ui.free()
		return
	_check(outcome.practice_defeat and not outcome.fallen and not ui.game.has_active_bout()
		and ui.game.state.gold == gold and ui.game.state.tournament == 0,
		"Debug defeats should automatically preserve the career, gold, and tournament round")
	var next := _find_button(ui.fight, "Next Match")
	if _check(next != null, "A first-round practice defeat should offer the next tournament match"):
		next.pressed.emit()
		var offer: Dictionary = ui.game.scouted_bout(true)
		_check(ui.current_screen == "scout" and offer.get("round") == 0
			and offer.get("opponent_seed") == snapshot.opponent_seed,
			"Continuing after a practice defeat should scout the same tournament rival")
	ui.free()

func _check_fight_turn_flow() -> void:
	var ui = Game.instantiate()
	root.add_child(ui)
	ui.game.create(0, "Turn flow", 0, 0, ui.data.build_stats("weapon", 10))
	ui.game.state.journey = {}
	ui.game.state.stats.Magic = 10
	ui.game.state.loadout.spells = ["fireball", "", "magic_shield"]
	ui.game.state.loadout.draught = "potion"
	var snapshot: Dictionary = ui.game.start_bout(false, 42)
	ui._open_bout(snapshot)
	_check(ui.fight.stage.kind == "battle" and ui.fight.stage.full_arena, "The fight scene should initialize a full arena stage")
	var actions: Dictionary = ui.fight.hud.action_buttons
	_check(actions.cast_slot_0.keycap.text == "1" and actions.cast_slot_2.keycap.text == "2"
		and actions.potion.keycap.text == "9", "Equipped spells should be numbered in dock order and potion should use 9")
	_press_key(KEY_W)
	_press_key(KEY_9)
	_check(ui.fight.bout.turn == 0, "Keys should respect unavailable attacks and potions")
	_press_key(KEY_RIGHT)
	_press_key(KEY_LEFT)
	if not _check(ui.game.state.active_bout.actions == ["advance"] and not ui.fight.hud.action_layer.visible,
			"Save the shortcut move immediately and lock out further input while it animates"):
		ui.queue_free()
		return
	await ui.fight.stage.turn_animation_finished
	await process_frame
	_check(ui.game.state.active_bout.actions.size() == 2 and not ui.fight.hud.action_layer.visible,
		"The opponent should commit one reply while the action controls are locked")
	await ui.fight.stage.turn_animation_finished
	await process_frame
	_check(ui.fight.bout.active == 0 and ui.fight.hud.action_layer.visible,
		"The action controls should reopen after the opponent's animation")
	var history: Array = ui.fight.bout.history.duplicate(true)
	ui._open_bout(snapshot)
	_check(ui.fight.bout.history == history, "Reopening the fight scene should replay both recorded turns")
	_press_key(KEY_2)
	if _check(ui.game.state.active_bout.actions.back() == "cast_slot_2", "The spell key should resolve its prepared slot"):
		await ui.fight.stage.turn_animation_finished
		await process_frame
		await ui.fight.stage.turn_animation_finished
		await process_frame
		_check(ui.fight.hud.action_buttons.cast_slot_2.keycap.text == "2" and ui.fight.hud.action_buttons.cast_slot_2.disabled,
			"A spent spell should keep its number and cannot be cast again")
		ui.fight.bout.positions[1] = ui.fight.bout.positions[0] + 2
		ui.fight.refresh()
		_press_key(KEY_W)
		if _check(ui.fight.bout.history.back().action == "lunge", "The main attack key should lunge when in lunge range"):
			while ui.current_screen == "battle" and not ui.fight.hud.action_layer.visible:
				await ui.fight.stage.turn_animation_finished
				await process_frame
	ui.queue_free()

func _check_music_cues() -> void:
	var ui = Game.instantiate()
	root.add_child(ui)
	ui.venue_music_enabled = true
	ui.town_music_enabled = true
	ui.current_screen = "town"
	_check(ui._music_for_screen() == ui.TOWN_THEME, "The town should select its own theme")
	ui.current_screen = "shop"
	for kind in ["armor", "weapon", "spell"]:
		ui.shop_type = kind
		_check(ui._music_for_screen() == ui.TOWN_THEME, "All shops should continue the town theme")
	_check(ui.TOWN_THEME.loop, "The Amber Ring theme should loop")
	ui.current_screen = "character"
	ui.character_return = "shop"
	_check(ui._music_for_screen() == ui.TOWN_THEME, "The character sheet should keep the town theme")
	ui.venue_music_enabled = false
	_check(ui._music_for_screen() == null, "The venue music setting should mute the shop track")
	ui.venue_music_enabled = true
	ui.game.state = {"arena": 0}
	ui.fight = FightScreen.instantiate()
	ui.add_child(ui.fight)
	var themes := []
	for arena in ui.data.arenas.size():
		ui.game.state.arena = arena
		ui.fight.stage.arena = arena
		ui.current_screen = "town"
		var local: AudioStreamOggVorbis = ui._music_for_screen()
		_check(local.loop and local.resource_path not in themes, "Each town has its own looping theme")
		themes.append(local.resource_path)
		ui.town_music_enabled = false
		_check(ui._music_for_screen() == null, "The town music setting mutes every town")
		ui.town_music_enabled = true
		for screen in ["allocate", "shop", "character", "training"]:
			ui.current_screen = screen
			_check(ui._music_for_screen() == local, "Keep the local theme in " + screen)
		for screen in ["arena", "scout", "tournament", "battle"]:
			ui.current_screen = screen
			var track: AudioStreamOggVorbis = ui._music_for_screen()
			_check(track.resource_path == Content.arena(arena).music and track.loop,
				"An arena should use its own continuous track through %s" % screen)
	var stats: Dictionary = ui.data.stats_empty()
	var fighter: Dictionary = ui.data.fighter("Music test", stats, {})
	ui.fight.bout = Duel.new(ui.data, fighter, fighter, 42)
	ui.current_screen = "result"
	for arena in ui.data.arenas.size():
		ui.fight.stage.arena = arena
		for regular_bout in [true, false]:
			ui.fight.bout.regular_bout = regular_bout
			for winner in [0, 1]:
				ui.fight.bout.winner = winner
				var track: AudioStreamOggVorbis = ui._music_for_screen()
				_check(track == (ui.VICTORY_THEME if winner == 0 else ui.DEFEAT_THEME)
					and track.loop and track.loop_offset > 0, "Results should play the same shared cues in every league")
	ui.venue_music_enabled = false
	_check(ui._music_for_screen() == null, "The shop and arena toggle should mute result music")
	ui.free()

func _check_champion_presentation() -> void:
	var ui = Game.instantiate()
	root.add_child(ui)
	ui.venue_music_enabled = true
	for index in ui.data.arenas.size():
		ui.game.create(0, "Champion test", 0, 0, ui.data.build_stats("weapon", 10))
		ui.game.state.journey = {}
		ui.game.state.arena = index
		ui.game.state.level = int(ui.game.arena().cap)
		ui.game.state.tournament = ui.game.arena().tournament.size() - 1
		ui._scout_bout(true)
		var rival: Dictionary = ui.game.scouted_bout(true).rival
		var champion := Content.champion(index, rival.name)
		if not _check(not champion.is_empty(), "%s should have a champion presentation" % rival.name):
			continue
		var comparison: Node = ui.find_child("FaceoffComparison", true, false)
		var labels := comparison.find_children("*", "Label", true, false)
		var lore := labels.filter(func(label: Label) -> bool: return label.text == champion.lore)
		_check(lore.size() == 1 and lore[0].get_theme_font_size("font_size") < 15,
			"The face-off should show the full lore in smaller type")
		var entrance: AudioStreamOggVorbis = ui._music_for_screen()
		_check(entrance.resource_path == champion.music and entrance.loop, "The champion's theme should begin at the face-off")
		if champion.has("announcement"):
			var announcement: AudioStreamOggVorbis = ui._champion_announcer.stream
			_check(announcement != null and announcement.resource_path == champion.announcement
				and not announcement.loop, "The spoken announcement should play once over the champion's theme")
		ui._new_bout(true)
		var track: AudioStreamOggVorbis = ui._music_for_screen()
		_check(track == entrance and track.loop_offset > 0, "The final should continue the champion's track")
		_check(ui.fight.stage.rival_look.get("champion_weapon", {}) == champion.weapon_art
			and ui.fight.bout.fighters[1].loadout == rival.loadout,
			"Signature gear should draw over the original combat loadout")
		var fitted_set := Content.armor_parts(champion.armor_family)
		var stage: Stage = ui.fight.stage
		for slot in Data.SLOTS:
			var part := stage._armor_piece(rival.loadout.armor, stage.rival_look, slot)
			_check(not part.is_empty() and part.texture.resource_path == fitted_set[slot].texture,
				"%s should use the fitted %s from their own set" % [rival.name, slot])
		var chest := stage._armor_piece(rival.loadout.armor, stage.rival_look, "chest")
		var sleeves: Array = chest.get("weapon_arm", [])
		_check(sleeves.map(func(piece: Dictionary) -> int: return piece.joint) == [
			Rig.WEAPON_SHOULDER, Rig.WEAPON_ELBOW, Rig.WEAPON_WRIST],
			"%s should have fitted armor from shoulder to weapon grip" % rival.name)
	ui.free()

func _check_display_settings() -> void:
	var path := "user://settings.cfg"
	var had_settings := FileAccess.file_exists(path)
	var previous := FileAccess.get_file_as_bytes(path) if had_settings else PackedByteArray()
	for stored_mode in [-1, 0, 1, 2]:
		var settings := ConfigFile.new()
		if stored_mode < 0:
			settings.set_value("display", "fullscreen_bouts", true)
		else:
			settings.set_value("display", "mode", stored_mode)
		_check(settings.save(path) == OK, "The display settings fixture should be writable")
		var ui = Game.instantiate()
		root.add_child(ui)
		ui._show_settings()
		var display := _find_button(ui.settings_popup, "Display") as OptionButton
		var effects := _find_button(ui.settings_popup, "Ambient effects") as OptionButton
		if _check(effects != null and effects.item_count == 3 and effects.selected == Stage.Ambience.FULL,
				"Existing settings should default to full ambience"):
			effects.select(Stage.Ambience.REDUCED)
			effects.item_selected.emit(Stage.Ambience.REDUCED)
		var scale_choice := _find_button(ui.settings_popup, "UI scale") as OptionButton
		if _check(scale_choice != null and scale_choice.item_count == 5 and scale_choice.get_selected_id() == 0,
				"Older settings should default to automatic UI scaling and offer four manual sizes"):
			var large := scale_choice.get_item_index(125)
			scale_choice.select(large)
			scale_choice.item_selected.emit(large)
		if _check(display != null and display.item_count == 2, "Settings should offer only two display modes"):
			_check(display.get_item_text(0) == "Windowed" and display.get_item_text(1) == "Fullscreen",
				"The display choices should read Windowed and Fullscreen")
			var expected_index := 1 if stored_mode == 2 else 0
			_check(display.selected == expected_index,
				"Display mode %d should reopen with the correct selection" % stored_mode)
			var next_index := 1 - expected_index
			display.select(next_index)
			display.item_selected.emit(next_index)
			var saved := ConfigFile.new()
			_check(saved.load(path) == OK and saved.get_value("display", "mode", -1) == display.get_item_id(next_index)
				and saved.get_value("display", "scale", -1) == 125
				and saved.get_value("display", "ambience", -1) == Stage.Ambience.REDUCED
				and not saved.has_section_key("display", "fullscreen_bouts"),
				"Changing the display setting should save the selected mode and remove the legacy key")
		ui.free()
	if had_settings:
		_check(FileAccess.open(path, FileAccess.WRITE).store_buffer(previous), "Restore the previous settings after the display test")
	else:
		DirAccess.remove_absolute(path)

func _check_control_settings() -> void:
	var ui = Game.instantiate()
	root.add_child(ui)
	ui.game.create(0, "Controls test", 0, 0, ui.data.build_stats("weapon", 10))
	ui.game.state.journey = {}
	var legacy := ConfigFile.new()
	legacy.set_value("controls", "armor_helmet", KEY_1)
	legacy.set_value("controls", "magic_damage", KEY_G)
	legacy.set_value("controls", "armor_pants", KEY_H)
	legacy.set_value("controls", "magic_potions", KEY_L)
	ui._load_key_bindings(legacy)
	_check(ui.key_bindings.shop_tab_1 == KEY_G and ui.key_bindings.shop_tab_3 == KEY_H,
		"Shared shop tabs should keep a customized legacy key, preferring Armory if both keys were customized")
	ui._load_key_bindings(ConfigFile.new())
	ui.show_town()
	ui._show_pause()
	_find_button(ui.settings_popup, "Settings").pressed.emit()
	_check(paused and ui.modal_shade.visible and not ui.content.can_process() and ui.settings_popup.can_process(),
		"Settings should dim and freeze the screen while its controls stay active")
	_check(_find_button(ui.settings_popup, "Display") != null and _find_button(ui.settings_popup, "Town music") != null,
		"Controls should be shown alongside display and audio settings")
	var choices := {"Back / Pause": KEY_B, "Return to town": KEY_J, "Next bout or match": KEY_M,
		"Tab 2 · Chest / Utility": KEY_5, "Attack / Lunge": KEY_R, "Prepared spell 1": KEY_2}
	for caption in choices:
		_find_button(ui.settings_popup, "Rebind " + caption).pressed.emit()
		_press_key(choices[caption])
	_check(ui.key_bindings.battle_spell_1 == KEY_2 and ui.key_bindings.battle_spell_2 == KEY_1,
		"Combat supply buttons should support key swaps like the other controls")
	_press_key(KEY_B)
	_check(ui.settings_popup == null and not paused and not ui.modal_shade.visible,
		"The new Back key should close Settings, lift the shade, and resume the game")
	ui._enter_shop("armor")
	_press_key(KEY_4)
	_press_key(KEY_5)
	_check(ui.armor_slot == "chest", "The shared key should select Chest in the Armory")
	ui._enter_shop("spell")
	_press_key(KEY_5)
	_check(ui.magic_category == "Utility", "The shared key should select Utility in the Magic shop")
	ui.show_arena()
	_press_escape()
	_check(ui.current_screen == "arena", "The old Back key should stop navigating after a rebind")
	_press_key(KEY_B)
	_check(ui.current_screen == "town", "The new Back key should navigate to town")
	var snapshot: Dictionary = ui.game.start_bout(false, 42)
	ui._open_bout(snapshot)
	_check(ui.fight.hud.action_buttons.attack.keycap.text == "R", "Combat keycaps should reflect the player's binding")
	ui.fight.bout.winner = 0
	var outcome: Dictionary = ui.game.record_turn("attack", 0)
	ui.fight.finished.emit(outcome)
	_check(_find_button(ui.fight, "Next Bout") != null, "Regular victories should offer the next bout")
	_press_key(KEY_N)
	_check(ui.current_screen == "result", "The old Next key should stop navigating after a rebind")
	_press_key(KEY_M)
	_check(ui.current_screen == "scout" and not ui.game.scouted_bout().is_empty(), "The new Next key should scout the regular rival")
	ui.game.state.xp = 0
	_find_button(ui, "Fight").pressed.emit()
	ui.fight.bout.winner = 0
	outcome = ui.game.record_turn("attack", 0)
	ui.fight.finished.emit(outcome)
	_press_key(KEY_T)
	_check(ui.current_screen == "result", "The old Town key should stop navigating after a rebind")
	_press_key(KEY_J)
	_check(ui.current_screen == "town", "The new Town key should leave a regular result for town")
	ui.free()
	var reloaded = Game.instantiate()
	root.add_child(reloaded)
	_check(reloaded.key_bindings.back == KEY_B and reloaded.key_bindings.town == KEY_J and reloaded.key_bindings.next == KEY_M,
		"Changed navigation and result bindings should survive restarting the game")
	_check(reloaded.key_bindings.shop_tab_2 == KEY_5 and reloaded.key_bindings.shop_tab_5 == KEY_2,
		"Shared shop tabs and their swapped keys should survive restarting the game")
	_check(reloaded.key_bindings.battle_attack == KEY_R and reloaded.key_bindings.scout_regular == KEY_R,
		"Combat bindings should persist and can share keys with navigation")
	reloaded._show_settings()
	_find_button(reloaded.settings_popup, "Reset defaults").pressed.emit()
	_check(reloaded.key_bindings == reloaded.DEFAULT_KEYS, "Reset should restore every shortcut default")
	reloaded.free()

func _find_button(node: Node, caption: String) -> Button:
	if node is Button and (node.text == caption or node.accessibility_name == caption):
		return node
	for child in node.get_children():
		var match_button := _find_button(child, caption)
		if match_button != null:
			return match_button
	return null

func _check(condition: bool, message: String) -> bool:
	if not condition:
		failures.append(message)
	return condition
