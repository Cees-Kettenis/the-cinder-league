extends RefCounted
## Local coordinates are in the three 224 x 108 workshop details of the town painting.
const Town = preload("res://game/screens/town/town_ambience.gd")
const Actors = preload("res://game/screens/town/town_actors.gd")
const PLATES = preload("res://content/arenas/glass-crucible/town/workshops.webp")
const ORIGINS := [Vector2(388, 151), Vector2(155, 543), Vector2(827, 576)]
const SIZE := Vector2(224, 108)
const GALLERY := [
	Vector2(37, 42), Vector2(198, 45), Vector2(199, 98), Vector2(166, 88),
	Vector2(116, 83), Vector2(68, 82), Vector2(37, 62)]
const FORGE := [
	Vector2(73, 31), Vector2(168, 34), Vector2(168, 92), Vector2(148, 94),
	Vector2(94, 94), Vector2(94, 98), Vector2(76, 98)]
const STUDIO := [
	Vector2(80, 26), Vector2(149, 24), Vector2(150, 62), Vector2(100, 65),
	Vector2(100, 58), Vector2(83, 58)]
const SMITH := [
	Vector2(81, 94), Vector2(83, 73), Vector2(85, 59), Vector2(91, 50),
	Vector2(100, 46), Vector2(102, 40), Vector2(109, 36), Vector2(115, 41),
	Vector2(114, 46), Vector2(110, 53), Vector2(106, 53), Vector2(102, 68),
	Vector2(100, 77), Vector2(101, 92), Vector2(93, 94), Vector2(93, 99), Vector2(76, 99)]
const GLASSBLOWER := [
	Vector2(86, 64), Vector2(89, 57), Vector2(85, 46), Vector2(91, 42),
	Vector2(89, 38), Vector2(91, 31), Vector2(97, 30), Vector2(101, 34),
	Vector2(100, 41), Vector2(97, 42), Vector2(101, 48), Vector2(99, 57), Vector2(99, 64)]

static func draw(canvas: CanvasItem, painting: Texture2D, art: Rect2, now: float, effects: RefCounted) -> void:
	var scale := art.size.x / Town.DESIGN_SIZE.x
	for i in ORIGINS.size():
		canvas.draw_set_transform(art.position + ORIGINS[i] * scale, 0, Vector2.ONE * scale)
		match i:
			0:
				_plate(canvas, GALLERY, i)
				_gallery(canvas, now)
			1:
				_plate(canvas, FORGE, i)
				_smith(canvas, painting, now, effects)
			2:
				_plate(canvas, STUDIO, i)
				_glassblower(canvas, painting, now, effects)
	canvas.draw_set_transform(art.position, 0, Vector2.ONE * scale)

# Only uncover the area behind the moving actors. Keep the rest of the painting fixed.
static func _plate(canvas: CanvasItem, outline: Array, strip: int) -> void:
	var uv := PackedVector2Array()
	for p: Vector2 in outline:
		uv.append((p + Vector2(0, strip * SIZE.y)) / (SIZE * Vector2(1, 3)))
	canvas.draw_polygon(PackedVector2Array(outline), PackedColorArray([Color.WHITE]), uv, PLATES)

static func _actor(canvas: CanvasItem, painting: Texture2D, strip: int, outline: Array, pivot: Vector2, angle: float) -> void:
	var uv := PackedVector2Array()
	var points := PackedVector2Array()
	for p: Vector2 in outline:
		uv.append((ORIGINS[strip] + p) / Town.DESIGN_SIZE)
		points.append(pivot + (p - pivot).rotated(angle))
	canvas.draw_polygon(points, PackedColorArray([Color.WHITE]), uv, painting)

