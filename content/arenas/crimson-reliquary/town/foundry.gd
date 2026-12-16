extends RefCounted
## Crimson Vale. All anchors are in the town painting's 1536 x 1024 coordinates.
const Champion = preload("res://content/arenas/crimson-reliquary/champion/champion.gd")
const Data = preload("res://game/catalog/data.gd")
const Town = preload("res://game/screens/town/town_ambience.gd")
const Actors = preload("res://game/screens/town/town_actors.gd")
const Kitchen = preload("res://content/arenas/crimson-reliquary/town/kitchen.gd")
const Effects = preload("res://game/screens/backdrop_effects.gd")
const Crane = preload("res://content/arenas/crimson-reliquary/town/crane.gd")
const Bird = preload("res://content/arenas/crimson-reliquary/town/cinderbird.gd")
const EVENTS := {"winter-stores": 14.6, "hoist": 9.0, "furnace-run": 9.5, "cinderbird": 10.0}
const DESIGN := Vector2(1536, 1024)
# Trace the crenellations on the sunlit wall where the sky shows through.
const HIGH_WALL := [
	Vector2(1236, 163), Vector2(1246, 160), Vector2(1250, 159), Vector2(1266, 153),
	Vector2(1273, 150), Vector2(1279, 150), Vector2(1280, 152.5), Vector2(1281, 152),
	Vector2(1281.5, 149.5), Vector2(1287, 148), Vector2(1287.5, 151), Vector2(1289, 150.5),
	Vector2(1289.5, 147), Vector2(1294.5, 145.5), Vector2(1295, 148), Vector2(1296, 147.5),
	Vector2(1296.5, 145), Vector2(1302, 143), Vector2(1302.5, 146), Vector2(1303.5, 145.5),
	Vector2(1304, 142), Vector2(1309, 140),
]
const Smoke = preload("res://content/arenas/crimson-reliquary/town/smoke.gd")

static func advance(town: RefCounted, now: float) -> void:
	if now >= town._round_end:
		town.event = ""
	if now >= town._next_scene:
		var choices := EVENTS.keys()
		choices.erase(town._last_event)
		if now < town._next_warden_visit:
			choices.erase("winter-stores")
		var id: String = choices[town._rng.randi_range(0, choices.size() - 1)]
		town._last_event = id
		if id == "winter-stores":
			town._next_warden_visit = now + 180
		begin(town, id, now)
		town._next_scene = now + town._rng.randf_range(55, 90)
	town._kitchen.advance(now, town._rng)
	if town.event == "winter-stores":
		# Leave space at the counter. Let anyone already in the street finish walking.
		var clear_at: float = town._round_start + 10
		for i in 2:
			var shopper: Dictionary = town._walks[i]
			var crosses_market := minf(shopper.from.x, shopper.to.x) < 940 and maxf(shopper.from.x, shopper.to.x) > 595
			if shopper.start > now and crosses_market:
				shopper.start = maxf(shopper.start, clear_at + i * 1.75)

static func begin(town: RefCounted, id: String, now: float) -> void:
	town.event = id
	town._round_start = now
	town._round_end = now + EVENTS[id]
	town._walks.resize(2)
	if id == "winter-stores":
		var keeper: Dictionary = town._resident("provisions", now, Vector2(1102, 735), Vector2(536, 735), 71)
		var gear := {}
		for slot in Data.SLOTS:
			gear[slot] = Champion.DESIGN.armor_family
		keeper.loadout = {"armor": gear}
		keeper.look = {"armor": gear, "build": Champion.DESIGN.build}
		keeper.tint = Color.WHITE
		var neighbour: Dictionary = town._resident("neighbour", now, Vector2(517, 743), Vector2(917, 743), 50)
		neighbour.tint = Color("#d5dcff")
		# Both routes reach their midpoint together, including the half-ramp to a stop.
		for actor: Dictionary in [keeper, neighbour]:
			actor.stature = 1.0
			actor.returns_home = true
			actor.stop = 3.76
			actor.duration = 8.0 + actor.pause
			town._walks.append(actor)
	town.sound_requested.emit(id)

static func draw(canvas: CanvasItem, art: Texture2D, fx: RefCounted, now: float, event: String, age: float) -> void:
	_smith(canvas, art, fx, now)
	_skyline(canvas, art, fx, now, age if event == "furnace-run" else -1.0)
	Crane.draw(canvas, art, fx, now, age if event == "hoist" else -1.0)
	if event == "cinderbird":
		Bird.draw(canvas, fx, age)

# Rotate the painted sleeve and gauntlet separately around the elbow.
static func _limb(canvas: CanvasItem, art: Texture2D, outline: Array, a: Vector2, b: Vector2,
		start: Vector2, end: Vector2) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var turn := (b - a).angle_to(end - start)
	for p: Vector2 in outline:
		var along := (p - a).dot(b - a) / a.distance_squared_to(b)
		points.append(start.lerp(end, along) + (p - a.lerp(b, along)).rotated(turn))
		uv.append(p / DESIGN)
	canvas.draw_polygon(points, PackedColorArray([Color.WHITE]), uv, art)

