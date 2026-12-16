extends RefCounted
## The Glasswright's wards, in town painting coordinates.
const Champion = preload("res://content/arenas/glass-crucible/champion/champion.gd")
const Data = preload("res://game/catalog/data.gd")
const Effects = preload("res://game/screens/backdrop_effects.gd")
const PROJECTILES = preload("res://content/spells/shared/projectiles.png")
const Workshop = preload("res://content/arenas/glass-crucible/town/workshops.gd")
const BUTTERFLY = preload("res://content/arenas/glass-crucible/town/butterfly.webp")
const EVENTS := ["eruption", "glasswing", "inspection"]
const WARD_START := 2.45
const VENT := Vector2(1241, 107)
const RELEASE := .74
const IMPACT := 3.05
const ARC_HEIGHT := 414.0
const VIOLET := Color("#c080ff")
# Foreground silhouettes where the rock passes behind the hanging glass.
const CORD := [
	Vector2(777, 96), Vector2(875, 121), Vector2(968, 159), Vector2(1048, 189),
	Vector2(1100, 207), Vector2(1100, 211), Vector2(1048, 194), Vector2(968, 164),
	Vector2(875, 126), Vector2(777, 100)]
const CRYSTAL := [
	Vector2(804, 102), Vector2(796, 114), Vector2(802, 128), Vector2(789, 137),
	Vector2(783, 154), Vector2(788, 169), Vector2(806, 182), Vector2(823, 170),
	Vector2(830, 155), Vector2(826, 140), Vector2(812, 129), Vector2(817, 114), Vector2(809, 102)]
const STAR := [
	Vector2(968, 122), Vector2(974, 172), Vector2(1001, 157), Vector2(988, 183),
	Vector2(1022, 190), Vector2(988, 199), Vector2(1005, 226), Vector2(976, 211),
	Vector2(970, 255), Vector2(963, 212), Vector2(936, 229), Vector2(948, 201),
	Vector2(914, 197), Vector2(949, 186), Vector2(931, 160), Vector2(962, 176)]
const LANTERN := [
	Vector2(872, 123), Vector2(864, 145), Vector2(869, 159), Vector2(855, 171),
	Vector2(849, 187), Vector2(854, 204), Vector2(875, 223), Vector2(894, 207),
	Vector2(901, 191), Vector2(896, 172), Vector2(880, 159), Vector2(885, 144), Vector2(878, 123)]

static func begin(town: RefCounted, walks: Array[Dictionary], event: String, start: float) -> float:
	if event == "inspection":
		var veyra: Dictionary = town._resident("veyra", start, Vector2(958, 722), Vector2(1377, 722), 86, 4.2)
		var design := Champion.DESIGN
		var armor := {}
		for slot in Data.SLOTS:
			armor[slot] = design.armor_family
		veyra.loadout = {"armor": armor}
		veyra.look = {"armor": armor, "tint": design.armor_tint, "build": design.build, "stance": design.stance}
		veyra.stature = 1.06
		veyra.tint = Color.WHITE
		veyra.stop = 2.25
		walks.append(veyra)
		return veyra.duration
	return 8.5 if event == "glasswing" else 6.5

static func draw(canvas: CanvasItem, painting: Texture2D, fx: RefCounted, event: String, t: float, start: float) -> void:
	match event:
		"inspection": _inspection(canvas, fx, t)
		"glasswing": _glasswing(canvas, painting, fx, t, start)
		"eruption":
			_eruption(canvas, fx, t, start)
			if t > RELEASE and t < IMPACT + 2.4:
				_foreground(canvas, painting, t + start)

static func _foreground(canvas: CanvasItem, painting: Texture2D, now: float) -> void:
	for shape in [CORD, CRYSTAL, STAR, LANTERN]:
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		var swing := .064 * Effects.wind(now, 846) if shape == LANTERN else 0.0
		var pivot := Vector2(874, 135)
		for p: Vector2 in shape:
			points.append(pivot + (p - pivot).rotated(swing))
			uv.append(p / Vector2(1536, 1024))
		canvas.draw_polygon(points, PackedColorArray([Color.WHITE]), uv, painting)

