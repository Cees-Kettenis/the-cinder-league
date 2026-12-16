extends RefCounted
## The vigil continues between stories. Street actors and river props share one clock.
const Dockside = preload("res://content/arenas/hollowroot-vault/town/dockside.gd")
const Grove = preload("res://content/arenas/hollowroot-vault/town/grove.gd")
const Signs = preload("res://content/arenas/hollowroot-vault/town/signs.gd")
const Champion = preload("res://content/arenas/hollowroot-vault/champion/champion.gd")
const Rig = preload("res://game/combat/fighter_rig.gd")
const Armor = preload("res://game/combat/armor_art.gd")
const Content = preload("res://game/catalog/content_catalog.gd")
const Data = preload("res://game/catalog/data.gd")
const EVENTS := {"drowned-oath": 14.0, "white-stag": 11.0, "great-bloom": 12.0, "river-surge": 11.0, "missing-name": 16.0}
const LANES := 3
const BANK := Vector2(770, 654)
var _dockside: Dockside
var _remaining := []
var _next_vigil := INF
var _sera_after := 0.0
var _art: Rect2
var _boot_toe := Armor.profile_toe(Content.armor_parts(Champion.DESIGN.armor_family).shoes)

func _init(town: RefCounted) -> void:
	town._next_scene = town._rng.randf_range(26, 33)
	_dockside = Dockside.new(town._rng)

	town._walks[0].start = town._rng.randf_range(7, 9)
	town._walks[1].start = town._rng.randf_range(12, 15)
	town._walks.append(_trip(town, 2, town._rng.randf_range(4, 6)))
	_vigil(town, .25, 3)

static func vigil_active(town: RefCounted) -> bool:
	return town.event.is_empty() and town._walks.size() > LANES

static func _vigil(town: RefCounted, start: float, count: int) -> void:
	town._walks.resize(LANES)
	town._round_start = start
	var clerk: Dictionary = town._resident("archivist", start, town.layout.route[0], town.layout.route[1], 80)
	clerk.loadout = {"armor": {"chest": "leather_chest"}}
	town._walks.append(clerk)
	for i in count:
		var bearer: Dictionary = town._resident("vigil", start + i * .62, Vector2(1230 + i * 75, 724),
			Vector2(216 + i * 75, 724), 58, 3.2)
		bearer.stop = 3.4
		bearer.tint = [Color("#96b7a7"), Color("#cec2a1"), Color("#b5b0ca")][i]
		if i == 0:
			bearer.loadout = {"armor": {"chest": "studded_chest", "shoes": "leather_shoes"}}
		elif i == 2:
			bearer.loadout = {"armor": {"chest": "mail_chest", "pants": "mail_pants", "shoes": "mail_shoes"}}
		town._walks.append(bearer)

# Two shopping routes and a wider circuit for residents carrying supplies.
static func _trip(town: RefCounted, lane: int, start: float) -> Dictionary:
	var rng: RandomNumberGenerator = town._rng
	var west := rng.randi_range(0, 1)
	var east := rng.randi_range(2, 3)
	var speed := rng.randf_range(76, 103)
	var crossing: float = town.layout.doors[east].get_center().x - town.layout.doors[west].get_center().x
	# Take a short errand at either end if a crossing would obscure the riverbank.
	if start + crossing / speed > town._next_scene + 1 or town.event in ["missing-name", "drowned-oath"]:
		west = 0 if lane == 0 else 2
		east = west + 1
	var y: float = [691, 712, 734][lane]
	var a := Vector2(town.layout.doors[west].get_center().x, y)
	var b := Vector2(town.layout.doors[east].get_center().x, y)
	var left := rng.randf() < .5
	var person: Dictionary = town._resident("walk", start, b if left else a, a if left else b, speed, 0)
	person.route = [2, 3, 1][lane]
	if lane == 2:
		person.scene = "night_watch" if town.daylight == 3 else ("market" if rng.randf() < .59 else "scribe")
		person.tint = [Color("#e5b079"), Color("#91b8cf"), Color("#bda3cd"), Color("#b8c797")][rng.randi_range(0, 3)]
		if rng.randf() < .55:
			person.loadout = {"armor": {"chest": "leather_chest", "pants": "leather_pants"}}
	else:
		var outfit: Dictionary = town._walker_outfit()
		person.loadout = outfit.loadout
		person.look = outfit.look
		person.tint = town.layout.tint.lerp(town.CLOTHING[rng.randi_range(0, town.CLOTHING.size() - 1)], .65)
	return person

static func _traffic(town: RefCounted, now: float) -> void:
	var rng: RandomNumberGenerator = town._rng
	for lane in LANES:
		var person: Dictionary = town._walks[lane]
		# The stage sets the time of day after constructing the first three walks.
		if lane == 2 and town.daylight == 3 and now < person.start:
			person.scene = "night_watch"
		if now < person.start + person.duration:
			continue
		var gap := rng.randf_range(1.0, 3.0) if lane != 2 else rng.randf_range(4, 8)
		if town.daylight == 3:
			gap += rng.randf_range(1, 3)
		var start := now + gap
		if town.event in ["missing-name", "drowned-oath"] and lane == 2:
			start = maxf(start, town._round_end + 1)
		elif lane != 2:
			# If the other shopper is leaving, bring this one out before the door closes.
			var other: Dictionary = town._walks[1 - lane]
			start = minf(start, maxf(now + .35, other.start + other.duration - .85))
		town._walks[lane] = _trip(town, lane, start)

