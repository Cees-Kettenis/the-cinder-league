extends "res://game/screens/town/town_ambience.gd"
## Local activities share the walking rig, but every overlay is anchored to its own painting.

const Story = preload("res://game/campaign/story.gd")
const Rig = preload("res://game/combat/fighter_rig.gd")
const PROPS = preload("res://game/screens/town/props.webp")
const PASS_BASKET_AT := 6.0
var layout: Dictionary = {}
var venue_id: String
var champion_available: bool
var event := ""
var _last_event := ""
var _round_start := 0.0
var _round_end := 0.0
var _strike: RefCounted
var _next_warden_visit := 0.0
var _next_wardkeeper := 0.0
var _next_inspection := 0.0
var _bastion: RefCounted
var _grove: RefCounted
var _kitchen: RefCounted

func _init(data: RefCounted, venue: int, allow_champion: bool = true) -> void:
	venue_id = Story.arena_id(venue)
	champion_available = allow_champion
	var script: Script = load("res://content/arenas/%s/town/ambience.gd" % venue_id)
	layout = script.get_script_constant_map().LAYOUT
	super(data, 0, venue)
	_max_level = int(data.arenas[venue].cap)
	_next_scene = _rng.randf_range(14, 24)
	if layout.has("wards"):
		_next_wardkeeper = _rng.randf_range(25, 45)
		_next_inspection = _rng.randf_range(50, 90)
	if layout.has("bastion"):
		_bastion = layout.bastion.new(self)
	elif layout.has("foundry"):
		_kitchen = layout.foundry.Kitchen.new()
	elif layout.has("grove"):
		_grove = layout.grove.new(self)
	else:
		_start_round(.25)

# Only the quarry has porters, chases and tavern mishaps. Other towns use their
# own shop entrances and leave space for the first local event on arrival.
func _schedule_walk(start: float, occupied_route: int, fully_armed: bool = false) -> Dictionary:
	var route := _rng.randi_range(0, 3)
	if route == occupied_route:
		route = (route + 1) % 4
	var door: Rect2 = layout.doors[route]
	var other: Rect2 = layout.doors[(route + _rng.randi_range(1, 3)) % 4]
	var y: float = layout.route[0].y
	var origin := Vector2(door.get_center().x, y)
	var destination := Vector2(other.get_center().x, y)
	var outfit := _walker_outfit(fully_armed)
	if fully_armed and not layout.has("foundry"):
		start += 7
	var walk := _resident("walk", start, origin, destination, _rng.randf_range(79, 96), 0)
	walk.route = route
	walk.loadout = outfit.loadout
	walk.look = outfit.look
	walk.tint = layout.tint.lerp(CLOTHING[_rng.randi_range(0, CLOTHING.size() - 1)], .56)
	if layout.has("watch"):
		layout.watch.dress_resident(walk, _rng)
	return walk

func _resident(job: String, start: float, origin: Vector2, destination: Vector2, speed: float,
		pause: float = 4.4) -> Dictionary:
	var duration := origin.distance_to(destination) / speed
	return {
		"scene": job, "route": 2, "from": origin, "to": destination, "start": start,
		"stop": minf(4, duration * .55), "pause": pause, "duration": duration + pause,
		"period": clampf(90.0 / speed, .75, 1.4),
		"stature": _rng.randf_range(.93, 1.01), "skin": _rng.randi_range(0, Appearance.SKIN.size() - 1),
		"hair": _rng.randi_range(0, Appearance.HAIR.size() - 1),
		"loadout": {}, "look": {"build": 100}, "tint": layout.tint,
	}

# Slots zero and one are independent shoppers. Schedule the rest together so
# the patrol halts in step and the procession stays together.
func _start_round(start: float) -> void:
	_walks.resize(2)
	_round_start = start
	_round_end = start
	event = ""
	var local_events: Script = layout.get("watch", layout.get("wards"))
	if local_events != null and start >= _next_scene:
		var choices: Array = local_events.EVENTS.duplicate()
		choices.erase(_last_event)
		if start < _next_inspection:
			choices.erase("inspection")
		event = choices[_rng.randi_range(0, choices.size() - 1)]
		_last_event = event
		_next_scene = start + _rng.randf_range(42, 72)
		if layout.has("wards"):
			if event == "inspection":
				_next_inspection = start + _rng.randf_range(150, 210)
			_round_end = start + layout.wards.begin(self, _walks, event, start)
			return
		match event:
			"remembrance":
				layout.watch.vigil(self, _walks, start)
			"relight":
				_round_end = start + layout.castle.RELIGHT_DURATION
			"lightning":
				_strike = layout.lightning.new(_rng, _strike.target if _strike else Vector2.ZERO)
				_round_end = start + _strike.thunder_at + 6.5
		return
	if layout.has("wards"):
		_glass_street(start)
		return
	_walks.append(_resident(layout.job, start, layout.route[0], layout.route[1], 80))
	if layout.has("watch"):
		layout.watch.patrol(self, _walks, start, _rng)

