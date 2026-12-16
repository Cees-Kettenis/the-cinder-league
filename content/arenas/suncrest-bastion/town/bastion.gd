extends RefCounted
## Suncrest keeps its own clock so daily errands don't restart with each spectacle.
const Terrace = preload("res://content/arenas/suncrest-bastion/town/terrace.gd")
const Griffins = preload("res://content/arenas/suncrest-bastion/town/griffins.gd")
const Champion = preload("res://content/arenas/suncrest-bastion/champion/champion.gd")
const Rig = preload("res://game/combat/fighter_rig.gd")
const Armor = preload("res://game/combat/armor_art.gd")
const Content = preload("res://game/catalog/content_catalog.gd")
const Data = preload("res://game/catalog/data.gd")
const EVENTS := {"sunrise": 9.0, "griffins": 11.0, "cloud-sea": 11.0, "offering": 10.6}
const GOLD := Color("#ffce57")
const POOL := Vector2(731, 639)
const RELEASE := 3.76
const SPLASH := 4.61

var _errands := {"gardener": 0.0, "pilgrim": 0.0}
var _available := {}
var _quiet_until := 0.0
var _west_bed := false
var _art: Rect2
var _boot_toe := Armor.profile_toe(Content.armor_parts(Champion.DESIGN.armor_family).shoes)

func _init(town: RefCounted) -> void:
	var rng: RandomNumberGenerator = town._rng
	town._next_scene = rng.randf_range(23, 33)
	var first := rng.randi_range(0, 1)
	_errands[_errands.keys()[first]] = rng.randf_range(7, 14)
	_errands[_errands.keys()[1 - first]] = rng.randf_range(47, 65)
	_west_bed = rng.randf() < .5

func advance(town: RefCounted, now: float) -> void:
	var rng: RandomNumberGenerator = town._rng
	if now < town._round_end:
		return
	town.event = ""
	if now >= town._next_scene:
		var eligible := []
		for id in EVENTS:
			if id != town._last_event and now >= _available.get(id, 0.0):
				eligible.append(id)
		var id: String = eligible[rng.randi_range(0, eligible.size() - 1)]
		begin(town, id, now)
		_available[id] = now + (200 if id in ["griffins", "offering"] else 100)
		town._next_scene = now + rng.randf_range(55, 95)
		_quiet_until = town._round_end + 4
		return
	if now < _quiet_until or town._next_scene - now < 19:
		return
	var job := "gardener" if _errands.gardener < _errands.pilgrim else "pilgrim"
	if now < _errands[job]:
		return
	_errands[job] = now + rng.randf_range(90, 150)
	_quiet_until = now + 31
	town._walks.resize(2)
	if job == "gardener":
		_west_bed = not _west_bed
		var a: Vector2 = town.layout.route[0]
		var b: Vector2 = town.layout.route[1]
		var gardener: Dictionary = town._resident(job, now, b if _west_bed else a, a if _west_bed else b, 80, 3.1)
		gardener.stop = 1.3 if _west_bed else 3.15
		town._walks.append(gardener)
	else:
		for i in 2:
			var pilgrim: Dictionary = town._resident(job, now + i * .62, Vector2(312 - i * 94, 755),
				Vector2(1310 - i * 94, 755), 74, 2.1)
			pilgrim.stop = 3.2 + .23 * i
			if i == 0:
				pilgrim.loadout = {"armor": {"chest": "bastion_chest", "pants": "bastion_pants"}}
			pilgrim.tint = Color("#fff3da") if i == 0 else Color("#f7b779")
			town._walks.append(pilgrim)

func begin(town: RefCounted, id: String, now: float) -> void:
	town.event = id
	town._last_event = id
	town._round_start = now
	town._round_end = now + EVENTS[id]
	town._walks.resize(2)
	if id == "offering":
		var keeper: Dictionary = town._resident("garran", now, Vector2(288, 752), Vector2(838, 755), 94, 4.6)
		keeper.stop = 2.26
		var gear := {}
		for slot in Data.SLOTS:
			gear[slot] = Champion.DESIGN.armor_family
		keeper.loadout = {"armor": gear}
		keeper.look = {"armor": gear, "tint": Champion.DESIGN.armor_tint,
			"build": Champion.DESIGN.build, "stance": Champion.DESIGN.stance}
		keeper.stature = 1.12
		keeper.tint = Color.WHITE
		town._walks.append(keeper)
	town.sound_requested.emit(id)

func pose(body: Rig.Pose, actor: Dictionary, work: float) -> void:
	var age: float = actor.age
	Rig.kneel_legs(body, work, _boot_toe)
	var toss := smoothstep(3.41, RELEASE, age) * (1 - smoothstep(4.35, 4.95, age))
	body.head -= work * (.17 + .39 * toss)
	body.spine += work * .12
	body.weapon_arm = body.weapon_arm.lerp(Rig.aim_weapon_arm(Vector2(832, 761 - 451 * toss), -.95 * toss), work)