static func _gallery(canvas: CanvasItem, now: float) -> void:
	# Walk out of sight behind a mullion, pause to tend a kiln, then turn back.
	for i in 4:
		var span := 6.1 + i * .82
		var lap := span + 2.3
		var clock: float = now + [1.6, 5.1, 9.4, 13.1][i]
		var age := fposmod(clock, lap)
		var direction := 1 if int(clock / lap) % 2 == 0 else -1
		var t := minf(1, age / span)
		var x := lerpf(68 + i * 24, 106 + i * 28, t if direction == 1 else 1 - t)
		var y := 79.5 + maxf(0, x - 116) * .065 + maxf(0, x - 153) * .19
		var height := 29.0 - 1.9 * i
		var phase := age * TAU * (1.0 + .042 * i)
		var pace := smoothstep(0, .22, age) * (1 - smoothstep(span - .22, span, age))
		var ink := Color("#382638" if i % 2 == 0 else "#512d38", .9 - i * .07)
		var hip := Vector2(x, y - height * .38 - absf(sin(phase)) * pace)
		var shoulder := hip + Vector2(direction * .85, -height * .34)
		var head := shoulder + Vector2(direction * 1.1, -height * .17)
		canvas.draw_line(shoulder, head, ink, height * .12, true)
		canvas.draw_circle(head, height * .098, ink, true, -1, true)
		canvas.draw_circle(shoulder, height * .12, ink, true, -1, true)
		canvas.draw_line(hip, shoulder, ink, height * .24, true)
		for side in [-1, 1]:
			var swing: float = sin(phase) * pace * side
			var foot := Vector2(x + side * 1.85 + swing * 3, y - maxf(0, side * cos(phase)) * pace * 2)
			var hand := shoulder + Vector2(side * 4 - swing * 2, 8 + swing)
			if side == direction:
				hand += Vector2(direction * 3, -6 - 3 * sin(now * 3)) * (1 - pace)
			canvas.draw_line(hip, foot, ink, 3.4, true)
			var elbow := shoulder + Vector2(side * 3 - swing, 4.6)
			canvas.draw_polyline(PackedVector2Array([shoulder, elbow, hand]), ink, 2.3, true)
	# Put the original curved handrail and glazing bars back in front of the silhouettes.
	_plate(canvas, [Vector2(62, 66), Vector2(115, 64), Vector2(165, 72), Vector2(199, 85),
		Vector2(199, 89), Vector2(165, 76), Vector2(115, 68), Vector2(62, 70)], 0)
	for post in [Rect2(62, 43, 5, 36), Rect2(113, 40, 5, 40), Rect2(163, 43, 4, 41)]:
		canvas.draw_texture_rect_region(PLATES, post, Rect2(post.position * 2, post.size * 2))

static func _smith(canvas: CanvasItem, painting: Texture2D, now: float, effects: RefCounted) -> void:
	var clock := fposmod(now, Town.SMITH_PERIOD)
	var lift := .16
	var since := 10.0
	for beat in Town.SMITH_BEATS:
		var t: float = clock - beat
		lift += .84 * smoothstep(-.8, -.3, t) * (1 - smoothstep(-.24, 0, t))
		lift -= .16 * smoothstep(-.24, 0, t) * (1 - smoothstep(.06, .32, t))
		if t >= 0:
			since = minf(since, t)
	var lean := .065 - lift * .21 + sin(now * 2) * .014
	var pivot := Vector2(88, 90)
	var shoulder := pivot + (Vector2(92, 55) - pivot).rotated(lean)
	var target := Vector2(131, 92)
	var elbow := shoulder + Vector2(4 + lift * 6, 16 - lift * 6)
	var grip := Vector2(117, 78).lerp(Vector2(112, 46), lift)
	var axis := Vector2.from_angle(lerpf(.52, -1.46, lift))
	var head := grip + axis * 17
	# Far hand holds the work still while the near arm swings.
	canvas.draw_line(shoulder, Vector2(114, 78), Color("#442121"), 5, true)
	canvas.draw_line(Vector2(111, 76), target, Color("#f7b068"), 1.8, true)
	_actor(canvas, painting, 1, SMITH, pivot, lean)
	canvas.draw_line(shoulder, elbow, Color("#9e573c"), 7, true)
	canvas.draw_line(shoulder - Vector2(2, 1), elbow - Vector2(2, 0), Color("#dc945b"), 1.7, true)
	canvas.draw_circle(elbow, 3.6, Color("#894229"), true, -1, true)
	canvas.draw_line(elbow, grip, Color("#55231c"), 6, true)
	canvas.draw_line(elbow - Vector2(0, 1), grip, Color("#c4794a"), 3, true)
	Actors.draw_hammer(canvas, grip, head, true)
	canvas.draw_circle(grip, 3.1, Color("#8f4e30"), true, -1, true)
	canvas.draw_line(target - Vector2(5, 0), target + Vector2(5, 0), Color("#ffcf68"), 2, true)
	if since < .42:
		effects.light(canvas, target, Vector2(55, 41), Color(1, .51, .12, .9 * exp(-since * 13)))
		for i in 14:
			var v := Vector2(22 + i * 8, -58 - (i * 31 % 87))
			var p := target + v * since + Vector2.DOWN * (260 * since * since)
			if p.y < 94:
				canvas.draw_line(p, p + v * .031, Color(1, .89, .48, 1 - since / .42), 1.1, true)

