extends RefCounted
## Ambient motion registered to the pixels of the original town painting.

signal sound_requested(cue: String)

const BackdropEffects = preload("res://game/screens/backdrop_effects.gd")
const ArenaGate = preload("res://game/screens/town/arena_gate.gd")
const Data = preload("res://game/catalog/data.gd")
const Appearance = preload("res://game/catalog/appearance.gd")
const BuildingEffects = preload("res://game/screens/town/town_building_effects.gd")
const DESIGN_SIZE := Vector2(1536, 1024)
const BANNERS := [
	[Rect2(807, 227, 17, 52), -10], [Rect2(981, 207, 18, 63), -13],
	[Rect2(1207, 269, 46, 181), -47], [Rect2(1471, 209, 57, 222), -55],
]
const AWNINGS := [
	[Vector3(145, 359, 397), Vector3(191, 377, 438), Vector3(256, 398, 458), Vector3(321, 427, 474), Vector3(411, 467, 475)],
	[Vector3(462, 399, 460), Vector3(501, 407, 449), Vector3(577, 421, 482), Vector3(643, 429, 462), Vector3(668, 433, 485)],
	[Vector3(965, 435, 440), Vector3(1027, 451, 486), Vector3(1100, 466, 499), Vector3(1165, 495, 508)],
]
const FLAMES := [Rect2(117, 551, 134, 92), Rect2(1209, 488, 30, 39), Rect2(1491, 470, 31, 40)]
const GUARD_HELMET_BOUNDS := Rect2(1262, 539, 21, 25)
const GUARD_NECK := Vector2(1270, 561)
const GUARD_HELMET := [
	Vector2(1263, 557), Vector2(1263.5, 550), Vector2(1265, 545), Vector2(1268, 542.5),
	Vector2(1270, 541), Vector2(1275, 541), Vector2(1277, 542), Vector2(1276.5, 544.5),
	Vector2(1274, 547), Vector2(1274, 549), Vector2(1276, 551), Vector2(1277, 554),
	Vector2(1277, 560.5), Vector2(1274, 562), Vector2(1269, 561.5), Vector2(1266, 560),
	Vector2(1266, 555.5), Vector2(1265, 555.5), Vector2(1265, 557.5),
]
const BRIDGE_PERCHES := [Vector2(855, 221.5), Vector2(925, 214.7), Vector2(1019, 204.1)]
const HORIZON := 540.0
# Fraction of the stride in contact with the street. Both feet support the
# body briefly at each landing.
const SUPPORT := .58
# At heel strike the ankle lands ahead of the hips. It passes underneath
# before mid-stance, leaving room for the heel to rise behind the body.
const PASSING := .265
const WALK_BACK_Y := 690.0
const WALK_FRONT_Y := 836.0
# Feet enter at the alley, shop thresholds or arena gate. A bend in
# each route takes them out onto the square rather than through the stalls.
const WALK_ROUTES := [
	[Vector2(741, 683), Vector2(1390, 674), 46.0],
	[Vector2(1390, 674), Vector2(612, 701), 74.0],
	[Vector2(743, 683), Vector2(1061, 686), 23.0],
	[Vector2(615, 701), Vector2(1061, 686), 36.0],
]
const CLOTHING := [Color("#c2b1a1"), Color("#b5b0ca"), Color("#bac7bb"), Color("#d7c09d")]
const BIRD_ARRIVAL := 2.1
const BIRD_DEPARTURE := 1.7

const CAT = preload("res://game/screens/town/cat.webp")
const SMITH_BEATS := [1.2, 2.12, 3.04, 6.77, 7.69]
const SMITH_PERIOD := 11.8
var daylight := 0
var _last_time := 0.0
var _next_scene := 24.0
var _meeting := 0.0
var _rng := RandomNumberGenerator.new()
var _effects := BackdropEffects.new()
var _gate: ArenaGate
var _buildings: BuildingEffects
var _walks: Array[Dictionary] = []
var _player_armor: Dictionary = {}
var _weapons: Array[String] = []
var _max_level: int
var _bird_start := 0.0
var _bird_hold := 0.0
var _bird_perch := Vector2.ZERO
var _bird_facing := 1.0

