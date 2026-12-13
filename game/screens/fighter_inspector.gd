extends HBoxContainer
## The inspector uses synthetic presentation events and never opens a campaign.

const Stage = preload("res://game/combat/stage.gd")
const Data = preload("res://game/catalog/data.gd")
const Content = preload("res://game/catalog/content_catalog.gd")
const Duel = preload("res://game/combat/duel.gd")
const MOTIONS := ["Idle", "Town walk", "Opening", "Long reach", "Close range", "Advance", "Retreat",
	"Jump", "Jump back", "Quick", "Attack", "Power", "Lunge", "Guard", "Taunt", "Sleep", "Potion",
	"Block", "Dodge", "Hit", "Yield", "Defeat", "Victory"]

class Preview extends Stage:
	var solo := true
	var walk := false
	var subject := 0

	func _draw() -> void:
		if not solo:
			super._draw()
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color("#384551"))
		var gear := left_loadout if subject == 0 else right_loadout
		var height := minf(size.x * .82, size.y * .80)
		var feet := size * .5 + Vector2(-.08 if subject == 0 else .08, .48) * height
		_draw_fighter_shadow(feet, height)
		if not walk:
			# Use the opening stance. At melee distance the arena tucks the elbow in.
			var gap: float = height * SPACE_PER_FIGHTER_HEIGHT * (positions[1] - positions[0])
			_draw_fighter(feet, height, gear, subject, gap, 0, 0, 0, 0)
			return
		var look := {} if subject == 0 else rival_look
		var pose := _rest_pose(gear, look)
		var phase := elapsed / action_time
		# A level, constant-speed stretch of street for scrubbing one stride.
		var contacts := PackedVector3Array()
		for side in 2:
			var cycle := fposmod(phase + side * .5, 1.0)
			var swing := TownAmbience.swing_progress(cycle)
			var travel := (TownAmbience.PASSING - cycle + swing) * 870
			contacts.append(Vector3(travel, 0, 1))
		feet.y += height * _street_step(pose, phase, contacts, 1, gear)
		_avatar(feet, height, gear, subject == 1, skin if subject == 0 else rival_skin,
			hair if subject == 0 else rival_hair, pose, look)

var data: Data
var stage := Preview.new()
var controls := VBoxContainer.new()
var area := Control.new()
var model := OptionButton.new()
var motion := OptionButton.new()
var timeline := HSlider.new()
var play: Button
var equipment := {}
var visible_parts := {}
var zoom := 1.0
var playing := true
var subject := 0

func _init(profile: Data) -> void:
	data = profile

func _ready() -> void:
	var margin := MarginContainer.new()
	add_child(margin)
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 14)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 334
	scroll.follow_focus = true
	margin.add_child(scroll)
	scroll.add_child(controls)
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_theme_constant_override("separation", 9)
	add_child(area)
	area.clip_contents = true
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.data = data
	stage.kind = "battle"
	stage.full_arena = true
	stage.arena_width = data.rules.arena_size
	area.add_child(stage)
	stage.set_process(false)
	area.resized.connect(_reset_view)
	area.gui_input.connect(_pan)
	_label("Fighter")
	controls.add_child(model)
	model.add_item("Player")
	model.add_item("Rival")
	for arena in data.arenas:
		model.add_item(arena.tournament.back().name)
	model.item_selected.connect(_select_model)
	for slot in ["weapon"] + Data.SLOTS:
		var row := HBoxContainer.new()
		controls.add_child(row)
		var toggle := CheckBox.new()
		toggle.text = "Boots" if slot == "shoes" else slot.capitalize()
		toggle.custom_minimum_size.x = 108
		row.add_child(toggle)
		visible_parts[slot] = toggle
		toggle.toggled.connect(_change_gear.unbind(1))
		var list := OptionButton.new()
		list.fit_to_longest_item = false
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(list)
		equipment[slot] = list
		list.item_selected.connect(_change_gear.unbind(1))
	_label("Animation")
	controls.add_child(motion)
	for title in MOTIONS:
		motion.add_item(title)
	for item in data.items.values():
		if data.is_prepared_spell(item):
			motion.add_item(item.name)
			motion.set_item_metadata(motion.item_count - 1, item.id)
	motion.item_selected.connect(func(_index: int) -> void: _restart())
	controls.add_child(timeline)
	timeline.step = .001
	timeline.value_changed.connect(func(time: float) -> void:
		_set_playing(false)
		_seek(time))
	var buttons := HBoxContainer.new()
	controls.add_child(buttons)
	for frames in [-1, 0, 1]:
		var button := Button.new()
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(button)
		if frames == 0:
			play = button
			play.pressed.connect(func() -> void: _set_playing(not playing))
		else:
			button.text = "Previous" if frames < 0 else "Next"
			button.pressed.connect(func() -> void:
				_set_playing(false)
				_seek(clampf(stage.elapsed + frames / 60.0, 0, timeline.max_value)))
	var reset := Button.new()
	reset.text = "Reset view"
	reset.pressed.connect(_reset_view)
	controls.add_child(reset)
	_label("Scroll to zoom. Drag to pan.")
	_select_model(0)
	_set_playing(true)
	_reset_view()

