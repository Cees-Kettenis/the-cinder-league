extends RefCounted
## The painted pulley slides along the fixed ropes. The four slings and cargo
## swing together around the hook, independently of the operator and scenery.
const DESIGN := Vector2(1536, 1024)
const HOOK := Vector2(909, 244)
const PULLEY := [Vector2(899, 218), Vector2(904, 211), Vector2(914, 211), Vector2(919, 222),
	Vector2(916, 232), Vector2(912, 235), Vector2(913, 244), Vector2(904, 244), Vector2(906, 235), Vector2(899, 229)]
const LOAD := [Vector2(865, 316), Vector2(891, 309), Vector2(893, 295), Vector2(920, 291),
	Vector2(937, 296), Vector2(939, 309), Vector2(952, 319), Vector2(953, 346),
	Vector2(957, 354), Vector2(906, 361), Vector2(863, 350)]

static func draw(canvas: CanvasItem, art: Texture2D, fx: RefCounted, now: float, age: float) -> void:
	var lift := smoothstep(.34, 2.32, age)
	var fall := clampf((age - 2.38) / .66, 0, 1)
	var caught := maxf(0, age - 3.04)
	var return_load := smoothstep(4.6, 8.26, age)
	var drop := -27 * lift + 69 * fall * fall - 42 * return_load
	drop -= 12 * sin(caught * 12) * exp(-caught * 2.5)
	# The hanging load keeps its phase through the lift, catch and recovery.
	var swing := .047 * sin(now * 1.51) + .013 * sin(now * 2.13 + .72)
	swing += .058 * sin(lift * TAU) + .21 * sin(caught * 4.8) * exp(-caught * .72)
	var hook := HOOK + Vector2(0, drop)
	var fade := smoothstep(0, .32, age) * (1 - smoothstep(8.4, 9, age))
	_valley(canvas, art, fx)
	for side: int in [-1, 1]:
		_rope(canvas, Vector2(909 + side * 6, 170), hook + Vector2(side * 6, -19))
	_piece(canvas, art, PULLEY, HOOK, hook, 0.0)
	for anchor: Vector2 in [Vector2(868, 317), Vector2(889, 314), Vector2(935, 312), Vector2(951, 321)]:
		_rope(canvas, hook, hook + (anchor - HOOK).rotated(swing))
	_piece(canvas, art, LOAD, HOOK, hook, swing)
	if age < 0:
		return
	_operator(canvas, art, fx, age, lift, return_load)
	for i in 10:
		var spoke := Vector2.RIGHT.rotated(i * TAU / 10 + drop * .043) * Vector2(17, 20)
		canvas.draw_line(Vector2(702, 318) + spoke * .74, Vector2(702, 318) + spoke,
			Color("#e49e68", fade * .48), 1.4, true)

# Move the painted operator within a fixed perimeter. The mesh covers his
# entire original pose even as he leans back when the load catches.
static func _operator(canvas: CanvasItem, art: Texture2D, fx: RefCounted, age: float,
		lift: float, recovery: float) -> void:
	var brace := smoothstep(2.93, 3.15, age) * (1 - smoothstep(3.38, 4.57, age))
	var pull := sin(lift * TAU * 2) + sin(recovery * TAU * 4)
	var effort := .48 * pull - brace
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for row in 11:
		for col in 11:
			var p := Vector2(634 + col * 4, 264 + row * 3)
			var weight := smoothstep(0, 12, minf(p.x - 634, 674 - p.x))
			weight *= smoothstep(264, 273, p.y) * (1 - smoothstep(282, 294, p.y))
			# Keep motion along the vertical pier behind his head. Only the
			# shoulder rocks sideways, below the arch and clear of the rail.
			var shoulder := smoothstep(276, 282, p.y) * (1 - smoothstep(646, 656, p.x))
			points.append(p + Vector2(1.9 * shoulder, 2.1) * effort * weight)
			uv.append(p / DESIGN)
	fx.draw_grid(canvas, art, points, uv, PackedColorArray([Color.WHITE]), 11)

static func _rope(canvas: CanvasItem, a: Vector2, b: Vector2) -> void:
	canvas.draw_line(a, b, Color("#240f16"), 2.4, true)
	canvas.draw_dashed_line(a + Vector2(.7, 0), b + Vector2(.7, 0), Color("#79413a"), .64, 2.2, true)

static func _piece(canvas: CanvasItem, art: Texture2D, outline: Array, pivot: Vector2, at: Vector2, turn: float) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for p: Vector2 in outline:
		uv.append(p / DESIGN)
		points.append(at + (p - pivot).rotated(turn))
	canvas.draw_polygon(points, PackedColorArray([Color.WHITE]), uv, art)

# Fill only the area behind the original load, blending the two adjacent rock
# faces. The edges follow the slings to leave the distant arches visible.
static func _valley(canvas: CanvasItem, art: Texture2D, fx: RefCounted) -> void:
	for side in 3:
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		var colors := PackedColorArray()
		for row in 25:
			var y := 174.0 + row * 8
			var width := 20 + 36 * clampf((y - 242) / 61, 0, 1)
			for col in 17:
				var u := col / 16.0
				var x := 909 + width * (2 * u - 1)
				# Continue the viaduct using its next two arches at the same scale.
				var source := Vector2(834 + absf(fposmod(x - 874, 48) - 24), y - (x - 860) * .21)
				if side == 1:
					source = Vector2(1042 + clampf(x - 890, 0, 74), y - 28 - .13 * (x - 891))
				if side == 2:
					source = Vector2(860 + absf(fposmod(x - 860, 58) - 29), y - (x - 906) * .16)
				points.append(Vector2(x, y))
				uv.append(source / DESIGN)
				var alpha := smoothstep(0, 7, minf(u, 1 - u) * width * 2) * smoothstep(0, 8, minf(y - 174, 366 - y))
				if side != 2:
					alpha *= smoothstep(220, 243, y)
				if side == 2:
					alpha *= 1 - smoothstep(241, 276, y)
				elif side == 1:
					alpha *= smoothstep(.33, .59, u) * (1 - smoothstep(324, 355, y))
				colors.append(Color(Color.WHITE, alpha))
		fx.draw_grid(canvas, art, points, uv, colors, 17)
