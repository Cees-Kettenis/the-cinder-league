extends RefCounted
## The stone sentinels use the plumage, paws and gold leaf of the Dawn Gate painting.
const DESIGN := Vector2(1536, 1024)
const PIVOT := Vector2(1234, 318)
const BODY := [
	Vector2(1212, 330), Vector2(1217, 320), Vector2(1233, 302), Vector2(1235, 286),
	Vector2(1241, 278), Vector2(1237, 272), Vector2(1246, 276), Vector2(1245, 272),
	Vector2(1250, 276), Vector2(1260, 282), Vector2(1260, 285), Vector2(1256, 284),
	Vector2(1258, 290), Vector2(1253, 287), Vector2(1254, 295), Vector2(1261, 309),
	Vector2(1258, 321), Vector2(1246, 330), Vector2(1230, 336), Vector2(1218, 338)]
const WING := [
	Vector2(1236, 314), Vector2(1234, 301), Vector2(1224, 299), Vector2(1223, 288),
	Vector2(1215, 283), Vector2(1203, 278), Vector2(1187, 267), Vector2(1189, 272),
	Vector2(1194, 276), Vector2(1187, 275), Vector2(1192, 282), Vector2(1188, 282),
	Vector2(1196, 289), Vector2(1190, 289), Vector2(1199, 295), Vector2(1192, 294),
	Vector2(1201, 300), Vector2(1196, 300), Vector2(1206, 305), Vector2(1198, 306),
	Vector2(1209, 308), Vector2(1202, 313), Vector2(1213, 312), Vector2(1209, 316),
	Vector2(1217, 315), Vector2(1214, 319), Vector2(1228, 318)]
const FORE := [Vector2(1234, 315), Vector2(1242, 310), Vector2(1247, 315), Vector2(1244, 324),
	Vector2(1247, 338), Vector2(1251, 342), Vector2(1244, 344), Vector2(1235, 326)]
const HIND := [Vector2(1206, 335), Vector2(1211, 326), Vector2(1220, 325), Vector2(1224, 334),
	Vector2(1217, 345), Vector2(1225, 346), Vector2(1207, 350), Vector2(1209, 345)]
const TAIL := [Vector2(1212, 331), Vector2(1206, 344), Vector2(1202, 357), Vector2(1197, 366),
	Vector2(1190, 368), Vector2(1186, 362), Vector2(1189, 355), Vector2(1192, 355),
	Vector2(1190, 361), Vector2(1193, 364), Vector2(1198, 359), Vector2(1200, 344), Vector2(1204, 335)]
# Leave the stone caps and rays of the arch in front of the sky.
# Each strip is bounded by the sky, the sun rays and the diagonal ledges.
# Values are left edge, right edge, height and opacity.
const WEST := [
	Vector4(1166, 1269, 245, 0), Vector4(1166, 1269, 265, 1),
	Vector4(1176, 1274, 286, 1), Vector4(1183, 1276, 317, 1),
	Vector4(1183, 1265, 341, 1), Vector4(1182, 1199, 353, 1),
	Vector4(1177, 1199, 365, 1), Vector4(1177, 1198, 371, 1)]
const EAST := [
	Vector4(1434, 1550, 181, 0), Vector4(1435, 1550, 205, 1),
	Vector4(1436, 1550, 253, 1), Vector4(1447, 1550, 279, 1),
	Vector4(1461, 1550, 294, 1), Vector4(1469, 1550, 313, 1)]
const CYPRESS := [Vector2(1120, 321), Vector2(1126, 350), Vector2(1129, 366), Vector2(1137, 400),
	Vector2(1137, 431), Vector2(1108, 432), Vector2(1105, 396), Vector2(1112, 356)]
const PERCHES := [Vector2(1234, 318), Vector2(1488, 274)]

static func draw(canvas: CanvasItem, painting: Texture2D, fx: RefCounted, t: float) -> void:
	for i in 2:
		var age := t - i * .56
		if age < 0 or age >= 10.4:
			continue
		var u := clampf((age - 1) / 8.68, 0, 1)
		var shimmer := exp(-absf(age - .96) * 5) + exp(-absf(age - 9.68) * 5)
		var perch: Vector2 = PERCHES[i]
		if u > 0 and u < 1:
			_sky(canvas, painting, fx, i)
			_fly(canvas, painting, fx, perch, i, u, age)
		fx.light(canvas, perch, Vector2.ONE * 158, Color(1, .81, .39, shimmer))
		fx.light(canvas, perch, Vector2.ONE * 87, Color(1, .98, .78, shimmer))
		for j in 26:
			var v := (age - (.68 if age < 6 else 9.13) - .4 * fposmod(j * .618, 1)) / 1.28
			if v > 0 and v < 1:
				var p := perch + Vector2((32 + 55 * v) * sin(2.3 * j), 25 * cos(j) - 55 * v + 141 * v * v)
				fx.light(canvas, p, Vector2.ONE * 11, Color(1, .77, .31, sin(v * PI)))
				canvas.draw_circle(p, 1.55, Color(1, .96, .68, sin(v * PI)))