func _label(caption: String) -> void:
	var label := Label.new()
	label.add_theme_color_override("font_color", Color("#f4c68c"))
	label.text = caption
	controls.add_child(label)

func _select_model(index: int) -> void:
	subject = mini(1, index)
	stage.subject = subject
	stage.arena = maxi(0, index - 2)
	stage._sync_backdrop()
	stage.rival_skin = 0
	stage.rival_hair = 0
	var champion := {}
	var gear := {"weapon": "sword", "armor": {}}
	stage.rival_look = {}
	if index == 1:
		stage.rival_look = Data.rival_look(47, data.max_level())
	elif index > 1:
		var arena: Dictionary = data.arenas[stage.arena]
		champion = Content.champion(stage.arena, arena.tournament.back().name)
		var fighter := data.generate_opponent(arena.cap, stage.arena, 17, arena.tournament.size() - 1)
		gear = fighter.loadout.duplicate(true)
		stage.set_rival(fighter, arena.cap, champion)
	for slot in equipment:
		var list: OptionButton = equipment[slot]
		var id: String = gear.weapon if slot == "weapon" else gear.armor.get(slot, "court_" + slot)
		list.clear()
		if index == 1 and slot != "weapon":
			id = stage.rival_look.armor[slot]
			for family in Content.rival_armor_levels():
				list.add_item(family.capitalize())
				list.set_item_metadata(list.item_count - 1, family)
		else:
			for item in data.items.values():
				if item.kind == "weapon" and slot == "weapon" or item.kind == "armor" and item.slot == slot:
					list.add_item(item.name)
					list.set_item_metadata(list.item_count - 1, item.id)
		for i in list.item_count:
			if list.get_item_metadata(i) == id:
				list.select(i)
				break
		visible_parts[slot].set_pressed_no_signal(true)
		list.disabled = index > 1
		if list.disabled:
			var family: String = stage.rival_look.armor.get(slot, "")
			list.text = champion.get("weapon_name", "") if slot == "weapon" else family.capitalize()
		else:
			list.text = list.get_item_text(list.selected)
	_restart()

func _change_gear() -> void:
	# Keep the same frame for comparisons, but rebuild attacks from their start.
	_restart(stage.elapsed if stage.solo else 0.0)

