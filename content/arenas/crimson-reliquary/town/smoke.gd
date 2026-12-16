extends RefCounted
## Crimson Vale's smoke-free cliff plate covers the same area as the top left
## 630 x 268 pixels of the town painting. All three chimneys sit on that plate.
const CLIFFS = preload("res://content/arenas/crimson-reliquary/town/cliffs.png")
const BILLOWS = preload("res://content/arenas/crimson-reliquary/town/smoke.png")
const SIZE := Vector2(630, 268)
const STACKS := [
	{"mouth": Vector2(72, 192), "path": [Vector2(72, 144), Vector2(4, 136), Vector2(-58, 64)],
		"ignition": 1.34, "travel": 6.4, "count": 18, "width": Vector2(32, 106), "opacity": .22},
	{"mouth": Vector2(266, 248), "path": [Vector2(265, 193), Vector2(360, 125), Vector2(440, 82)],
		"ignition": 2.14, "travel": 8.2, "count": 28, "width": Vector2(14, 94), "opacity": .37},
	{"mouth": Vector2(329, 228), "path": [Vector2(334, 151), Vector2(528, 112), Vector2(564, -108)],
		"ignition": 2.8, "travel": 12.0, "count": 39, "width": Vector2(16, 143), "opacity": .43},
]

# Horizontal spans and their heights. Keep the original fortress, bridge and
# roofs, feathering the join outside the edges of the old painted smoke.
const PLATE := [
	[Vector3(0, 93, 66), Vector3(0, 100, 98), Vector3(0, 126, 177),
		Vector3(0, 118, 205), Vector3(0, 110, 224)],
	[Vector3(369, 673, 0), Vector3(356, 649, 27), Vector3(350, 610, 46), Vector3(310, 573, 96),
		Vector3(256, 540, 140), Vector3(222, 480, 173), Vector3(214, 462, 228),
		Vector3(214, 402, 253), Vector3(214, 396, 268)],
]

static func draw(canvas: CanvasItem, fx: RefCounted, now: float, age: float) -> void:
	for strip in PLATE:
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		var colors := PackedColorArray()
		for line: Vector3 in strip:
			var fade: bool = (line.z == strip[0].z and line.z > 0) or line.z == strip.back().z
			for col in 4:
				var x: float = [line.x, line.x + 28, line.y - 28, line.y][col]
				var p := Vector2(x, line.z)
				points.append(p)
				uv.append(Vector2(SIZE.x - absf(SIZE.x - x), p.y) / SIZE)
				var edge := (col == 0 and x > 0) or col == 3
				colors.append(Color(Color.WHITE, 0 if fade or edge else 1))
		fx.draw_grid(canvas, CLIFFS, points, uv, colors, 4)
	for i in STACKS.size():
		_plume(canvas, STACKS[i], now, age, i)

# Derive births from the town clock so opening a shop never resets the plume.
# Older, wider billows go behind the new smoke. Each fades before it is retired.
static func _plume(canvas: CanvasItem, stack: Dictionary, now: float, age: float, index: int) -> void:
	var mouth: Vector2 = stack.mouth
	var path: Array = stack.path
	var count: int = stack.count
	var time: float = now / stack.travel * count + index * 3.71
	var atlas := BILLOWS.get_size() * .5
	for i in range(count - 1, -1, -1):
		var birth := floori(time) - i
		var t := (time - birth) / count
		var seed := birth * 4.17 + index * 2.36
		var center := mouth.bezier_interpolate(path[0], path[1], path[2], t)
		# A gust travels through neighbours together, with smaller eddies
		# rolling away at the edges. Keep the column narrow at the opening.
		var rise := smoothstep(.015, .36, t)
		var gust: float = now * .91 - t * stack.travel * 1.26
		var swell := .21 * sin(gust * 1.39) + .09 * cos(3 * gust)
		var width := lerpf(stack.width.x, stack.width.y, t * (1.30 - .30 * t))
		width *= 1 + rise * swell
		var drift := Vector2(.15 * sin(gust), .13 * cos(gust * 1.71))
		drift += Vector2(.18 * sin(seed + t * 3), .14 * cos(seed + 4 * t))
		center += drift * width * rise
		var extent := Vector2(1 + .16 * sin(seed), 1.11 + .17 * cos(seed + 2 * t)) * width
		# Open the plume above the rim so a wider billow cannot be sliced
		# flat against the cliff beside the mouth.
		center.y = minf(center.y, mouth.y - extent.y * .5 + maxf(0, 7 - t * 110))
		var box := Rect2(center - extent * .5, extent)
		var visible := box.intersection(Rect2(0, 0, SIZE.x + 100, mouth.y))
		if not visible.has_area():
			continue
		var cell := Vector2(posmod(birth, 2), posmod(floori(birth * .5), 2))
		var source := Rect2((cell + (visible.position - box.position) / extent) * atlas,
			visible.size / extent * atlas)
		var pulse: float = age - stack.ignition - t * stack.travel
		var heat := smoothstep(0, .7, pulse) * (1 - smoothstep(2, 4, pulse))
		var light := .95 + .52 * (1 - smoothstep(0, .31, t)) + .065 * sin(seed)
		var alpha: float = stack.opacity * smoothstep(0, .76, t * count) * (1 - smoothstep(.52, 1, t))
		canvas.draw_texture_rect_region(BILLOWS, visible, source,
			Color(light + .85 * heat, light * .83 + .19 * heat, light * .80 - .25 * heat, alpha))
