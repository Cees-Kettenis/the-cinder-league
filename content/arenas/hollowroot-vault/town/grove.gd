extends RefCounted
## All coordinates are on the original 1536 x 1024 town painting.
const Mill = preload("res://content/arenas/hollowroot-vault/town/mill.gd")
const Effects = preload("res://game/screens/backdrop_effects.gd")
const CANOPY = preload("res://content/arenas/hollowroot-vault/town/canopy.png")
const LIFE = preload("res://content/arenas/hollowroot-vault/town/woodland.png")
const SMOKE = preload("res://content/arenas/crimson-reliquary/town/smoke.png")
const WINDOWS := [
	Vector2(454, 197), Vector2(485, 190), Vector2(514, 189), Vector2(551, 201),
	Vector2(612, 171), Vector2(699, 120), Vector2(735, 115), Vector2(771, 103),
	Vector2(929, 174), Vector2(959, 146), Vector2(979, 169), Vector2(1006, 242),
	Vector2(1040, 230), Vector2(1405, 127), Vector2(1440, 123),
]
const BRIDGES := [
	[Vector2(397, 224), Vector2(447, 210), Vector2(491, 205), Vector2(554, 215)],
	[Vector2(579, 190), Vector2(612, 186), Vector2(663, 176), Vector2(717, 163)],
	[Vector2(807, 336), Vector2(856, 334), Vector2(895, 324), Vector2(941, 305), Vector2(1009, 282)],
]
const ROOT := [Vector2(437, 320), Vector2(487, 291), Vector2(546, 267), Vector2(603, 248),
	Vector2(637, 237), Vector2(667, 240), Vector2(700, 253), Vector2(740, 269), Vector2(791, 279), Vector2(840, 311)]

static func sprite(canvas: CanvasItem, index: int, center: Vector2, size: Vector2, opacity: float) -> void:
	var cell := LIFE.get_size() / 3
	var source := Rect2(Vector2(index % 3, floori(index / 3.0)) * cell, cell).grow(-1)
	canvas.draw_texture_rect_region(LIFE, Rect2(center - size * .5, size), source, Color(Color.WHITE, opacity))

static func lantern(canvas: CanvasItem, fx: RefCounted, at: Vector2, size: float, alpha: float) -> void:
	fx.light(canvas, at, Vector2.ONE * size * 3.35, Color(1, .57, .12, alpha * .54))
	sprite(canvas, 4, at, Vector2.ONE * size, alpha)
	fx.light(canvas, at, Vector2.ONE * size * .95, Color(1, .94, .62, alpha * .75))

static func on_path(path: Array, x: float) -> Vector2:
	for i in range(1, path.size()):
		var a: Vector2 = path[i - 1]
		var b: Vector2 = path[i]
		if x <= b.x:
			return a.lerp(b, clampf((x - a.x) / (b.x - a.x), 0, 1))
	return path.back()

static func _chimney(canvas: CanvasItem, fx: RefCounted, now: float) -> void:
	# Cover the original smoke once. Feather only the perimeter of the clean canopy.
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	for y in [101, 145, 261, 281]:
		for x in [61, 92, 185, 234]:
			var p := Vector2(x, y)
			points.append(p)
			uv.append(p / Vector2(340, 330))
			colors.append(Color(1, 1, 1, 0 if x in [61, 234] or y in [101, 281] else 1))
	fx.draw_grid(canvas, CANOPY, points, uv, colors, 4)
	var cell := SMOKE.get_size() * .5
	var clock := now * 3.2
	for i in range(18, -1, -1):
		var birth := floori(clock) - i
		var u := (clock - birth) / 19
		var width := 21 + 93 * u
		var drift := (63 + 16 * sin(now * .78 - 5 * u) + 8 * sin(birth * 1.8)) * u
		var p := Vector2(120 + drift, 257 - 135 * u)
		var alpha := .45 * smoothstep(0, .06, u) * (1 - smoothstep(.34, 1, u))
		var src := Rect2(Vector2(posmod(birth, 2), posmod(floori(birth * .5), 2)) * cell, cell)
		canvas.draw_texture_rect_region(SMOKE, Rect2(p - Vector2.ONE * width * .5, Vector2.ONE * width),
			src, Color(1.52, 1.85, 1.85, alpha))