func advance(town: RefCounted, now: float) -> void:
	_dockside.advance(now, town._rng)
	_traffic(town, now)
	if now < town._round_end:
		return
	if not town.event.is_empty():
		town._walks.resize(LANES)
		town.event = ""
	if now >= town._next_scene:
		if _remaining.is_empty():
			_remaining = EVENTS.keys()
			if not town.champion_available:
				_remaining.erase("drowned-oath")
		var choices := _remaining.duplicate()
		choices.erase(town._last_event)
		if now < _sera_after:
			choices.erase("drowned-oath")
		var id: String = choices[town._rng.randi_range(0, choices.size() - 1)]
		_remaining.erase(id)
		begin(town, id, now)
		town._next_scene = now + town._rng.randf_range(55, 90)
		_next_vigil = town._round_end + town._rng.randf_range(6, 12)
	elif now >= _next_vigil and town._next_scene - now > 23:
		_next_vigil = INF
		_vigil(town, now, town._rng.randi_range(1, 3))

# Returning residents turn at the midpoint after a 0.48 s deceleration.
static func _visit(town: RefCounted, role: String, start: float, door: Vector2,
		x: float, travel: float, pause: float) -> Dictionary:
	var end := Vector2(2 * x - door.x, door.y)
	var actor: Dictionary = town._resident(role, start, door, end, absf(x - door.x) / travel, pause)
	actor.stop = travel - .24
	actor.returns_home = true
	town._walks.append(actor)
	return actor

func begin(town: RefCounted, id: String, now: float) -> void:
	town.event = id
	town._last_event = id
	town._round_start = now
	town._round_end = now + EVENTS[id]
	town._walks.resize(LANES)
	if id in ["drowned-oath", "missing-name"]:
		var delivery: Dictionary = town._walks[2]
		if delivery.start >= now:
			delivery.start = maxf(delivery.start, town._round_end + 1)
	if id == "drowned-oath":
		_sera_after = now + 180
		var keeper := _visit(town, "sera", now, Vector2(1250, 694), 867, 3.6, 6.1)
		var gear := {}
		for slot in Data.SLOTS:
			gear[slot] = Champion.DESIGN.armor_family
		keeper.loadout = {"armor": gear}
		keeper.look = {"armor": gear, "build": Champion.DESIGN.build}
		keeper.stature = 1.10
		keeper.tint = Color.WHITE
	elif id == "missing-name":
		var clerk := _visit(town, "retriever", now, Vector2(1250, 694), 864, 3.6, 8)
		clerk.loadout = {"armor": {"chest": "leather_chest"}}
		clerk.tint = Color("#f7e9c8")
		for i in 3:
			var west := i < 2
			var witness := _visit(town, "witness", now + [3.0, 4.4, 4.0][i],
				Vector2(365 if west else 1315, 710 + 9 * i), [702, 596, 1004][i], 3.4, [4.8, 3.8, 4.9][i])
			witness.tint = [Color("#dac3a7"), Color("#a8bbae"), Color("#bcaccc")][i]
			if i == 1:
				witness.loadout = {"armor": {"chest": "studded_chest", "pants": "leather_pants"}}
			elif not west:
				witness.loadout = {"armor": {"chest": "mail_chest", "pants": "mail_pants"}}
	town.sound_requested.emit(id)

func pose(body: Rig.Pose, actor: Dictionary, work: float) -> void:
	var age: float = actor.age
	if actor.scene == "witness":
		body.head += work * (.16 + .11 * sin(age * 2.2))
		body.spine += .11 * work
		return
	var sera: bool = actor.scene == "sera"
	var lift := 0.0 if sera else smoothstep(5, 6.6, age)
	Rig.kneel_legs(body, work * (1 - lift), _boot_toe if sera else Armor.profile_toe({}))
	body.head += work * (.21 - .28 * lift)
	body.spine += work * (.17 - .13 * lift)
	var carry := 1.0 - smoothstep(5.3, 6.1, age) if sera else lift
	var aim := Vector2(855, lerpf(520, 785 - 455 * lift, work))
	body.weapon_arm = body.weapon_arm.lerp(Rig.aim_weapon_arm(aim, -.18 - .55 * lift), maxf(work, carry))

func draw_work(canvas: CanvasItem, fx: RefCounted, actor: Dictionary, hand: Vector2) -> void:
	var age: float = actor.age
	var scale := _art.size.x / 1536
	var river := _art.position + BANK * scale
	if actor.scene == "sera":
		if age >= 5.5:
			return
		var u := smoothstep(4.15, 5.5, age)
		var pos := hand.lerp(river, u) + Vector2.UP * (13 + 42 * u * (1 - u)) * scale
		Grove.lantern(canvas, fx, pos, 35 * scale, actor.tint.a)
	elif age > 3.9:
		var u := smoothstep(3.9, 4.95, age)
		var pos := river.lerp(hand + Vector2.UP * 13 * scale, u) + Vector2.UP * 80 * u * (1 - u) * scale
		fx.light(canvas, pos, Vector2.ONE * 105 * scale, Color(1, .84, .38, .48 * sin(PI * smoothstep(4, 12, age))))
		Grove.sprite(canvas, 5, pos, Vector2.ONE * (27 + 9 * u) * scale, actor.tint.a)

func draw(canvas: CanvasItem, painting: Texture2D, fx: RefCounted, art: Rect2, view: Rect2,
		now: float, event: String, t: float) -> void:
	_art = art
	Grove.draw(canvas, painting, fx, now, t if event == "river-surge" else 0.0)
	_dockside.draw(canvas, painting, fx, now, (view.end.y - art.position.y) * 1536 / art.size.x)
	match event:
		"white-stag": Signs.stag(canvas, fx, t)
		"great-bloom": Signs.bloom(canvas, fx, t)
		"drowned-oath": Signs.memorial(canvas, fx, t, BANK)
		"missing-name": Signs.page(canvas, fx, t, BANK)
