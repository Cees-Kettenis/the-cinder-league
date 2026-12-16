extends RefCounted
## Iron Court skyline. Coordinates follow the 1536 x 1024 painting.
const Rig = preload("res://game/combat/fighter_rig.gd")
const RELIGHT_DURATION := 11.0
const DESIGN := Vector2(1536, 1024)
const Effects = preload("res://game/screens/backdrop_effects.gd")

# Centre of the cloth at the pole, then the free tip. The poles stay in the sky layer.
const PENNANTS := [
	[Vector2(533, 140), Vector2(485, 159)],
	[Vector2(624, 220), Vector2(616, 224)],
	[Vector2(667, 235), Vector2(663, 237)],
	[Vector2(866, 196), Vector2(855, 201)],
	[Vector2(868, 196), Vector2(876, 200)],
	[Vector2(965, 131), Vector2(935, 144)],
	[Vector2(1032, 151), Vector2(1024, 157)],
	[Vector2(1166, 85), Vector2(1125, 109)],
	[Vector2(1330, 16), Vector2(1289, 37)],
]
# Bottom of the flame and its height. The forge, tower and both bowls are already lit in the art.
const FIRES := [Vector3(763, 166, 37), Vector3(1212, 602, 29), Vector3(1506, 596, 32), Vector3(192, 639, 40)]
const WINDOWS := [Vector2(453, 202), Vector2(718, 323), Vector2(956, 182), Vector2(984, 182),
	Vector2(1077, 155), Vector2(1166, 126), Vector2(1197, 121), Vector2(1324, 76), Vector2(1365, 81)]

static func draw(canvas: CanvasItem, painting: Texture2D, art: Rect2, now: float, strength: float,
		event: String, elapsed: float, fx: Effects) -> void:
	for flag in PENNANTS:
		fx.draw_pennant(canvas, painting, flag[0], flag[1], now, strength, DESIGN)
	var outage := 0.0
	if strength == 1 and event == "relight" and elapsed >= 0:
		outage = _relight(canvas, painting, art, elapsed, fx)
	for i in FIRES.size():
		_fire(canvas, FIRES[i], now + 3.73 * i, strength * (1 - outage if i == 0 else 1.0), fx)
		# A patrol signal brightens the light on the stone without moving the fire.
		var age := elapsed - 4.1 - .55 * i
		if event.is_empty() and strength == 1 and i < 3 and age > 0 and age < 1.7:
			var flash := smoothstep(0, .3, age) * (1 - smoothstep(.4, 1.7, age))
			var fire: Vector3 = FIRES[i]
			fx.light(canvas, Vector2(fire.x, fire.y - 14), Vector2(146, 163), Color(1, .57, .2, .21 * flash))
	if strength < 1:
		return
	_rooks(canvas, now)
	for p: Vector2 in WINDOWS:
		var light := .15 + .18 * smoothstep(.25, .94, sin(now * .67 + p.x))
		fx.light(canvas, p, Vector2(15, 24), Color(1, .69, .33, light))
	_patrol(canvas, Vector2(995, 185), Vector2(1144, 142), now, 21.0, fx)
	_patrol(canvas, Vector2(1208, 119), Vector2(1297, 90), now + 8, 15.0, fx)
	_patrol(canvas, Vector2(1367, 81), Vector2(1536, 28), now + 14, 24.0, fx)

