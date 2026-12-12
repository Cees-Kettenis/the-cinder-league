extends Control
## Presents a single bout. Duel applies the combat rules and Campaign records each turn.

signal settings_requested
signal finished(outcome: Dictionary)
signal versus_action(action: String)
signal versus_error

const Stage = preload("res://game/combat/stage.gd")
const BattleHud = preload("res://game/combat/battle_hud.gd")
const Campaign = preload("res://game/campaign/campaign.gd")
const Duel = preload("res://game/combat/duel.gd")
const Foley = preload("res://game/audio/foley.gd")
const Content = preload("res://game/catalog/content_catalog.gd")
const VersusMatch = preload("res://game/multiplayer/versus_match.gd")

@onready var stage: Stage = $CombatStage
@onready var hud: BattleHud = $BattleHud

var bout: Duel
var _campaign: Campaign
var _sound: Foley
var _locked := false
var _input_blocked := false
var _shortcut_actions: Dictionary[int, String] = {}
var _champion: Dictionary = {}
var _boss_music_path := ""
var _resume_champion_music := false
var local_side := 0
var _versus_queue: Array[Dictionary] = []
var _versus_animating := false
var _versus_waiting := false

## Configure the stage before it enters the tree so it loads the correct arena on its first draw.
func configure(campaign: Campaign, duel: Duel, snapshot: Dictionary, sound: Foley) -> void:
	_campaign = campaign
	_configure_stage(campaign.data, duel, int(snapshot.arena), sound)
	var combat_stage: Stage = $CombatStage
	combat_stage.skin = int(_campaign.state.skin)
	combat_stage.hair = int(_campaign.state.hair)
	combat_stage.lethal_bout = snapshot.rewards.get("lethal_defeat", false)
	combat_stage.bout_items = snapshot.equipment
	if snapshot.get("tournament", false):
		_champion = Content.champion(combat_stage.arena, bout.fighters[1].name)
	_boss_music_path = _champion.get("music", "")
	_resume_champion_music = not _champion.is_empty() and not bout.history.is_empty()
	combat_stage.set_rival(bout.fighters[1], int(_campaign.state.get("level", 1)), _champion)

func configure_versus(data: RefCounted, duel: Duel, seat: int, arena: int, sound: Foley) -> void:
	local_side = seat
	_configure_stage(data, duel, arena, sound)
	_boss_music_path = Content.champion_music(arena)
	_versus_waiting = true
	_locked = true
	var combat_stage: Stage = $CombatStage
	combat_stage.lethal_bout = true
	combat_stage.use_rival_weapon_art = false
	combat_stage.right_loadout = bout.fighters[1 - local_side].loadout

func _configure_stage(data: RefCounted, duel: Duel, arena: int, sound: Foley) -> void:
	bout = duel
	_sound = sound
	_locked = bout.active != local_side
	var combat_stage: Stage = $CombatStage
	combat_stage.kind = "battle"
	combat_stage.full_arena = true
	combat_stage.data = data
	combat_stage.has_pits = bout.has_attack_styles()
	combat_stage.arena = arena
	combat_stage.arena_width = int(bout.rules.arena_size)
	combat_stage.opening_distance = bout.opening_distance
	combat_stage.mirrored_arena = local_side == 1
	combat_stage.left_loadout = bout.fighters[local_side].loadout
	# Reconstruct the visual from the restored actions, without changing saved fighter data.
	for turn in bout.history:
		if turn.get("utility") == "shield":
			var shield := Duel.spell_for_action(bout.fighters[turn.side], turn.action)
			combat_stage.crimson_wards[_screen_side(turn.side)] = shield.get("id") == "holdfast"
	for seat in bout.fighters.size():
		var fighter: Dictionary = bout.fighters[seat]
		for action in Duel.spell_actions(fighter):
			var spell := Duel.spell_for_action(fighter, action)
			if spell.get("effect", "") == "enchant":
				combat_stage.etching_ranks[_screen_side(seat)] = Duel.enchant_rank(spell, fighter)
				break

func start(font: Font, input_blocked: bool, item_icon: Callable) -> void:
	_input_blocked = input_blocked
	for splash in stage.damage_splashes:
		splash.font.base_font = font
	stage.foot_planted.connect(_sound.footstep)
	hud.local_side = local_side
	hud.build(font, Duel.spell_actions(bout.fighters[local_side]), str(Content.arena(stage.arena).get("id", "")), item_icon)
	hud.action_selected.connect(play_action)
	hud.settings_requested.connect(func() -> void: settings_requested.emit())
	hud.resized.connect(_place_actions)
	refresh()
	# A resumed bout can open after the player has acted, with the rival's turn still pending.
	if _campaign != null and bout.active == 1:
		_play_opponent_turn()
	else:
		_offer_auto_sleep()

func set_shortcuts(bindings: Dictionary, key_name: Callable) -> void:
	_shortcut_actions.clear()
	var spell_number := 0
	for action: String in hud.action_buttons:
		var binding := "battle_" + action
		if Duel.is_spell_action(action):
			if Duel.spell_for_action(bout.fighters[local_side], action).is_empty():
				continue
			# Number the spells in dock order. A spent spell keeps its key until the end of the bout.
			spell_number += 1
			binding = "battle_spell_%d" % spell_number
		if bindings.has(binding):
			_shortcut_actions[int(bindings[binding])] = action
			hud.set_keycap(action, key_name.call(binding))

func play_shortcut(code: int) -> bool:
	if not _shortcut_actions.has(code):
		return false
	var button: Button = hud.action_buttons[_shortcut_actions[code]]
	if not _input_blocked and button.is_visible_in_tree() and not button.disabled:
		button.pressed.emit()
	return true

