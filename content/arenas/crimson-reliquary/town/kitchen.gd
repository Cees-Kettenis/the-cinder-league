extends RefCounted
## All positions use the Vale painting's 1536 x 1024 coordinate system.
const STALL = preload("res://content/arenas/crimson-reliquary/town/kitchen.png")
const CHILDREN = preload("res://content/arenas/crimson-reliquary/town/children.png")
const MARKET_CHILDREN = preload("res://content/arenas/crimson-reliquary/town/market-children.png")
const COOK = preload("res://content/arenas/crimson-reliquary/town/serving.png")
const STEAM = preload("res://content/arenas/crimson-reliquary/town/smoke.png")
const STALL_RECT := Rect2(559, 550, 416, 214)
const COOK_SIZE := Vector2(1774, 887)

# Atlas coordinates before texture import. Keep the cut just below each tunic
# so the legs move freely and the soup stays registered to the painted bowl.
const CHILDREN_ART := [
	{"body": Rect2(0, 53, 501, 694), "bowl": Vector2(102, 399), "knees": Vector2(236, 349), "ankles": Vector2(213, 388), "scale": .094},
	{"body": Rect2(504, 53, 501, 694), "bowl": Vector2(607, 405), "knees": Vector2(727, 835), "ankles": Vector2(709, 869), "scale": .094},
	{"body": Rect2(1008, 53, 501, 694), "bowl": Vector2(1096, 396), "knees": Vector2(1235, 1350), "ankles": Vector2(1218, 1385), "scale": .098},
]
const MARKET_ART := [
	{"body": Rect2(16, 0, 272, 381), "bowl": Vector2(81, 189), "knees": Vector2(155, 220), "ankles": Vector2(139, 244), "scale": .164},
	{"body": Rect2(296, 0, 268, 399), "bowl": Vector2(360, 189), "knees": Vector2(429, 501), "ankles": Vector2(417, 516), "scale": .174},
	{"body": Rect2(578, 0, 267, 359), "bowl": Vector2(639, 188), "knees": Vector2(705, 766), "ankles": Vector2(691, 797), "scale": .157},
	{"body": Rect2(858, 0, 264, 392), "bowl": Vector2(922, 189), "knees": Vector2(992, 1061), "ankles": Vector2(976, 1080), "scale": .162},
	{"body": Rect2(1142, 0, 273, 374), "bowl": Vector2(1201, 189), "knees": Vector2(1275, 1341), "ankles": Vector2(1259, 1367), "scale": .171},
	{"body": Rect2(16, 540, 266, 410), "bowl": Vector2(82, 724), "knees": Vector2(144, 218), "ankles": Vector2(133, 233), "scale": .157},
	{"body": Rect2(296, 540, 267, 372), "bowl": Vector2(362, 725), "knees": Vector2(433, 499), "ankles": Vector2(412, 523), "scale": .169},
	{"body": Rect2(578, 540, 270, 412), "bowl": Vector2(641, 725), "knees": Vector2(704, 785), "ankles": Vector2(694, 800), "scale": .161},
	{"body": Rect2(858, 540, 276, 386), "bowl": Vector2(926, 725), "knees": Vector2(996, 1064), "ankles": Vector2(981, 1085), "scale": .172},
	{"body": Rect2(1150, 540, 280, 406), "bowl": Vector2(1216, 725), "knees": Vector2(1284, 1364), "ankles": Vector2(1274, 1377), "scale": .165},
]

var _line: Array[Dictionary] = []
var _pours: Array[float] = []
var _remaining: Array[int] = []
var _recent: Array[int] = []

# Everyone visits once per round. Across rounds keep the last seven out
# of the draw, including anyone still on the way out of the market.
func _next_child(rng: RandomNumberGenerator) -> int:
	if _remaining.is_empty():
		_remaining.assign(range(CHILDREN_ART.size() + MARKET_ART.size()))
	var choices := _remaining.duplicate()
	for recent in _recent:
		choices.erase(recent)
	var id: int = choices[rng.randi_range(0, choices.size() - 1)]
	_remaining.erase(id)
	_recent.append(id)
	if _recent.size() > 7:
		_recent.pop_front()
	return id

func advance(now: float, rng: RandomNumberGenerator) -> void:
	# The market is already open on arrival. Schedule each step from the
	# previous customers' pours so changing the tempo never breaks the line.
	if _pours.is_empty():
		_pours = [now - 10.5, now - 6.5, now - 2.5]
	while _pours[0] + 1.8 <= now:
		var pour := _pours[2] + rng.randf_range(3.65, 4.45)
		_line.append({
			"id": _next_child(rng), "pour": pour,
			"arrival": _pours[0] + rng.randf_range(1.85, 3.88),
			"middle": _pours[1] + rng.randf_range(1.55, 1.85),
			"front": _pours[2] + rng.randf_range(1.36, 1.59),
			"stride": rng.randf_range(36, 42), "exit": rng.randf_range(5.08, 5.78),
		})
		_pours.pop_front()
		_pours.append(pour)
	while _line[0].pour + _line[0].exit <= now:
		_line.pop_front()

