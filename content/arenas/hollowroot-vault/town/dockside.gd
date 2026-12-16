extends RefCounted
## Short visits on the front of the boardwalk, independent of the river stories.
const RABBIT = preload("res://content/arenas/hollowroot-vault/town/rabbit.png")
const WOODLAND = preload("res://content/arenas/hollowroot-vault/town/woodland.png")
# Trim each pose to its paws, in the original atlas coordinates.
const BUNNY := [
	Rect2(45, 117, 404, 307), Rect2(548, 44, 424, 397), Rect2(1030, 36, 494, 361),
	Rect2(87, 640, 380, 306), Rect2(565, 705, 397, 240), Rect2(1117, 499, 294, 461),
]
const SQUIRREL := [Rect2(0, 95, 418, 201), Rect2(431, 78, 388, 255), Rect2(880, 42, 321, 332)]
# Redraw the near edges of the painting over the animals as they come and go.
const APPLES := [
	Vector2(1294, 862), Vector2(1306, 857), Vector2(1316, 857), Vector2(1326, 851),
	Vector2(1339, 854), Vector2(1350, 848), Vector2(1372, 852), Vector2(1384, 805),
	Vector2(1399, 801), Vector2(1440, 799), Vector2(1473, 801), Vector2(1473, 949),
	Vector2(1302, 949), Vector2(1297, 898),
]
const LAMP := [
	Vector2(0, 682), Vector2(67, 682), Vector2(67, 717), Vector2(88, 699),
	Vector2(113, 723), Vector2(108, 727), Vector2(110, 769), Vector2(114, 773),
	Vector2(95, 786), Vector2(68, 778), Vector2(68, 797), Vector2(0, 797),
]

var _next := 0.0
var _start := -20.0
var _rabbit := false
var _reach := 0.0
var _pause := 0.0

func _init(rng: RandomNumberGenerator) -> void:
	_next = rng.randf_range(1.2, 3.1)
	_rabbit = rng.randf() < .5

func advance(now: float, rng: RandomNumberGenerator) -> void:
	if now < _next:
		return
	_rabbit = not _rabbit
	_start = now
	_reach = rng.randf()
	_pause = rng.randf_range(1.1, 2.6)
	_next = now + rng.randf_range(11, 17)

static func _cover(canvas: CanvasItem, painting: Texture2D, outline: Array) -> void:
	var uv := PackedVector2Array()
	for point: Vector2 in outline:
		uv.append(point / Vector2(1536, 1024))
	canvas.draw_polygon(PackedVector2Array(outline), PackedColorArray([Color.WHITE]), uv, painting)

static func _pose(canvas: CanvasItem, fx: RefCounted, texture: Texture2D, frame: Rect2,
		ground: Vector2, height: float, left: bool, scale: float) -> void:
	var size := frame.size * scale
	var feet := ground - Vector2(0, height)
	var shadow := 1.0 - smoothstep(0, 56, height)
	fx.light(canvas, ground, Vector2(63, 12) * (.75 + .25 * shadow), Color(.09, .048, .025, .52 * shadow))
	var target := Rect2(feet - Vector2(size.x * .5, size.y), size)
	if left:
		target.size.x *= -1
	var ratio := texture.get_width() / (1536.0 if texture == RABBIT else 1254.0)
	canvas.draw_texture_rect_region(texture, target, Rect2(frame.position * ratio, frame.size * ratio),
		Color(1, .94, .86))

# Each bound has a short planted interval and a ballistic flight between contacts.
static func _hops(canvas: CanvasItem, fx: RefCounted, a: Vector2, b: Vector2, u: float, count: int) -> void:
	var step := u * count
	var phase := fposmod(step, 1)
	var flight := clampf((phase - .12) / .78, 0, 1)
	var at := a.lerp(b, (floorf(step) + flight) / count)
	var frame := 0
	if phase > .12 and phase < .95:
		frame = 1 if flight < .28 else 2 if flight < .69 else 3
	_pose(canvas, fx, RABBIT, BUNNY[frame], at, 82 * flight * (1 - flight), b.x < a.x, .155)

func _forage(canvas: CanvasItem, fx: RefCounted, t: float, bottom: float) -> void:
	var y := minf(893, bottom - 10)
	var basket := Vector2(1430, 900)
	var near := Vector2(1261, y)
	var grass := Vector2(1110 + 85 * _reach, y - 9)
	if t < 1.22:
		_hops(canvas, fx, basket, near, t / 1.22, 2)
	elif t < 2.55:
		_pose(canvas, fx, RABBIT, BUNNY[4 if t < 2.26 else 0], near, 0, true, .155)
	elif t < 3.63:
		_hops(canvas, fx, near, grass, (t - 2.55) / 1.08, 2)
	elif t < 4.55 + _pause:
		var frame := 5 if t > 4.15 and t < 4.15 + _pause else 0
		_pose(canvas, fx, RABBIT, BUNNY[frame], grass, 0, t < 4.15 + _pause, .155)
	elif t < 5.44 + _pause:
		_hops(canvas, fx, grass, near, (t - 4.55 - _pause) / .89, 2)
	elif t < 6.58 + _pause:
		_pose(canvas, fx, RABBIT, BUNNY[4], near, 0, false, .155)
	else:
		_hops(canvas, fx, near, basket, (t - 6.58 - _pause) / 1.02, 2)

func _crates(canvas: CanvasItem, fx: RefCounted, t: float) -> void:
	var post := Vector2(29, 782)
	var lid := Vector2(145 + 22 * _reach, 784)
	var barrel := Vector2(244, 829)
	var ground := lid
	var height := 0.0
	var frame := 2
	var left := t >= 3.2 + _pause
	if t < .87 or t > 4.94 + _pause:
		var u := (5.81 + _pause - t) / .87 if left else t / .87
		ground = post.lerp(lid, u)
		height = 9 * absf(sin(u * TAU))
		frame = 0 if height > 5 else 1
	elif t >= 1.86 and t < 3.78 + _pause:
		var u := (3.78 + _pause - t) / .58 if left else (t - 1.86) / .58
		ground = lid.lerp(barrel, minf(1, u))
		if u < 1:
			height = 192 * u * (1 - u)
			frame = 0 if u > .14 and u < .84 else 1
		else:
			frame = 1 if t < 2.89 else 2
	_pose(canvas, fx, WOODLAND, SQUIRREL[frame], ground, height, left, .17)

func draw(canvas: CanvasItem, painting: Texture2D, fx: RefCounted, now: float, bottom: float) -> void:
	var t := now - _start
	if t < 0:
		return
	if _rabbit and t < 7.6 + _pause:
		_forage(canvas, fx, t, bottom)
		_cover(canvas, painting, APPLES)
	elif not _rabbit and t < 5.81 + _pause:
		_crates(canvas, fx, t)
		_cover(canvas, painting, LAMP)