func _glass_street(start: float) -> void:
	var arrival := _last_time == 0.0
	if start >= _next_wardkeeper:
		var keeper := _resident(layout.job, start, layout.route[0], layout.route[1], 80)
		keeper.loadout = {"armor": {"chest": "glassguard_chest", "pants": "glassguard_pants"}}
		_walks.append(keeper)
		_next_wardkeeper = start + _rng.randf_range(60, 100)
	elif arrival or _rng.randf() < .35:
		var source := Vector2(182, 738) if arrival or _rng.randf() < .5 else Vector2(616, 738)
		_walks.append(_resident("apprentice", start, source, Vector2(955, 738), 94, 2.5))
	else:
		_walks.append(_schedule_walk(start, _walks[0].route))
	_walks.append(_schedule_walk(start + _rng.randf_range(2.5, 5.0), _walks[2].route))

func advance(now: float) -> void:
	if (layout.has("workers") or layout.has("foundry")) and crossed_beat(_last_time, now):
		sound_requested.emit("smith")
	if event == "lightning":
		var thunder_at: float = _round_start + _strike.thunder_at
		if _last_time < thunder_at and now >= thunder_at:
			sound_requested.emit("thunder")
	elif layout.has("wards") and not event.is_empty():
		var cue_at: float = _round_start + (layout.wards.WARD_START if event == "inspection" else 0.0)
		if _last_time < cue_at and now >= cue_at and now < _round_end:
			sound_requested.emit(event)
	_last_time = now
	if _grove != null:
		_grove.advance(self, now)
		return
	_advance_passersby(now)
	if layout.has("foundry"):
		layout.foundry.advance(self, now)
		return
	if _bastion != null:
		_bastion.advance(self, now)
		return
	if now < _round_end:
		return
	for i in range(2, _walks.size()):
		if now < _walks[i].start + _walks[i].duration:
			return
	_start_round(now + _rng.randf_range(3.5, 7.0))

func town_camera(art: Rect2, now: float) -> Transform2D:
	if event != "eruption":
		return Transform2D.IDENTITY
	var age: float = now - _round_start - layout.wards.RELEASE
	if age <= 0 or age >= .65:
		return Transform2D.IDENTITY
	var strength := smoothstep(0, .035, age) * (1 - smoothstep(.035, .65, age))
	var shift := Vector2(.85 * sin(age * 43), 1.65 * sin(age * 54)) * strength * art.size.y / DESIGN_SIZE.y
	# A tiny margin around the original crop keeps the painting over every edge.
	var margin := .0034 * strength
	return Transform2D(0, Vector2.ONE * (1 + margin), 0, shift - art.get_center() * margin)

func pose_worker(pose: Rig.Pose, actor: Dictionary) -> void:
	var work := 1.0 - float(actor.pace)
	var lift := 0.0
	var grip := 1.0
	match actor.scene:
		"patrol":
			pose.weapon_arm = pose.weapon_arm.lerp(Rig.aim_weapon_arm(Vector2(740, 278), -.9), work)
			pose.head -= .23 * work
			return
		"sera", "retriever", "witness":
			_grove.pose(pose, actor, work)
			return
		"garran":
			_bastion.pose(pose, actor, work)
			return
		"pilgrim":
			pose.spine += .39 * work
			pose.head += .29 * work
			pose.weapon_arm = pose.weapon_arm.lerp(Rig.aim_weapon_arm(Vector2(720, 495), -.72), work)
			return
		"market":
			lift = .22 + .09 * sin(actor.age * 4)
		"vigil", "night_watch":
			pose.head += .25 * work
			lift = .44 + .6 * work
		"apprentice":
			pose.spine += .1 * float(actor.pace)
			lift = .43 + .12 * sin(actor.age * 3)
		"lamplighter":
			lift = work
			pose.head -= work * .36
		"wardkeeper":
			lift = work * (.86 + .14 * sin(actor.age * 4))
			pose.off_arm.x += work * .85
		"veyra":
			grip = work
			pose.head -= .56 * work
			lift = work * (1.18 + .1 * sin(actor.age * 3))
		"gardener":
			pose.spine += work * .18
			lift = .18 * work
		"provisions", "neighbour":
			var carrying: bool = (actor.age < PASS_BASKET_AT) == (actor.scene == "provisions")
			grip = 1.0 if carrying else work
			lift = .3 * float(carrying) * (1 - work) + (.65 if actor.scene == "provisions" else .70) * work
			pose.head += .23 * work
		"archivist", "scribe":
			lift = .7 * work
			pose.head += work * (.12 + .04 * sin(actor.age * 4))
		_:
			return
	var holding := Rig.aim_weapon_arm(Vector2(853, 675 - 300 * lift), -.55 * lift)
	pose.weapon_arm = pose.weapon_arm.lerp(holding, grip)