# Feather the edge of the sampled firelight where the arm reveals the hearth.
static func _blend(canvas: CanvasItem, art: Texture2D, fx: RefCounted, box: Rect2, source: Rect2,
		skew: float, opacity: float) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	for row in 9:
		for col in 9:
			var unit := Vector2(col, row) / 8
			var p := box.position + unit * box.size
			points.append(p + Vector2(skew * (unit.y - .5), 0))
			uv.append((source.position + source.size * unit) / DESIGN)
			var mask := 1 - smoothstep(.26, .54, (unit - Vector2(.5, .5)).length())
			colors.append(Color(Color.WHITE, opacity * mask))
	fx.draw_grid(canvas, art, points, uv, colors, 9)

static func _smith(canvas: CanvasItem, art: Texture2D, fx: RefCounted, now: float) -> void:
	var lift := .12
	var since := Town.SMITH_PERIOD
	for beat in Town.SMITH_BEATS:
		var t: float = fposmod(now, Town.SMITH_PERIOD) - beat
		lift += .88 * smoothstep(-.69, -.23, t) * (1 - smoothstep(-.22, 0, t))
		lift -= .12 * smoothstep(-.22, 0, t) * (1 - smoothstep(.05, .3, t))
		if t >= 0:
			since = minf(since, t)
	var shoulder := Vector2(176, 630)
	var elbow := Vector2(179, 649).lerp(Vector2(160, 622), lift) + Vector2(-4, 8) * sin(PI * lift)
	var hand := Vector2(199, 650).lerp(Vector2(178, 609), lift)
	var head := hand + Vector2(23, 4.7).rotated(-1.89 * lift)
	# Fill behind the sleeve with the forge and apron. Leave the other hand on the work.
	_blend(canvas, art, fx, Rect2(153, 618, 25, 40), Rect2(145, 615, 15, 37), -12, 1.0)
	_blend(canvas, art, fx, Rect2(166, 622, 21, 39), Rect2(179, 629, 10, 23), -9, 1.0)
	# The painted shower only shows for a moment at impact.
	var cover := 1 - exp(-since * 15)
	_blend(canvas, art, fx, Rect2(217, 605, 48, 59), Rect2(200, 595, 23, 42), -4, cover * .91)
	_blend(canvas, art, fx, Rect2(218, 642, 35, 22), Rect2(149, 627, 9, 22), -4, cover * .86)
	_limb(canvas, art, [Vector2(158, 647), Vector2(163, 636), Vector2(170, 627), Vector2(177, 624),
		Vector2(180, 632), Vector2(169, 648), Vector2(164, 650)], shoulder, Vector2(164, 646), shoulder, elbow)
	Actors.draw_hammer(canvas, hand, head, true)
	_limb(canvas, art, [Vector2(159, 647), Vector2(160, 644), Vector2(164, 642), Vector2(169, 646), Vector2(177, 651),
		Vector2(178, 655), Vector2(175, 657), Vector2(169, 653)], Vector2(164, 646), Vector2(175, 655), elbow, hand)
	canvas.draw_circle(hand, 3.3, Color("#8c4229"), true, -1, true)
	canvas.draw_arc(hand, 2.7, -2.3, -.35, 6, Color("#dc8652"), 1.3, true)
	if since > .45:
		return
	var target := Vector2(222, 660)
	fx.light(canvas, target, Vector2(105, 84), Color(1, .76, .23, .94 * exp(-since * 10)))
	for i in 19:
		var speed := Vector2(-112 + i * 15, -60 - (i * 71 % 167))
		var p := target + (speed + Vector2.DOWN * 465 * since) * since
		if p.y < target.y:
			var tail := (speed + Vector2.DOWN * 930 * since) * .025
			canvas.draw_line(p, p - tail, Color(1, .91 - since, .38, 1 - since / .45), 1.35, true)

static func _skyline(canvas: CanvasItem, art: Texture2D, fx: RefCounted, now: float, age: float) -> void:
	for i in 4:
		var window: Vector2 = [Vector2(325, 339), Vector2(356, 336), Vector2(376, 340), Vector2(392, 344)][i]
		var t := age - .35 - .35 * i
		var heat := smoothstep(0, .54, t) * (1 - smoothstep(3, 6, t))
		fx.light(canvas, window, Vector2(48, 81), Color(1, .38, .07, .14 + .05 * sin(now * 3 + i) + .56 * heat))
		fx.light(canvas, window, Vector2(13, 35), Color(1, .92, .46, heat))
	_rooks(canvas, now)
	Smoke.draw(canvas, fx, now, age)
	for i in Smoke.STACKS.size():
		var vent: float = age - Smoke.STACKS[i].ignition
		if vent > 0:
			_exhaust(canvas, fx, Smoke.STACKS[i].mouth, vent, i)
	_bridge(canvas, art, fx, now, Vector2(541, 215), Vector2(681, 233), 16.4, Rect2(581, 209, 28, 17))
	_bridge(canvas, art, fx, now, Vector2(1120, 245.8), Vector2(1044, 263.6), 11.7)
	_bridge(canvas, art, fx, now, Vector2(1239, 162), Vector2(1306, 141.5), 21.3,
		Rect2(1272, 142, 3, 12), HIGH_WALL)

