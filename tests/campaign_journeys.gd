extends SceneTree
## Run with an isolated XDG_DATA_HOME. --capture additionally saves rendered game views.

const Data = preload("res://game/catalog/data.gd")
const Campaign = preload("res://game/campaign/campaign.gd")
const Story = preload("res://game/campaign/story.gd")
const Game = preload("res://game/screens/cinder_league.tscn")
const Stage = preload("res://game/combat/stage.gd")
var failures: Array[String] = []
var capture := false
var screen: SubViewport

func _initialize() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _check_iron_weather(data: RefCounted) -> void:
	var town := Stage.VenueTownAmbience.new(data, 1)
	town._rng.seed = 91
	var previous := Vector2.ZERO
	var seen := {}
	var cues := []
	town.sound_requested.connect(func(cue): cues.append(cue))
	for i in 120:
		var start := i * 30.0 + 1
		town._next_scene = start
		town._start_round(start)
		seen[town.event] = true
		if town.event != "lightning":
			continue
		var strike := town._strike
		check(strike.target != previous and strike.target in strike.TOWERS, "A strike chooses a different tower")
		previous = strike.target
		cues.clear()
		town.advance(start + strike.strike_at)
		check(cues.is_empty(), "Lightning is visible before the thunder")
		town.advance(start + strike.thunder_at + .01)
		town.advance(start + strike.thunder_at + .11)
		check(cues == ["thunder"], "Thunder plays once when its delay expires")
	check(seen.size() == 3 and seen.has_all(["relight", "lightning", "remembrance"]),
		"Iron Court alternates the watchfire, storm and vigil")

func _check_glass_events(data: RefCounted) -> void:
	var town := Stage.VenueTownAmbience.new(data, 2)
	town._rng.seed = 131
	var seen := {}
	var previous := ""
	var last_start := -100.0
	var last_keeper := -60.0
	var last_inspection := -150.0
	var cues := []
	town.sound_requested.connect(func(cue):
		if cue != "smith":
			cues.append(cue)
	)
	for tick in 4800:
		var time := tick * .25
		cues.clear()
		town.advance(time)
		var cue_at := town._round_start + (2.45 if town.event == "inspection" else 0.0)
		if not town.event.is_empty() and time >= cue_at and time < cue_at + .25:
			check(cues == [town.event], "The Glass Crucible cue plays on the matching animation beat")
		else:
			check(cues.is_empty(), "The Glass Crucible cue does not repeat")
		if town._walks.size() > 2 and town._walks[2].scene == "wardkeeper" and town._round_start != last_keeper:
			check(town._round_start >= 25 and town._round_start - last_keeper >= 60, "Wardkeeper visits are spaced out")
			last_keeper = town._round_start
		if town.event.is_empty() or time < town._round_start or last_start == town._round_start:
			continue
		check(town.event != previous, "The same Glass Crucible event never runs twice in succession")
		check(town._round_start - last_start >= 42, "The workshops have quiet intervals between rare events")
		check(town._round_end > town._round_start + 6, "The event has time to finish")
		if town.event == "eruption":
			var art := Rect2(Vector2.ZERO, Stage.TOWN_DESIGN_SIZE)
			var launch: float = town._round_start + town.layout.wards.RELEASE
			var peak := 0.0
			for frame in 42:
				var camera := town.town_camera(art, launch + frame / 60.0)
				peak = maxf(peak, art.get_center().distance_to(camera * art.get_center()))
				check((camera * art).encloses(art), "The eruption never exposes a border")
			check(peak > 0 and peak < 2 and town.town_camera(art, launch + .7) == Transform2D.IDENTITY,
				"The eruption gives the town a small, brief shake")
		if town.event == "inspection":
			check(town._round_start >= 50 and town._round_start - last_inspection >= 150, "Veyra seldom resets the ward")
			last_inspection = town._round_start
			var visitors := town.pedestrians(town._round_start + 4).filter(func(w): return w.scene == "veyra")
			check(visitors.size() == 1 and visitors[0].pace == 0 and visitors[0].look.armor.chest == "kilnwarden",
				"Veyra stops in her tournament armor to check the gate")
			check(visitors.size() == 1 and visitors[0].loadout.armor.get("shield") == "kilnwarden"
				and visitors[0].look.armor.get("shield") == "kilnwarden", "Veyra carries her Kilnwarden shield")
		seen[town.event] = true
		last_start = town._round_start
		previous = town.event
	check(seen.size() == 3 and seen.has_all(["inspection", "glasswing", "eruption"]), "All three Glass Crucible events run")
	check(last_keeper > 0, "The wardkeeper still visits the street")