func music() -> AudioStream:
	var path := _boss_music_path
	if path.is_empty():
		path = Content.arena(stage.arena).get("music", "")
	return load(path) if not path.is_empty() else null

func music_start(track: AudioStream) -> float:
	if _resume_champion_music and track is AudioStreamOggVorbis:
		return track.loop_offset
	return 0.0

func refresh() -> void:
	stage.positions = _screen_positions(bout.positions)
	for seat in bout.fighters.size():
		var fighter: Dictionary = bout.fighters[seat]
		var side := _screen_side(seat)
		stage.wards[side] = int(fighter.get("magic_shield", 0))
		stage.enchantments[side] = int(fighter.get("enchant_hits", 0))
	stage.queue_redraw()
	hud.refresh(bout, _locked)
	hud.show_save_error(_campaign.save_error if _campaign != null else "")
	_place_actions()

func set_input_blocked(blocked: bool) -> void:
	_input_blocked = blocked
	if not blocked:
		_offer_auto_sleep()

func celebrate() -> void:
	_locked = true
	refresh()
	hud.show_save_error("")
	stage.celebrate(_screen_side(bout.winner))

func _place_actions() -> void:
	hud.place_actions(stage.fighter_feet(0), stage.fighter_height(), stage.fighter_feet(1).x)
	for side in 2:
		stage.damage_splashes[side].bounds = hud.damage_bounds(side)

# Network seats keep their original order. The stage and HUD put the local fighter on the left.
func _screen_side(seat: int) -> int:
	return 1 - seat if local_side == 1 and seat >= 0 else seat

func _screen_positions(positions: Array) -> Array:
	if local_side == 0:
		return positions.duplicate()
	var edge := int(bout.rules.arena_size)
	return [edge - positions[1], edge - positions[0]]

func _offer_auto_sleep() -> void:
	if _input_blocked or _locked or bout.active != local_side or not bout.must_sleep():
		return
	var turn := bout.turn
	await get_tree().create_timer(.60, false).timeout
	# The action may have changed or the player may have left the fight during the delay.
	if is_inside_tree() and turn == bout.turn and bout.must_sleep():
		play_action("sleep")

func play_action(action: String) -> void:
	if _input_blocked or _locked or bout.active != local_side or not bout.reason(action).is_empty():
		return
	# Keep controls locked through both animations so rapid input cannot spend another turn.
	_locked = true
	if _campaign == null:
		hud.action_layer.hide()
		versus_action.emit(action)
		return
	await _play_turn(action)
	if is_inside_tree() and bout.winner == -2:
		await _play_opponent_turn()

func _play_opponent_turn() -> void:
	await _play_turn(bout.choose(bout.fighters[1].style))
	if not is_inside_tree() or bout.winner != -2:
		return
	_locked = false
	refresh()
	_offer_auto_sleep()

func _play_turn(action: String) -> void:
	var event := bout.act(action)
	# Save the resolved turn before waiting for animation so closing mid-strike can still resume it.
	var outcome := _campaign.record_turn(event.action, bout.winner)
	if outcome.get("practice_defeat", false):
		stage.lethal_bout = false
	await _present_turn(event)
	if is_inside_tree() and bout.winner != -2:
		finished.emit(outcome)

func receive_versus_turn(result: Dictionary) -> void:
	_versus_queue.append(result)
	if not _versus_animating:
		_play_versus_queue()

func begin_versus(first: int) -> void:
	if not _versus_waiting:
		return
	_versus_waiting = false
	bout.active = first
	_locked = bout.active != local_side
	refresh()
	_offer_auto_sleep()

func reject_versus_turn() -> void:
	if not _versus_waiting and not _versus_animating:
		_locked = bout.active != local_side
		refresh()

func _play_versus_queue() -> void:
	_versus_animating = true
	_locked = true
	while not _versus_queue.is_empty():
		var result: Dictionary = _versus_queue.pop_front()
		if int(result.turn) != bout.turn + 1 or not bout.reason(result.action).is_empty():
			versus_error.emit()
			return
		bout.random.seed = int(result.seed)
		var event := bout.act(result.action)
		if VersusMatch.turn_checksum(bout) != result.check:
			versus_error.emit()
			return
		await _present_turn(event)
		if not is_inside_tree():
			return
		if bout.winner != -2:
			finished.emit({})
			return
	_versus_animating = false
	_locked = bout.active != local_side
	refresh()
	_offer_auto_sleep()

func _present_turn(event: Dictionary) -> void:
	hud.action_layer.hide()
	var fighter: Dictionary = bout.fighters[event.side]
	var weapon_art := int(fighter.weapon.get("art", 0))
	var spell_id := ""
	var presentation := event.duplicate()
	if Duel.is_spell_action(event.action):
		spell_id = Duel.spell_for_action(fighter, event.action).get("id", "")
		# Slot actions share the cast animation and keep their identity in the saved history.
		presentation.action = "cast"
		presentation.spell_id = spell_id
	if local_side == 1:
		presentation.side = _screen_side(event.side)
		presentation.positions = _screen_positions(event.positions)
		for field in ["health", "armor", "energy", "wards", "enchantments"]:
			if event.has(field):
				presentation[field] = [event[field][1], event[field][0]]
		if event.has("yielded"):
			presentation.yielded = _screen_side(event.yielded)
	if event.action in Duel.WEAPON_ACTIONS:
		stage.swing_released.connect(_sound.swing.bind(event.action, weapon_art), CONNECT_ONE_SHOT)
	stage.animate(presentation)
	_sound.begin_turn(presentation, spell_id, str(fighter.get("draught", "")))
	await stage.impact_reached
	if not is_inside_tree():
		return
	# Play the impact sound and reveal the resolved damage together on contact.
	_sound.impact(presentation, weapon_art, spell_id)
	refresh()
	await stage.turn_animation_finished