func _init(data: RefCounted, seed_value: int = 0, venue: int = 0) -> void:
	_gate = ArenaGate.new(venue)
	_max_level = data.max_level()
	for item in data.items.values():
		if item.kind == "weapon":
			_weapons.append(item.id)
		elif item.kind == "armor" and not str(item.id).begins_with("rival_"):
			if not _player_armor.has(item.slot):
				_player_armor[item.slot] = []
			_player_armor[item.slot].append(item.id)
	if seed_value == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value
	_schedule_bird(_rng.randf_range(4.5, 8.5))
	# Show a fully equipped fighter on the first walk. Later outfits vary what they carry.
	_walks.append(_schedule_walk(_rng.randf_range(1.5, 3.0), -1, true))
	_walks.append(_schedule_walk(_rng.randf_range(8.5, 14.0), _walks[0].route))
	_buildings = BuildingEffects.new(data, _player_armor, _rng, _effects.glow)
	_buildings.sound_requested.connect(sound_requested.emit)

static func crossed_beat(before: float, now: float) -> bool:
	for beat in SMITH_BEATS:
		if floorf((before - beat) / SMITH_PERIOD) < floorf((now - beat) / SMITH_PERIOD):
			return true
	return false

func advance(now: float) -> void:
	if daylight != 3 and crossed_beat(_last_time, now):
		sound_requested.emit("smith")
	_last_time = now
	_buildings.advance(now)
	if now > _bird_start + BIRD_ARRIVAL + _bird_hold + BIRD_DEPARTURE:
		_schedule_bird(now + _rng.randf_range(6.0, 14.0))
	_advance_passersby(now)

func _advance_passersby(now: float) -> void:
	# Two overlapping street scenes. Each tries to avoid the other's route.
	for index in 2:
		var walk := _walks[index]
		if now >= walk.start + walk.duration:
			var other_route: int = _walks[1 - index].route
			var wait := _rng.randf_range(3.5, 9.5) + (14.0 if daylight == 3 else 0.0)
			_walks[index] = _schedule_walk(now + wait, other_route)

func _schedule_bird(start: float) -> void:
	_bird_start = start
	_bird_hold = _rng.randf_range(2.0, 4.8)
	_bird_perch = BRIDGE_PERCHES[_rng.randi_range(0, BRIDGE_PERCHES.size() - 1)]
	var offset := _rng.randf_range(-9.0, 9.0)
	_bird_perch += Vector2(offset, -.10 * offset)
	_bird_facing = 1.0 if _rng.randf() > .5 else -1.0

func _schedule_walk(start: float, occupied_route: int, fully_armed: bool = false) -> Dictionary:
	var route := _rng.randi_range(0, WALK_ROUTES.size() - 2) if occupied_route >= 0 else _rng.randi_range(0, WALK_ROUTES.size() - 1)
	if occupied_route >= 0 and route >= occupied_route:
		route += 1
	var ends: Array = WALK_ROUTES[route]
	var reverse := _rng.randf() > .5
	var from: Vector2 = ends[1] if reverse else ends[0]
	var to: Vector2 = ends[0] if reverse else ends[1]
	var scene := "walk"
	if start >= _next_scene:
		scene = ["stumble", "chase", "carry"][_rng.randi_range(0, 2)]
		_next_scene = start + _rng.randf_range(39, 70)
		route = 0
		from = WALK_ROUTES[0][1]
		to = WALK_ROUTES[0][0]
	# Approximate the curve by the two stretches either side of the square.
	var middle: Vector2 = (from + to) * .5 + Vector2.DOWN * WALK_ROUTES[route][2]
	var distance := from.distance_to(middle) + middle.distance_to(to)
	var duration := distance / (151.0 if scene == "chase" else _rng.randf_range(82.0, 94.0))
	var stature := _rng.randf_range(.92, 1.07)
	var outfit := _walker_outfit(fully_armed)
	if scene in ["carry", "chase"]:
		outfit = {"loadout": {}, "look": {"build": 98}}
	# A short pause near a storefront. Ease into and out of the stop.
	var pause := _rng.randf_range(1.0, 2.3) if scene == "walk" and not fully_armed and _rng.randf() < .6 else 0.0
	var stop := duration * (.87 if to.x > 1200 else .83)
	if scene == "walk" and not fully_armed and route == 3 and start >= _meeting:
		# Two neighbours walk out from opposite shops and chat before passing.
		scene = "chat"
		stop = duration * .405 - .24
		pause = 2.9
		_meeting = start + 42
		outfit = {"loadout": {}, "look": {"build": 100}}
	return {
		"scene": scene, "route": route, "start": start, "duration": duration + pause,
		"pause": pause, "stop": stop, "period": (.68 if scene == "chase" else 1.13) * stature,
		"from": from, "to": to, "stature": stature,
		"skin": _rng.randi_range(0, Appearance.SKIN.size() - 1), "hair": _rng.randi_range(0, Appearance.HAIR.size() - 1),
		"loadout": outfit.loadout, "look": outfit.look,
		"tint": CLOTHING[_rng.randi_range(0, CLOTHING.size() - 1)],
	}

