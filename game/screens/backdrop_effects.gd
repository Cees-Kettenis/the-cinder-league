extends RefCounted
## Ambient details shared by towns and arenas.

const MESH_COLUMNS := 10
const MESH_ROWS := 12

var glow: GradientTexture2D

func _init() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, .45, 1.0])
	gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, .40), Color(1, 1, 1, 0)])
	glow = GradientTexture2D.new()
	glow.gradient = gradient
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(.5, .5)
	glow.fill_to = Vector2(1.0, .5)
	glow.width = 64
	glow.height = 64

static func draw_rook(canvas: CanvasItem, at: Vector2, span: float, flap: float, ink: Color, facing := 1.0) -> void:
	canvas.draw_line(at + Vector2(-3 * facing, 1), at + Vector2(2 * facing, -.7), ink, 1.65, true)
	for side in [-1, 1]:
		var elbow := at + Vector2(side * span * .48, -1.6 + flap * 2)
		var tip := at + Vector2(side * span - 1.4 * facing, span * flap - .6)
		canvas.draw_primitive(PackedVector2Array([at, elbow, tip, elbow + Vector2(0, 1.25)]),
			PackedColorArray([ink]), PackedVector2Array())

# A gust crosses the scene before the lighter fabric settles. Use the same
# clock for adjoining flags, smoke and foliage.
static func wind(time: float, x: float) -> float:
	var t := time - x * .002
	return (.53 + .28 * sin(t * .67) + .19 * sin(t * 1.09)) * (.72 * sin(t * 1.68) + .28 * sin(t * 2.73))

# A travelling ripple follows the diagonal pennant. Ease it out in the narrow
# strip of sky on each side, with no displacement at the pole or the outer rim.
func draw_pennant(canvas: CanvasItem, painting: Texture2D, root: Vector2, tip: Vector2,
		now: float, strength: float, design: Vector2) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var span := absf(tip.x - root.x)
	var small := span < 14
	var steps := 5 if small else 14
	var gust := .63 + .34 * wind(now, root.x)
	for row in 7:
		var v := (row - 3) / 3.0
		for col in steps + 1:
			var u := float(col) / steps
			var center := root.lerp(tip, u * 1.12)
			var point := center + Vector2(0, v * clampf(span * .31, 4, 13))
			var wave := now * 4.7 - u * 7.5 + root.x * .017
			var free := smoothstep(0, .88, u) * (1 - smoothstep(.85, 1, u))
			var weight := free * (1 - v * v) * gust * strength
			var rise := sin(wave) + .28 * sin(wave * 1.6 + 1.1)
			points.append(point + Vector2(.012 * cos(wave), .11 * rise) * span * weight)
			uv.append(point / design)
			var shade := 1 + .16 * weight * cos(wave)
			colors.append(Color(shade, shade, shade))
	draw_grid(canvas, painting, points, uv, colors, steps + 1)

# The banner is painted into the wall. Carry a narrow strip of background
# with the hem so it can move without exposing a second, stationary edge.
# A positive notch cuts a swallowtail. A negative one forms a pointed pennant.
func draw_banner(canvas: CanvasItem, painting: Texture2D, design: Vector2,
		box: Rect2, time: float, notch: float, strength: float) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var pad := clampf(box.size.x * .16, 2.5, 10)
	var t := time - box.position.x * .002
	var stride := MESH_COLUMNS + 3
	for row in MESH_ROWS + 2:
		var v := minf(1, float(row) / MESH_ROWS)
		var sway := wind(time - v * .68, box.position.x)
		var gust := .56 + .28 * sin(t * .9) + .16 * cos(t * .53)
		for col in stride:
			var u := clampf(float(col - 1) / MESH_COLUMNS, 0, 1)
			var tip := 1.0 - absf(2.0 * u - 1.0)
			var length := box.size.y - (notch * tip if notch > 0 else -notch * (1.0 - tip))
			var base := box.position + Vector2(u * box.size.x, v * length)
			var rim := col == 0 or col == stride - 1 or row == MESH_ROWS + 1
			if col == 0 or col == stride - 1:
				base.x += -pad if col == 0 else pad
			if row == MESH_ROWS + 1:
				base.y += pad
			var fold := u * TAU * 1.42 - v * 2.4 + t * 1.52 + sway * .75
			var free := 0.0 if rim else strength * v * (1.3 - .3 * v)
			var offset := Vector2(sway + .28 * gust * sin(fold), -.26 * absf(sway) + .19 * gust * cos(fold))
			var shade := 1.0 + free * gust * (.094 * cos(fold) - .027 * sin(fold * 2.0))
			points.append(base + offset * pad * .38 * free)
			uv.append(base / design)
			colors.append(Color(shade, shade, shade))
	draw_grid(canvas, painting, points, uv, colors, stride)

