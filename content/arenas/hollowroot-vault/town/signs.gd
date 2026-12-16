extends RefCounted
## Hollowroot's stories play out on the upper boughs and along the waterline.
const Grove = preload("res://content/arenas/hollowroot-vault/town/grove.gd")
const HART = preload("res://content/arenas/hollowroot-vault/town/hart.png")
const ROOFS := [
	[Vector2(0, 439), Vector2(119, 389), Vector2(289, 308)],
	[Vector2(407, 453), Vector2(510, 403), Vector2(563, 379)],
	[Vector2(820, 492), Vector2(935, 403), Vector2(1028, 348)],
	[Vector2(1028, 349), Vector2(1156, 466)],
	[Vector2(891, 397), Vector2(978, 345), Vector2(1092, 234), Vector2(1231, 90)],
]
const AMBER := Color("#ffbf43")

static func _dusk(canvas: CanvasItem, amount: float) -> void:
	canvas.draw_rect(Rect2(0, 0, 1536, 1024), Color(.025, .074, .116, amount))

static func _spark(canvas: CanvasItem, fx: RefCounted, p: Vector2, alpha: float, size: float) -> void:
	fx.light(canvas, p, Vector2.ONE * 13 * size, Color(AMBER, alpha * .68))
	canvas.draw_circle(p, size, Color(1, .97, .66, alpha), true, -1, true)

static func stag(canvas: CanvasItem, fx: RefCounted, t: float) -> void:
	var alpha := smoothstep(.2, 1.6, t) * (1 - smoothstep(9.1, 10.8, t))
	_dusk(canvas, .28 * alpha)
	var x := 820 - 164 * smoothstep(.2, 3.85, t) - 188 * smoothstep(6.8, 10.9, t)
	var at := Grove.on_path(Grove.ROOT, x)
	var cell := HART.get_size() / Vector2(3, 2)
	var watching := smoothstep(3.65, 4.02, t) * (1 - smoothstep(6.45, 6.82, t))
	var still := t >= 3.55 and t < 7.08
	var frame := 4 if still else posmod(floori((820 - x) / 11.5), 4)
	var bob := sin(t * 3.4) if still else 1.6 * cos((820 - x) * TAU / 23)
	var center := at + Vector2(0, -45 + bob)
	fx.light(canvas, center, Vector2(259, 223), Color(.71, 1, .88, .49 * alpha))
	fx.light(canvas, at, Vector2(142, 18), Color(.96, .91, .56, .59 * alpha))
	for i in 50:
		var u := fposmod(t * .46 + .618 * i, 1)
		var p := at + Vector2(56 * sin(i * 18.7) + 78 * u, -u * (39 + 75 * absf(cos(i))) + 5)
		_spark(canvas, fx, p, sin(PI * u) * alpha, .85 + .48 * sin(i * 4))
	for pose in [frame, 5]:
		var blend := watching if pose == 5 else 1 - watching
		if blend <= 0:
			continue
		var src := Rect2(Vector2(pose % 3, floori(pose / 3.0)) * cell, cell).grow(-1)
		canvas.draw_texture_rect_region(HART, Rect2(center - Vector2.ONE * 55, Vector2.ONE * 110),
			src, Color(1, 1, 1, alpha * blend))