func coin(canvas: CanvasItem, fx: RefCounted, hand: Vector2, age: float) -> void:
	if age < 2.95 or age >= SPLASH:
		return
	var scale := _art.size.x / 1536
	var u := clampf((age - RELEASE) / (SPLASH - RELEASE), 0, 1)
	var point := hand.lerp(_art.position + POOL * scale, u) + Vector2.UP * scale * 446 * u * (1 - u)
	fx.light(canvas, point, Vector2.ONE * 39 * scale, Color(1, .66, .12, .76))
	canvas.draw_set_transform(point, u * TAU, Vector2(maxf(.25, absf(cos(u * 15))), 1) * scale)
	canvas.draw_circle(Vector2.ZERO, 6.2, Color("#a95e11"))
	canvas.draw_circle(Vector2(-.4, -.7), 5.5, GOLD)
	canvas.draw_arc(Vector2.ZERO, 3.5, PI, 5.3, 8, Color.WHITE, 1.3, true)
	canvas.draw_set_transform(Vector2.ZERO)

func draw(canvas: CanvasItem, painting: Texture2D, fx: RefCounted, art: Rect2,
		now: float, event: String, t: float) -> void:
	_art = art
	Terrace.draw(canvas, painting, now, fx, t if event == "cloud-sea" else -1.0)
	match event:
		"sunrise": _sunrise(canvas, fx, t)
		"griffins": Griffins.draw(canvas, painting, fx, t)
		"offering": _ripple(canvas, fx, t - SPLASH)

static func _ripple(canvas: CanvasItem, fx: RefCounted, age: float) -> void:
	if age < 0:
		return
	for i in 21:
		var u := age / (.38 + .32 * absf(cos(i)))
		if u < 1:
			var p := POOL + Vector2(41 * u * sin(i * 4.7), -155 * u * (1 - u))
			canvas.draw_circle(p, 1.8 - u, Color("#fff8d7"))
	for i in 3:
		var u := (age - .27 * i) / 1.82
		if u > 0 and u < 1:
			var ring := PackedVector2Array()
			for j in 65:
				ring.append(POOL + Vector2.from_angle(j * TAU / 64) * Vector2(81, 8) * u)
			canvas.draw_polyline(ring, Color(GOLD, 1 - u), 2, true)
	for at: Vector2 in [POOL, Vector2(787, 586), Vector2(787, 544), Vector2(788, 441)]:
		var light := maxf(0, 1 - absf(age - .33 - (639 - at.y) * .008))
		fx.light(canvas, at, Vector2(162, 103), Color(1, .84, .33, .76 * light))
	if age > .26 and age < 4.65:
		for i in 5:
			var u := (age - .26 - i * .13) / 3.67
			if u > 0 and u < 1:
				var p := Vector2(702 - 22 * i - (246 + i * 41) * u, 649 - 442 * u + 14 * sin(u * 8 + i))
				Terrace.dove(canvas, p, u * 69 + i, -1, 1.83 - u, smoothstep(0, .1, minf(u, 1 - u)))

static func _sunrise(canvas: CanvasItem, fx: RefCounted, t: float) -> void:
	var sun := Vector2(645, 80)
	var fountain := Vector2(789, 442)
	var floor_mark := Vector2(783, 868)
	var fade := 1 - smoothstep(6.0, 8.9, t)
	var glow := smoothstep(0, 1.88, t) * fade
	fx.light(canvas, sun, Vector2.ONE * 455, Color(1, .77, .28, .63 * glow))
	fx.light(canvas, sun, Vector2.ONE * 148, Color(1, .99, .84, glow))
	var reach := smoothstep(1.35, 3.85, t)
	for i in 15:
		var off := sin(i * 4.33 + t * .42)
		var tip := sun.lerp(fountain + Vector2(off * 75, 28), reach)
		var width := 11 + 21 * absf(sin(i * 7.3))
		var ray := PackedVector2Array([sun + Vector2(off * 9, 0), tip + Vector2(-width, 0), tip + Vector2(width, 0)])
		if reach > .001:
			var gold := Color(1, .91, .54, glow * .21)
			canvas.draw_polygon(ray, PackedColorArray([gold, Color(gold, 0), Color(gold, 0)]))
	fx.light(canvas, sun.lerp(fountain, reach), Vector2.ONE * 122, Color(1, .96, .68, glow * .83))
	var blessing := smoothstep(3.1, 4.15, t) * fade
	fx.light(canvas, Vector2(786, 555), Vector2(337, 407), Color(1, .77, .29, .58 * blessing))
	for i in 6:
		var u := smoothstep(3.68 + i * .09, 5.3 + i * .09, t)
		var p := fountain.lerp(floor_mark, u) + Vector2(154 * sin(PI * u) * (-1 if i % 2 else 1), 0)
		fx.light(canvas, p, Vector2.ONE * 68, Color(1, .95, .67, blessing * .62))
	var seal := smoothstep(4.95, 5.84, t) * fade
	fx.light(canvas, floor_mark, Vector2(635, 176), Color(1, .84, .4, seal * .87))
	for i in 48:
		var u := fposmod(i * .618 + t * .45, 1)
		var at := floor_mark + Vector2(273 * sin(i * 38.2), 28 * cos(i * 7.5) - 199 * u)
		fx.light(canvas, at, Vector2.ONE * 13, Color(1, .96, .68, seal * sin(PI * u)))