# Alternate between the two distant bridges. Both curves crest above the
# tip of the crane before the flock recedes towards the opposite ridge.
static func _rook_path(t: float, eastbound: bool) -> Vector2:
	if eastbound:
		return Vector2(549, 216).bezier_interpolate(Vector2(690, 68), Vector2(849, 0), Vector2(1140, 202), t)
	return Vector2(1110, 247).bezier_interpolate(Vector2(1023, 113), Vector2(891, 0), Vector2(622, 167), t)

static func _rooks(canvas: CanvasItem, now: float) -> void:
	var flight := floori(now / 27.0)
	var since := fposmod(now, 27.0) - 2.0 - 5.0 * absf(sin(flight * 2.17))
	if since < 0 or since > 12:
		return
	var eastbound := flight % 2 == 1
	var facing := 1.0 if eastbound else -1.0
	for i in 5 + roundi(sin(flight * 1.73)):
		var seed := i * 2.4 + flight * 3.7
		var age := since - i * .46 - .08 * sin(seed)
		var t := age / (8.7 + .16 * cos(seed))
		if t < 0 or t >= 1:
			continue
		var at := _rook_path(t, eastbound)
		var spread := smoothstep(0, .22, t)
		at.y += spread * (11 * sin(seed) + 3 * sin(age * 2.1 + seed) - 10 * sin(PI * t))
		# Strong beats off the parapet, then short glides in the rising heat.
		var effort := 1.0 - smoothstep(.65, 1.8, age) * smoothstep(-.4, .8, cos(age * 2.5 + seed))
		var flap := sin(age * (15 + cos(seed)) + seed) * effort
		var span := (7.8 + .8 * sin(seed)) * (1 - .5 * t)
		var opacity := .93 * smoothstep(0, .32, age) * (1 - smoothstep(.76, 1, t))
		Effects.draw_rook(canvas, at, span, flap, Color("#170f19", opacity), facing)

# Each route follows the parapet. Restore the stone lip, watchtower and flagpole
# in front of the walkers, leaving just heads and swinging shoulders visible.
static func _bridge(canvas: CanvasItem, art: Texture2D, fx: RefCounted, now: float, start: Vector2,
		end: Vector2, period: float, obstruction := Rect2(), contour: Array = []) -> void:
	var visible := false
	for i in 2:
		var t := fposmod(now - i * 1.25, period)
		var u := t * 13 / start.distance_to(end)
		if u >= 1:
			continue
		visible = true
		var rim := start.lerp(end, u)
		var gait := sin(t * 5)
		var head := rim + Vector2(.2 * gait, -4.1 - .46 * absf(gait))
		var ink := Color("#572e35", .81 * smoothstep(0, .06, u) * (1 - smoothstep(.94, 1, u)))
		canvas.draw_circle(head, 1.08, ink, true, -1, true)
		var shoulder := head + Vector2(0, 1.4)
		canvas.draw_line(shoulder, rim + Vector2(0, 4), ink, 2.5, true)
		canvas.draw_line(shoulder, rim + Vector2(1.75 * gait, .4), ink, 1.1, true)
	if not visible:
		return
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	if contour.is_empty():
		contour = [start.move_toward(end, -3), end.move_toward(start, -3)]
	for y in [-.65, .45, 6.0]:
		for p: Vector2 in contour:
			var pixel := p + Vector2(0, y)
			points.append(pixel)
			uv.append(pixel / DESIGN)
			colors.append(Color(Color.WHITE, 0 if y < 0 else 1))
	fx.draw_grid(canvas, art, points, uv, colors, contour.size())
	if obstruction.has_area():
		var scale := art.get_size() / DESIGN
		canvas.draw_texture_rect_region(art, obstruction, Rect2(obstruction.position * scale, obstruction.size * scale))

static func _exhaust(canvas: CanvasItem, fx: RefCounted, root: Vector2, age: float, stack: int) -> void:
	var heat := smoothstep(0, .35, age) * (1 - smoothstep(2.4, 4.3, age))
	fx.light(canvas, root, Vector2(138, 120), Color(1, .32, .05, heat * .68))
	fx.light(canvas, root - Vector2(0, 4), Vector2(41, 20), Color(1, .87, .43, heat))
	for i in 98:
		var t := age - i * .034
		if t < 0 or t > 2:
			continue
		var speed := Vector2(59 * sin(i * 7.2), -95 - i * 37 % 156)
		var drift := Vector2(-30 if stack == 0 else 32, 84)
		var p := root + (speed + drift * t) * t
		if p.y > root.y:
			continue
		var color := Color(1, .84 - .26 * t, .21, 1 - smoothstep(.58, 2, t))
		fx.light(canvas, p, Vector2.ONE * 13, Color(1, .29, .04, color.a * .51))
		canvas.draw_line(p, p - (speed + 2 * drift * t) * .021, color, 1.5, true)