func _check_suncrest(data: RefCounted) -> void:
	var town := Stage.VenueTownAmbience.new(data, 3)
	town._rng.seed = 401
	var previous := ""
	var last_event := -100.0
	var last_errand := -100.0
	var visits := {}
	var cues := []
	town.sound_requested.connect(func(cue): cues.append(cue))
	for tick in 7200:
		var now := tick * .25
		cues.clear()
		town.advance(now)
		if not town.event.is_empty() and town._round_start == now:
			var gap := now - last_event
			check(previous.is_empty() or (gap >= 55 and gap <= 95), "Suncrest spaces its rare events")
			check(previous != town.event and cues == [town.event], "Each Suncrest scene has its own opening sound")
			if town.event in ["griffins", "offering"]:
				check(now - visits.get(town.event, -200) >= 200, "Garran and the griffins have longer cooldowns")
			if town.event == "offering":
				var visitors := town.pedestrians(now + 3.75).filter(func(actor): return actor.scene == "garran")
				check(town._walks.size() == 3 and visitors.size() == 1 and visitors[0].pace == 0,
					"Garran stops alone to make the fountain offering")
				if visitors.size() == 1:
					for slot in Data.SLOTS:
						check(visitors[0].loadout.armor.get(slot) == "dawn_gate" and visitors[0].look.armor.get(slot) == "dawn_gate",
							"Garran wears his tournament " + slot)
			visits[town.event] = now
			last_event = now
			previous = town.event
		else:
			check(cues.is_empty(), "A Suncrest sound plays only once")
		if town._walks.size() <= 2 or town._walks[2].start != now:
			continue
		var job: String = town._walks[2].scene
		if job in ["gardener", "pilgrim"]:
			check(now - visits.get(job, -90) >= 90 and now - last_errand >= 31,
				"Watering and bowing have separate schedules")
			check(town._walks.size() == (3 if job == "gardener" else 4), "The errands never run together")
			visits[job] = now
			last_errand = now
	check(visits.size() == 6 and visits.has_all(["gardener", "pilgrim", "sunrise", "griffins", "cloud-sea", "offering"]),
		"Suncrest has two daily routines and four rare events")