# Replace the painted queue before the hearth and lantern light are drawn.
func draw_stall(canvas: CanvasItem, fx: RefCounted) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	for y in [555, 588, 723, 747]:
		for x in [577, 607, 881, 904]:
			var p := Vector2(x, y)
			points.append(p)
			uv.append((p - STALL_RECT.position) / STALL_RECT.size)
			colors.append(Color.WHITE if x in [607, 881] and y in [588, 723] else Color.TRANSPARENT)
	fx.draw_grid(canvas, STALL, points, uv, colors, 4)

static func _feet(child: Dictionary, now: float) -> Vector2:
	var enter := clampf((now - child.arrival) / 1.1, 0, 1)
	var feet := Vector2(931, 702).lerp(Vector2(883, 715), enter)
	for step: float in [child.middle, child.front]:
		feet += Vector2(-43, 2) * smoothstep(step, step + 1.08, now)
	var progress := clampf((now - child.pour - .95) / (child.exit - .95), 0, 1)
	feet.x -= 244 * progress
	feet.y += 13 * smoothstep(0, .17, progress) - 19 * smoothstep(.7, 1, progress)
	return feet

# Attach each painted piece to two moving joints without changing its width.
static func _part(canvas: CanvasItem, atlas: Texture2D, size: Vector2, box: Rect2, tint: Color,
		a: Vector2, b: Vector2, origin: Vector2, end: Vector2, width: float) -> void:
	var along := (b - a).normalized()
	var cross := (end - origin).normalized().orthogonal() * width
	var axis := (end - origin) / a.distance_to(b)
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for p: Vector2 in [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]:
		uv.append(p / size)
		points.append(origin + axis * (p - a).dot(along) + cross * (p - a).dot(along.orthogonal()))
	canvas.draw_polygon(points, PackedColorArray([tint]), uv, atlas)

static func _steam(canvas: CanvasItem, source: Vector2, now: float, scale: float, alpha: float) -> void:
	var cell := STEAM.get_size() * .5
	for i in 10:
		var t := fposmod(now * .44 + i * .1, 1)
		var drift := sin(3 * now - t * 6 + i) * 8 + 8 * t
		var center := source + Vector2(drift, -t * 77 - 4) * scale
		var size := Vector2(27, 33) * scale * (1 + 1.52 * t)
		var color := Color(1.6, 1.46, 1.32, .28 * sin(t * PI) * alpha)
		canvas.draw_texture_rect_region(STEAM, Rect2(center - size * .5, size), Rect2(Vector2(i % 2, (i / 2) % 2) * cell, cell), color)

static func _child(canvas: CanvasItem, fx: RefCounted, child: Dictionary, now: float) -> Vector2:
	var since: float = now - child.pour
	var alpha := smoothstep(0, .38, now - child.arrival) * (1 - smoothstep(child.exit - .42, child.exit, since))
	if alpha <= 0:
		return Vector2.ZERO
	var id: int = child.id
	var original := id < CHILDREN_ART.size()
	var atlas := CHILDREN if original else MARKET_CHILDREN
	var size := Vector2(1536, 1024) if original else Vector2(1460, 1077)
	var art: Dictionary = CHILDREN_ART[id] if original else MARKET_ART[id - CHILDREN_ART.size()]
	var body: Rect2 = art.body
	var sole := 972.0 if original else (516.0 if body.position.y == 0 else 1058.0)
	var center: float = (art.ankles.x + art.ankles.y) * .5
	var s: float = art.scale
	var feet := _feet(child, now)
	var pace := clampf(_feet(child, now - .08).distance_to(_feet(child, now + .08)) / 7, 0, 1)
	var phase: float = (931 - feet.x) / child.stride
	var bob := (cos(phase * TAU * 2) * .95 - .55) * pace + .32 * sin(now * 3 + id)
	var tint := Color(.87, .78, .80, alpha)
	var origin := feet - Vector2(center, sole) * s + Vector2(0, bob)
	fx.light(canvas, feet, Vector2(48, 8), Color(.11, .045, .05, .86 * alpha))
	for side in [1, 0]:
		var cycle := fposmod(phase + side * .5, 1)
		var swing := smoothstep(.5, 1, cycle)
		var knee := Vector2(art.knees[side], body.end.y - 3)
		var ankle := Vector2(art.ankles[side], sole - 58)
		var travel: float = (cycle - .25 - swing) * child.stride
		var step := Vector2(lerpf((ankle.x - center) * s, travel, pace), -58 * s - 4 * sin(swing * PI) * pace)
		var left := body.position.x if side == 0 else center - 8
		var right := center - 8 if side == 0 else body.end.x
		var shin := Rect2(left, knee.y - 4, right - left, ankle.y - knee.y + 10)
		var shoe := Rect2(left, ankle.y - 6, right - left, 75)
		_part(canvas, atlas, size, shin, tint, knee, ankle, origin + knee * s, feet + step, s)
		var roll := -.27 * sin(TAU * swing) * pace
		_part(canvas, atlas, size, shoe, tint, ankle, ankle + Vector2.RIGHT,
			feet + step, feet + step + Vector2.from_angle(roll) * s, s)
	canvas.draw_texture_rect_region(atlas, Rect2(origin + body.position * s, body.size * s),
		Rect2(body.position / size * atlas.get_size(), body.size / size * atlas.get_size()), tint)
	var bowl: Vector2 = origin + art.bowl * s
	var fill := smoothstep(.12, .6, since)
	if fill > 0:
		_soup(canvas, bowl, fill, 0, alpha)
		_steam(canvas, bowl, now + id, .29, alpha * fill * .72)
	return bowl

