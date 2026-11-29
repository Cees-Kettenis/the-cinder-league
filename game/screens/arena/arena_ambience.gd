extends RefCounted
## Adds motion to features already painted into the arena backdrop.

const BackdropEffects = preload("res://game/screens/backdrop_effects.gd")

var _effects := BackdropEffects.new()
var _design_size := Vector2.ZERO
var _banners: Array = []
var _drapes: Array[Dictionary] = []
var _flames: Array = []
var _lights: Array = []
var _walkways: Array = []
var _smoke: Array = []
var _drips: Array = []

func _init(backdrop_stem: String) -> void:
	# Each arena can place an optional ambience.gd alongside its two backdrop resolutions.
	var path := backdrop_stem.get_base_dir().path_join("ambience.gd")
	if not ResourceLoader.exists(path):
		return
	var layout: Script = load(path)
	var anchors := layout.get_script_constant_map()
	_design_size = anchors.get("DESIGN_SIZE", Vector2.ZERO)
	_banners = anchors.get("BANNERS", [])
	_flames = anchors.get("FLAMES", [])
	_lights = anchors.get("LIGHTS", [])
	_walkways = anchors.get("WALKWAYS", [])
	_smoke = anchors.get("SMOKE", [])
	_drips = anchors.get("DRIPS", [])
	for columns: Array in anchors.get("DRAPES", []):
		var folds := PackedVector3Array(columns)
		var bounds := Rect2(Vector2(folds[0].x, folds[0].y), Vector2.ZERO)
		for fold in folds:
			bounds = bounds.expand(Vector2(fold.x, fold.y)).expand(Vector2(fold.x, fold.z))
		_drapes.append({"folds": folds, "bounds": bounds})

func draw(canvas: CanvasItem, painting: Texture2D, crop: Rect2, output: Vector2, time: float) -> void:
	if _design_size == Vector2.ZERO:
		return
	# Use exactly the crop the stage painted so details follow the fight camera and texture resolution.
	var to_design := _design_size / painting.get_size()
	var visible := Rect2(crop.position * to_design, crop.size * to_design)
	var scale := output / visible.size
	canvas.draw_set_transform(-visible.position * scale, 0.0, scale)
	for index in _walkways.size():
		_draw_walkway(canvas, _walkways[index], visible, time, index)
	for index in _banners.size():
		var cloth: Rect2 = _banners[index]
		if visible.intersects(cloth):
			_effects.draw_banner(canvas, painting, _design_size, cloth, time + index * 1.18, 1.45)
	for index in _drapes.size():
		var drape := _drapes[index]
		if visible.intersects(drape.bounds):
			_effects.draw_drape(canvas, painting, _design_size, drape.folds, time + index * .82)
	for index in _flames.size():
		var fire: Rect2 = _flames[index]
		if visible.grow(fire.size.y * .5).intersects(fire):
			var age := time + index * 2.67
			# Bend the painted flame above its bowl and layer a few translucent embers over it.
			_effects.draw_banner(canvas, painting, _design_size, fire, age * 2.4, .65)
			_effects.draw_fire(canvas, fire, age, false, .65)
	for index in _lights.size():
		var light: Array = _lights[index]
		var center: Vector2 = light[0]
		var extent: Vector2 = light[1]
		var area := Rect2(center - extent * .5, extent)
		if visible.intersects(area):
			var age := time + index * 1.91
			var pulse := .18 + .09 * sin(age * 2.1) + .035 * sin(age * 4.7)
			canvas.draw_texture_rect(_effects.glow, area, false, Color(light[2], pulse))
	for source: Vector2 in _smoke:
		if visible.grow(75).has_point(source):
			_draw_smoke(canvas, source, time)
	for index in _drips.size():
		var endpoints: Array = _drips[index]
		if visible.grow(20).intersects(Rect2(endpoints[0], Vector2.ZERO).expand(endpoints[1]).grow(1.0)):
			_draw_drip(canvas, endpoints[0], endpoints[1], time + index * 1.23)
	canvas.draw_set_transform(Vector2.ZERO)

func _draw_drip(canvas: CanvasItem, source: Vector2, pool: Vector2, time: float) -> void:
	var phase := fposmod(time * .53, 1.0)
	var fall := clampf(phase / .62, 0.0, 1.0)
	if fall < 1.0:
		var drop := source.lerp(pool, fall * fall)
		canvas.draw_line(drop - Vector2(0, 1.0 + fall * 4.0), drop, Color("#b9e6d5", .42 * fall), 1.0, true)
	else:
		var ripple := (phase - .62) / .38
		var arc := PackedVector2Array()
		for step in 21:
			var unit := Vector2.from_angle(float(step) * TAU / 20.0)
			arc.append(pool + unit * Vector2(1.0, .24) * lerpf(2.0, 17.0, ripple))
		canvas.draw_polyline(arc, Color("#a4dcca", .38 * (1.0 - ripple)), .9, true)

func _draw_smoke(canvas: CanvasItem, source: Vector2, time: float) -> void:
	for index in 7:
		var age := fposmod(time * .26 + float(index) / 7.0, 1.0)
		var alpha := smoothstep(.04, .20, age) * (1.0 - smoothstep(.36, .99, age))
		var drift := sin(age * 5.0 + index * 2.39) * age * 12.0
		var center := source + Vector2(drift + age * age * 20.0, -age * 76.0)
		var extent := Vector2(1.0, .8) * lerpf(15.0, 49.0, age)
		canvas.draw_texture_rect(_effects.glow, Rect2(center - extent * .5, extent),
			false, Color("#94818c", alpha * .23))

func _draw_walkway(canvas: CanvasItem, route: Array, visible: Rect2, time: float, index: int) -> void:
	var entry: Vector2 = route[0]
	var exit: Vector2 = route[1]
	var height: float = route[2]
	var bounds := Rect2(entry, Vector2.ZERO).expand(exit).grow(height)
	if not visible.intersects(bounds):
		return
	var travel_time := entry.distance_to(exit) / (height * .63)
	var clock := time + index * 7.17 + 2.9
	var lap := travel_time + 4.0 + index * .7
	var age := fposmod(clock, lap)
	if age >= travel_time:
		return
	var progress := age / travel_time
	var direction := 1.0 if posmod(floori(clock / lap) + index, 2) == 0 else -1.0
	var at := entry.lerp(exit, progress if direction > 0.0 else 1.0 - progress)
	# Fade at the ends of each section of stands, where columns and shadows hide the entrances.
	var opacity := smoothstep(0.0, .16, progress) * (1.0 - smoothstep(.84, 1.0, progress))
	var stride := sin(age * TAU * 1.8)
	var shoulders := at + Vector2(stride * height * .05, -height * (.61 + absf(stride) * .05))
	var ink := Color(route[3], opacity * .94)
	var arm := Vector2(direction * stride * height * .19, height * .35)
	var hips := at - Vector2(0, height * .17)
	# Below the hips the ledge hides the stride, so only the upper body and swinging arm are visible.
	canvas.draw_colored_polygon(PackedVector2Array([
		shoulders - Vector2(height * .18, 0), shoulders + Vector2(height * .18, 0),
		hips + Vector2(height * .14, 0), at + Vector2(height * .11, 0),
		at - Vector2(height * .11, 0), hips - Vector2(height * .14, 0),
	]), ink)
	canvas.draw_line(shoulders + Vector2(height * .12 * direction, height * .08),
		shoulders + Vector2(height * .12 * direction, 0) + arm, ink, height * .12, true)
	var head := shoulders + Vector2(direction * height * .05, -height * .14)
	canvas.draw_circle(head, height * .15, ink, true, -1.0, true)
