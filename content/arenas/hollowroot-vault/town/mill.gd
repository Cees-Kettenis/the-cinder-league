extends RefCounted
## Hollowroot's overshot mill, projected onto the 1536 x 1024 town painting.
const VALLEY = preload("res://content/arenas/hollowroot-vault/town/mill-valley.png")
const SIZE := Vector2(1536, 1024)
const HUB := Vector2(690, 465)
const DEPTH := Vector2(56, -8)
const PADDLES := 20
const RATE := .31

# The front spoke supplies the weathered wood, moss and iron fasteners.
const PLANK := [Vector2(707, 461), Vector2(766, 454)]
const CHUTE := [
	Vector2(629, 366), Vector2(641, 361), Vector2(646, 352), Vector2(656, 350),
	Vector2(656, 337), Vector2(674, 332), Vector2(707, 339), Vector2(742, 324),
	Vector2(750, 327), Vector2(748, 345), Vector2(776, 349), Vector2(776, 361),
	Vector2(757, 358), Vector2(748, 372), Vector2(731, 370), Vector2(725, 359),
	Vector2(697, 360), Vector2(695, 362), Vector2(681, 361), Vector2(651, 375),
	Vector2(649, 385), Vector2(645, 376), Vector2(629, 379),
]
const ROOF := [
	Vector2(595, 400), Vector2(623, 426), Vector2(656, 454), Vector2(678, 468),
	Vector2(691, 482), Vector2(699, 480), Vector2(703, 485), Vector2(692, 488),
	Vector2(689, 514), Vector2(699, 525), Vector2(697, 552), Vector2(708, 588),
	Vector2(698, 609), Vector2(595, 603),
]

static func _project(p: Vector2) -> Vector2:
	return Vector2(.72 * p.x, p.y - .12 * p.x)

static func _restore(canvas: CanvasItem, art: Texture2D, outline: Array) -> void:
	var uv := PackedVector2Array()
	for p: Vector2 in outline:
		uv.append(p / SIZE)
	canvas.draw_polygon(PackedVector2Array(outline), PackedColorArray([Color.WHITE]), uv, art)

static func _timber(canvas: CanvasItem, art: Texture2D, fx: RefCounted, a: Vector2, b: Vector2,
		half_width: Vector2, shade: float, bolts: bool = false) -> void:
	var end: Vector2 = PLANK[1] if bolts else Vector2(745, 456)
	var across := Vector2(.65, 5.6)
	var uv := PackedVector2Array([(PLANK[0] - across) / SIZE, (end - across) / SIZE,
		(PLANK[0] + across) / SIZE, (end + across) / SIZE])
	var corners := PackedVector2Array([a - half_width, b - half_width, a + half_width, b + half_width])
	fx.draw_grid(canvas, art, corners, uv, PackedColorArray([Color(shade, shade, shade)]), 2)

# Build the annulus in wheel space so the joints and the grain turn with the spokes.
static func _rim(canvas: CanvasItem, art: Texture2D, fx: RefCounted, hub: Vector2, angle: float, shade: float) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	for i in 97:
		var ray := Vector2.from_angle(angle + TAU * i / 96)
		var source := Vector2.from_angle(.16 + .48 * absf((i % 24) / 12.0 - 1))
		var light := shade * (.92 - .19 * ray.y + .09 * ray.x)
		for r in [83, 85, 99, 101]:
			var tone: float = light * (.46 if r == 83 else 1.12 if r == 101 else 1)
			points.append(hub + _project(ray * r))
			uv.append((HUB + _project(source * lerpf(86, 98, (r - 83) / 18.0))) / SIZE)
			colors.append(Color(tone, tone, tone))
	fx.draw_grid(canvas, art, points, uv, colors, 4)

static func _face(canvas: CanvasItem, art: Texture2D, fx: RefCounted, hub: Vector2, angle: float, shade: float) -> void:
	_rim(canvas, art, fx, hub, angle, shade)
	for i in 8:
		var ray := Vector2.from_angle(angle + i * TAU / 8)
		var width := _project(Vector2(-ray.y, ray.x) * 6.3)
		var end := hub + _project(ray * 104)
		var shadow := Vector2(4, 1.4)
		_timber(canvas, art, fx, hub + shadow, end + shadow, width, shade * .54)
		_timber(canvas, art, fx, end, end + shadow, width, shade * .62)
		_timber(canvas, art, fx, hub, end, width, shade * (.92 - .19 * ray.y), true)
		canvas.draw_line(hub - width, end - width, Color(.99, .78, .52, shade * .32), .85, true)

static func _buckets(canvas: CanvasItem, art: Texture2D, fx: RefCounted, angle: float, near: bool) -> void:
	for i in PADDLES:
		var ray := Vector2.from_angle(angle + i * TAU / PADDLES)
		if (ray.x >= 0) != near:
			continue
		var normal := _project(ray)
		var edge := HUB + normal * 105
		var light := .48 - .14 * ray.y
		_timber(canvas, art, fx, edge - normal * 10, edge + DEPTH - normal * 10, normal * 10, light)
		_timber(canvas, art, fx, edge, edge + DEPTH, Vector2(.2, 2.2), light * 1.16)
		canvas.draw_line(edge, edge + DEPTH, Color(.92, .78, .55, light * .40), .95, true)