func _walker_outfit(fully_armed: bool = false) -> Dictionary:
	var look := Data.rival_look(_rng.randi(), _max_level)
	if not fully_armed and _rng.randf() < .32:
		return {"loadout": {}, "look": {"build": look.build}}
	var armor := {}
	var slots := ["chest", "pants", "helmet", "shoes"]
	if fully_armed or _rng.randf() < .55:
		slots.append("shield")
	var player_slot: String = slots[_rng.randi_range(0, slots.size() - 1)]
	for slot in slots:
		var pool: Array = _player_armor.get(slot, [])
		if pool.is_empty():
			continue
		if slot != player_slot and slot in ["helmet", "shoes"] and _rng.randf() < .25:
			continue
		# An equipped ID occupies the slot. Leaving its rival override in place draws the rival sprite.
		armor[slot] = pool[_rng.randi_range(0, pool.size() - 1)]
		if slot == player_slot:
			look.armor.erase(slot)
	var loadout := {"armor": armor}
	if not _weapons.is_empty() and (fully_armed or _rng.randf() < .70):
		loadout.weapon = _weapons[_rng.randi_range(0, _weapons.size() - 1)]
	return {"loadout": loadout, "look": look}

# Integral of a linear speed ramp into and out of a stop.
static func _ramp_distance(time: float) -> float:
	var ramp := clampf(time, 0, .48)
	return ramp * ramp / .96 + maxf(0, time - .48)

static func _street_position(walk: Dictionary, age: float, lane_depth: float, companion: bool) -> Vector2:
	var since: float = age - walk.stop
	var travel := age - _ramp_distance(since) + _ramp_distance(since - walk.pause)
	if walk.get("returns_home", false):
		travel = minf(travel, walk.duration - walk.pause - travel)
	var t := clampf(travel / (walk.duration - walk.pause), 0, 1)
	# Cover more of the painting per second near the camera, where the same step looks longer.
	var progress := t + .34 * lane_depth * t * (1 - t) * (2 * t - 1)
	var feet: Vector2 = walk.from.lerp(walk.to, progress)
	feet.y += WALK_ROUTES[walk.route][2] * sin(progress * PI) * lane_depth
	if walk.scene == "stumble":
		feet.y += 5 * sin(3.4 * age)
	if companion:
		if walk.scene == "chat":
			feet.x = walk.from.x + walk.to.x - feet.x
			feet.y -= 21
		else:
			feet += Vector2(84 if walk.scene == "carry" else 76 + 23 * sin(age * 1.4), 5)
	return feet

static func _pace(walk: Dictionary, age: float) -> float:
	var since: float = age - walk.stop
	return 1.0 - clampf(since / .48, 0, 1) + clampf((since - walk.pause) / .48, 0, 1)

static func _faces_left(walk: Dictionary, age: float) -> bool:
	var returning: bool = walk.get("returns_home", false) and age >= walk.stop + walk.pause
	return (walk.to.x < walk.from.x) != returning