static func _glass_angle(now: float) -> float:
	return .09 * sin(now * 1.2) + .065 * (.5 - .5 * cos(now * TAU / 5.6))

static func pipe_tip(now: float) -> Vector2:
	var mouth := Vector2(93, 62) + Vector2(6, -22).rotated(_glass_angle(now))
	return mouth + Vector2.from_angle(.10 + .16 * sin(now * 1.17)) * 36

static func _glassblower(canvas: CanvasItem, painting: Texture2D, now: float, effects: RefCounted) -> void:
	var breath := .5 - .5 * cos(now * TAU / 5.6)
	var angle := _glass_angle(now)
	var hip := Vector2(93, 62)
	_actor(canvas, painting, 2, GLASSBLOWER, hip, angle)
	var mouth := hip + (Vector2(99, 40) - hip).rotated(angle)
	var pipe := Vector2.from_angle(.10 + .16 * sin(now * 1.17))
	var hand := mouth + pipe * 13
	var glass := pipe_tip(now)
	var elbow := hip + Vector2(9, -7 + 2 * sin(now))
	canvas.draw_line(mouth, glass, Color("#e5ae94"), 1.1, true)
	canvas.draw_line(mouth + Vector2(-5, 7), elbow, Color("#351c3d"), 5, true)
	canvas.draw_circle(elbow, 2.4, Color("#5d2a4a"), true, -1, true)
	canvas.draw_line(elbow, hand, Color("#c87961"), 2.5, true)
	canvas.draw_circle(hand, 1.9, Color("#f1ad77"))
	var radius := 5.2 + breath * 3.4
	effects.light(canvas, glass, Vector2.ONE * radius * 5, Color(1, .36, .06, .65))
	orb(canvas, painting, glass, radius, false, 1)
	var shine := glass + Vector2.from_angle(now * 2) * radius * .38
	effects.light(canvas, shine, Vector2.ONE * radius * 1.85, Color("#fff6b2"))
	canvas.draw_circle(shine, 1.5, Color.WHITE, true, -1, true)

# Reuse the two blown-glass lamps on the festoon above the shop.
static func orb(canvas: CanvasItem, painting: Texture2D, center: Vector2, radius: float, violet: bool, alpha: float) -> void:
	var origin := Vector2(875, 173) if violet else Vector2(723, 110)
	var extent := Vector2(24, 29) if violet else Vector2(42, 38)
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 20:
		var unit := Vector2.from_angle(TAU * i / 20)
		points.append(center + unit * radius)
		uv.append((origin + unit * extent) / Town.DESIGN_SIZE)
	canvas.draw_polygon(points, PackedColorArray([Color(1.26, 1.24, 1.12, alpha)]), uv, painting)