static func _inspection(canvas: CanvasItem, fx: RefCounted, t: float) -> void:
	# Violet runs up one jamb, crosses the voussoirs and seals the other side.
	var power := smoothstep(WARD_START, 2.95, t) * (1 - smoothstep(5.9, 6.9, t))
	if power <= 0:
		return
	var path := PackedVector2Array([Vector2(1274, 636), Vector2(1274, 592)])
	for i in 33:
		path.append(Vector2(1378, 543) + Vector2.from_angle(PI + PI * i / 32) * Vector2(104, 103))
	path.append(Vector2(1482, 592))
	path.append(Vector2(1482, 636))
	var reach := smoothstep(2.6, 5.55, t) * (path.size() - 1)
	for i in range(1, path.size()):
		var lit := clampf(reach - i + 1, 0, 1)
		if lit <= 0:
			break
		var point := path[i - 1].lerp(path[i], lit)
		canvas.draw_line(path[i - 1], point, Color(VIOLET, .42 * power), 7, true)
		canvas.draw_line(path[i - 1], point, Color("#faedff", power), 1.7, true)
		if i % 4 == 2:
			var outward := Vector2(1378, 543).direction_to(point)
			var seam := point + outward * 21
			canvas.draw_line(point, seam, Color(VIOLET, power * lit), 1.6, true)
			fx.light(canvas, seam, Vector2.ONE * 48, Color(VIOLET, .72 * power * lit))
		if i == ceili(reach):
			fx.light(canvas, point, Vector2.ONE * 89, Color(VIOLET, power))
			fx.light(canvas, point, Vector2.ONE * 28, Color(Color.WHITE, power))
	var seal := smoothstep(5.15, 5.6, t) * power
	fx.light(canvas, Vector2(1378, 401), Vector2(209, 140), Color(VIOLET, seal))
	fx.light(canvas, Vector2(1378, 704), Vector2(274, 48), Color(VIOLET, seal * .53))

static func _glasswing(canvas: CanvasItem, painting: Texture2D, fx: RefCounted, t: float, start: float) -> void:
	# One bubble lifts off the glassblower's pipe and opens into a flight of glass wings.
	var origin := Workshop.ORIGINS[2] + Workshop.pipe_tip(start)
	var bloom := Vector2(1030, 509)
	if t < 1.95:
		var rise := minf(1, t / 1.65)
		var center := origin.bezier_interpolate(origin + Vector2(47, -2), bloom + Vector2(-46, 26), bloom, rise)
		var alpha := 1 - smoothstep(1.54, 1.91, t)
		fx.light(canvas, center, Vector2.ONE * (63 + 90 * rise), Color(1, .55, .17, alpha))
		Workshop.orb(canvas, painting, center, 7 + rise * 13, false, alpha)
	var burst := exp(-absf(t - 1.7) * 6)
	fx.light(canvas, bloom, Vector2.ONE * 157, Color(1, .87, .62, burst))
	var direction := 1.0 if sin(start) > 0 else -1.0
	for i in 7:
		var age := t - 1.6 - .09 * i
		if age < 0:
			continue
		var u := age / (6.6 - .15 * i)
		if u >= 1:
			continue
		var side := direction * (i - 3) / 3.0
		# Fan out over the rooftops, then climb past the top of the painting.
		var drift := 512 + 90 * sin(2.3 * i + start)
		var phase := age * (3.1 + .22 * i) + i + start
		var center := bloom + Vector2(side * drift * u, -365 * u - 222 * u * u * u)
		center += Vector2(38 * sin(phase), 18 * sin(phase * 1.43)) * smoothstep(0, .9, age)
		var alpha := smoothstep(0, .24, age)
		var span := (71.0 if i == 0 else 44.0 + 9 * sin(i * 4.7)) * (1 - .55 * u)
		var beat := age * (17 + i) + i + .9 * sin(age * 4.6 + i)
		fx.light(canvas, center, Vector2.ONE * span * 2, Color(1, .5, .28, .48 * alpha))
		_wings(canvas, fx, center, span, side * .7 + .55 * cos(phase), beat, alpha)

static func _wings(canvas: CanvasItem, fx: RefCounted, at: Vector2, span: float, heading: float, beat: float, alpha: float) -> void:
	# Hinge the wings independently at the edges of the fixed central body.
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	for y in [0.0, 1.0]:
		for x in [-.5, -.036, .036, .5]:
			var side := signf(x)
			var angle := .78 + .65 * sin(beat + side * .27)
			var depth := maxf(0, absf(x) - .036)
			var projected := Vector2(x - side * depth * (1 - cos(angle)), y - .54 - depth * .23 * sin(angle))
			points.append(at + projected.rotated(heading) * span)
			uv.append(Vector2(.5 + x, y))
			var shine := 1 + .4 * sin(angle * 2)
			colors.append(Color(shine, shine, 1, alpha))
	fx.draw_grid(canvas, BUTTERFLY, points, uv, colors, 4)

static func _flight(t: float) -> float:
	# The crater is farther from the camera than the ward.
	var u := clampf((t - RELEASE) / (IMPACT - RELEASE), 0, 1)
	return u / (1.0 + .8 * (1.0 - u))

static func _arc(impact: Vector2, u: float) -> Vector2:
	return VENT.lerp(impact, u) + Vector2.UP * (ARC_HEIGHT * u * (1 - u))