static func _crossing(canvas: CanvasItem, art: Texture2D, fx: RefCounted, now: float, lane: int) -> void:
	var path: Array = BRIDGES[lane]
	var clock := now + lane * 7.8
	var period := 14.2 + 2.7 * lane
	var run := floori(clock / period)
	var u := fposmod(clock, period) / (11.0 + lane * 1.6)
	if u >= 1:
		return
	var dir := 1 if run % 2 == 0 else -1
	var alpha := smoothstep(0, .085, minf(u, 1 - u))
	var x := lerpf(path[0].x, path[-1].x, u if dir > 0 else 1 - u)
	var at := on_path(path, x)
	var h := 14.0 if lane == 1 else 21.0
	var step := sin(clock * 6.3)
	var ink := Color("#29262c", .84 * alpha)
	var hip := at - Vector2(0, h * .40 + absf(step) * .9)
	for side in [-1, 1]:
		canvas.draw_line(hip, at + Vector2(step * side * h * .15, -maxf(0, side * cos(clock * 6.3))), ink, h * .099, true)
	var head := hip + Vector2(dir, -h * .48)
	canvas.draw_line(hip, head + Vector2(0, h * .17), ink, h * .25, true)
	canvas.draw_circle(head, h * .12, ink, true, -1, true)
	if (lane + run) % 3 == 0:
		canvas.draw_circle(hip + Vector2(-dir * 3, -h * .17), h * .21, Color("#735237", alpha), true, -1, true)
	else:
		var grip := hip + Vector2(dir * h * .29, -h * .15 + step * .6)
		canvas.draw_line(head + Vector2(0, h * .13), grip, ink, 1.5, true)
		lantern(canvas, fx, grip + Vector2(0, 2.8), h * .32, alpha)
	# The painted handrail passes in front of the traveller, including on the sloping ramp.
	for i in range(1, path.size()):
		var a: Vector2 = path[i - 1]
		var b: Vector2 = path[i]
		if x < a.x - 11 or x > b.x + 11:
			continue
		var rail := Vector2.UP * h * .46
		var p := PackedVector2Array([a - rail, b - rail, b, a])
		var uv := PackedVector2Array()
		for point in p:
			uv.append(point / Vector2(1536, 1024))
		canvas.draw_polygon(p, PackedColorArray([Color.WHITE]), uv, art)

static func _wildlife(canvas: CanvasItem, now: float) -> void:
	var age := fposmod(now + 2.0, 22.7)
	if age < 7.4:
		var travel := minf(age, 2.5) + maxf(0, age - 5.2)
		var x := 42 + 58 * travel
		var y := on_path([Vector2(42, 260), Vector2(105, 227), Vector2(203, 201),
			Vector2(239, 191), Vector2(315, 227)], x).y
		var rest := age > 2.5 and age < 5.2
		var hop := absf(sin(travel * TAU * 1.6))
		sprite(canvas, 2 if rest else int(hop < .48), Vector2(x, y - 11 - (0.0 if rest else hop * 8)),
			Vector2.ONE * 34, smoothstep(0, .42, minf(age, 7.4 - age)))
	for i in 5:
		var u := (fposmod(now + 9, 31.2) - .31 * i) / 8.4
		if u > 0 and u < 1:
			var p := Vector2(440 + 618 * u, 203 - 135 * sin(u * 2.7) - i * 6 + 13 * sin(9 * u + i))
			Effects.draw_rook(canvas, p, 6 + i * .45, sin(13 * now + i * 1.7) * .73, Color("#182427", sin(PI * u)))
	var jump := fposmod(now + 3, 17.5)
	if jump < 1.1:
		var u := jump / 1.1
		var at := Vector2(688 + u * 116, 619 - 202 * u * (1 - u))
		sprite(canvas, 3, at, Vector2(34, 29), smoothstep(0, .10, minf(u, 1 - u)))
	if jump < 1.8:
		_splash(canvas, Vector2(804, 609), jump - 1.0, .6)