static func _footprint(walk: Dictionary, age: float, lane_depth: float, companion: bool, side: int) -> Vector2:
	var point := _street_position(walk, age, lane_depth, companion)
	# Set the feet apart when stopping. Choose the stance at the instant of
	# the footprint so an already planted shoe never slides out sideways.
	var facing_left: bool = _faces_left(walk, age) != (companion and walk.scene == "chat")
	var spread := (point.y - HORIZON) * .055 * (1.0 - _pace(walk, age))
	point.x += spread if facing_left == (side == 0) else -spread
	return point

static func swing_progress(cycle: float) -> float:
	# Let the knee pull the foot through early, leaving the last part of
	# the swing to extend the shin and ease the heel onto the street.
	var t := smoothstep(SUPPORT, 1, cycle)
	return t + .30 * t * (1 - t)

static func _place_feet(actor: Dictionary, walk: Dictionary, lane_depth: float, companion: bool) -> void:
	var age: float = actor.age
	var period: float = walk.period * lerpf(.82, 1.0, lane_depth)
	if companion and walk.scene == "chat":
		period *= .92
	var phase := age / period + (.32 if companion and walk.scene != "carry" else 0.0)
	actor.feet = _street_position(walk, age, lane_depth, companion)
	actor.phase = fposmod(phase, 1.0)
	var contacts := PackedVector3Array()
	for side in 2:
		var cycle := fposmod(phase + .5 * side, 1.0)
		var middle := age + (PASSING - cycle) * period
		var contact := _footprint(walk, middle, lane_depth, companion, side)
		# Drive the heel roll from the incoming stride, then the outgoing
		# one. During flat support the changeover has no effect on the shoe.
		var adjacent := middle + (-period if cycle < .25 else period)
		var other := _footprint(walk, adjacent, lane_depth, companion, side)
		var stride := smoothstep(0, .34, contact.distance_to(other) / (actor.feet.y - HORIZON))
		if cycle > SUPPORT:
			contact = contact.lerp(other, swing_progress(cycle))
		contacts.append(Vector3(contact.x - actor.feet.x, contact.y - actor.feet.y, stride))
	actor.contacts = contacts

func pedestrians(now: float, nearest_y: float = WALK_FRONT_Y) -> Array[Dictionary]:
	var visible: Array[Dictionary] = []
	# Fit the routes behind the player even when an ultrawide viewport crops the street.
	var lane_depth := clampf(inverse_lerp(WALK_BACK_Y, WALK_FRONT_Y, nearest_y), 0.0, 1.0)
	for walk in _walks:
		var age: float = now - walk.start
		if age <= 0.0 or age >= walk.duration:
			continue
		var fade := smoothstep(0.0, .36, age) * (1.0 - smoothstep(walk.duration - .36, walk.duration, age))
		var actor := {
			"scene": walk.scene, "stature": walk.stature, "age": age, "pace": _pace(walk, age),
			"facing_left": _faces_left(walk, age),
			"skin": walk.skin, "hair": walk.hair, "tint": Color(walk.tint, fade), "loadout": walk.loadout, "look": walk.look,
		}
		_place_feet(actor, walk, lane_depth, false)
		visible.append(actor)
		if walk.scene in ["chase", "carry", "chat"]:
			var extra := actor.duplicate()
			_place_feet(extra, walk, lane_depth, true)
			if walk.scene == "chat":
				extra.facing_left = not extra.facing_left
			else:
				extra.scene = "porter" if walk.scene == "carry" else "helper"
				if walk.scene == "chase":
					extra.loadout = {"armor": {"chest":"leather_chest", "helmet":"mail_helmet"}}
			extra.skin = (walk.skin + 2) % Appearance.SKIN.size()
			extra.hair = (walk.hair + 2) % Appearance.HAIR.size()
			extra.tint = Color(CLOTHING[3], fade)
			visible.append(extra)
	visible.sort_custom(func(left: Dictionary, right: Dictionary) -> bool: return left.feet.y < right.feet.y)
	return visible

func draw_details(canvas: CanvasItem, painting: Texture2D, art: Rect2, view: Rect2, now: float, level: int) -> void:
	_gate.draw(canvas, art, now, level, _effects)
	if level > 0:
		_draw_activity(canvas, painting, art, view, now, level)