func draw_drape(canvas: CanvasItem, painting: Texture2D, design_size: Vector2,
		folds: PackedVector3Array, time: float, strength: float) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var left := folds[0].x
	var width := folds[-1].x - left
	for row in MESH_ROWS + 1:
		var v := float(row) / MESH_ROWS
		for fold in folds:
			var u := (fold.x - left) / width
			var base := Vector2(fold.x, lerpf(fold.y, fold.z, v))
			var weight := sin(u * PI) * sin(v * PI) * strength
			var wave := wind(time - u * .6 - v * .3, left)
			var shade := 1.0 + (.045 * sin(time * 1.7 - u * 5.0 - v) + wave * .04) * weight
			points.append(base + Vector2(.36, 1.0) * minf(2.6, (fold.z - fold.y) * .09) * wave * weight)
			uv.append(base / design_size)
			colors.append(Color(shade, shade, shade))
	draw_grid(canvas, painting, points, uv, colors, folds.size())

var _grids := {}

func draw_grid(canvas: CanvasItem, painting: Texture2D, points: PackedVector2Array,
		uv: PackedVector2Array, colors: PackedColorArray, stride: int) -> void:
	var key := Vector2i(stride, points.size())
	if not _grids.has(key):
		var indices := PackedInt32Array()
		for row in points.size() / stride - 1:
			for col in stride - 1:
				var a := row * stride + col
				indices.append_array(PackedInt32Array([a, a + 1, a + stride, a + 1, a + stride + 1, a + stride]))
		_grids[key] = indices
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), _grids[key], points, colors,
		uv, PackedInt32Array(), PackedFloat32Array(), painting.get_rid())

func light(canvas: CanvasItem, center: Vector2, extent: Vector2, color: Color) -> void:
	canvas.draw_texture_rect(glow, Rect2(center - extent * .5, extent), false, color)

func motes(canvas: CanvasItem, area: Rect2, time: float, color: Color, count: int, drift: Vector2, radius: float) -> void:
	for i in count:
		var age := fposmod(i * .38196 + time * (.072 + .011 * (i % 5)), 1)
		var at := Vector2(fposmod(i * .718 + age * drift.x, 1), fposmod(i * .429 + age * drift.y, 1))
		at.x += .025 * sin(time * .88 + i)
		var fade := sin(age * PI) * smoothstep(0, .13, minf(at.x, 1 - at.x)) * smoothstep(0, .13, minf(at.y, 1 - at.y))
		var size := radius * (1.0 + .33 * sin(i * 3.1 + time))
		var point := area.position + at * area.size
		light(canvas, point, Vector2.ONE * size * 6, Color(color, color.a * fade * .38))
		canvas.draw_circle(point, size, Color(color, color.a * fade), true, -1, true)

func shaft(canvas: CanvasItem, source: Vector2, end: Vector2, width: float, color: Color) -> void:
	var clear := Color(color, 0)
	var edge := Vector2(width, 0)
	for sign_x in [-1, 1]:
		canvas.draw_primitive(PackedVector2Array([source, source + edge * .35 * sign_x, end + edge * sign_x, end]),
			PackedColorArray([color, clear, clear, Color(color, color.a * .14)]), PackedVector2Array())

