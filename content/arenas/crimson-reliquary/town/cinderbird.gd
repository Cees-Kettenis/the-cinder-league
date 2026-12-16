extends RefCounted
## A coal rises from the hearth, takes flight and dissolves over the gate brazier.
const ATLAS = preload("res://content/arenas/crimson-reliquary/town/phoenix.png")
const BODY := Rect2(567, 100, 687, 580)
const SHOULDER := Vector2(992, 467)
const BEAT := .425
const BURST := 8.03
const GOLD := Color("#ffdc63")
const FLAME := Color("#ff6721")
const CORE := Color("#fff9c3")

static func _path(t: float) -> Vector2:
	if t < 1.5:
		return Vector2(151, 633).bezier_interpolate(Vector2(146, 576), Vector2(202, 551), Vector2(230, 488), t / 1.5)
	if t < 4.8:
		return Vector2(230, 488).bezier_interpolate(Vector2(363, 163), Vector2(482, 251), Vector2(672, 376), (t - 1.5) / 3.3)
	return Vector2(672, 376).bezier_interpolate(Vector2(894, 520), Vector2(1088, 109), Vector2(1218, 247), (t - 4.8) / (BURST - 4.8))

static func draw(canvas: CanvasItem, fx: RefCounted, age: float) -> void:
	var t := minf(BURST, age)
	var p := _path(t)
	var spread := smoothstep(1.04, 1.98, t) * (1 - smoothstep(7.63, BURST, t))
	var burn := smoothstep(0, .62, t) * (1 - smoothstep(BURST, BURST + .38, age))
	fx.light(canvas, p, Vector2.ONE * (78 + 176 * spread), Color(1, .24, .035, burn * .68))
	_embers(canvas, fx, age)
	if age >= BURST:
		_scatter(canvas, fx, p, age - BURST)
		return
	if spread < .24:
		canvas.draw_circle(p, 4 * burn * (1 - smoothstep(.06, .24, spread)), CORE, true, -1, true)
	if spread <= .005:
		return
	var beat := (t - 1.49) * TAU / BEAT
	var glide := smoothstep(3.35, 3.84, t) * (1 - smoothstep(4.8, 5.45, t))
	var heading := (_path(t + .04) - _path(t - .04)).angle()
	var pitch := .56 * heading + .18 - .038 * sin(beat) * (1 - glide)
	var size := spread * (.132 + .031 * sin(PI * (t - 1.1) / 7.0))
	var body := Transform2D(pitch, Vector2.ONE * size, 0,
			p + Vector2(0, 3.8 * cos(beat) * (1 - glide) * spread))
	var bank := .43 + .51 * glide + .1 * sin(t * 2.3)
	_tail(canvas, fx, body, t, heading - pitch)
	_wing(canvas, fx, body, beat, bank, glide, -1)
	var corners := PackedVector2Array()
	var uv := PackedVector2Array()
	for corner: Vector2 in [BODY.position, Vector2(BODY.end.x, BODY.position.y),
			BODY.end, Vector2(BODY.position.x, BODY.end.y)]:
		corners.append(body * (corner - SHOULDER))
		uv.append(corner / ATLAS.get_size())
	canvas.draw_polygon(corners, PackedColorArray([Color.WHITE]), uv, ATLAS)
	_wing(canvas, fx, body, beat, bank, glide, 1)
	fx.light(canvas, body * Vector2(-150, 45), Vector2(113, 79) * spread, Color(1, .55, .06, .21))

# Integrate each wing from the shoulder through the wrist to the primaries.
# Depth separates the near and far wing as the phoenix rolls into its glide.
static func _wing(canvas: CanvasItem, fx: RefCounted, body: Transform2D, beat: float,
		bank: float, glide: float, side: int) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var joint := Vector3.ZERO
	var shade := Color.WHITE if side == 1 else Color(1, .69, .53)
	for row in 25:
		var u := row / 24.0
		var stroke := beat - .93 * smoothstep(.15, .96, u)
		var angle := lerpf(.18 + 1.09 * cos(stroke), .12 + .10 * u, glide) - side * bank
		var fold := (1 - glide) * maxf(0, -sin(stroke)) * smoothstep(.1, .75, u)
		var sweep := .28 * maxf(0, -cos(stroke)) * (1 - glide) - .47 * fold
		var direction := Vector3(sweep, -sin(angle), side * cos(angle)).normalized()
		if row == 0:
			joint = -direction * 112
		else:
			joint += direction * 30
		var span := Vector2(joint.x - joint.z * .31, joint.y)
		var y := 720 - row * 30
		for col in 9:
			var x := col * 70
			var offset := Vector2((x - 447) * (1 - fold * .21), 0)
			points.append(body * (span + offset))
			uv.append(Vector2(x, y) / ATLAS.get_size())
			colors.append(shade)
	fx.draw_grid(canvas, ATLAS, points, uv, colors, 9)

# Each trailing section takes the heading of an earlier point on the flight path.
static func _tail(canvas: CanvasItem, fx: RefCounted, body: Transform2D, t: float, yaw: float) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var spine := Vector2(-262, 46)
	var heading := (_path(t + .04) - _path(t - .04)).angle()
	for col in 33:
		var u := col / 32.0
		var when := t - .82 * u
		var bend := (_path(when + .04) - _path(when - .04)).angle() - heading
		var angle := yaw + .72 * bend + u * (.18 * sin(7 * t - 9 * u) + .12 * sin(11 * t - 15 * u))
		if col > 0:
			spine -= Vector2.from_angle(angle) * 34
		for row in 7:
			var y := 744 + 85 * row
			var offset := Vector2(0, (y - 974) * .82).rotated(angle)
			points.append(body * (spine + offset))
			uv.append(Vector2(1248 - col * 39, y) / ATLAS.get_size())
			colors.append(Color(1, 1, 1, 1 - .36 * u))
	fx.draw_grid(canvas, ATLAS, points, uv, colors, 7)

static func _embers(canvas: CanvasItem, fx: RefCounted, age: float) -> void:
	for i in 78:
		var delay := fposmod(age + i * .057, 1.54)
		if age - delay < 0 or age - delay > BURST:
			continue
		var fleck := _path(age - delay) + Vector2(sin(i * 17.0) * 24, 27 + cos(i * 12.0) * 27) * delay
		var alpha := 1 - delay / 1.54
		fx.light(canvas, fleck, Vector2.ONE * 12, Color(FLAME, alpha))
		canvas.draw_circle(fleck, 1.45 * alpha, GOLD, true, -1, true)

static func _scatter(canvas: CanvasItem, fx: RefCounted, p: Vector2, t: float) -> void:
	fx.light(canvas, p, Vector2.ONE * (170 + t * 180), Color(1, .81, .32, exp(-5 * t)))
	for i in 88:
		var v := Vector2.RIGHT.rotated(i * 2.4) * (36 + i * 31 % 167)
		var pos := p + v * (1 - exp(-t * 2)) * .62 + Vector2.DOWN * t * t * 51
		var alpha := 1 - smoothstep(.2, 1.1 + .09 * (i % 10), t)
		fx.light(canvas, pos, Vector2.ONE * 14, Color(FLAME, alpha))
		canvas.draw_line(pos, pos - (v * exp(-t * 2) + Vector2.DOWN * t * 82) * .038, Color(GOLD, alpha), 1.7, true)
