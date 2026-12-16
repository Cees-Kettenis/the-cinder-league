extends RefCounted
## Adds motion to features already painted into the arena backdrop.

const BackdropEffects = preload("res://game/screens/backdrop_effects.gd")

var _effects := BackdropEffects.new()
var _design_size := Vector2.ZERO
var _venue: String
var _fronds: Array = []
var _cheer_start := -10.0
var _crowd_energy := 0.0
var _close_finish := false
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
	_venue = backdrop_stem.get_base_dir().get_file()
	_fronds = anchors.get("FRONDS", [])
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

func react(event: Dictionary, now: float) -> void:
	if not event.has("health"):
		return
	var hp := int(event.health[1 - event.side])
	_close_finish = mini(event.health[0], event.health[1]) < 12
	if hp <= 0 or event.get("critical", false) or event.has("yielded") or (hp < 12 and event.damage > 0):
		_cheer_start = now
		_crowd_energy = 1.0 if hp <= 0 or event.has("yielded") else .74

func draw(canvas: CanvasItem, painting: Texture2D, crop: Rect2, output: Vector2, time: float, level: int) -> void:
	if level == 0 or _design_size == Vector2.ZERO:
		return
	# Use exactly the crop the stage painted so details follow the fight camera and texture resolution.
	var to_design := _design_size / painting.get_size()
	var visible := Rect2(crop.position * to_design, crop.size * to_design)
	var scale := output / visible.size
	canvas.draw_set_transform(-visible.position * scale, 0.0, scale)
	var strength := 1.0 if level == 2 else .34
	if level == 2:
		for index in _walkways.size():
			_draw_walkway(canvas, _walkways[index], visible, time, index)
			_cheer(canvas, _walkways[index], time)
	for index in _banners.size():
		var cloth: Rect2 = _banners[index][0]
		if visible.intersects(cloth):
			_effects.draw_banner(canvas, painting, _design_size, cloth, time, _banners[index][1], strength)
	for index in _drapes.size():
		var drape := _drapes[index]
		if visible.intersects(drape.bounds):
			_effects.draw_drape(canvas, painting, _design_size, drape.folds, time, strength)
	for index in _flames.size():
		var fire: Rect2 = _flames[index]
		if visible.grow(fire.size.y * .5).intersects(fire):
			var age := time + index * 2.67
			_effects.draw_fire(canvas, fire, age, false, .65 * strength)
	for index in _lights.size():
		var light: Array = _lights[index]
		var center: Vector2 = light[0]
		var extent: Vector2 = light[1]
		var area := Rect2(center - extent * .5, extent)
		if visible.intersects(area):
			var age := time + index * 1.91
			var pulse := .18 + .09 * sin(age * 2.1) + .035 * sin(age * 4.7)
			canvas.draw_texture_rect(_effects.glow, area, false, Color(light[2], pulse))
	for leaves: Rect2 in _fronds:
		var x := leaves.position.x
		var y := leaves.position.y
		_effects.draw_drape(canvas, painting, _design_size, PackedVector3Array([
			Vector3(x, y, leaves.end.y), Vector3(leaves.get_center().x, y, leaves.end.y),
			Vector3(leaves.end.x, y, leaves.end.y)]), time, strength)
	if level < 2:
		canvas.draw_set_transform(Vector2.ZERO)
		return
	_weather(canvas, time)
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
	if _venue == "iron-court":
		var helmet := at - Vector2(0, height * (.77 + absf(stride) * .05))
		canvas.draw_circle(helmet, height * .23, Color("#667284", opacity), true, -1, true)
		canvas.draw_line(helmet - Vector2(height * .19, 0), helmet + Vector2(height * .19, 0),
			Color("#d2b474", opacity), height * .078, true)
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

func _cheer(canvas: CanvasItem, route: Array, time: float) -> void:
	var age := time - _cheer_start
	var restless := age > 2 and _close_finish
	if age > 2 and not restless:
		return
	var height: float = route[2]
	for i in 7:
		var phase := age - i * .056
		var rise := smoothstep(0, .28, phase) * (1 - smoothstep(.66, 1.5, phase)) * _crowd_energy
		if restless:
			rise = maxf(0, sin(time * 2.4 + i * 4.1)) * .33
		if rise <= .01:
			continue
		var foot: Vector2 = route[0].lerp(route[1], (i + .5) / 7)
		var head := foot - Vector2(0, height * (1.25 + .17 * sin(i + time * 8)) * rise)
		var ink := Color(route[3], minf(1, rise * 2))
		canvas.draw_line(foot, head, ink, height * .29, true)
		canvas.draw_circle(head, height * .16, ink, true, -1, true)
		for side in [-1, 1]:
			canvas.draw_line(foot.lerp(head, .65), head + Vector2(side * .4, -.3) * height * rise, ink, height * .1, true)