# Only emissive accents change. Never resample the wall, grate or painted flame.
static func _fire(canvas: CanvasItem, fire: Vector3, time: float, strength: float, fx: Effects) -> void:
	var base := Vector2(fire.x, fire.y)
	var h := fire.z
	var pulse := .57 + .19 * sin(time * 6.4) + .14 * sin(time * 12.1) + .1 * sin(time * 17.4)
	fx.light(canvas, base - Vector2(0, h * .39), Vector2(1.9, 2.1) * h,
		Color(1, .52, .1, (.08 + .13 * pulse) * strength))
	for i in 3:
		var phase := fposmod(time * (.93 + i * .17) + i * .34, 1)
		var path := Vector2((i - 1) * .13, -.12 - phase * (.62 if i == 1 else .36))
		var core := base + path * h
		fx.light(canvas, core, Vector2(.3, .51) * h, Color(1, .91, .46, .44 * sin(PI * phase) * strength))
		var t := fposmod(time * (.38 + i * .055) + i * .31, 1)
		var spark := base + Vector2(.19 * sin(i * 4 + t * 6) - t * .13, -.53 - t * .94) * h
		canvas.draw_circle(spark, .74, Color(1, .76, .36, .78 * sin(PI * t) * strength), true, -1, true)

# The parapet hides the guards below the shoulders. Stagger the crossings so
# individual lamps vanish into the towers before coming back the other way.
static func _patrol(canvas: CanvasItem, start: Vector2, end: Vector2, now: float, period: float, fx: Effects) -> void:
	var leg := now / period
	var t := fposmod(leg, 1) * 1.28
	if t >= 1:
		return
	var direction := 1 if int(leg) % 2 == 0 else -1
	var alpha := smoothstep(0, .075, minf(t, 1 - t))
	var feet := start.lerp(end, t if direction == 1 else 1 - t)
	var step := now * 5.4
	var shoulder := feet + Vector2(0, -5 + .45 * sin(step * 2))
	var coat := Color("#243048", .87 * alpha)
	canvas.draw_line(feet, shoulder, coat, 4.3, true)
	canvas.draw_circle(shoulder - Vector2(0, 2.7), 1.85, coat, true, -1, true)
	var lamp := shoulder + Vector2(direction * (4 + .7 * sin(step)), 1.2 + .53 * cos(step))
	canvas.draw_line(shoulder, lamp, coat, 1.5, true)
	fx.light(canvas, lamp, Vector2(18, 20), Color(1, .51, .16, .58 * alpha))
	canvas.draw_circle(lamp, 1.3, Color("#ffdf94", alpha), true, -1, true)

# The rooks take off in sequence, then coast between bursts of wingbeats.
static func _rooks(canvas: CanvasItem, now: float) -> void:
	for i in 5:
		var age := fposmod(now - .39 * i, 27)
		if age > 8:
			continue
		var t := age / 8
		var at := Vector2(819 + 435 * t, 167 - 109 * t - 38 * sin(t * PI) + i * 5 + 5 * sin(age * 2 + i))
		var opacity := .78 * smoothstep(0, .5, minf(age, 8 - age))
		var ink := Color("#1b2433", opacity)
		var flap := sin(age * 14 + i) * smoothstep(-.8, .2, cos(age * 2.6 + i))
		var span := 6.4 - i * .43
		Effects.draw_rook(canvas, at, span, flap, ink)

