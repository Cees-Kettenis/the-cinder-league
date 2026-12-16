extends RefCounted
## The promenade slopes down to the right. Feet are hidden by the parapet.
const Town = preload("res://game/screens/town/town_ambience.gd")
const VISITOR := [
	Vector2(299, 326), Vector2(300, 313), Vector2(299, 308), Vector2(302, 305),
	Vector2(303, 300), Vector2(306, 298), Vector2(308, 301), Vector2(307, 305),
	Vector2(309, 310), Vector2(308, 315), Vector2(309, 327)]
const COLUMNS := [Rect2(312, 284, 16, 46), Rect2(344, 284, 15, 52),
	Rect2(368, 296, 9, 41), Rect2(402, 293, 11, 50),
	Rect2(440, 304, 9, 44), Rect2(470, 309, 11, 48)]
const FLOWERS := [Vector2(158, 269), Vector2(410, 253), Vector2(443, 265), Vector2(485, 282)]

static func draw(canvas: CanvasItem, painting: Texture2D, now: float, fx: RefCounted, sea: float) -> void:
	_sky(canvas, painting, fx, now, sea)
	# A pair of pilgrims and a faster courier walking the opposite way.
	_visitor(canvas, painting, now + 2, 12, 1, Color("#eed6ff"))
	_visitor(canvas, painting, now + .63, 12, .9, Color("#ffd499"))
	_visitor(canvas, painting, now + 4, -16, 1.04, Color("#a8d7ff"))
	for column: Rect2 in COLUMNS:
		canvas.draw_texture_rect_region(painting, column, Rect2(column.position * painting.get_size() / Town.DESIGN_SIZE,
			column.size * painting.get_size() / Town.DESIGN_SIZE))
	for i in 26:
		var t := fposmod(now * (.21 + i % 4 * .023) + i * .38197, 1)
		var point: Vector2 = FLOWERS[i % FLOWERS.size()] + Vector2(32 * t + 10 * sin(t * 8 + i), 95 * t)
		var tip := Vector2.from_angle(now * 3.5 + i) * 2.6
		canvas.draw_line(point, point + tip, Color("#ffabd8", .88 * sin(t * PI)), 1.45, true)
	_doves(canvas, now)

static func _visitor(canvas: CanvasItem, painting: Texture2D, age: float, speed: float, height: float, tint: Color) -> void:
	var t := fposmod(age * absf(speed), 288)
	if t > 260:
		return
	var direction := signf(speed)
	var x := 278 + t if direction > 0 else 538 - t
	var stride := age * speed * .48
	var base := Vector2(x, 320 + (x - 270) * .173)
	tint.a = smoothstep(0, 10, minf(t, 260 - t))
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for p: Vector2 in VISITOR:
		var local := (p - Vector2(304, 327)) * Vector2(direction, height)
		local.y += absf(sin(stride)) * .045 * local.y
		points.append(base + local)
		uv.append(p / Town.DESIGN_SIZE)
	canvas.draw_polygon(points, PackedColorArray([tint]), uv, painting)
	var shoulder := base + Vector2(0, -19 * height)
	var elbow := shoulder + Vector2(sin(stride) * 3, 6)
	var wrist := elbow + Vector2(direction * 3 + sin(stride) * 2, 4)
	canvas.draw_polyline(PackedVector2Array([shoulder, elbow, wrist]), Color("#694435", tint.a) * tint, 3, true)
	canvas.draw_line(elbow, wrist, Color("#e3ab6f", tint.a), 1.3, true)

static func _doves(canvas: CanvasItem, now: float) -> void:
	var cycle := floorf(now / 35)
	var side := 1 if int(cycle) % 2 == 0 else -1
	for i in 3 + int(cycle) % 3:
		var t := fposmod(now, 35) - i * .32 - 4
		if t > 10 or t < 0:
			continue
		var x := 186 + 66 * (t if side > 0 else 10 - t)
		var p := Vector2(x, 276 - 31 * sqrt(t) + 10 * sin(t * 1.73 + i) - 4 * i)
		dove(canvas, p, 19 * t + i, side, 1.0, smoothstep(0, .64, minf(t, 10 - t)))

static func dove(canvas: CanvasItem, at: Vector2, beat: float, direction: int, size: float, opacity: float) -> void:
	var ivory := Color("#fff9ee", opacity)
	var tail := at - Vector2(5 * direction, -1) * size
	canvas.draw_line(tail, at + Vector2(3 * direction, -1) * size, ivory, 2.3 * size, true)
	for side in [-1, 1]:
		var elbow := at + Vector2(side * 3, -2 + sin(beat) * 2.7) * size
		var tip := at + Vector2(side * 6 - direction * 2, sin(beat - .6) * 6) * size
		canvas.draw_line(at, elbow, ivory, 2.1 * size, true)
		canvas.draw_line(elbow, tip, ivory, 1.24 * size, true)