# Draw in units of the resident's height, at the animated hand, facing along the route.
func draw_work(canvas: CanvasItem, actor: Dictionary, hand: Vector2, height: float, painting: Texture2D) -> void:
	var work := 1.0 - float(actor.pace)
	var alpha: float = actor.tint.a
	if actor.scene in ["sera", "retriever"]:
		_grove.draw_work(canvas, _effects, actor, hand)
		return
	if actor.scene == "garran":
		_bastion.coin(canvas, _effects, hand, actor.age)
		return
	var direction := -1 if actor.facing_left else 1
	var tilt := 1.12 * work if actor.scene == "gardener" else .065 * sin(actor.age * 5.5) * float(actor.pace)
	canvas.draw_set_transform(hand, tilt * direction, Vector2(direction, 1) * height / 100)
	var tint := Color(Color.WHITE, alpha)
	match actor.scene:
		"lamplighter", "vigil", "night_watch":
			var swing := (.16 - .12 * work) * sin(actor.age * 5.1)
			canvas.draw_set_transform(hand, swing, Vector2.ONE * height / 100)
			var flame := Vector2(.35, 15)
			var flicker := .9 + .06 * sin(actor.age * 9) + .04 * sin(actor.age * 17)
			_effects.light(canvas, flame, Vector2.ONE * (49 + work * 16), Color(1, .55, .15, alpha * .39 * flicker))
			canvas.draw_texture_rect_region(PROPS, Rect2(-13, -2, 26, 27), Rect2(256, 0, 256, 256), tint)
			_effects.light(canvas, flame, Vector2(7, 12), Color(1, .89, .45, alpha * flicker))
		"apprentice":
			var glow := Vector2(0, -3)
			_effects.light(canvas, glow, Vector2.ONE * 35, Color(1, .36, .07, alpha * .84))
			layout.workers.orb(canvas, painting, glow, 5.8, false, alpha)
		"wardkeeper":
			var point := Vector2(1, -5 - work * (8 + 2 * sin(actor.age * 4)))
			_effects.light(canvas, point, Vector2.ONE * 54, Color(.65, .14, 1, alpha * .95))
			layout.workers.orb(canvas, painting, point, 6.7, true, alpha)
		"veyra":
			if work > 0:
				_effects.light(canvas, Vector2.ZERO, Vector2.ONE * 54, Color(.77, .32, 1, work))
				_effects.light(canvas, Vector2.ZERO, Vector2.ONE * 17, Color(1, .95, 1, work))
		"gardener":
			canvas.draw_texture_rect_region(PROPS, Rect2(-10, -1.8, 24, 24), Rect2(0, 0, 256, 256), tint)
			# Water leaves the rose as the can tips, then falls vertically in world space.
			if work > .72:
				for i in 18:
					var t := fposmod(actor.age * 1.85 + i * .137, 1)
					var spray := Vector2(t * (7 + i % 5), t * t * 17 + t * 3)
					var drop := Vector2(12.3, 3.5) + spray.rotated(-tilt)
					canvas.draw_line(drop, drop + Vector2(.35, t + .35).rotated(-tilt),
						Color(.76, .92, 1, alpha * smoothstep(.72, 1, work) * (1 - t)), .5, true)
		"market", "provisions", "neighbour":
			if actor.scene == "market" or (actor.age < PASS_BASKET_AT) == (actor.scene == "provisions"):
				canvas.draw_texture_rect_region(PROPS, Rect2(-12, -1.5, 24, 21), Rect2(0, 256, 256, 256), tint)
		"archivist", "scribe":
			var length := 17 + work * 6
			canvas.draw_texture_rect_region(PROPS, Rect2(-10, -.8, 20, length), Rect2(256, 256, 256, 256), tint)
	canvas.draw_set_transform(Vector2.ZERO)

