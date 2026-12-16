extends RefCounted
## Oren's old watch still gathers in the square. All positions use the town painting.
const Town = preload("res://game/screens/town/town_ambience.gd")
const EVENTS := ["relight", "lightning", "remembrance"]
const COATS := [Color("#d49a80"), Color("#98babb"), Color("#cdb78d"), Color("#a69cca"), Color("#cad2de")]
const UNIFORMS := [
	{"helmet": "court_helmet", "chest": "court_chest", "pants": "court_pants", "shoes": "court_shoes", "shield": "court_shield"},
	{"chest": "mail_chest", "helmet": "mail_helmet", "pants": "leather_pants", "shoes": "mail_shoes"},
	{"chest": "court_chest", "pants": "mail_pants", "shoes": "court_shoes"},
]
const STREET_CLOTHES := [
	{}, {"chest": "leather_chest"}, {"pants": "mail_pants", "shoes": "leather_shoes"},
	{"helmet": "leather_helmet", "pants": "leather_pants"}, {"chest": "mail_chest", "shoes": "mail_shoes"},
]

static func dress_resident(walk: Dictionary, rng: RandomNumberGenerator) -> void:
	walk.stature = rng.randf_range(.82, 1.07)
	walk.look.build = rng.randi_range(86, 118)
	walk.tint = COATS[rng.randi_range(0, COATS.size() - 1)]
	if rng.randf() < .75:
		walk.look.erase("armor")
		walk.loadout = {"armor": STREET_CLOTHES[rng.randi_range(0, STREET_CLOTHES.size() - 1)]}
		if rng.randf() < .5:
			walk.scene = ["market", "scribe", "night_watch"][rng.randi_range(0, 2)]
	# Some people linger beneath an awning while others hurry through the rain.
	var speed := rng.randf_range(71, 123)
	var travel: float = walk.from.distance_to(walk.to) / speed
	walk.period = 89 / speed
	walk.pause = rng.randf_range(.8, 2.5) if speed < 89 else 0
	walk.stop = travel * .72
	walk.duration = travel + walk.pause

static func patrol(town: RefCounted, walks: Array[Dictionary], start: float, rng: RandomNumberGenerator) -> void:
	var lamp := walks[2]
	lamp.look.build = rng.randi_range(88, 109)
	lamp.loadout = {"armor": {"chest": "leather_chest", "shoes": "leather_shoes"}}
	var returning := start > 1 and rng.randf() < .5
	if returning:
		lamp.from = Vector2(1254, 714)
		lamp.to = Vector2(285, 714)
	var count := rng.randi_range(1, 3)
	var uniform := rng.randi_range(0, UNIFORMS.size() - 1)
	for i in count:
		var origin := Vector2(1190 + i * 101, 722)
		var destination := Vector2(376 + i * 101, 722)
		var guard: Dictionary = town._resident("patrol", start, destination if returning else origin,
			origin if returning else destination, 76, 2.6)
		guard.loadout = {"armor": UNIFORMS[(uniform + i) % UNIFORMS.size()]}
		guard.look.build = rng.randi_range(91, 116)
		guard.stature = 1.04 - .065 * i
		walks.append(guard)

static func vigil(town: RefCounted, walks: Array[Dictionary], start: float) -> void:
	# Veterans halt in a line and raise their lanterns for the missing patrols.
	for i in 4:
		var veteran: Dictionary = town._resident("vigil", start + .55 * i,
			Vector2(182 + 89 * i, 712), Vector2(1040 + 89 * i, 712), 72, 4.8)
		veteran.loadout = {"armor": UNIFORMS[1 + i % 2]}
		veteran.tint = COATS[i]
		veteran.hair = 5
		if i >= 2:
			veteran.from.x += 345
			veteran.to.x += 65
		veteran.stop = 3.6 + .23 * i
		walks.append(veteran)

static func draw(canvas: CanvasItem, painting: Texture2D, chimney: Vector2, now: float,
		event: String, age: float, effects: RefCounted) -> void:
	_smoke(canvas, painting, chimney, now, effects)
	# Firelight breaks into short glints across the wet cobbles.
	for x in [130, 635, 1123, 1212, 1506]:
		for i in 13:
			var y := 699 + i * 11 + sin(i * 17 + x) * 6
			var p := Vector2(x + sin(i * 5.7 + x) * 16, y)
			var shimmer := .14 + .085 * sin(now * 4 + i * 5 + x)
			effects.light(canvas, p, Vector2(19 + i % 4 * 10, 2 + i % 3), Color(1, .69, .34, shimmer))
	if event == "remembrance" and age > 0:
		var strength := smoothstep(5.5, 6.9, age) * (1 - smoothstep(7.4, 9.7, age))
		effects.light(canvas, Vector2(762, 158), Vector2(206, 239), Color(1, .59, .18, .88 * strength))
		effects.light(canvas, Vector2(762, 804), Vector2(168, 245), Color(1, .61, .24, .35 * strength))

# Sample the painted plume through feathered masks. The texture rises and curls
# with the wind. No pixels of the chimney or roof travel with the smoke.
static func _smoke(canvas: CanvasItem, painting: Texture2D, source: Vector2, time: float, effects: RefCounted) -> void:
	for i in 12:
		var t := fposmod(time / 5.6 + i / 12.0, 1)
		var wind := sin(t * 6 + time * .61) * 13 + 26 * t
		var center := source + Vector2(t * wind + sin(i * 2.4 + t * 5) * (4 + 9 * t), -9 - t * 123)
		var sample_at := Vector2(375 + i % 3 * 5, 160 - i % 4 * 11)
		var opacity := smoothstep(0, .1, t) * (1 - smoothstep(.46, 1, t))
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		var colors := PackedColorArray()
		for row in 5:
			for col in 5:
				var delta := Vector2(col - 2, row - 2) * .5
				var at := center + delta.rotated(t * 2 + i) * (16 + 33 * t)
				points.append(at)
				uv.append((sample_at + delta * 17) / Town.DESIGN_SIZE)
				var alpha := (1 - smoothstep(.15, 1, delta.length())) * opacity * smoothstep(0, 14, source.y - at.y)
				colors.append(Color(1, 1, 1.06, alpha * .66))
		effects.draw_grid(canvas, painting, points, uv, colors, 5)