static func _splash(canvas: CanvasItem, base: Vector2, age: float, amount: float) -> void:
	if age < 0 or age > .8:
		return
	for j in 19:
		var u := age / .8
		var p := base + Vector2(sin(j * 83.4) * 44 * u, -140 * u * (1 - u) * (.5 + .5 * cos(j))) * amount
		canvas.draw_line(p, p + Vector2(.5, 3 * (1 - 2 * u)), Color(.8, .97, 1, .86 * (1 - u)), 1.5, true)

static func _falls(canvas: CanvasItem, fx: RefCounted, now: float, swell: float) -> void:
	for fall: Rect2 in [Rect2(829, 225, 34, 83), Rect2(749, 244, 17, 24), Rect2(875, 257, 6, 53)]:
		for i in 27:
			var u := fposmod(now * (.63 + .07 * (i % 7)) + i * .618, 1)
			var x := fall.get_center().x + (fposmod(i * .37, 1) - .5) * fall.size.x * (1 + swell * .52)
			var p := Vector2(x + 8 * (1 - u) * (1 - u), fall.position.y + fall.size.y * u)
			canvas.draw_line(p, p + Vector2(-1.7 * (1 - u), fall.size.y * .22),
				Color(.73, .90, 1, (.24 + swell * .47) * sin(PI * u)), 1.2 + 1.7 * swell, true)
		for i in 7:
			var mist := Vector2(fall.get_center().x + 16 * sin(now + i), fall.end.y - 7 + 6 * sin(i * 5.2 + now))
			fx.light(canvas, mist, Vector2(62, 32), Color(.74, .92, 1, .095 + .15 * swell))

static func _river(canvas: CanvasItem, fx: RefCounted, now: float, swell: float) -> void:
	for i in 24:
		var u := fposmod(now * .64 + i * .38197, 1)
		var point := Vector2(470 + i * 18 - 27 * u, 659 + (i % 4) * 4)
		fx.light(canvas, point, Vector2(31, 3), Color(.46, .94, .96, (.43 + swell * .48) * sin(PI * u)))
	for i in 10:
		var p := Vector2(789 + sin(i * 4.21 + now * 1.6) * 22, 597 + cos(now * 2.3 + i) * 8)
		fx.light(canvas, p, Vector2(57, 32 + swell * 59), Color(.72, .93, 1, .083 + .22 * swell))
	if swell > 0:
		for i in 13:
			_splash(canvas, Vector2(748 + 54 * sin(i * 4.4), 667), fposmod(now + .35 * i, 1.3), swell * 1.75)
			_splash(canvas, Vector2(789 + 20 * sin(i), 607), fposmod(now + .35 * i, 1.1), swell)

static func draw(canvas: CanvasItem, art: Texture2D, fx: RefCounted, now: float, surge: float) -> void:
	var swell := smoothstep(0, 3.4, surge) * (1 - smoothstep(7, 11, surge))
	_chimney(canvas, fx, now)
	_falls(canvas, fx, now, swell)
	for lane in BRIDGES.size():
		_crossing(canvas, art, fx, now, lane)
	for i in WINDOWS.size():
		var lit := smoothstep(-.24, .36, sin(now * (.42 + .03 * i) + i * 4.13))
		fx.light(canvas, WINDOWS[i], Vector2(38, 51), Color(1, .63, .23, .52 * lit))
	# A whole extra revolution leaves the wheel at exactly its normal phase.
	Mill.draw(canvas, art, fx, now, swell, TAU * smoothstep(.5, 10.7, surge))
	_river(canvas, fx, now, swell)
	_wildlife(canvas, now)
	for i in 5:
		var u := .5 + .5 * sin(now * .61 + i)
		fx.light(canvas, Vector2(290 + 56 * i + u * 28, 124 + i * 33), Vector2(164, 244), Color(1, .86, .47, .18 * u))
	for i in 15:
		var u := fposmod(now * (.052 + .007 * (i % 4)) + i * .53, 1)
		var point := Vector2(fposmod(i * 411.2, 1350) + 92 * u + 21 * sin(12 * u), 74 + u * 528)
		var tip := Vector2.from_angle(now * 2 + i) * (2.6 + 2 * sin(19 * u))
		canvas.draw_line(point, point + tip, Color(.85, .77, .31, sin(PI * u) * .84), 2.1, true)
	fx.motes(canvas, Rect2(50, 190, 1390, 530), now, Color(.7, 1, .53, .6), 32, Vector2(.1, -.2), 1.5)