static func _sky(canvas: CanvasItem, painting: Texture2D, fx: RefCounted, side: int) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	for row: Vector4 in WEST if side == 0 else EAST:
		for col in 5:
			var feather := minf((row.y - row.x) * .29, maxf(3, (341 - row.z) * .21))
			var x: float = [row.x, row.x + feather, (row.x + row.y) * .5, row.y - feather, row.y][col]
			var y := row.z
			if side == 1:
				y -= .12 * (x - 1469) * smoothstep(279, 313, row.z)
			elif row.z == 353:
				y -= (x - 1199) * .13
			var opacity := row.w
			if col == 0 or (col == 4 and side == 0 and row.z <= 317):
				opacity = 0
			points.append(Vector2(x, y))
			var sample_x: float = (1142 if side == 0 else 1221) + (x - PERCHES[side].x) * .51
			var sample_y := 274 + (y - 300) * .49 if side == 0 else 217 + (y - 250) * .57
			uv.append(Vector2(sample_x, sample_y) / DESIGN)
			colors.append(Color(Color.WHITE, opacity))
	fx.draw_grid(canvas, painting, points, uv, colors, 5)
	if side == 1:
		points.clear()
		uv.clear()
		for p: Vector2 in CYPRESS:
			points.append(Vector2(1484, 191) + (p - Vector2(1120, 321)) * Vector2(1, 1.095))
			uv.append(p / DESIGN)
		canvas.draw_polygon(points, PackedColorArray([Color.WHITE]), uv, painting)
		var tail := PackedVector2Array([Vector2(1520, 285), Vector2(1536, 291), Vector2(1536, 331), Vector2(1524, 305)])
		uv.clear()
		for p in tail:
			uv.append((p - Vector2(383, 14)) / DESIGN)
		canvas.draw_polygon(tail, PackedColorArray([Color.WHITE]), uv, painting)

static func _fly(canvas: CanvasItem, painting: Texture2D, fx: RefCounted, perch: Vector2,
		i: int, u: float, age: float) -> void:
	var distance := sin(PI * u)
	var air := smoothstep(0, .095, minf(u, 1 - u))
	var turn := .10 if i == 0 else .9
	var far_turn := .51 if i == 0 else .48
	var facing := 1.0 if (i == 0 and (u < turn or u > far_turn)) or (i == 1 and u > far_turn and u < turn) else -1.0
	var bank := minf(absf(u - turn), absf(u - far_turn))
	var angle := 1 - .79 * (1 - smoothstep(0, .042, bank))
	var beat := (age - 1) * TAU / .566
	var pos := perch.lerp(Vector2(680 + i * 123, 143 + i * 42), distance * distance)
	pos.x += (119 if i == 0 else -102) * sin(TAU * u)
	pos.y -= 132 * sin(distance * PI) + air * (5.5 * sin(beat + .42) + 26 * sin(u * TAU + i))
	var size := (1 + .17 * i) * (1 - .63 * distance)
	var scale := Vector2(size * facing * angle, size)
	var tilt := air * (.51 + .08 * sin(beat - .82)) + .18 * sin(TAU * u)
	var body := Transform2D(0, scale, 0, pos) * Transform2D(tilt, -PIVOT.rotated(tilt))
	var light := Color.WHITE.lerp(Color("#e5d4cf"), distance * .48)
	var flap := air * (.12 - 1.29 * (.5 - .5 * cos(beat)))
	_part(canvas, painting, WING, body, Vector2(1235, 309), flap + .35 * air, light.darkened(.29))
	_part(canvas, painting, TAIL, body, Vector2(1208, 333), air * (.32 + .24 * sin(beat - 1.3)), light)
	_part(canvas, painting, FORE, body, Vector2(1234, 316), -air * 1.47, light.darkened(.26))
	_part(canvas, painting, BODY, body, PIVOT, 0, light)
	_part(canvas, painting, HIND, body, Vector2(1217, 328), air * .62, light)
	_part(canvas, painting, FORE, body, Vector2(1239, 318), -air * 1.06, light)
	_part(canvas, painting, WING, body, Vector2(1235, 309), flap, light)
	fx.light(canvas, pos, Vector2.ONE * 92 * size, Color(1, .76, .28, .26))

static func _part(canvas: CanvasItem, painting: Texture2D, shape: Array, body: Transform2D,
		hinge: Vector2, angle: float, tint: Color) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for p: Vector2 in shape:
		points.append(body * (hinge + (p - hinge).rotated(angle)))
		uv.append(p / DESIGN)
	canvas.draw_polygon(points, PackedColorArray([tint]), uv, painting)