static func _falling_ember(canvas: CanvasItem, fx: RefCounted, t: float, impact: Vector2) -> void:
	if t <= RELEASE or t >= IMPACT + .65:
		return
	# Smoke and sparks stay on the path already travelled and dissipate after contact.
	for i in 32:
		var age := fposmod(i * .618 + t * 1.55, 1)
		var birth := t - age * .645
		if birth < RELEASE or birth >= IMPACT:
			continue
		var u := _flight(birth)
		var offset := Vector2(17 * sin(i * 8.4), -35 + 34 * cos(i * 2.7)) * age
		var point := _arc(impact, u) + offset
		var fade := (1 - age) * (.4 + u * .6)
		if i % 3 == 0:
			fx.light(canvas, point, Vector2.ONE * (18 + 37 * age), Color("#503641", .52 * fade))
		else:
			fx.light(canvas, point, Vector2.ONE * 10, Color("#ff6923", .8 * fade))
			canvas.draw_line(point, point + Vector2(2, -2 - 3 * u), Color("#ffda74", fade), 1.35, true)
	if t >= IMPACT:
		return
	var u := _flight(t)
	var core := _arc(impact, u)
	var tangent := impact - VENT + Vector2.UP * (ARC_HEIGHT * (1 - 2 * u))
	var width := lerpf(23, 106, u)
	var heat := .91 + .09 * sin(t * 29)
	fx.light(canvas, core, Vector2.ONE * width * 1.4, Color(1, .29, .04, .48 * heat))
	fx.light(canvas, core, Vector2.ONE * width * .72, Color(1, .65, .09, .72 * heat))
	# Falling Ember is painted down-right in the lower-left quarter of the spell atlas.
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var angle := tangent.angle() - .59
	for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
		var local := (corner - Vector2(.73, .73)) * Vector2(width, width * .67)
		points.append(core + local.rotated(angle))
		uv.append((corner + Vector2.DOWN) * .5)
	canvas.draw_polygon(points, PackedColorArray([Color(1, heat, heat)]), uv, PROJECTILES)

static func _eruption(canvas: CanvasItem, fx: RefCounted, t: float, start: float) -> void:
	var heat := smoothstep(0, .69, t) * (1 - smoothstep(1.25, 3.1, t))
	fx.light(canvas, VENT, Vector2(493, 224), Color(1, .3, .07, heat * .72))
	fx.light(canvas, VENT, Vector2(201, 73), Color(1, .91, .42, heat))
	for i in 76:
		var age := t - .32 - fposmod(i * .618, 1.0)
		if age < 0 or age > 1.5:
			continue
		var velocity := Vector2(99 * sin(i * 7.2), -76 - i % 13 * 15)
		var p := VENT + velocity * age + Vector2.DOWN * 166 * age * age
		if p.y < VENT.y:
			canvas.draw_line(p, p - (velocity + Vector2.DOWN * age * 332) * .04, Color(1, .72, .26, .9), 1.6, true)
	# Each visit throws the rock at a different section of the ward above the bridge.
	var impact := Vector2(814 + 114 * sin(start), 292 + 24 * cos(start))
	var age := t - IMPACT
	_falling_ember(canvas, fx, t, impact)
	if age < -.36:
		return
	var flash := smoothstep(-.14, 0, age) * exp(-maxf(age, 0) * 2.8)
	fx.light(canvas, impact, Vector2.ONE * 221, Color(.86, .55, 1, flash))
	fx.light(canvas, impact, Vector2.ONE * 92, Color(1, .98, 1, flash))
	# A curved wall of glass catches the impact. Light spreads along its seams.
	for side in [-1, 1]:
		for i in 15:
			var wave := age - i * .063
			var power := smoothstep(-.18, .06, wave) * (1 - smoothstep(.11, 1.5, wave)) * (1 - i / 15.0)
			if power <= 0:
				continue
			var x: float = side * (i + .5) * 24
			var at := impact + Vector2(x, .00108 * x * x)
			var normal := Vector2(-.00216 * x, 1).normalized()
			var facet := PackedVector2Array()
			for corner in [Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
				facet.append(at + (corner * Vector2(12, 20)).rotated(.00216 * x))
			fx.light(canvas, at, Vector2(92, 100), Color(VIOLET, .49 * power))
			canvas.draw_colored_polygon(facet.slice(0, 4), Color(VIOLET, .48 * power))
			canvas.draw_polyline(facet, Color("#f6e8ff", power), 1.6, true)
			var down := normal * 74
			canvas.draw_polygon(PackedVector2Array([facet[0], facet[2], facet[2] + down, facet[0] + down]),
				PackedColorArray([Color(VIOLET, .46 * power), Color(VIOLET, .24 * power), Color.TRANSPARENT, Color.TRANSPARENT]))
	if age < 0 or age > 2.4:
		return
	var burst := exp(-age * 10)
	fx.light(canvas, impact, Vector2.ONE * (125 + age * 310), Color(1, .53, .1, burst))
	fx.light(canvas, impact, Vector2.ONE * 77, Color(1, .96, .79, burst))
	for i in 47:
		var velocity := Vector2(sin(i * 4.2) * 187, -68 - (i * 37 % 143))
		var point := impact + velocity * age + Vector2.DOWN * 123 * age * age
		var fade := 1 - smoothstep(.34, 1.1 + (i % 7) * .18, age)
		var tint := Color("#ffb841").lerp(VIOLET, smoothstep(.08, .75, age))
		fx.light(canvas, point, Vector2.ONE * 21, Color(tint, fade * .82))
		canvas.draw_line(point, point + (velocity + Vector2.DOWN * age * 246) * .026, Color("#fff5d2", fade), 2, true)