func _draw_activity(canvas: CanvasItem, painting: Texture2D, art: Rect2, view: Rect2, now: float, level: int) -> void:
	var scale := art.size.x / DESIGN_SIZE.x
	var visible := Rect2((view.position - art.position) / scale, view.size / scale)
	canvas.draw_set_transform(art.position, 0.0, Vector2.ONE * scale)
	var strength := 1.0 if level == 2 else .32
	for awning in AWNINGS:
		_effects.draw_drape(canvas, painting, DESIGN_SIZE, PackedVector3Array(awning), now, strength)
	for index in BANNERS.size():
		var box: Rect2 = BANNERS[index][0]
		if visible.intersects(box):
			_effects.draw_banner(canvas, painting, DESIGN_SIZE, box, now, BANNERS[index][1], strength)
	if level == 2 and visible.intersects(GUARD_HELMET_BOUNDS):
		_draw_guard(canvas, painting, now)
	for index in FLAMES.size():
		var box: Rect2 = FLAMES[index]
		if visible.grow(35).intersects(box):
			_effects.draw_fire(canvas, box, now + index * 3.23, index == 0, strength)
	if level == 2:
		_buildings.draw(canvas, painting, DESIGN_SIZE, visible, now)
		if daylight != 3:
			_draw_bird(canvas, now)
		_effects.draw_drape(canvas, painting, DESIGN_SIZE, PackedVector3Array([
			Vector3(0, 107, 384), Vector3(26, 89, 359), Vector3(65, 110, 284)]), now, 1.25)
		var scale_y := 44.0 + .72 * sin(now * 2.12)
		_effects.light(canvas, Vector2(463, 751), Vector2(85, 18), Color("#170c0e", .85))
		canvas.draw_texture_rect(CAT, Rect2(429, 754 - scale_y, 68, scale_y), false, Color("#d2aaa2"))
		if daylight == 3:
			_effects.motes(canvas, Rect2(350, 474, 920, 273), now, Color("#ffdb75", .89), 32, Vector2(.15, -.43), 1.6)
		else:
			_effects.light(canvas, Vector2(fposmod(now * 50, 2900) - 630, 743), Vector2(1340, 501), Color("#241b43", .24))
			_effects.motes(canvas, Rect2(50, 354, 1286, 417), now, Color("#ffe5a1", .59), 39, Vector2(.33, -.16), 1.3)
	canvas.draw_set_transform(Vector2.ZERO)

func _draw_guard(canvas: CanvasItem, painting: Texture2D, now: float) -> void:
	var phase := fposmod(now, 8.0)
	var nod := smoothstep(.9, 1.45, phase) * (1.0 - smoothstep(1.85, 2.5, phase))
	if is_zero_approx(nod):
		return
	var angle := deg_to_rad(11.0) * nod
	var helmet := PackedVector2Array()
	var helmet_uv := PackedVector2Array()
	var stone_uv := PackedVector2Array()
	var stone_colors := PackedColorArray()
	# Fill the original silhouette from the clean stone above it, keeping the vertical mortar line aligned.
	for point: Vector2 in GUARD_HELMET:
		stone_uv.append(Vector2(point.x, remap(point.y, 541.0, 562.0, 532.0, 539.0)) / DESIGN_SIZE)
		# Blend into the original neck and collar where the helmet meets the figure.
		stone_colors.append(Color(Color.WHITE, 1.0 - smoothstep(554.0, 560.0, point.y)))
		helmet_uv.append(point / DESIGN_SIZE)
		helmet.append(GUARD_NECK + (point - GUARD_NECK).rotated(angle))
	canvas.draw_polygon(PackedVector2Array(GUARD_HELMET), stone_colors, stone_uv, painting)
	canvas.draw_polygon(helmet, PackedColorArray([Color.WHITE]), helmet_uv, painting)