# Keep the rim fixed and move the painted white core along with the added sparks.
func draw_brazier(canvas: CanvasItem, painting: Texture2D, design_size: Vector2, box: Rect2,
		time: float, strength: float) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for row in 7:
		var v := row / 6.0
		var sway := 2.4 * sin(time * 7 + v * 4) + sin(time * 13 + v * 6)
		for col in 7:
			var u := col / 6.0
			var point := box.position + box.size * Vector2(u, v)
			var weight := sin(PI * u) * sin(PI * v) * strength
			var rise := 2.6 * sin(time * 9 + u * 5) + sin(time * 16)
			points.append(point + Vector2(sway, rise) * weight)
			uv.append(point / design_size)
	draw_grid(canvas, painting, points, uv, PackedColorArray([Color.WHITE]), 7)
	draw_fire(canvas, box, time, false, strength * .58)

func draw_fire(canvas: CanvasItem, box: Rect2, time: float, forge: bool = false,
		intensity: float = 1.0) -> void:
	var hearth := box.position + box.size * Vector2(.53, .92)
	var flicker := .70 + .17 * sin(time * 10.7) + .13 * sin(time * 17.3)
	var light_size := box.size * Vector2(1.22, 1.36)
	canvas.draw_texture_rect(glow, Rect2(hearth - light_size * Vector2(.5, .78), light_size),
		false, Color("#ffac4e", .20 * flicker * intensity))
	var tongues := 5 if forge else 3
	for index in tongues:
		var phase := fposmod(time * (1.35 + index * .17) + index * .381, 1.0)
		var alpha := smoothstep(0.0, .18, phase) * (1.0 - smoothstep(.52, 1.0, phase))
		var offset := float(index) / (tongues - 1) - .5
		var root := hearth + Vector2(offset * box.size.x * .56, -float(index % 2) * box.size.y * .048)
		var length := box.size.y * lerpf(.24, .83, phase) * (1.0 - absf(offset) * .49)
		var width := box.size.x * (.14 if forge else .21) * (1.0 - phase * .34)
		_draw_flame_tongue(canvas, root, length, width, time * 6.2 + index * 2.17, alpha * intensity)
	for index in (5 if forge else 2):
		var phase := fposmod(time * (.59 + index * .073) + index * .393, 1.0)
		var alpha := smoothstep(.10, .24, phase) * (1.0 - smoothstep(.60, 1.0, phase))
		var drift := sin(index * 2.5 + time * 1.6) * box.size.x * (.09 + .14 * phase)
		var point := hearth + Vector2(drift, -box.size.y * (.35 + .88 * phase))
		canvas.draw_circle(point, lerpf(1.14, .45, phase), Color("#ffc267", alpha * .74 * intensity), true)

func _draw_flame_tongue(canvas: CanvasItem, root: Vector2, height: float, width: float, time: float, alpha: float) -> void:
	var past := root
	var past_width := width * .35
	var past_core := Color("#ffce62", .55 * alpha)
	var rim := Color("#fd6432", 0.0)
	# Soft edges and a taper keep the flame attached to the same ember bed as it rises.
	for segment in range(1, 7):
		var t := float(segment) / 6.0
		var drift := sin(time - t * 4.7) * width * .70 * t
		var center := root + Vector2(drift, -height * t)
		var spread := width * (.35 + .65 * sin(t * PI)) * (1.0 - t)
		var core := Color(Color("#ffed9a").lerp(Color("#ff7026"), t), alpha * .69 * (1.0 - t * t))
		canvas.draw_primitive(PackedVector2Array([past - Vector2(past_width, 0), past, center, center - Vector2(spread, 0)]),
			PackedColorArray([rim, past_core, core, rim]), PackedVector2Array())
		canvas.draw_primitive(PackedVector2Array([past, past + Vector2(past_width, 0), center + Vector2(spread, 0), center]),
			PackedColorArray([past_core, rim, rim, core]), PackedVector2Array())
		past = center
		past_width = spread
		past_core = core