func _check_crimson(data: RefCounted) -> void:
	var town := Stage.VenueTownAmbience.new(data, 4)
	town._rng.seed = 402
	var kitchen: Script = town.layout.foundry.Kitchen
	var last_pour := -1.0
	var rotation: Array[int] = []
	var recent: Array[int] = []
	var servings := 0
	var served_during_handoff := false
	var market_crossings := 0
	var last := ""
	var start := 0.0
	var visits := {}
	var cues := []
	town.sound_requested.connect(func(cue): cues.append(cue))
	for tick in 7200:
		var now := tick * .25
		cues.clear()
		town.advance(now)
		var waiting := 0
		for child in town._kitchen._line:
			if child.arrival <= now and now < child.pour:
				waiting += 1
			if child.pour <= last_pour or child.pour > now:
				continue
			var pour: float = child.pour
			var counter := Vector2(797, 719)
			check(kitchen._feet(child, pour) == counter and kitchen._feet(child, pour + .7) == counter,
				"Each child waits at the counter for the entire pour")
			check(kitchen._feet(child, pour + 3).x < counter.x - 90, "The served child leaves the queue")
			if last_pour >= 0:
				check(pour - last_pour >= 3.65 and pour - last_pour <= 4.45, "The cook serves continuously")
				check(kitchen._feet(child, last_pour + 1.3).x > counter.x + 40, "The next child waits for space")
			check(child.id not in rotation and child.id not in recent, "Avoid repeats even across rotations")
			rotation.append(child.id)
			if rotation.size() == 13:
				rotation.clear()
			recent.append(child.id)
			if recent.size() > 7:
				recent.pop_front()
			servings += 1
			last_pour = pour
			if town.event == "winter-stores":
				served_during_handoff = true
		check(waiting >= 1 and waiting <= 3, "The soup line stays occupied without overflowing the aisle")
		for index in 2:
			var shopper := town._walks[index]
			var crosses := minf(shopper.from.x, shopper.to.x) < 768 and maxf(shopper.from.x, shopper.to.x) > 768
			if crosses and now >= shopper.start and now < shopper.start + .25:
				market_crossings += 1
		check(cues.count("smith") == int(town.crossed_beat(now - .25, now)), "The Vale smith sounds on contact")
		cues.erase("smith")
		if town.event.is_empty() or now != town._round_start:
			check(cues.is_empty(), "A Vale event has just one opening cue")
			continue
		check(cues == [town.event] and town.event != last, "Distinct Vale events carry their own sounds")
		check((now >= 14 and now <= 24) if last.is_empty() else (now - start >= 55 and now - start <= 90),
			"Crimson Vale spaces out rare events")
		if town.event == "winter-stores":
			check(now - visits.get(town.event, -180) >= 180, "Maera gives the town time between visits")
			var visitors := town.pedestrians(now + 6).filter(func(actor): return actor.scene != "walk")
			check(visitors.size() == 2, "Maera brings provisions to one neighbour")
			if visitors.size() == 2:
				var handoff: Vector2 = visitors[0].feet.lerp(visitors[1].feet, .5)
				check(absf(handoff.x - 768) < 1 and handoff.x - town.layout.player_x > 300,
					"The bread exchange stays centred and clear of the player")
				var distance: float = visitors[0].feet.distance_to(visitors[1].feet)
				check(visitors[0].pace == 0 and visitors[1].pace == 0 and distance > 75 and distance < 110,
					"Maera and the neighbour stop within reach to pass the basket")
				check(visitors[0].loadout.get("armor", {}).get("shield") == "outer_warden", "Maera wears the broken seal")
				for actor in town.pedestrians(now + 10):
					if actor.scene in ["provisions", "neighbour"]:
						check(actor.facing_left == (actor.scene == "neighbour"), "Both residents turn back after the exchange")
		visits[town.event] = now
		start = now
		last = town.event
	check(servings > 400 and served_during_handoff, "The kitchen keeps serving during Maera's visits")
	check(market_crossings > 0, "Regular shoppers can still cross the market")
	check(visits.has_all(["winter-stores", "hoist", "furnace-run", "cinderbird"]), "All four Vale events can occur")

func _check_hollowroot(data: RefCounted) -> void:
	var town := Stage.VenueTownAmbience.new(data, 5)
	var sounds := preload("res://game/audio/foley.gd").TOWN_EVENTS
	for id in town.layout.grove.EVENTS:
		var clip: AudioStreamOggVorbis = sounds.get(id)
		check(clip != null and not clip.loop and absf(clip.get_length() - town.layout.grove.EVENTS[id]) < .1,
			"Hollowroot has a matching one-shot sound for " + id)
	check(town._next_scene >= 26 and town._next_scene <= 33, "Hollowroot lets the first vigil finish")
	town._rng.seed = 713
	var cues := []
	var cycle := {}
	var previous := ""
	var last_event := -100.0
	var last_sera := -180.0
	var cycles := 0
	town.sound_requested.connect(func(cue): cues.append(cue))
	for tick in 7200:
		var now := tick * .25
		cues.clear()
		town.advance(now)
		if town.event.is_empty() or town._round_start != now:
			check(cues.is_empty(), "Hollowroot cues only play at the beginning of a scene")
			continue
		check(town.event != previous and cues == [town.event], "Hollowroot varies scenes and plays one cue")
		var gap := now - last_event
		check(previous.is_empty() or (gap >= 55 and gap <= 90), "Hollowroot spaces out the rare scenes")
		check(town.event not in cycle, "All five stories play before the next cycle")
		cycle[town.event] = true
		if cycle.size() == 5:
			check(cycle.has_all(["drowned-oath", "great-bloom", "white-stag", "river-surge", "missing-name"]),
				"Hollowroot has five distinct stories")
			cycle.clear()
			cycles += 1
		for actor in town._walks.slice(town.layout.grove.LANES):
			check(actor.start + actor.duration <= town._round_end, "Visitors have time to walk home")
		if town.event == "drowned-oath":
			check(now - last_sera >= 180, "Sera waits three minutes before returning")
			last_sera = now
			var visitors := town.pedestrians(now + 4.5).filter(func(actor): return actor.scene == "sera")
			check(visitors.size() == 1 and visitors[0].pace == 0 and visitors[0].look.armor.shield == "drowned_oath",
				"Sera stops at the water in her own armor")
			if visitors.size() == 1:
				var pose := preload("res://game/combat/fighter_rig.gd").Pose.new()
				town.pose_worker(pose, visitors[0])
				check(pose.kneel == 1.0, "Sera kneels before releasing the lantern")
		if town.event == "missing-name":
			var gathering := town.pedestrians(now + 8.5).filter(func(actor): return actor.scene == "witness" and actor.pace == 0)
			check(gathering.size() == 3, "Three witnesses gather to see the lost page")
		previous = town.event
		last_event = now
	check(cycles >= 4, "A half hour in Hollowroot contains at least four complete cycles")