static func _soup(canvas: CanvasItem, center: Vector2, fill: float, angle: float, alpha: float) -> void:
	# Fade the last drop instead of triangulating a subpixel sliver.
	var surface := PackedVector2Array()
	for j in 12:
		var point := Vector2.from_angle(TAU * j / 12) * Vector2(5.1, 1) * maxf(.5, fill)
		surface.append(center + point.rotated(angle))
	canvas.draw_colored_polygon(surface, Color(.95, .49, .13, alpha * smoothstep(0, .5, fill)))

static func _serve(canvas: CanvasItem, now: float, since: float, bowl: Vector2) -> void:
	# Dip, raise the ladle over the rim and tip it towards the waiting bowl.
	var lift := smoothstep(-1.43, -.86, since) * (1 - smoothstep(1.27, 1.85, since))
	var reach := smoothstep(-.92, -.05, since) * (1 - smoothstep(.68, 1.46, since))
	var pour := smoothstep(-.13, .12, since) * (1 - smoothstep(.52, .73, since))
	var tip := Vector2(736 + 5 * sin(now * 1.92), 637 + sin(now * 3))
	tip = tip.lerp(Vector2(744, 621), lift).lerp(bowl - Vector2(6, 19), reach)
	var angle := -.10 + .02 * lift + .23 * reach + .34 * pour
	var hand := tip - Vector2.from_angle(angle) * (37 + 14 * reach)
	var shoulder := Vector2(675, 632)
	var arm := hand - shoulder
	var elbow := shoulder.lerp(hand, .5) - arm.normalized().orthogonal() * sqrt(maxf(0, 29 * 29 - arm.length_squared() * .25))
	var tint := Color(.81, .76, .77)
	_part(canvas, COOK, COOK_SIZE, Rect2(500, 8, 710, 337), tint, Vector2(673, 178), Vector2(1093, 189), shoulder, elbow, .060)
	_part(canvas, COOK, COOK_SIZE, Rect2(114, 610, 1540, 264), tint, Vector2(379, 720), Vector2(1462, 720), hand, tip, .046)
	var full := lift * (1 - smoothstep(0, .58, since))
	if full > .01:
		_soup(canvas, tip + Vector2(0, -2.2).rotated(angle), full, angle, 1)
	# The dip disappears behind the near edge of the cauldron.
	if tip.y > 628 and reach < .1:
		var rim := Rect2(717, 637, 38, 11)
		canvas.draw_texture_rect_region(STALL, rim, Rect2((rim.position - STALL_RECT.position) / STALL_RECT.size * STALL.get_size(),
			rim.size / STALL_RECT.size * STALL.get_size()))
	_part(canvas, COOK, COOK_SIZE, Rect2(480, 357, 800, 250), tint, Vector2(590, 488), Vector2(1154, 488), elbow, hand, .047)
	if pour > 0:
		var lip := tip + Vector2(6, 1)
		canvas.draw_line(lip.lerp(bowl, smoothstep(.55, .73, since)), lip.lerp(bowl, smoothstep(-.08, .12, since)),
			Color(.98, .56, .18, pour), 1.55, true)

func draw(canvas: CanvasItem, fx: RefCounted, now: float) -> void:
	var since := -10.0
	var target := Vector2.ZERO
	_steam(canvas, Vector2(738, 634), now, 1, 1)
	for i in range(_line.size() - 1, -1, -1):
		var child := _line[i]
		var bowl := _child(canvas, fx, child, now)
		var relative: float = now - child.pour
		if relative >= -1.5 and relative < 1.9:
			since = relative
			target = bowl
	_serve(canvas, now, since, target)