# The iron boss and its rivets turn inside the fixed bearing.
static func _hub(canvas: CanvasItem, art: Texture2D, angle: float) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 32:
		var ray := Vector2.from_angle(i * TAU / 32)
		points.append(HUB + _project(ray.rotated(angle) * 19))
		# Sample the exposed iron, clear of the protruding axle on the left.
		uv.append((HUB + Vector2(7, -1) + Vector2(5, 12) * ray) / SIZE)
	canvas.draw_polygon(points, PackedColorArray([Color.WHITE]), uv, art)
	points.append(points[0])
	canvas.draw_polyline(points, Color("#a78860", .7), 1.1, true)
	for i in 6:
		var bolt := HUB + _project(Vector2.from_angle(angle + i * TAU / 6) * 15)
		canvas.draw_circle(bolt, 1.35, Color("#593a2b"), true, -1, true)
		canvas.draw_circle(bolt - Vector2(.2, .55), .92, Color("#cbac84"), true, -1, true)
	_restore(canvas, art, [Vector2(669, 459), Vector2(687, 455), Vector2(691, 459),
		Vector2(693, 468), Vector2(688, 475), Vector2(678, 476), Vector2(668, 471)])

# Keep the spillway in town space. Its translucent edges let the moving boards
# show through, with faster falling droplets below the last bucket.
const WATER := [
	Vector3(732, 750, 370), Vector3(747, 767, 380), Vector3(757, 779, 397),
	Vector3(767, 791, 422), Vector3(776, 804, 454), Vector3(781, 811, 486),
	Vector3(782, 812, 525), Vector3(779, 815, 560), Vector3(770, 819, 583), Vector3(758, 821, 599),
]
static func _water(canvas: CanvasItem, art: Texture2D, fx: RefCounted, now: float, turn: float, surge: float) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	for row: Vector3 in WATER:
		for u in [-.22, .12, .87, 1.22]:
			var point := Vector2(lerpf(row.x, row.y, u), row.z)
			points.append(point + Vector2((u - .5) * surge * (row.y - row.x), 0))
			uv.append(point / SIZE)
			var opacity := .9 - .34 * smoothstep(380, 427, row.z) + .44 * smoothstep(490, 566, row.z)
			colors.append(Color(Color.WHITE, opacity if u > 0 and u < 1 else 0.0))
	fx.draw_grid(canvas, art, points, uv, colors, 4)
	# A small splash follows each passing lip beneath the chute.
	for i in PADDLES:
		var angle := fposmod(turn + i * TAU / PADDLES + PI, TAU) - PI
		if angle < -1.35 or angle > .26:
			continue
		var lip := HUB + _project(Vector2.from_angle(angle) * 105) + DEPTH * .5
		var strength := smoothstep(-1.35, -.9, angle) * (1 - smoothstep(-.17, .26, angle))
		fx.light(canvas, lip, Vector2(30, 7), Color(.86, .95, 1, strength * .43))
		for j in 5:
			var t := fposmod(now * 2.9 + j * .39, 1)
			var spray := Vector2(sin(j * 4.8) * (8 + 7 * t), 12 * t * t - 6 * t)
			canvas.draw_circle(lip + spray, .8, Color(.84, .94, 1, .72 * strength * (1 - t)), true, -1, true)
	for i in 46:
		var t := fposmod(now * (.63 + .04 * (i % 6)) + .618 * i, 1)
		var step := t * (WATER.size() - 1)
		var k := floori(step)
		var row: Vector3 = WATER[k].lerp(WATER[k + 1], step - k)
		var x := lerpf(row.x, row.y, fposmod(i * .26795, 1))
		var drop := Vector2(5 * (1 - smoothstep(380, 468, row.z)), 4 + t * 7)
		canvas.draw_line(Vector2(x, row.z), Vector2(x, row.z) + drop, Color(.83, .93, 1, .39 * sin(t * PI)), .76, true)

# Feather the replacement valley into the original outside the swept area.
static func _valley(canvas: CanvasItem, fx: RefCounted) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	for y in [312, 345, 390, 471, 525, 575, 608]:
		var right := 785.0 + 44 * smoothstep(345, 406, y) - 19 * smoothstep(470, 503, y)
		for x in [603, 627, 675, 750, right, right + 22]:
			var point := Vector2(x, y)
			points.append(point)
			uv.append((point - Vector2(510, 250)) / 400)
			var alpha := 0.0 if y in [312, 608] or x < 627 or x > right else 1.0
			colors.append(Color(1, 1, 1, alpha))
	fx.draw_grid(canvas, VALLEY, points, uv, colors, 6)

static func draw(canvas: CanvasItem, art: Texture2D, fx: RefCounted, now: float, surge: float, extra_turn: float) -> void:
	var angle := fposmod(now * RATE + extra_turn, TAU)
	_valley(canvas, fx)
	# The flume rests on timber posts on the far bank.
	_timber(canvas, art, fx, Vector2(639, 472), Vector2(639, 369), Vector2(6, 0), .49)
	_timber(canvas, art, fx, Vector2(639, 401), Vector2(678, 356), Vector2(3.6, 2.4), .48)
	_timber(canvas, art, fx, Vector2(742, 574), Vector2(742, 351), Vector2(8, 0), .35)
	_buckets(canvas, art, fx, angle, false)
	_face(canvas, art, fx, HUB + DEPTH, angle, .48)
	_timber(canvas, art, fx, HUB, HUB + DEPTH, Vector2(0, 10), .39)
	_buckets(canvas, art, fx, angle, true)
	# The bearing sits on a fixed strut running down to the waterline.
	_restore(canvas, art, [Vector2(692, 480), Vector2(703, 483), Vector2(727, 541),
		Vector2(744, 592), Vector2(731, 593), Vector2(712, 537)])
	_face(canvas, art, fx, HUB, angle, .87)
	_hub(canvas, art, angle)
	_restore(canvas, art, CHUTE)
	_water(canvas, art, fx, now, angle, surge)
	_restore(canvas, art, [Vector2(811, 495), Vector2(848, 466), Vector2(853, 603),
		Vector2(822, 603), Vector2(824, 518)])
	_restore(canvas, art, ROOF)