func _draw_activity(canvas: CanvasItem, painting: Texture2D, art: Rect2, view: Rect2, now: float, level: int) -> void:
	var scale := art.size.x / DESIGN_SIZE.x
	canvas.draw_set_transform(art.position, 0, Vector2.ONE * scale)
	var strength := 1.0 if level == 2 else .25
	var elapsed := now - _round_start
	if layout.has("castle"):
		layout.castle.draw(canvas, painting, art, now, strength, event, elapsed, _effects)
	for flag in layout.get("pennants", []):
		_effects.draw_pennant(canvas, painting, flag[0], flag[1], now, strength, DESIGN_SIZE)
	for banner in layout.get("banners", []):
		_effects.draw_banner(canvas, painting, DESIGN_SIZE, banner[0], now, banner[1], strength)
	var billow := strength * float(layout.get("billow", 1.0))
	for folds in layout.get("drapes", []):
		_effects.draw_drape(canvas, painting, DESIGN_SIZE, PackedVector3Array(folds), now, billow)
	if level == 2 and _kitchen != null:
		# Story backdrops run without the town's event clock.
		if _last_time == 0:
			_kitchen.advance(now, _rng)
		_kitchen.draw_stall(canvas, _effects)
	for fire in layout.get("fires", []):
		_effects.draw_fire(canvas, fire, now, true, strength)
	for bowl: Rect2 in layout.get("braziers", []):
		_effects.draw_brazier(canvas, painting, DESIGN_SIZE, bowl, now + bowl.position.x * .021, strength)
	for lamp in layout.get("lamps", []):
		var violet: bool = layout.kind == "wards"
		_effects.light(canvas, lamp, Vector2(85, 110), Color(.65, .3, 1, .2 + .06 * sin(now * 1.7)) if violet else Color(1, .69, .3, .16))
	if level == 2:
		for chimney in layout.get("smoke", []):
			_steam(canvas, chimney, now, 1.0)
		match layout.kind:
			"rain":
				layout.watch.draw(canvas, painting, layout.chimney, now, event, elapsed, _effects)
				if event == "lightning":
					_strike.draw(canvas, elapsed, _effects)
				_rain(canvas, now)
			"wards":
				layout.workers.draw(canvas, painting, art, now, _effects)
				# The keeper's light runs outward from the ward over the shop.
				var keeper_present: bool = _walks.size() > 2 and _walks[2].scene == "wardkeeper"
				for lantern: Vector2 in layout.ward_lights if keeper_present else []:
					var pulse := elapsed - 4.35 - absf(lantern.x - 970) / 192
					if pulse > 0 and pulse < 1.55:
						var power := smoothstep(0, .22, pulse) * (1 - smoothstep(.28, 1.55, pulse))
						_effects.light(canvas, lantern, Vector2.ONE * 141, Color(.74, .34, 1, .83 * power))
						_effects.light(canvas, lantern, Vector2.ONE * 54, Color(.97, .89, 1, power))
				for ornament: Rect2 in layout.glass:
					var gust := BackdropEffects.wind(now, ornament.position.x)
					_swing(canvas, painting, ornament, .064 * gust)
					var glint := pow(maxf(0, sin(now * 1.8 - ornament.position.x * .016)), 8)
					_effects.light(canvas, ornament.get_center(), Vector2(63, 80), Color(.95, .72, 1, glint * .46))
				_effects.motes(canvas, Rect2(370, 390, 780, 370), now, Color(.72, .45, 1, .7), 27, Vector2(.3, -.4), 1.4)
				if elapsed >= 0 and not event.is_empty():
					layout.wards.draw(canvas, painting, _effects, event, elapsed, _round_start)
			"fountain":
				_falls(canvas, now)
				_bastion.draw(canvas, painting, _effects, art, now, event, elapsed)
				_effects.motes(canvas, Rect2(30, 290, 1420, 470), now, Color(1, .8, .65, .55), 25, Vector2(.9, .2), 2.0)
				for i in 3:
					_effects.light(canvas, Vector2(fposmod(now * 6 + i * 470, 1900) - 150, 280 + i * 25), Vector2(500, 125), Color(1, .95, .86, .09))
			"embers":
				layout.foundry.draw(canvas, painting, _effects, now, event, elapsed)
				_effects.motes(canvas, Rect2(0, 300, 1536, 500), now, Color(1, .48, .15, .7), 35, Vector2(.8, -.5), 1.3)
				_kitchen.draw(canvas, _effects, now)
			"water":
				_grove.draw(canvas, painting, _effects, art, view, now, event, elapsed)
				if _grove.vigil_active(self):
					_votive_lights(canvas, elapsed)
	canvas.draw_set_transform(Vector2.ZERO)

