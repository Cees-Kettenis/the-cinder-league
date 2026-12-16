extends RefCounted
## Project the combat painting behind the town's open doors and portcullis.
const Content = preload("res://game/catalog/content_catalog.gd")
const Effects = preload("res://game/screens/backdrop_effects.gd")

var painting: Texture2D
var _layers: Array[Dictionary] = []
var _banners: Array = []
var _fires: Array[Rect2] = []
var _lights: Array = []
var _projection: Rect2

func _init(venue: int) -> void:
	var stem: String = Content.arena(venue).backdrop
	var script := stem.get_base_dir().path_join("ambience.gd")
	if not ResourceLoader.exists(script):
		return
	var layout: Dictionary = load(script).get_script_constant_map()
	if not layout.has("GATE"):
		return
	painting = load(stem + "-compact.webp")
	var gate: Dictionary = layout.GATE
	_projection = gate.projection
	var haze: Color = gate.haze
	var opening := PackedVector2Array(gate.opening)
	for gap in gate.get("grille", []):
		# Overlap the bars by half a pixel to cover the original sky at either resolution.
		for pane in Geometry2D.offset_polygon(PackedVector2Array(gap), .5, Geometry2D.JOIN_MITER):
			_add_layer(pane, gate.fade, haze)
	# Split at the threshold so only the near strip of floor blends into the steps.
	var fade: Vector2 = gate.fade
	for bounds in [Rect2(0, 0, 1536, fade.x), Rect2(0, fade.x, 1536, 1024 - fade.x)]:
		var strip := PackedVector2Array([bounds.position, Vector2(bounds.end.x, bounds.position.y),
			bounds.end, Vector2(bounds.position.x, bounds.end.y)])
		for points in Geometry2D.intersect_polygons(opening, strip):
			_add_layer(points, fade, haze)
	# Only animate details that clear the doorposts and the teeth of the portcullis.
	var scale: Vector2 = _projection.size / layout.DESIGN_SIZE
	for flame: Rect2 in layout.get("FLAMES", []):
		var box := Rect2(_projection.position + flame.position * scale, flame.size * scale)
		if _inside(opening, box.grow(1)):
			_fires.append(box)
	for lamp in layout.get("LIGHTS", []):
		var center: Vector2 = _projection.position + lamp[0] * scale
		if Geometry2D.is_point_in_polygon(center, opening):
			_lights.append([center, lamp[1] * scale, lamp[2]])
	for banner in layout.get("BANNERS", []):
		var cloth: Rect2 = banner[0]
		var box := Rect2(cloth.position * scale, cloth.size * scale)
		if _inside(opening, Rect2(_projection.position + box.position, box.size).grow(3)):
			_banners.append([box, banner[1] * scale.y])

func _add_layer(points: PackedVector2Array, fade: Vector2, haze: Color) -> void:
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var mist := PackedColorArray()
	for point in points:
		var alpha := 1 - smoothstep(fade.x, fade.y, point.y)
		var light := smoothstep(fade.x - 32, fade.x, point.y)
		uv.append((point - _projection.position) / _projection.size)
		colors.append(Color(Color.WHITE, alpha))
		mist.append(Color(haze, (haze.a + .16 * light) * alpha))
	_layers.append({"points": points, "uv": uv, "colors": colors, "mist": mist})

static func _inside(opening: PackedVector2Array, box: Rect2) -> bool:
	for corner in [box.position, box.end, Vector2(box.position.x, box.end.y), Vector2(box.end.x, box.position.y)]:
		if not Geometry2D.is_point_in_polygon(corner, opening):
			return false
	return true

func draw(canvas: CanvasItem, art: Rect2, now: float, level: int, effects: Effects) -> void:
	if painting == null:
		return
	var scale := Vector2.ONE * art.size.x / 1536
	canvas.draw_set_transform(art.position, 0, scale)
	for layer in _layers:
		canvas.draw_polygon(layer.points, layer.colors, layer.uv, painting)
	if level > 0:
		var strength := .85 if level == 2 else .25
		canvas.draw_set_transform(art.position + _projection.position * scale, 0, scale)
		for cloth in _banners:
			effects.draw_banner(canvas, painting, _projection.size, cloth[0], now, cloth[1], strength)
		canvas.draw_set_transform(art.position, 0, scale)
		for box in _fires:
			effects.draw_fire(canvas, box, now + box.position.x, false, strength)
		for lamp in _lights:
			var pulse := .23 + .12 * sin(now * 2.1 + lamp[0].x)
			effects.light(canvas, lamp[0], lamp[1], Color(lamp[2], strength * pulse))
	for layer in _layers:
		canvas.draw_polygon(layer.points, layer.mist)
	canvas.draw_set_transform(Vector2.ZERO)