# Sky traffic follows the sloping decks of the high aqueducts.
static func _bridge(canvas: CanvasItem, a: Vector2, b: Vector2, now: float, size: float) -> void:
	for i in 5:
		var u := fposmod(now * (.039 if i < 3 else -.054) + i * .073 + (.33 if i >= 3 else 0), 1)
		var p := a.lerp(b, u)
		var alpha := smoothstep(0, .08, minf(u, 1 - u))
		var stride := sin(7.8 * now + 7 * i)
		var cloth := Color([Color("#76564b"), Color("#c98f42"), Color("#6c6174")][i % 3], alpha)
		var head := p - Vector2(0, size + .34 * absf(stride))
		canvas.draw_circle(head, size * .15, cloth)
		canvas.draw_line(head + Vector2.DOWN, p - Vector2(0, 2), cloth, size * .38, true)
		for foot in [-1, 1]:
			canvas.draw_line(p - Vector2(0, 2.5), p + Vector2(foot * stride, 0), cloth, .8, true)
		if i == 0:
			var mast := head - Vector2(0, size * .86)
			canvas.draw_line(mast, p, cloth, .95, true)
			canvas.draw_polygon(PackedVector2Array([mast, mast + Vector2(-8, 1 + sin(now * 4)), mast + Vector2(0, 4)]),
				PackedColorArray([Color("#f8c35b", alpha)]))

static func _sky(canvas: CanvasItem, painting: Texture2D, fx: RefCounted, now: float, sea: float) -> void:
	_bridge(canvas, Vector2(854, 222), Vector2(988, 211), now, 7.0)
	_bridge(canvas, Vector2(1061, 215), Vector2(1148, 228), now + 14, 6.2)
	_bridge(canvas, Vector2(721, 358), Vector2(861, 383), now + 7, 8.3)
	for i in 13:
		var age := fposmod(now * .64 + i * .618, 1)
		fx.light(canvas, Vector2(768 + 49 * sin(i) + 22 * age, 351 - age * 27),
			Vector2(52, 31) * (.8 + age), Color(.89, .95, 1, .28 * sin(age * PI)))
	# Light travels across the gilded roofs and upper windows as the clouds pass.
	for p: Vector2 in [Vector2(438, 53), Vector2(539, 42), Vector2(644, 36), Vector2(683, 161),
			Vector2(771, 108), Vector2(832, 156), Vector2(996, 172), Vector2(1014, 188), Vector2(1044, 199)]:
		var light := pow(maxf(0, cos(now * .78 - p.x * .019)), 16)
		fx.light(canvas, p, Vector2(40, 38), Color(1, .78, .39, light * .74))
		fx.light(canvas, p, Vector2(8, 23), Color(1, 1, .94, light))
		fx.light(canvas, p, Vector2(33, 5), Color(1, 1, .94, light))
	for j in 7:
		var age := fposmod(now * .036 + j * .15, 1)
		var p := Vector2(801 + age * 459, 296 - age * 94 + sin(j * 4.6) * 21)
		_cloud(canvas, painting, fx, p, Vector2(89, 38), .4 * sin(PI * age), j)
	if sea < 0:
		return
	var lift := smoothstep(0, 4.96, sea) * (1 - smoothstep(6.04, 11, sea))
	# Successive banks obscure the lower rock, then the two distant bridges.
	for layer in 3:
		for j in 10:
			var x := 555 + j * 70 + 9 * sea + 26 * sin(j * 13.0 + layer)
			var crest := 236 - layer * 36 + 17 * sin(2.13 * j + layer)
			var y := crest + (1 - lift) * 144 + .12 * absf(x - 946)
			_cloud(canvas, painting, fx, Vector2(x, y), Vector2(136, 84), lift * .97, j + layer)
	fx.light(canvas, Vector2(1009, 175), Vector2(171, 94), Color(1, .83, .56, .45 * lift))

# Sample the local sunlit cloud bank. Fade the mesh at the roofs in front of the valley.
static func _cloud(canvas: CanvasItem, painting: Texture2D, fx: RefCounted, center: Vector2,
		radius: Vector2, opacity: float, seed_value: int) -> void:
	if opacity < .01:
		return
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var origin := Vector2(1193 + seed_value % 3 * 20, 220 + seed_value % 2 * 6)
	for row in 9:
		for column in 13:
			var d := Vector2(column / 6.0 - 1, row / 4.0 - 1)
			var p := center + d * radius
			var floor_y := minf(344, minf(265 + absf(p.x - 986) * .56, 308 + absf(p.x - 653) * .44))
			var alpha := opacity * (1 - smoothstep(.28, 1, d.length_squared()))
			alpha *= smoothstep(588, 733, p.x) * (1 - smoothstep(1100, 1180, p.x))
			alpha *= 1 - smoothstep(floor_y - 37, floor_y, p.y)
			points.append(p)
			uv.append((origin + d * Vector2(54 if seed_value % 2 == 0 else -54, 22)) / Town.DESIGN_SIZE)
			colors.append(Color(Color.WHITE, alpha))
	fx.draw_grid(canvas, painting, points, uv, colors, 13)