func _weather(canvas: CanvasItem, time: float) -> void:
	match _venue:
		"amber-ring":
			var x := fposmod(time * 24, 1640) - 320
			_effects.light(canvas, Vector2(x, 237), Vector2(660, 198), Color("#533d64", .19))
			_effects.motes(canvas, Rect2(0, 181, 1000, 131), time, Color("#ffebac", .6), 43, Vector2(.66, -.16), .59)
			for i in 4:
				var bird := Vector2(fposmod(time * 21 - i * 9, 1360) - 230, 35 + 7 * sin(i * 2.5 + time * .6))
				if bird.x > 470 and bird.x < 596:
					var flap := 1.4 * sin(time * 7 + i)
					canvas.draw_polyline(PackedVector2Array([bird + Vector2(-3, flap), bird, bird + Vector2(3, flap)]), Color("#503948", .75), .7, true)
		"iron-court":
			_court_rain(canvas, time)
		"glass-crucible":
			for i in 3:
				var tint: Color = [Color("#66cfee"), Color("#cf9bfb"), Color("#ffd27a")][i]
				var point := Vector2(490 + 95 * sin(time * .48) + i * 13, 425 + i * 3)
				_effects.light(canvas, point, Vector2(210, 48), Color(tint, .18))
				_effects.shaft(canvas, Vector2(260, 136), point, 37, Color(tint, .08))
			_effects.motes(canvas, Rect2(50, 184, 902, 280), time, Color("#f2baff", .88), 54, Vector2(.11,-.84), 1.1)
		"suncrest-bastion":
			for i in 4:
				_effects.shaft(canvas, Vector2(817, 48), Vector2(244 + i * 109 + 27 * sin(time * .3), 513),
					88, Color("#ffdf85", .14))
			_effects.motes(canvas, Rect2(0, 89, 1000, 394), time, Color("#ffe289", .86), 68, Vector2(.48,.74), .96)
		"crimson-reliquary":
			_effects.light(canvas, Vector2(502, 272), Vector2(489, 372), Color("#cd1637", .11 + .07 * sin(time * 1.6)))
			_effects.motes(canvas, Rect2(0, 60, 1000, 411), time, Color("#dfb6ad", .65), 62, Vector2(.2,.92), 1.1)
			for x in [142, 858]:
				_effects.motes(canvas, Rect2(x - 43, 143, 99, 149), time * 2, Color("#ff8337", .92), 13, Vector2(.24,-1), 1.2)
		"hollowroot-vault":
			for i in 7:
				var mist := Vector2(125 + i * 128 + 87 * sin(time * .27 + i), 364 + 9 * cos(i * 2.2 + time * .58))
				_effects.light(canvas, mist, Vector2(390, 66), Color("#b8ece2", .12))
			for i in 23:
				var at := Vector2(60 + i * 41 + 14 * sin(time * .72 + i), 298 + 48 * sin(i * 4.1 + time * .45))
				var pulse := .5 + .46 * sin(time * 2.2 + i * 7.8)
				_effects.light(canvas, at, Vector2(23, 23), Color("#8dffbe", pulse * .56))
				canvas.draw_circle(at, 1.3, Color("#ebff99", pulse), true, -1, true)
				_effects.light(canvas, Vector2(at.x, 373 + 6 * sin(i + time)), Vector2(17, 4), Color("#a1fff3", pulse * .48))
			_effects.motes(canvas, Rect2(0, 158, 1000, 243), time, Color("#cce7ae", .73), 40, Vector2(.12,.56), .8)

func _court_rain(canvas: CanvasItem, time: float) -> void:
	# Follow the same wind as the square. Stop each streak where it meets the floor.
	for i in 145:
		var depth := fposmod(i * .618, 1.0)
		var floor_y := lerpf(464, _design_size.y, depth)
		var y := fposmod(time * (427 + depth * 206) + i * 157.2, floor_y)
		var x := fposmod(i * 381.7 - y * .14 - time * 9, _design_size.x)
		var tail := Vector2(.14, -1) * (9 + depth * 10)
		canvas.draw_line(Vector2(x, y) + tail, Vector2(x, y), Color(.7, .81, 1, .09 + .09 * depth), 1, true)
	for i in 23:
		var cycle := time * 1.6 + i * .381
		var phase := fposmod(cycle, 1)
		var x := fposmod(i * 337.1 + floorf(cycle) * 787.5, _design_size.x)
		var spot := Vector2(x, 466 + fposmod(i * 81.3, 248))
		var ring := PackedVector2Array()
		for step in 15:
			ring.append(spot + Vector2.from_angle(TAU * step / 14) * Vector2(1, .22) * (2 + phase * 13))
		canvas.draw_polyline(ring, Color(.77, .84, 1, .24 * (1 - phase)), 1, true)

func flash(canvas: CanvasItem, center: Vector2, height: float, tint: Color, alpha: float) -> void:
	if alpha > .001:
		_effects.light(canvas, center, Vector2.ONE * height * 2.7, Color(tint, alpha))