func _check_boardwalk(data: RefCounted) -> void:
	for light in [0, 3]:
		var town := Stage.VenueTownAmbience.new(data, 5)
		town.daylight = light
		town._rng.seed = 412
		var jobs := {}
		var last_seen := 0.0
		var longest_gap := 0.0
		var visits := 0
		var dock = town._grove._dockside
		var previous: bool = dock._rabbit
		for tick in 1200:
			var now := tick * .5
			town.advance(now)
			if dock._rabbit != previous:
				visits += 1
				previous = dock._rabbit
			for actor in town.pedestrians(now):
				jobs[actor.scene] = true
				# A resident behind the player's armor doesn't fill an empty street.
				if actor.tint.a > .45 and absf(actor.feet.x - town.layout.player_x) > 120:
					last_seen = now
			longest_gap = maxf(longest_gap, now - last_seen)
		check(longest_gap < 6, "The boardwalk stays busy between ceremonies, even at night")
		check(jobs.has("night_watch") if light == 3 else jobs.has_all(["market", "scribe"]),
			"Different residents use the delivery route by day and night")
		check(visits >= 30 and visits <= 55, "The two dockside animals alternate between short breaks")

func _run() -> void:
	var data := Data.new()
	check(data.load_profile().is_empty(), "Load campaign rules")
	_check_iron_weather(data)
	_check_glass_events(data)
	_check_suncrest(data)
	_check_crimson(data)
	_check_hollowroot(data)
	_check_boardwalk(data)
	var career := Campaign.new(data)
	check(career.create(81, "Aster", 2, 3, data.build_stats("weapon", 10)), "Create saved career")
	check(career.pending_journey().id == "amber-ring", "New careers begin with their goal")
	check(career.advance_journey("amber-ring", 0), "Advance the opening")
	var resumed := Campaign.new(data)
	check(resumed.resume(81) and resumed.pending_journey().section == 1, "Resume at the saved reading boundary")
	check(not resumed.advance_journey("amber-ring", 0), "A stale callback cannot skip the next passage")
	var obstruction := ProjectSettings.globalize_path(resumed.path(81) + ".%d.tmp" % OS.get_process_id())
	DirAccess.make_dir_absolute(obstruction)
	check(not resumed.advance_journey("amber-ring", 1, true), "Failed saves keep the pending journey")
	check(resumed.pending_journey().section == 1, "Failed journey save rolls back its progress")
	DirAccess.remove_absolute(obstruction)
	check(resumed.advance_journey("amber-ring", 1, true), "Retry after a failed save")
	check(resumed.pending_journey().is_empty(), "Skipping completes only the presentation")
	for arena in data.arenas.size():
		resumed.state.arena = arena
		resumed.state.level = int(data.arenas[arena].cap)
		resumed.state.xp = int(data.rules.xp_levels[resumed.state.level - 1])
		resumed.state.pending = false
		resumed.state.tournament = data.arenas[arena].tournament.size() - 1
		check(not resumed.start_bout(true, 932 + arena).is_empty(), "Enter champion bout %d" % arena)
		resumed._clock_origin_ms -= 1000
		var outcome := resumed.settle(0)
		var finish := resumed.elapsed_ms()
		check(finish >= (arena + 1) * 1000 and resumed._clock_running != resumed.state.complete,
			"Only the final victory stops the career clock")
		var id := "ending" if arena == data.arenas.size() - 1 else Story.arena_id(arena + 1)
		check(resumed.pending_journey().id == id, "Champion victory queues the next journey")
		var gold: int = resumed.state.gold
		var xp: int = resumed.state.xp
		check(resumed.settle(0) == outcome and resumed.state.gold == gold and resumed.state.xp == xp,
			"Settling a victory twice does not duplicate rewards")
		var reload := Campaign.new(data)
		check(reload.resume(81) and reload.pending_journey().id == id, "Victory and its journey survive restart")
		check(reload.advance_journey(id, 0, true), "Skip the saved journey")
		if id == "ending":
			check(not reload._clock_running and reload.elapsed_ms() == finish and reload.read_slot(81).elapsed_ms == finish,
				"Reloading and skipping the ending leave the winning time unchanged")
		check(reload.state.gold == gold and reload.state.xp == xp, "Skipping changes neither rewards nor experience")
		resumed = reload
	check(resumed.state.complete and resumed.arena_index() == 5, "The ending retains the final championship")
	resumed.state.erase("journey")
	resumed.save()
	check(resumed.resume(81) and resumed.pending_journey().is_empty(), "Older saves do not replay historical chapters")
	resumed.create(82, "Unfinished", 0, 0, data.build_stats("weapon", 10))
	var snapshot := resumed.start_bout(false, 55)
	check(not snapshot.is_empty() and resumed.pending_journey().is_empty(), "An unfinished fight takes precedence over story navigation")
	var ui = Game.instantiate()
	if capture:
		screen = SubViewport.new()
		screen.size = Vector2i(1200, 800)
		screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(screen)
		screen.add_child(ui)
	else:
		root.add_child(ui)
	ui.sound.enabled = false
	ui.music_enabled = false
	ui.town_music_enabled = false
	ui.venue_music_enabled = false
	ui.game.create(0, "Aster", 2, 3, data.build_stats("weapon", 10))
	ui.show_town()
	check(ui.current_screen == "journey", "Creation routes through the opening before town")
	ui.journey_view.set_process(false)
	if capture:
		ui.venue_music_enabled = true
		ui._sync_audio()
		check(ui.music_player.playing and ui.music_player.stream == ui.journey_view.music(), "Opening score starts")
		ui.journey_view.toggle_pause()
		ui._sync_audio()
		check(ui.music_player.stream_paused, "Pausing reading pauses the score")
		ui.journey_view.toggle_pause()
		ui._sync_audio()
		check(not ui.music_player.stream_paused, "Resuming reading resumes the score")
		ui.town_music_enabled = true
		ui.sound.enabled = true
	ui.journey_view._process(19.9)
	check(ui.journey_view.section == 0, "A passage remains visible for its full twenty seconds")
	ui.journey_view.toggle_pause()
	ui.journey_view._process(50)
	check(ui.journey_view.section == 0, "Pausing reading stops automatic advancement")
	ui.journey_view.toggle_pause()
	ui.journey_view._process(.11)
	check(ui.journey_view.section == 1 and ui.game.pending_journey().section == 1, "Automatic advance saves the next passage")
	ui.journey_view.toggle_pause()
	ui.journey_view.request_advance(false)
	check(ui.journey_view.section == 2 and not ui.journey_view.reading_paused,
		"Manual continue from a paused story starts the next scene")
	ui._advance_journey(true)
	check(ui.current_screen == "town", "Skipping the opening arrives in the Amber Ring")
	ui.game.state.arena = 1
	ui.game.state.pending = true
	ui.game.state.pending_points = 2
	ui.game.state.journey = {"id": "iron-court", "section": 2}
	ui.show_town()
	check(ui.current_screen == "journey", "The champion journey precedes level allocation")
	ui._advance_journey(false)
	check(ui.current_screen == "allocate", "Arrival still requires spending earned level points")
	ui.game.state.pending = false
	var activities := []
	var local_events := ["", "patrol", "apprentice", "pilgrim", "neighbour", "vigil"]
	var scores := []
	for arena in data.arenas.size():
		ui.game.state.arena = arena
		ui.game.state.level = 1 if arena == 0 else int(data.arenas[arena - 1].cap) + 1
		ui.show_town()
		var stage: Stage = ui.content.get_child(0)
		check(stage.arena == arena and stage._backdrop.resource_path.contains("town/backdrop"), "Town uses its destination artwork")
		var gate := stage._town_ambience._gate
		var arena_art := "res://content/arenas/%s/backdrop-compact.webp" % Story.arena_id(arena)
		check(gate.painting != null and gate.painting.resource_path == arena_art and not gate._layers.is_empty(),
			"The gate opens onto the local combat stage in " + Story.arena_id(arena))
		for layer in gate._layers:
			check(not Geometry2D.triangulate_polygon(layer.points).is_empty(), "The gate outline can be drawn")
		if arena > 0:
			check(stage._town_ambience is Stage.VenueTownAmbience, "Destinations use local ambient activities")
			var town := stage._town_ambience as Stage.VenueTownAmbience
			check(town.layout.job not in activities, "Every town needs a different local routine")
			activities.append(town.layout.job)
			var job: String = "apprentice" if arena == 2 else town.layout.job
			var working := town.pedestrians(6).filter(func(actor): return actor.scene == job and actor.pace == 0)
			check(working.size() == (0 if arena in [3, 4] else 1), "The arrival routine fits " + Story.arena_id(arena))
			var event: String = local_events[arena]
			var participants := town.pedestrians(6).filter(func(actor): return actor.scene == event)
			check(participants.is_empty() == (arena in [3, 4]), "Suncrest and Crimson Vale delay visits until after arrival")
		stage.elapsed = 6
		stage._town_ambience.advance(6)
		await process_frame
		await _capture("town-" + Story.arena_id(arena))
		if arena > 0:
			var seen_again := false
			var returning: String = "wardkeeper" if arena == 2 else local_events[arena]
			# Pedestrians are hidden at age zero. Sample inside their first second
			# even when a scheduled errand starts exactly on a tick.
			for tick in range(13, 149):
				var second := tick * .5
				stage._town_ambience.advance(second)
				if arena == 4 and not stage._town_ambience.event.is_empty():
					seen_again = true
				for actor in stage._town_ambience.pedestrians(second):
					if (actor.scene == returning or (arena == 3 and actor.scene == "gardener")) and actor.age < 1:
						seen_again = true
					check(actor.scene not in ["stumble", "chase", "carry", "porter", "chat"],
						"Quarry street scenes stay in Amber Ring")
			check(seen_again, "Local events repeat after a break in " + Story.arena_id(arena))
		if Story.arena_id(arena) == "iron-court":
			var life := stage._town_ambience as Stage.VenueTownAmbience
			var last_event := ""
			var count := 0
			for second in range(75, 300):
				life.advance(second)
				if not life.event.is_empty() and life.event != last_event:
					check(life.event in life.layout.watch.EVENTS, "Iron Court's occasional visitors belong to the watch district")
					last_event = life.event
					count += 1
			check(count >= 2, "Different rare events arrive between ordinary patrols")
			ui._enter_shop("armor")
			ui.show_town()
			stage = ui.content.get_child(0)
			check(stage._town_ambience == life and stage.elapsed == 299, "A shop visit keeps the Iron Court event clock")
		if Story.arena_id(arena) in ["glass-crucible", "suncrest-bastion", "crimson-reliquary", "hollowroot-vault"]:
			var workshop = stage._town_ambience
			ui._enter_shop("armor")
			ui.show_town()
			stage = ui.content.get_child(0)
			check(stage._town_ambience == workshop and stage.elapsed == 74, "Shopping preserves the event clock in " + Story.arena_id(arena))
		if capture:
			check(ui.music_player.playing and ui.music_player.stream == ui._town_music(), "Local music plays on arrival")
			check(ui.sound._rain_requested == (Story.arena_id(arena) == "iron-court"), "Rain belongs to the Iron Court")
			if ui.sound._rain_requested:
				check(ui.sound._rain.playing and ui.sound._rain.stream.loop, "Rain loops under the town music")
			ui.show_arena()
			await process_frame
			check(ui.sound._rain_requested == (Story.arena_id(arena) == "iron-court"), "Only the Iron Court arena shares its town's rain")
		ui.game.state.journey = {"id": Story.arena_id(arena), "section": 0 if arena == 0 else 1}
		ui._show_journey()
		ui.journey_view.set_process(false)
		ui.venue_music_enabled = true
		var road: Array = ui.journey_view.chapter.sections[ui.journey_view.section].path
		check(road[1][1] < road[0][1], "The road recedes toward " + Story.arena_id(arena))
		if arena == 0:
			check(road[1][0] < road[0][0], "The quarry approach bends left toward the Amber Ring")
		for passage in ui.journey_view.chapter.sections:
			check(passage.music not in scores, "Each passage has its own score")
			scores.append(passage.music)
		check(ui._music_for_screen().resource_path == ui.journey_view.chapter.sections[ui.journey_view.section].music,
			"The music follows the saved passage")
		ui.journey_view._process(8)
		await process_frame
		check(ui.journey_view._footer.get_global_rect().end.y <= ui.size.y + 1, "Narration controls fit the viewport")
		await _capture("journey-" + Story.arena_id(arena))
		if capture:
			check(not ui.sound._rain_requested, "Rain fades when the journey starts")
			check(ui.journey_view._traveller.velocity_x * (road[1][0] - road[0][0]) > 0,
				"The fighter faces along the road to " + Story.arena_id(arena))
			for section in 3:
				ui.journey_view.show_section(section)
				ui.journey_view._process(7)
				await _capture("scene-%s-%d" % [Story.arena_id(arena), section])
		ui.journey_view.show_section(2)
		check(ui.journey_view._traveller.show_rival and ui.journey_view._traveller.rival_look.has("champion_weapon"),
			"Each introduction shows the champion with their signature gear")
		ui.game.state.journey = {}
	ui.game.state.level = ui.game.arena().cap
	ui.game.state.xp = data.rules.xp_levels[ui.game.state.level - 1]
	check(not ui.game.scout_bout(true, 876).is_empty(), "Scout Hollowroot's first round")
	ui.show_town()
	var before: Stage.VenueTownAmbience = ui._town_life
	var visits := {}
	for i in 5:
		before.advance(before._next_scene)
		visits[before.event] = true
	check(visits.has("drowned-oath"), "Scouting alone still allows Sera to visit")
	for round_index in ui.game.arena().tournament.size():
		check(not ui.game.start_bout(true, 876 + round_index).is_empty(), "Start a Hollowroot tournament round")
		ui.game.settle(0)
	ui.show_town()
	for section in 3:
		ui.journey_view.set_process(false)
		ui.journey_view._process(8)
		await _capture("scene-ending-%d" % section)
		ui._advance_journey(false)
	check(ui.current_screen == "town" and ui.game.state.complete and ui.game.pending_journey().is_empty(),
		"Finishing the epilogue returns to the champion's final town")
	check(not ui.game.start_bout(false, 912).is_empty(), "Champions can still play regular bouts")
	var encore: Dictionary = ui.game.settle(0)
	check(not encore.complete and not encore.unlocked and ui.game.state.complete and ui.game.pending_journey().is_empty(),
		"A regular win after the epilogue must not celebrate the championship again")
	var after: Stage.VenueTownAmbience = ui._town_life
	var cues := []
	after.sound_requested.connect(func(cue): cues.append(cue))
	visits.clear()
	for i in 12:
		after.advance(after._next_scene)
		visits[after.event] = true
		check(after.event != "drowned-oath", "Sera no longer appears after the player wins the title")
		if i % 4 == 3:
			check(visits.has_all(["great-bloom", "white-stag", "river-surge", "missing-name"]),
				"All four other Hollowroot events remain available")
			visits.clear()
	check(cues.size() == 12 and "drowned-oath" not in cues, "The champion's town never plays Sera's cue")
	if capture:
		# As on game exit, stop playback and let the mixer release the last crossfade.
		ui.quitting = true
		ui.sound.stop()
		ui.music_player.stop()
		ui.fading_music.stop()
		await create_timer(.3).timeout
	ui.free()
	await process_frame
	for failure in failures:
		printerr(failure)
	if failures.is_empty():
		print("Campaign journey save, progression, timing, navigation, and town checks passed.")
	quit(0 if failures.is_empty() else 1)

func _capture(filename: String) -> void:
	if not capture:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var directory := "/tmp/cinder-campaign-captures"
	DirAccess.make_dir_recursive_absolute(directory)
	screen.get_texture().get_image().save_png(directory.path_join(filename + ".png"))