func _draw_bird(canvas: CanvasItem, now: float) -> void:
	var age := now - _bird_start
	if age < 0.0:
		return
	var perched := age >= BIRD_ARRIVAL and age <= BIRD_ARRIVAL + _bird_hold
	var at := _bird_perch
	if age < BIRD_ARRIVAL:
		var t := smoothstep(0.0, BIRD_ARRIVAL, age)
		var edge := _bird_perch + Vector2(-_bird_facing * 210.0, -69.0)
		at = edge.bezier_interpolate(edge + Vector2(_bird_facing * 88.0, -30.0),
			_bird_perch + Vector2(-_bird_facing * 47.0, -29.0), _bird_perch, t)
	elif not perched:
		var t := clampf((age - BIRD_ARRIVAL - _bird_hold) / BIRD_DEPARTURE, 0.0, 1.0)
		var edge := _bird_perch + Vector2(_bird_facing * 168.0, -92.0)
		at = _bird_perch.bezier_interpolate(_bird_perch + Vector2(_bird_facing * 18.0, -39.0),
			edge - Vector2(_bird_facing * 57.0, -8.0), edge, t)
	var opacity := smoothstep(0.0, .30, age) * (1.0 - smoothstep(
		BIRD_ARRIVAL + _bird_hold + BIRD_DEPARTURE - .30, BIRD_ARRIVAL + _bird_hold + BIRD_DEPARTURE, age))
	var plumage := Color("#3e373c", opacity)
	if perched:
		var nod := .9 * smoothstep(.82, .98, sin(age * 2.6))
		canvas.draw_line(at - Vector2(.8, 0), at - Vector2(.8, 2.4), plumage, .7, true)
		canvas.draw_line(at + Vector2(.8, 0), at + Vector2(.8, -2.4), plumage, .7, true)
		canvas.draw_circle(at - Vector2(0, 3.0), 2.35, plumage, true)
		canvas.draw_circle(at + Vector2(_bird_facing * 1.8, -5.0 + nod), 1.40, plumage, true)
		return
	var flap := sin(age * 29.0)
	var near := at + Vector2(-_bird_facing * 2.1, 4.3 * flap)
	var far := at + Vector2(-_bird_facing * 1.6, -3.8 * flap)
	var beak := at + Vector2(_bird_facing * 3.1, 0)
	var tail := at + Vector2(-_bird_facing * 4, .8)
	var color := PackedColorArray([plumage])
	canvas.draw_primitive(PackedVector2Array([beak, near, tail]), color, PackedVector2Array())
	canvas.draw_primitive(PackedVector2Array([beak, tail, far]), color, PackedVector2Array())

# Set the hour using campaign progress. This layer covers the scene,
# including the people, before Godot draws the destination buttons.
func lighting(canvas: CanvasItem, art: Rect2, now: float) -> void:
	var shade: Color = [Color("#ffd188", .05), Color.TRANSPARENT, Color("#cc542e", .18), Color("#101737", .61)][daylight]
	canvas.draw_set_transform(art.position, 0, art.size / DESIGN_SIZE)
	canvas.draw_rect(Rect2(Vector2.ZERO, DESIGN_SIZE), shade)
	if daylight == 0:
		_effects.light(canvas, Vector2(807 + 41 * sin(now * .25), 564), Vector2(1038, 308), Color("#f6d5a6", .18))
	elif daylight >= 2:
		var intensity := .52 if daylight == 3 else .24
		_effects.light(canvas, Vector2(186, 590), Vector2(521, 429), Color("#ff821b", intensity))
		_effects.light(canvas, Vector2(1036, 527), Vector2(371, 326), Color("#ad50ef", intensity))
		for point: Vector2 in [Vector2(1227, 510), Vector2(1507, 498), Vector2(595, 549), Vector2(493, 315)]:
			_effects.light(canvas, point, Vector2(161, 211), Color("#ffac46", intensity * (.8 + .12 * sin(now * 4 + point.x))))
		for lamp: Vector2 in [Vector2(1227, 515), Vector2(1507, 501), Vector2(190, 596)]:
			_effects.light(canvas, lamp, Vector2(53, 82), Color("#ffdf65", intensity * 1.22))
		_effects.light(canvas, Vector2(1147, 422), Vector2(64, 83), Color("#ff9cff", intensity * 1.44))
		if daylight == 3:
			_effects.light(canvas, Vector2(869, 146), Vector2(866, 542), Color("#82aaff", .15))
	canvas.draw_set_transform(Vector2.ZERO)