# Pivot rigid objects at their suspension point. A feathered rim covers the original edge.
func _swing(canvas: CanvasItem, painting: Texture2D, box: Rect2, angle: float) -> void:
	if is_zero_approx(angle):
		return
	var pivot := Vector2(box.get_center().x, box.position.y)
	var pad := box.size.y * absf(angle) + 3
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	for y in [-pad, 0.0, box.size.y, box.size.y + pad]:
		for x in [-pad, 0.0, box.size.x, box.size.x + pad]:
			var point := box.position + Vector2(x, y)
			points.append(pivot + (point - pivot).rotated(angle))
			uv.append(point / DESIGN_SIZE)
			colors.append(Color.WHITE if x >= 0 and y >= 0 and x <= box.size.x and y <= box.size.y else Color(1, 1, 1, 0))
	_effects.draw_grid(canvas, painting, points, uv, colors, 4)

# Candles drift under the footbridge with small broken reflections.
func _votive_lights(canvas: CanvasItem, elapsed: float) -> void:
	for i in 6:
		var t := (elapsed - 3.5 - i * 1.36) / 10.5
		if t <= 0 or t >= 1:
			continue
		var point := Vector2(803 - 220 * t, 650 + 4 * (i % 3) + sin(14 * t + i))
		var fade := smoothstep(0, .12, minf(t, 1 - t))
		_effects.light(canvas, point, Vector2(50, 44), Color(1, .52, .13, fade * .7))
		canvas.draw_line(point - Vector2(6, 0), point + Vector2(6, 0), Color("#a96132", fade), 3, true)
		canvas.draw_line(point, point - Vector2(sin(elapsed * 7 + i), 5), Color("#fff5bc", fade), 2, true)
		for line in 3:
			var reflection := point + Vector2(sin(t * 75 + line) * 2, 3 + 3 * line)
			canvas.draw_line(reflection - Vector2(2, 0), reflection + Vector2(2, 0), Color(1, .7, .28, fade * .65), 1, true)

func lighting(canvas: CanvasItem, art: Rect2, _now: float) -> void:
	var tint: Color = [Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(.3, .13, .05, .10), Color(.08, .10, .25, .26)][daylight]
	canvas.draw_rect(art, tint)

func _steam(canvas: CanvasItem, source: Vector2, now: float, strength: float) -> void:
	for i in 8:
		var age := fposmod(now * .13 + i * .123, 1)
		var point := source + Vector2(sin(age * 4 + i) * 18 + age * 22, -age * 115)
		_effects.light(canvas, point, Vector2(25, 31) * (1 + age * 2), Color(.78, .77, .76, sin(age * PI) * .15 * strength))

func _rain(canvas: CanvasItem, now: float) -> void:
	for i in 100:
		var x := fposmod(i * 163.7 - now * 60, 1536)
		var y := fposmod(i * 97.3 + now * 460, 1024)
		canvas.draw_line(Vector2(x, y), Vector2(x - 3, y + 16), Color(.69, .8, .94, .16), 1, true)
	for i in 20:
		var phase := fposmod(now * .8 + i * .37, 1)
		var center := Vector2(120 + i * 67, 755 + (i % 4) * 53)
		var ring := PackedVector2Array()
		for j in 15:
			ring.append(center + Vector2.from_angle(TAU * j / 14) * Vector2(1, .26) * (2 + phase * 14))
		canvas.draw_polyline(ring, Color(.7, .81, 1, (1 - phase) * .27), 1, true)

func _falls(canvas: CanvasItem, now: float) -> void:
	for fall in layout.get("falls", []):
		for i in 17:
			var phase := fposmod(now * .8 + i * .137, 1)
			var point: Vector2 = fall[0].lerp(fall[1], phase) + Vector2(sin(i * 3.7) * 8, 0)
			canvas.draw_line(point, point + Vector2(1, 7), Color(.82, .93, 1, sin(phase * PI) * .38), 1.4, true)