# The arch darkens from the top down, revealing the unlit bowl. The light
# climbing past the two lower windows belongs to the keeper's taper.
static func _relight(canvas: CanvasItem, painting: Texture2D, art: Rect2, age: float, fx: Effects) -> float:
	var dark := smoothstep(.65, 1.48, age) * (1 - smoothstep(6.25, 7.2, age))
	if dark > 0:
		# Fade a cool patch of the same cloudy sky into the curved reveal.
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		var colors := PackedColorArray()
		for row in 13:
			var v := row / 12.0
			for col in 13:
				var u := col / 12.0
				var edge := absf(u * 2 - 1)
				var top := 111.0 + 24 * pow(edge, 2.25)
				var bottom := 167.25 + 2.1 * pow(edge, 4)
				var opacity := smoothstep(0, .19, minf(u, 1 - u)) * smoothstep(0, .18, v)
				if row == 12:
					opacity *= .68
				var tint := .46 + .42 * v
				points.append(Vector2(736 + 53 * u, lerpf(top, bottom, v)))
				uv.append(Vector2(858 + u * 63, 26 + v * 72) / DESIGN)
				colors.append(Color(tint, tint, tint, opacity * dark))
		fx.draw_grid(canvas, painting, points, uv, colors, 13)
		fx.light(canvas, Vector2(763, 151), Vector2(128, 127), Color(.08, .12, .21, dark * .4))
		fx.light(canvas, Vector2(763, 167), Vector2(29, 4), Color(.99, .27, .05, dark * .38))
		for i in 6:
			var t := (age - 1.14 - i * .18) / 1.82
			if t > 0 and t < 1:
				var smoke := Vector2(763 + 5 * sin(t * 5 + i), 166 - 46 * t)
				fx.light(canvas, smoke, Vector2(12, 18) * (1 + t), Color(.69, .75, .82, .29 * sin(t * PI)))
	var climb := smoothstep(1.8, 4.35, age)
	if climb > 0 and climb < 1:
		var lamp := Vector2(777 - climb * 31, 296 - 60 * climb)
		fx.light(canvas, lamp, Vector2(24, 39), Color(1, .64, .22, .84 * sin(PI * climb)))
	if age >= 3.8 and age < 10.5:
		_keeper(canvas, painting, art, age, fx)
	var flare := smoothstep(6.17, 6.56, age) * (1 - smoothstep(6.65, 7.76, age))
	if flare > 0:
		fx.light(canvas, Vector2(763, 160), Vector2(89, 101), Color(1, .54, .1, .68 * flare))
		fx.draw_fire(canvas, Rect2(749, 136, 27, 32), age, false, flare)
	return dark

static func _keeper(canvas: CanvasItem, painting: Texture2D, art: Rect2, age: float, fx: Effects) -> void:
	var enter := smoothstep(3.8, 5.86, age)
	var leave := smoothstep(8.25, 10.5, age)
	var walk := enter - leave
	var light := smoothstep(5.65, 6.23, age) * (1 - smoothstep(6.7, 7.57, age))
	var pose := Rig.Pose.new()
	var phase := fposmod((enter + leave) * 2, 1)
	var bob: float = canvas._walk_step(pose, phase, phase, 345, leave == 0)
	pose.spine += .22 * light
	pose.head -= .16 * light
	pose.weapon_arm = Rig.aim_weapon_arm(Vector2(834, 516 - 155 * light), -.38)
	var feet := Vector2(729 + 19 * walk, 203 - 8.5 * walk + bob * 36)
	var gear := {"armor": {"chest": "leather_chest", "helmet": "mail_helmet", "pants": "leather_pants"}}
	var scale := art.size.x / DESIGN.x
	var actor = canvas._avatar(art.position + feet * scale, 36 * scale, gear, false, 1, 3, pose,
		{}, 0, false, Rig.SkinPart.WHOLE, Color("#c9b9a8"))
	canvas.draw_set_transform(art.position, 0, Vector2.ONE * scale)
	var hand: Vector2 = (actor.hand - art.position) / scale
	var flame := hand + Vector2(1.4, -9).lerp(Vector2(7, -5), light)
	canvas.draw_line(hand, flame, Color("#693621"), 1.5, true)
	fx.light(canvas, flame, Vector2(24, 32), Color(1, .49, .09, .75))
	var tip := flame + Vector2(sin(age * 14), -4.7 - sin(age * 17))
	canvas.draw_circle(flame, 1.45, Color("#ff9a27"), true, -1, true)
	canvas.draw_colored_polygon(PackedVector2Array([flame - Vector2(1.4, 0), tip, flame + Vector2(1.4, 0)]), Color("#ffb747"))
	canvas.draw_circle(flame - Vector2(0, .85), .98, Color("#fff4b7"), true, -1, true)
	# The stairwell and the balcony lip occlude the keeper as he comes and goes.
	for box in [Rect2(697, 139, 41, 70), Rect2(737, 193, 39, 20)]:
		canvas.draw_texture_rect_region(painting, box, Rect2(box.position * painting.get_size() / DESIGN, box.size * painting.get_size() / DESIGN))