func _restart(time: float = 0.0) -> void:
	var kit := {"armor": {}}
	for slot in equipment:
		if not visible_parts[slot].button_pressed:
			continue
		var list: OptionButton = equipment[slot]
		if slot == "weapon":
			kit.weapon = list.get_selected_metadata()
		elif model.selected == 1:
			stage.rival_look.armor[slot] = list.get_selected_metadata()
			kit.armor[slot] = "court_" + slot
		else:
			kit.armor[slot] = list.get_selected_metadata()
	var other := {"weapon": "sword", "armor": {"shield": "mail_shield"}}
	stage.left_loadout = kit if subject == 0 else other
	stage.right_loadout = kit if subject == 1 else other
	var action := motion.get_item_text(motion.selected).to_snake_case()
	var reacting := action in ["block", "dodge", "hit", "defeat", "yield"]
	var side := 1 - subject if reacting else subject
	var spell: Dictionary = data.items.get(motion.get_selected_metadata(), {}) if motion.selected >= MOTIONS.size() else {}
	var solo := action in ["idle", "town_walk"]
	if solo != stage.solo:
		_reset_view()
	stage.solo = solo
	stage.walk = action == "town_walk"
	stage.event = {}
	stage.result_winner = -2
	stage.finisher = ""
	stage.crimson_wards = [false, false]
	var attacker := stage.left_loadout if side == 0 else stage.right_loadout
	var reach := int(data.items.get(attacker.get("weapon", ""), {}).get("reach", 1))
	var gap := reach if spell.is_empty() else 3
	var stance := action in ["opening", "long_reach", "close_range"]
	if solo or action == "opening":
		gap = int(data.rules.starting_distance)
	elif action == "long_reach":
		gap = 2
	elif action == "close_range":
		gap = 1
	var left := floori((stage.arena_width - gap) * .5)
	stage.positions = [left, left + gap]
	stage.action_time = 1.15 if stage.walk else 4.8
	if action == "victory":
		stage.celebrate(subject)
	elif not solo and not stance:
		var change := {"side": side, "action": "attack" if reacting else action, "positions": stage.positions.duplicate(),
			"critical": false, "blocked": action == "block", "miss": action == "dodge",
			"health": [80, 80], "armor": [30, 30], "damage": 0, "armor_hit": 0}
		if not spell.is_empty():
			change.action = "cast"
			change.spell_art = spell.art
			change.spell_id = spell.id
			change.guard_on_cast = spell.get("guard_on_cast", false)
			if spell.get("effect", "damage") != "damage":
				change.utility = spell.effect
			if change.get("utility") == "push":
				change.positions[1 - side] += 5 if side == 0 else -5
			if change.get("utility") == "pull":
				change.positions[1 - side] += -2 if side == 0 else 2
			if Data.spell_deals_damage(spell):
				change.damage = 5
		elif change.action in Duel.WEAPON_ACTIONS:
			change.damage = 0 if change.miss else 5
			if action == "yield":
				change.yielded = subject
			if action == "defeat":
				change.health[subject] = 0
			if action == "lunge":
				stage.positions[side] += Duel.lunge_range(data.rules, 0) * (-1 if side == 0 else 1)
		elif change.action in Duel.MOVEMENT:
			var forward := action in ["advance", "jump"]
			var distance := int(data.distances.jump if action.begins_with("jump") else data.distances[action])
			if not forward:
				stage.positions[1] += distance
				change.positions[1] += distance
			stage.positions[side] -= distance if forward == (side == 0) else -distance
		stage.animate(change)
	for splash in stage.damage_splashes:
		splash.amount = 0
	stage.show_damage(stage.impact_time)
	timeline.max_value = stage.action_time
	for splash in stage.damage_splashes:
		if splash.amount > 0:
			timeline.max_value = maxf(stage.action_time, stage.impact_time + splash.duration())
	_seek(time)

func _set_playing(active: bool) -> void:
	playing = active
	play.text = "Pause" if playing else "Play"

func _process(delta: float) -> void:
	if playing:
		_seek(fposmod(stage.elapsed + delta, timeline.max_value))

func _seek(time: float) -> void:
	if time < stage.elapsed or not playing:
		stage.swing_trace.clear()
		stage.impact_anchor_set = false
	stage.elapsed = time
	stage.idle_time = time
	stage.celebration_time = time
	timeline.set_value_no_signal(time)
	stage.queue_redraw()

func _reset_view() -> void:
	zoom = 1
	stage.size = area.size
	stage.position = Vector2.ZERO
	stage.scale = Vector2.ONE

func _pan(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		stage.position += event.relative
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var previous := zoom
		zoom = clampf(zoom * (1.18 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.18), 1, 8)
		stage.position = event.position - (event.position - stage.position) * zoom / previous
		stage.scale = Vector2.ONE * zoom
