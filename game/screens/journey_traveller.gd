extends "res://game/combat/stage.gd"
## The travel, introduction and victory shots use the same fighters as the arena.

const PERIOD := 1.2
var velocity_x := 0.0
var travel_clock := 0.0
var victory := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func cast_section(passage: Dictionary, venue: int) -> void:
	show_rival = passage.get("champion", false)
	victory = passage.get("victory", false)
	visible = show_rival or victory or passage.get("travel", false)
	if show_rival:
		var league: Dictionary = data.arenas[venue]
		var rival: Dictionary = data.generate_opponent(league.cap, venue, 0, league.tournament.size() - 1)
		set_rival(rival, league.cap, Content.champion(venue, rival.name))
	queue_redraw()

func _draw_lineup() -> void:
	# Frame the fighters on the sand above the story, leaving room for a salute.
	var floor_y := size.y - 14
	var height := minf(floor_y * .75, size.x * .34)
	var hero := Vector2(size.x * (.31 if show_rival else .50), floor_y)
	var pose := _idle_pose(left_loadout, {}, travel_clock)
	if victory:
		celebration_time = clampf(minf(travel_clock - 1, 6 - travel_clock), 0, 1)
		_victory_pose(pose, _rest_hand(left_loadout), _weapon_rotation(left_loadout))
	else:
		pose.head += .14 * _nod(4.8)
	_draw_fighter_shadow(hero, height)
	_avatar(hero, height, left_loadout, false, skin, hair, pose)
	if show_rival:
		var champion := Vector2(size.x * .69, floor_y)
		var guard := _idle_pose(right_loadout, rival_look, travel_clock + 1.1)
		guard.head += .18 * _nod(3.2)
		guard.off_arm.x += .16 * _nod(9.0)
		_draw_fighter_shadow(champion, height)
		_avatar(champion, height, right_loadout, true, rival_skin, rival_hair, guard, rival_look)

func _nod(start: float) -> float:
	var age := travel_clock - start
	return smoothstep(0, .45, age) * (1 - smoothstep(.65, 1.15, age))

func _draw() -> void:
	if size.y <= 0:
		return
	if show_rival or victory:
		_draw_lineup()
		return
	var height := size.y * .88
	var feet := Vector2(size.x * .5, size.y * .96)
	var pose := _rest_pose(left_loadout, {})
	var phase := fposmod(travel_clock / PERIOD, 1.0)
	# The planted foot moves backwards by exactly one road stride per cycle.
	# The rig mirrors the whole walk, so the local stride always runs forward.
	var stride_length := absf(velocity_x) * PERIOD * 1536.0 / height
	var contacts := PackedVector3Array()
	for side in 2:
		var cycle := fposmod(phase + side * .5, 1.0)
		var stride := (TownAmbience.PASSING - cycle + TownAmbience.swing_progress(cycle)) * stride_length
		contacts.append(Vector3(stride, 0, 1))
	var sink := _street_step(pose, phase, contacts, 1.0, left_loadout)
	_draw_fighter_shadow(feet, height, .65)
	_avatar(feet + Vector2(0, sink * height), height, left_loadout, velocity_x < 0, skin, hair, pose, {},
		0, false, Rig.SkinPart.WHOLE, Color("#c9c6be"))