static func bloom(canvas: CanvasItem, fx: RefCounted, t: float) -> void:
	_dusk(canvas, .32 * smoothstep(0, 2, t) * (1 - smoothstep(8, 12, t)))
	for path in [Grove.ROOT, ROOFS[-1]]:
		for i in 52:
			var p := Grove.on_path(path, lerpf(path[0].x, path[-1].x, i / 51.0))
			var u := t - absf(p.x - 839) * .006
			var pulse := smoothstep(0, 1.4, u) * (1 - smoothstep(3.3, 8, u))
			fx.light(canvas, p + Vector2.DOWN * 6, Vector2(49, 44 + 15 * sin(i)), Color(.81, .95, .35, (.14 + .065 * sin(i * .47)) * pulse))
	for j in ROOFS.size():
		var path: Array = ROOFS[j]
		var n := ceili((path[-1].x - path[0].x) / 18)
		for i in n:
			var x := lerpf(path[0].x, path[-1].x, i / float(n))
			var delay := absf(x - 810) * .004 + .4 * sin(i * 5.7)
			var u := t - 1.1 - delay
			var life := smoothstep(0, .63, u) * (1 - smoothstep(8.2 + delay * .5, 10.9, t))
			if life <= 0:
				continue
			var at := Grove.on_path(path, x)
			var size := (25 + 10 * cos(i * 2.3 + j)) * life
			var center := at + Vector2(1.4 * sin(t * 3 + i), -size * .32)
			fx.light(canvas, center, Vector2.ONE * size * 2.5, Color(1, .70, .22, .56 * life))
			Grove.sprite(canvas, 6 if u < .76 else 7 if u < 1.27 else 8, center, Vector2.ONE * size, life)
	for i in 250:
		var u := (t - 2.4 - fposmod(i * .781, 4.3)) / 5.3
		if u < 0 or u > 1:
			continue
		var path: Array = ROOFS[i % ROOFS.size()]
		var p := Grove.on_path(path, lerpf(path[0].x, path[-1].x, fposmod(i * .618, 1)))
		p += Vector2(51 * sin(u * 8 + i) + 90 * u, -(160 + 256 * absf(sin(i * 16))) * u)
		_spark(canvas, fx, p, sin(u * PI) * (.78 + .22 * cos(t * 5 + i)), 1.55 + .76 * cos(i * 13))

static func memorial(canvas: CanvasItem, fx: RefCounted, t: float, bank: Vector2) -> void:
	var dusk := smoothstep(2, 5.6, t) * (1 - smoothstep(10.4, 14, t))
	_dusk(canvas, dusk * .48)
	if t < 5.5:
		return
	var age := t - 5.5
	var at := bank + Vector2(-24 * age, -13 + 2 * sin(age * 4))
	var alpha := 1 - smoothstep(6.4, 8.4, age)
	Grove.lantern(canvas, fx, at, 35 - age, alpha)
	for j in 7:
		var p := at + Vector2(sin(5 * t + j) * 2, 14 + j * 3)
		fx.light(canvas, p, Vector2(41 - j * 3, 6), Color(1, .61, .13, .84 * alpha))
	for i in 45:
		var window: Vector2 = Grove.WINDOWS[i % Grove.WINDOWS.size()]
		var u := age - .13 * i - .47 * sin(i * 2.4)
		if u <= 0:
			continue
		var light := smoothstep(0, .53, u) * (1 - smoothstep(6.4, 8.4, age))
		var p := window + Vector2((13 + 16 * sin(i)) * u + 12 * sin(u * 1.6 + i), -u * (11 + i % 9))
		fx.light(canvas, window, Vector2.ONE * 54, Color(1, .64, .19, .14 * light))
		Grove.lantern(canvas, fx, p, 13 + i % 6, light)

static func page(canvas: CanvasItem, fx: RefCounted, t: float, bank: Vector2) -> void:
	if t <= 3.9:
		var u := t / 3.9
		var point := bank + Vector2(-211 * (1 - u), 3 * sin(u * TAU * 3))
		fx.light(canvas, point, Vector2(80, 33), Color(1, .84, .42, .47))
		Grove.sprite(canvas, 5, point, Vector2(27, 17 + 10 * u), smoothstep(0, .52, t))
	for i in 31:
		var u := (t - 5.5 - i * .118) / 3.4
		if u > 0 and u < 1:
			var point := bank + Vector2(108 * u * sin(i * 3.46), -79 - 144 * u)
			_spark(canvas, fx, point, sin(PI * u), 1.55)
