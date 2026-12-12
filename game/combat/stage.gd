extends Control
## Draws the town, fighter previews, and arena. Duel events supply the outcome of each animated move.

signal foot_planted(armored: bool)
signal swing_released
signal impact_reached
signal turn_animation_finished
signal town_sound_requested(cue: String)

const Symbol = preload("res://game/screens/ui_symbol.gd")
const Armor = preload("res://game/combat/armor_art.gd")
const Rig = preload("res://game/combat/fighter_rig.gd")
const DamageSplash = preload("res://game/combat/damage_splash.gd")
const MagicEffects = preload("res://game/combat/magic_effects.gd")
const Duel = preload("res://game/combat/duel.gd")
const Data = preload("res://game/catalog/data.gd")
const Content = preload("res://game/catalog/content_catalog.gd")
const BackdropArt = preload("res://game/screens/backdrop_art.gd")
const ArenaAmbience = preload("res://game/screens/arena/arena_ambience.gd")
const TownActors = preload("res://game/screens/town/town_actors.gd")
const ShopAmbience = preload("res://game/screens/shops/shop_ambience.gd")
const TownAmbience = preload("res://game/screens/town/town_ambience.gd")
const SPELLS = preload("res://content/spells/shared/projectiles.png")
const TOWN_DESIGN_SIZE := TownAmbience.DESIGN_SIZE
const TOWN_GROUND_HORIZON := TownAmbience.HORIZON
const TOWN_BACKGROUND_GAP := 27.0
const MAX_WALK_STEP := 490.0
const GLASSGUARD = preload("res://content/spells/shared/glass-crucible-icons.png")
const POCKET_ANVIL = preload("res://content/spells/pocket-anvil/icon.png")
const BASTION_SPELLS := {7: preload("res://content/spells/dawnbolt/effect.webp"), 8: preload("res://content/spells/sunseal/effect.webp")}
const RIVAL_PALETTES := [Color.WHITE, Color("#c5d5e5"), Color("#e1ac96"), Color("#a2b1ac"), Color("#d2bc9e")]
const SPELL_CONTACT := .60
const FIREBALL_ART := 0
const FALLING_EMBER_ART := 2
const RED_RUPTURE_ART := 9
const SPOREFALL_ART := Content.SPOREFALL_ART
const MURK_WAVE_ART := Content.MURK_WAVE_ART
const PROJECTILE_ART := [FIREBALL_ART, FALLING_EMBER_ART, SPOREFALL_ART]
const FIREBALL_RELEASE := .28
const SPELL_PREVIEW_DURATION := 1.9
const SPELL_PREVIEW_INTERVAL := 5.0
const MOVEMENT_PREVIEW_CONTACT := .43
const MOVEMENT_PREVIEW_RESET := .72
const SPELL_COLORS := [Color("#ffc378"), Color("#cf9eff"), Color("#ffb66e"), Color("#7cdfff"),
	Color("#e59bff"), Color("#d5b4e9"), Color("#ff855d"), Color("#f6c558"), Color("#ffc55e"), Color("#ff544d"),
	Color("#b6f573"), Color("#a6d96e"), Color("#bac1a8")]
const FIRE_CORES := {0: Color("#fff9bd"), 2: Color("#ffad65"), 3: Color("#c5f6ff"), 6: Color("#ffd777"), 8: Color("#fff0a6"), RED_RUPTURE_ART: Color("#ffd0a9")}
const FIRE_EDGES := {0: Color("#ff5025"), 2: Color("#ff662b"), 3: Color("#366fea"), 6: Color("#f04d78"), 8: Color("#ff7a36"), RED_RUPTURE_ART: Color("#d03036")}
const STRIKE_COLORS := {"quick": Color("#7ee8ff"), "attack": Color("#ffca6e"),
	"power": Color("#ff9156"), "lunge": Color("#a5eaff")}
const STRIKE_RELEASE := {"quick": .57, "attack": .73, "power": .83, "lunge": .76}
# Resting wrist position and angle in the rig's source coordinates.
# Turn the sabre forearm and hand forward together around the elbow.
const BLADE_REST_HAND := Vector3(823.33, 540.08, deg_to_rad(10.0))
const BLUNT_REST_HAND := Vector3(799, 655, .10)
# Shaft angles relative to the painted fist, before the wrist turns.
const BLADE_GRIP_ANGLE := deg_to_rad(-72.0)
const BLUNT_GRIP_ANGLE := deg_to_rad(-49.0)
const SWING_TRACE_TIME := .10
const OPENING_WIDTH := .60
# Express clearances in fighter heights so tuning the step doesn't move the pits
# under the boots or crowd the fighters' hands at the closest distance.
const SPACE_PER_FIGHTER_HEIGHT := .16
const MIN_GUARD_WIDTH := .39
const PIT_SPACE := .525 / SPACE_PER_FIGHTER_HEIGHT
const EDGE_ROOM := .945
const ARENA_MARGIN := EDGE_ROOM / SPACE_PER_FIGHTER_HEIGHT
const CLOSE_CONTACT := .50
const MAX_REACH_STEP := .45
const PREVIEW_SPACE := .37
const SHIELD_CENTER := Armor.SHIELD_CENTER

class FighterPoints:
	var hand := Vector2.ZERO
	var weapon_tip := Vector2.ZERO
	var chest := Vector2.ZERO
	var shield := Vector2.ZERO
	var has_shield := false
	var neck := Vector2.ZERO
	var elbow := Vector2.ZERO
enum Ambience {OFF, REDUCED, FULL}
var ambience := Ambience.FULL:
	set(value):
		ambience = value
		queue_redraw()
var room: ShopAmbience
var daylight := 0
var tired := false
var _scuffs: Array[Vector2] = []
var _ambient_time := 0.0
var kind := "town"
var data: RefCounted
var bout_items: Dictionary = {}
var left_loadout: Dictionary = {}
var right_loadout: Dictionary = {}
var skin := 0
var hair := 0
var rival_skin := 0
var rival_hair := 0
var rival_look: Dictionary = {}
var show_rival := true
var use_rival_weapon_art := true
var arena := 0:
	set(value):
		arena = value
		if is_node_ready():
			_sync_backdrop()
var positions: Array = [3, 7]
var previous_positions: Array = []
var arena_width := 10
var opening_distance := 5
var mirrored_arena := false
var walk_cycles := 1
var event: Dictionary = {}
var elapsed := 0.0
var action_time := .54
var impact_time := .24
var idle_time := 0.0
var spell_art := 0
# Shops can place the live preview directly on their own background.
var open_preview := false
var preview_spell_icon: Texture2D
var preview_spell_effect := "damage"
var preview_spell: Dictionary = {}
var preview_etching_rank := 1
var crimson_wards: Array[bool] = [false, false]
var wards: Array = [0, 0]
var enchantments: Array = [0, 0]
var etching_ranks: Array[int] = [1, 1]
var full_arena := false
var lethal_bout := false
var finisher := ""
var finishing_spell_art := -1
var has_pits := false
var impact_played := false
var contact_hold_left := 0.0
var contact_hold_elapsed := 0.0
var damage_splashes: Array[DamageSplash] = [DamageSplash.new(), DamageSplash.new()]
var impact_anchor_set := false
var impact_anchor := Vector2.ZERO
var wound_anchor := Vector2.ZERO
var neck_anchor := Vector2.ZERO
var elbow_anchor := Vector2.ZERO
var swing_trace: Array[Vector3] = []
var result_winner := -2
var celebration_time := 0.0
var _backdrop: Texture2D
var _arena_ambience: ArenaAmbience
var _town_ambience: TownAmbience
var _armor_pieces: Dictionary = {}
var _weapon_textures: Dictionary = {}
var _rest_widths: Dictionary = {}
var _weapon_halos: Dictionary = {}

func _ready() -> void:
	add_to_group("ambient_stages")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = kind in ["town", "arena_preview"]
	if kind == "town":
		if data != null:
			_town_ambience = TownAmbience.new(data)
			_town_ambience.daylight = daylight
			_town_ambience.sound_requested.connect(town_sound_requested.emit)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(queue_redraw)
	get_window().size_changed.connect(_sync_backdrop)
	_sync_backdrop()

func _sync_backdrop() -> void:
	var stem := ""
	match kind:
		"town": stem = BackdropArt.TOWN
		"battle", "arena_preview": stem = Content.arena(arena).get("backdrop", "")
	if stem.is_empty():
		return
	var path := BackdropArt.texture_path(stem, get_window().size)
	if _backdrop == null or _backdrop.resource_path != path:
		if kind != "town" and (_backdrop == null or _backdrop.resource_path.get_base_dir() != path.get_base_dir()):
			_arena_ambience = ArenaAmbience.new(stem)
		_backdrop = load(path)
	queue_redraw()

func set_rival(fighter: Dictionary, player_level: int, champion: Dictionary = {}) -> void:
	right_loadout = fighter.loadout
	rival_skin = int(fighter.get("skin", 0))
	rival_hair = int(fighter.get("hair", 0))
	var look: Dictionary = fighter.get("look", {})
	# Older saves can supply a build without an armor look. Derive one while keeping the saved proportions.
	if not look.has("armor"):
		var legacy_build := int(look.get("build", 100))
		look = Data.rival_look(str(fighter.name).hash(), player_level)
		look.build = legacy_build
	rival_look = look
	if not champion.is_empty():
		var armor := {}
		for slot in Data.SLOTS:
			armor[slot] = champion.armor_family
		rival_look = {
			"armor": armor, "build": champion.build, "palette": 0,
			"champion_weapon": champion.weapon_art,
			"stance": champion.get("stance", {}), "tint": champion.get("armor_tint", Color.WHITE),
		}

func _spell_preview_casting() -> bool:
	return open_preview and kind == "spell" and elapsed < SPELL_PREVIEW_DURATION

func _movement_spell_preview() -> bool:
	return preview_spell_effect in ["push", "pull"]

func _process(delta: float) -> void:
	if ambience != Ambience.OFF:
		var before := _ambient_time
		_ambient_time += delta
		if room != null:
			queue_redraw()
			if room.kind == "weapon" and ambience == Ambience.FULL and TownAmbience.crossed_beat(before, _ambient_time):
				town_sound_requested.emit("smith")
	if open_preview and kind == "spell":
		var was_casting := _spell_preview_casting()
		elapsed = fposmod(elapsed + delta, SPELL_PREVIEW_INTERVAL)
		var resetting := _movement_spell_preview() and elapsed >= SPELL_PREVIEW_INTERVAL - MOVEMENT_PREVIEW_RESET
		# Movement spells hold the result before the rival steps back to their mark.
		if was_casting or _spell_preview_casting() or resetting:
			queue_redraw()
	elif kind == "town":
		if ambience == Ambience.OFF:
			return
		if ambience == Ambience.FULL:
			elapsed += delta
			if _town_ambience != null:
				_town_ambience.advance(elapsed)
		queue_redraw()
	elif kind in ["arena_preview", "avatar"]:
		if kind == "avatar" and not event.is_empty():
			elapsed = minf(elapsed + delta, action_time)
			if elapsed >= action_time:
				event = {}
		idle_time += delta
		queue_redraw()
	elif full_arena:
		idle_time += delta
		if result_winner >= 0:
			celebration_time = minf(celebration_time + delta, 1.35)
		if not event.is_empty() and elapsed < action_time:
			var previous_elapsed := elapsed
			var hold := minf(delta, contact_hold_left)
			contact_hold_left -= hold
			contact_hold_elapsed += hold
			elapsed = minf(elapsed + (delta - hold), action_time)
			var swing_time := impact_time * float(STRIKE_RELEASE.get(event.action, .7))
			if event.action in ["advance", "retreat"]:
				var steps := walk_cycles
				for step in steps:
					for plant in [.49, .94]:
						var cue: float = (step + plant) * action_time / steps
						if previous_elapsed < cue and elapsed >= cue:
							var kit := left_loadout if event.side == 0 else right_loadout
							if ambience == Ambience.FULL:
								var mark := _battle_marks(previous_positions).lerp(_battle_marks(positions), (step + plant) / steps)
								_scuffs.append(Vector2(mark[event.side], -.018 if plant < .5 else .015))
								if _scuffs.size() > 32:
									_scuffs.pop_front()
							foot_planted.emit(not str(kit.get("armor", {}).get("shoes", "")).is_empty())
			if event.action in Duel.WEAPON_ACTIONS and previous_elapsed < swing_time and elapsed >= swing_time:
				swing_released.emit()
			if not impact_played and elapsed >= impact_time:
				impact_played = true
				if _arena_ambience != null and ambience == Ambience.FULL:
					_arena_ambience.react(event, _ambient_time)
				if _landed_strike():
					elapsed = impact_time
					contact_hold_left = .095 if event.action == "power" and not event.blocked else (.065 if event.blocked or event.critical else .040)
				show_damage(idle_time)
				# The controller updates the HUD and plays contact audio at this animation cue.
				impact_reached.emit()
			if elapsed >= action_time:
				turn_animation_finished.emit()
		queue_redraw()

## Keep both sets of positions so the renderer can animate movement after the duel has applied it.
func animate(change: Dictionary) -> void:
	result_winner = -2
	previous_positions = positions.duplicate()
	positions = change.positions.duplicate()
	event = change
	if event.get("utility") == "shield":
		crimson_wards[event.side] = event.get("spell_id") == "holdfast"
	elapsed = 0.0
	impact_played = false
	contact_hold_left = 0.0
	contact_hold_elapsed = 0.0
	impact_anchor_set = false
	swing_trace.clear()
	finisher = ""
	finishing_spell_art = -1
	if lethal_bout and _knockout():
		var kit := left_loadout if int(event.side) == 0 else right_loadout
		if event.action == "cast":
			finishing_spell_art = _casting_art(int(event.side))
			match finishing_spell_art:
				1, 4, 7: finisher = "ash"
				5: finisher = "crush"
				SPOREFALL_ART, MURK_WAVE_ART: finishing_spell_art = -1
				_: finisher = "burn"
		elif event.action in Duel.WEAPON_ACTIONS and int(_item(kit.get("weapon", "")).get("art", 1)) != 1:
			finisher = "arm" if event.action == "power" else "decapitation"
		else:
			finisher = "heart"
	match event.action:
		"attack":
			impact_time = .35
			action_time = .83 if event.critical else .72
		"quick":
			impact_time = .17
			action_time = .58 if event.critical else .44
		"power":
			impact_time = .56
			action_time = 1.09 if event.critical else .98
		"lunge":
			impact_time = .42
			action_time = .98 if event.critical else .85
		"cast":
			match str(event.get("utility", "")):
				"shield": action_time = .69
				"push": action_time = .76
				"pull": action_time = .91
				"enchant": action_time = .85
				_: action_time = .88
			impact_time = action_time * SPELL_CONTACT
			if event.get("utility") == "push":
				# Preserve the cast cue and leave time to settle after a long shove.
				action_time = maxf(action_time, impact_time + _shove_time(1 - event.side) + .06)
		"advance", "retreat":
			# Wider screens may need several boot plants to cover one combat space.
			var build := _build_scale(rival_look) if event.side == 1 else 1.0
			walk_cycles = maxi(_step_count(event.side), ceili(_move_length() / (.195 * build)))
			action_time = .37 if walk_cycles == 1 else .55 + .15 * (walk_cycles - 2)
			impact_time = action_time * .49
		"jump", "jump_back":
			impact_time = .62
			action_time = .93
		"sleep":
			impact_time = .22
			action_time = .74
		"taunt":
			impact_time = .36
			action_time = .87
		_:
			impact_time = .22
			action_time = .45
	if event.action in Duel.WEAPON_ACTIONS:
		var kit := left_loadout if event.side == 0 else right_loadout
		var tempo := 1.0
		match _swing_style(kit):
			"dagger": tempo = .82
			"hammer": tempo = 1.15
			"mace": tempo = 1.07
			"sabre": tempo = .94
		action_time *= tempo
		impact_time *= tempo
		# Give a longer stride time to land before the swing connects.
		if _uses_high_guard(kit) and previous_positions[1] - previous_positions[0] > 1:
			impact_time += .14
			action_time += .24
	if _landed_strike():
		action_time = maxf(action_time, impact_time + .35)
	if event.get("ring_out", false):
		action_time += .55
	elif not finisher.is_empty():
		action_time += 1.12
	elif event.has("yielded"):
		action_time += .58
	elif _knockout():
		action_time += .78
	queue_redraw()

func _step_count(side: int) -> int:
	return maxi(1, absi(int(positions[side]) - int(previous_positions[side])))

func _move_length() -> float:
	var start := _battle_marks(previous_positions)
	var finish := _battle_marks(positions)
	return absf(finish[event.side] - start[event.side]) * SPACE_PER_FIGHTER_HEIGHT

func _shove_time(side: int) -> float:
	if event.get("ring_out", false) or event.get("utility") == "pull":
		return .32
	return minf(.40, .18 + .04 * _step_count(side))

func _swing_style(gear: Dictionary) -> String:
	var item := _item(gear.get("weapon", ""))
	match str(item.get("id", "")):
		"dagger": return "dagger"
		"bellringer", "gatebreaker", "rootmaul", "sealbreaker": return "hammer"
		"glass_sabre", "fenblade": return "sabre"
	if int(item.get("art", 0)) == 1:
		return "mace"
	return "long" if int(item.get("reach", 1)) > 1 else "short"

func celebrate(winner: int) -> void:
	result_winner = winner
	celebration_time = 0.0
	queue_redraw()

func _knockout() -> bool:
	return (not event.is_empty() and not event.get("ring_out", false)
		and not event.has("yielded") and event.damage > 0 and event.health[1 - int(event.side)] <= 0)

func show_damage(time: float) -> void:
	if not event.is_empty():
		damage_splashes[1 - event.side].show_hit(event, time, _bloodied_hit())

func _bloodied_hit() -> bool:
	return ((event.damage > 0 or event.get("first_blood", false)) and not event.get("ring_out", false)
		and (event.action in Duel.WEAPON_ACTIONS or event.action == "cast"))

func _landed_strike() -> bool:
	return not event.get("miss", false) and (event.damage + event.armor_hit > 0 or event.has("shield_absorbed") or event.get("first_blood", false)) and event.action in Duel.WEAPON_ACTIONS

func preview_swing() -> void:
	if kind == "avatar" and not left_loadout.get("weapon", "").is_empty():
		animate({"action": "attack", "side": 0, "positions": positions, "blocked": false,
			"damage": 0, "armor_hit": 0, "critical": false, "miss": false})

func _draw_portrait() -> void:
	var height := _portrait_height()
	var center := .5
	if open_preview:
		center = .39 if _swing_style(left_loadout) in ["sabre", "long"] else .43
	var phase := elapsed / action_time
	var approach := minf(1, elapsed / impact_time)
	var recovery := maxf(0, (elapsed - impact_time) / (action_time - impact_time))
	if not event.is_empty():
		var focus := smoothstep(0, .48, approach) * (1.0 - smoothstep(.48, 1, recovery))
		center = lerpf(center, .35, focus)
		height = lerpf(height, minf(height, size.x * .82), focus)
	var at := Vector2(size.x * center, (size.y + height) * .5)
	if room != null:
		at.y = size.y * .795
		if room.kind == "armor":
			at.x = size.x * .455
			height = minf(height, size.x * 1.09)
		height = minf(height, size.y * .72)
	if open_preview:
		_draw_fighter_shadow(at, height)
	if not event.is_empty():
		_draw_fighter(at, height, left_loadout, 0, approach, recovery, phase, 0)
	else:
		_avatar(at, height, left_loadout, false, skin, hair, _idle_pose(left_loadout, {}, idle_time))

func _draw() -> void:
	if room != null:
		room.draw(self, _ambient_time, ambience)
	if not open_preview and kind != "town":
		draw_rect(Rect2(Vector2.ZERO, size), Color("#1a2024"))
	match kind:
		"town":
			var art := town_art_rect()
			var view := art.intersection(Rect2(Vector2.ZERO, size))
			if not view.has_area() or _backdrop == null:
				return
			var to_source := _backdrop.get_size() / art.size
			var crop := Rect2((view.position - art.position) * to_source, view.size * to_source)
			draw_texture_rect_region(_backdrop, view, crop)
			if _town_ambience != null and ambience != Ambience.OFF:
				_town_ambience.draw_details(self, _backdrop, art, view, elapsed if ambience == Ambience.FULL else _ambient_time, ambience)
				if ambience == Ambience.FULL:
					TownActors.draw(self, _backdrop, art, elapsed, daylight)
			_draw_town_figures(art, view)
		"avatar":
			_draw_portrait()
		"battle":
			_draw_battle()
		"arena_preview":
			_draw_arena_preview()
		"spell":
			if _movement_spell_preview():
				_draw_movement_spell_preview()
				return
			var phase := fmod(elapsed, SPELL_PREVIEW_DURATION) / SPELL_PREVIEW_DURATION
			var resting := open_preview and not _spell_preview_casting()
			var caster_x := size.x * (.31 if open_preview else .24)
			var feet_y := size.y * (.80 if open_preview else .9)
			var caster_height := minf(size.y * .64, size.x * .79) if open_preview else size.y * .63
			if room != null and ambience == Ambience.FULL:
				room.circle(self, Vector2(caster_x, feet_y), caster_height * .32, _ambient_time)
			var etching := 0.0
			var ward := 0.0
			if preview_spell_effect == "enchant":
				etching = smoothstep(.24, .55, phase) * (1.0 - smoothstep(.85, 1.0, phase))
			elif preview_spell_effect == "shield":
				ward = smoothstep(.10, .51, phase) * (1.0 - smoothstep(.90, 1.0, phase))
			var pose := _rest_pose(left_loadout)
			if not resting:
				if preview_spell_effect == "damage":
					_cast_arm(pose, left_loadout, spell_art, phase)
				elif preview_spell_effect == "shield":
					_brace(pose, sin(phase * PI) * .69, true, _weapon_rotation(left_loadout))
				else:
					pose.weapon_arm += Vector3(.12, -.33, -.22) * sin(phase * PI)
			if resting:
				pose = _rest_pose(left_loadout)
				etching = .65 if preview_spell_effect == "enchant" else 0.0
				ward = .72 if preview_spell_effect == "shield" else 0.0
			var fighter := _avatar(Vector2(caster_x, feet_y), caster_height, left_loadout, false, skin, hair,
				pose, {}, 0.0, false, Rig.SkinPart.WHOLE, Color.WHITE, etching, preview_etching_rank, ward)
			if resting:
				if preview_spell_effect != "shield":
					_draw_shop_spell_icon()
				return
			var target := Vector2(size.x * (.75 if open_preview else .70), size.y * .81)
			var height := minf(size.y * .72, size.x * .35)
			if preview_spell_effect == "damage":
				if spell_art == FIREBALL_ART:
					target.y = fighter.hand.y
				elif spell_art in [FALLING_EMBER_ART, SPOREFALL_ART, MURK_WAVE_ART]:
					target.y = feet_y - caster_height * .55
				_draw_spell(fighter.hand, target, height, spell_art, phase, 1.0, feet_y)
			elif preview_spell_effect != "shield":
				var approach := minf(1.0, phase / .51)
				var recovery := maxf(0.0, (phase - .51) / .49)
				var destination := target - Vector2(0, height * .26)

				MagicEffects.cast(self, preview_spell_effect, fighter.hand, destination, height, approach, recovery, 1.0, preview_etching_rank)

func _draw_movement_spell_preview() -> void:
	# Frame two fighters and reserve enough room to show the full push inside the shop panel.
	var pulling := preview_spell_effect == "pull"
	var gap := 3 if pulling else 2
	var travel := Duel.spell_movement_limit(data.rules, preview_spell, gap)
	travel = mini(travel, gap - 1 if pulling else int(data.rules.arena_size) - gap)
	var cast_phase := minf(elapsed / SPELL_PREVIEW_DURATION, 1.0)
	var approach := minf(cast_phase / MOVEMENT_PREVIEW_CONTACT, 1.0)
	var recovery := maxf(0.0, (cast_phase - MOVEMENT_PREVIEW_CONTACT) / (1.0 - MOVEMENT_PREVIEW_CONTACT))
	var reset := clampf((elapsed - (SPELL_PREVIEW_INTERVAL - MOVEMENT_PREVIEW_RESET)) / MOVEMENT_PREVIEW_RESET, 0.0, 1.0)
	var slide := smoothstep(0.0, .73, recovery) if pulling else 1.0 - pow(1.0 - clampf(recovery / .58, 0.0, 1.0), 3.0)
	var moved := travel * slide * (1.0 - smoothstep(0.0, 1.0, reset))
	var span := (gap + (-moved if pulling else moved)) * PREVIEW_SPACE
	var height := minf(size.y * .58, size.x / (span + 1.0))
	if height <= 0.0:
		return
	var distance := height * PREVIEW_SPACE
	var displacement := moved * distance
	var caster_feet := Vector2((size.x - span * height) * .5, size.y * (.79 if room != null else .66))
	if room != null and ambience == Ambience.FULL:
		room.circle(self, caster_feet, height * .30, _ambient_time)
	var rival_feet := caster_feet + Vector2(gap * distance + displacement * (-1.0 if pulling else 1.0), 0.0)
	_draw_fighter_shadow(caster_feet, height)
	_draw_fighter_shadow(rival_feet, height)

	var recoil := smoothstep(0.0, .13, recovery) * (1.0 - smoothstep(.48, .94, recovery))
	var rival_pose := _rest_pose({})
	rival_pose.weapon_arm += Vector3(.08, -.19, .16) * recoil
	rival_pose.off_arm += Vector3(-.12, -.18, .20) * recoil
	var step := sin(reset * TAU * 2.0) * sin(reset * PI)
	rival_pose.lead_leg = Vector3(-.26, .17, -.04) * step
	rival_pose.rear_leg = Vector3(.26, -.17, .04) * step
	var rival := _avatar(rival_feet, height, {}, true, 2, 2, rival_pose, {},
		recoil * (.17 if pulling else -.22), false, Rig.SkinPart.WHOLE, Color("#bbb8bf"))

	var reach := smoothstep(.05, .37, approach) * (1.0 - smoothstep(.55, 1.0, recovery))
	var cast_hand := Vector3(883, 536, -.43)
	if pulling:
		cast_hand = cast_hand.lerp(Vector3(772, 574, -.72), smoothstep(0.0, .59, recovery))
	var wrist := _rest_hand(left_loadout).lerp(cast_hand, reach)
	if pulling:
		# Keep long weapons out of the rival's silhouette while they stand next to the caster.
		var hold := smoothstep(.35, .73, recovery) * (1.0 - smoothstep(0.0, .78, reset))
		wrist = wrist.lerp(Vector3(747, 590, -1.04), hold)
	var caster_pose := _rest_pose(left_loadout)
	caster_pose.weapon_arm = Rig.aim_weapon_arm(Vector2(wrist.x, wrist.y), wrist.z)
	var caster := _avatar(caster_feet, height, left_loadout, false, skin, hair, caster_pose)
	if cast_phase < 1.0:
		var effect_height := height * .76
		if pulling:
			effect_height = clampf((rival.chest.x - caster.hand.x) * 2.0, height * .34, effect_height)
		var target := rival_feet if spell_art == Content.ROOT_SNARE_ART else rival.chest
		MagicEffects.cast(self, preview_spell_effect, caster.hand, target, effect_height, approach, recovery, 1.0, 1, spell_art)

func _draw_fighter_shadow(feet: Vector2, height: float, opacity: float = 1.0) -> void:
	draw_set_transform(feet, 0.0, Vector2(1.0, .25))
	draw_circle(Vector2.ZERO, height * .24, Color("#160f14", .28 * opacity), true)
	draw_set_transform(Vector2.ZERO)

func _draw_shop_spell_icon() -> void:
	if preview_spell_icon == null:
		return
	var art_size := preview_spell_icon.get_size()
	var limit := minf(size.x * .32, size.y * .25)
	var extent := art_size * (limit / maxf(art_size.x, art_size.y))
	var center := Vector2(size.x * .79, size.y * .53)
	draw_texture_rect(preview_spell_icon, Rect2(center - extent * .5, extent), false)

func _draw_town_figures(art: Rect2, view: Rect2) -> void:
	var scale := art.size.x / TOWN_DESIGN_SIZE.x
	var player_feet := view.position + view.size * Vector2(.49, .94)
	var player_height := view.size.y * .39
	var player_floor := (player_feet.y - art.position.y) / scale
	var player_depth := player_floor - TOWN_GROUND_HORIZON
	if _town_ambience != null and ambience == Ambience.FULL:
		for passerby in _town_ambience.pedestrians(elapsed, player_floor - TOWN_BACKGROUND_GAP):
			var feet: Vector2 = art.position + passerby.feet * scale
			_draw_passerby(passerby, feet, scale, player_height, player_depth)
	if _town_ambience != null:
		_town_ambience.lighting(self, art, _ambient_time)
	_draw_town_player(player_feet, player_height)

func _draw_town_player(feet: Vector2, height: float) -> void:
	_draw_fighter_shadow(feet, height)
	var light: Color = [Color.WHITE, Color.WHITE, Color("#ffdbc7"), Color("#bab5de")][daylight]
	_avatar(feet, height, left_loadout, false, skin, hair, _idle_pose(left_loadout, {}, _ambient_time), {},
		0, false, Rig.SkinPart.WHOLE, light)

func _idle_pose(gear: Dictionary, look: Dictionary, time: float) -> Rig.Pose:
	var pose := _rest_pose(gear, look)
	if ambience == Ambience.OFF:
		return pose
	var breath := sin(time * 2.25)
	var shift := sin(time * .82)
	pose.spine += .015 * breath + .012 * shift
	pose.neck -= .019 * breath
	pose.head += .025 * sin(time * 1.33) - .012 * shift
	pose.off_arm.x -= .025 * breath
	pose.weapon_arm.y += .035 * breath + .018 * shift
	if ambience == Ambience.FULL and gear == left_loadout and look.is_empty():
		# Vary the spacing of gestures. Ease back to the same rest pose before the next.
		var clock := fposmod(time, 37.0)
		var beat := int(clock / 9.25)
		var age := fposmod(clock, 9.25) - sin(beat * 4.1)
		var lift := smoothstep(2.0, 2.86, age) * (1 - smoothstep(3.46, 4.42, age))
		match beat:
			0:
				pose.head += lift * .21
				pose.weapon_arm += Vector3(-.09, -.22, .36) * lift
			1:
				pose.off_arm.x += .18 * lift
				pose.spine -= lift * .055
				pose.head -= lift * .09
			2:
				pose.weapon_arm.z += sin(age * 4) * lift * .14
				pose.neck += .12 * lift
			3:
				pose.spine += lift * .058
				pose.off_arm += Vector3(.08, -.19, .12) * lift
		if tired and kind == "town" and time < 4.0:
			var wipe := smoothstep(.28, 1.14, time) * (1 - smoothstep(1.65, 2.66, time))
			pose.spine += .09 * wipe
			pose.head += .18 * wipe
			var worn: Dictionary = gear.get("armor", {})
			if worn.get("shield", "").is_empty() and not _closed_helmet(worn, look):
				pose.off_arm += Vector3(2.37, 1.84, .16) * wipe
	return pose

# Source-pixel contact points on the profile shoe relative to the ankle.
const STREET_HEEL := Vector2(-42, 119)
const STREET_TOE := Vector2(166, 125)

static func _street_leg(pose: Rig.Pose, side: int, phase: float, contact: Vector3, sink: float, pace: float) -> Vector3:
	var cycle := fposmod(phase + side * .5, 1.0)
	var stride := contact.z
	# Settle onto the heel, roll over the toe, then let the shin swing through.
	var heel := 1.0 - smoothstep(0, .095, cycle) + smoothstep(.82, .975, cycle)
	var toe := smoothstep(.36, .64, cycle) * (1.0 - smoothstep(.64, .82, cycle))
	var pitch := (.70 * toe - .21 * heel) * stride
	var pivot := STREET_TOE if pitch > 0 else STREET_HEEL
	var roll := pivot - pivot.rotated(pitch)
	var swing := TownAmbience.swing_progress(cycle)
	var clearance := sin(PI * swing) * stride
	var ankle := Vector2(467 + contact.x, Rig.ANKLES[side].y + contact.y - sink - 42 * clearance) + roll
	var landing := smoothstep(0, .115, cycle) * (1 - smoothstep(.115, .32, cycle))
	var bend := smoothstep(.47, .69, cycle) * (1 - smoothstep(.69, .94, cycle))
	var flex := 2.5 + 16.0 * landing * pace + 68.0 * bend * stride
	return Rig.pedestrian_leg(pose, side, ankle, flex, pitch)

func _street_step(pose: Rig.Pose, phase: float, contacts: PackedVector3Array, pace: float, gear: Dictionary) -> float:
	var sink := 5.0 + (12.0 + 22.0 * cos((phase - .065) * TAU * 2)) * pace
	pose.rear_leg = _street_leg(pose, 0, phase, contacts[0], sink, pace)
	pose.lead_leg = _street_leg(pose, 1, phase, contacts[1], sink, pace)
	var swing := cos((phase - .015) * TAU) * pace
	pose.spine += .035 * pace + .009 * swing + .012 * sin(phase * TAU * 2) * pace
	pose.neck -= .035 * pace
	pose.head -= .009 * swing + .019 * sin(phase * TAU * 2) * pace
	if gear.get("armor", {}).get("shield", "") != "":
		pose.off_arm += Vector3(-.12, -.08, .08) + Vector3(.12, .03, -.09) * swing
	else:
		pose.off_arm += Vector3(-.18, -.21, .13) + Vector3(.31, .10, -.12) * swing
		pose.off_arm.y += .055 * sin(phase * TAU) * pace
	if gear.get("weapon", "") != "":
		pose.weapon_arm += Vector3(-.13, .06, .03) * swing
	else:
		pose.weapon_arm += Vector3(.32, .85, -.33) + Vector3(-.34, -.13, .12) * swing
	return sink / 1536.0

# Convert the two ground offsets into source pixels. The stride weight
# is independent of perspective and facing direction.
static func _street_contacts(passerby: Dictionary, height: float) -> PackedVector3Array:
	var width := float(passerby.look.get("build", 100)) / 100.0
	var units := 1536.0 / height
	var to_rig := Vector3((-units if passerby.facing_left else units) / width, units, 1)
	return PackedVector3Array([passerby.contacts[0] * to_rig, passerby.contacts[1] * to_rig])

func _draw_passerby(passerby: Dictionary, feet: Vector2, scale: float, player_height: float, player_depth: float) -> void:
	var depth: float = passerby.feet.y - TOWN_GROUND_HORIZON
	var height: float = player_height * passerby.stature * depth / player_depth
	var contacts := _street_contacts(passerby, height / scale)
	var pose := _idle_pose(passerby.loadout, passerby.look, elapsed)
	var crouch := _street_step(pose, passerby.phase, contacts, passerby.pace, passerby.loadout)
	var greeting := maxf(1.0 - passerby.pace, passerby.get("greeting", 0.0))
	pose.head += .19 * greeting
	pose.off_arm.x += .37 * greeting
	if passerby.scene == "chat":
		var talking := sin(elapsed * 4.0 + float(passerby.facing_left) * PI)
		pose.head += .14 * talking * greeting
		pose.weapon_arm += Vector3(-.38, -.42, .05) * maxf(0, talking) * greeting
	if passerby.scene == "stumble":
		pose.spine += .22 * sin(passerby.age * 3.4)
		pose.head -= .17 * sin(passerby.age * 3.4)
		pose.off_arm.x += .63
	elif passerby.scene == "chase":
		pose.spine += .16
		pose.head -= .17
		draw_circle(feet + Vector2(-.17, -.44) * height, height * .058, Color("#b3712c", passerby.tint.a))
	_draw_fighter_shadow(feet - Vector2(0, height * .023), height * .82, passerby.tint.a)
	feet.y += height * crouch
	_avatar(feet, height, passerby.loadout, passerby.facing_left, passerby.skin, passerby.hair, pose, passerby.look,
		0.0, false, Rig.SkinPart.WHOLE, passerby.tint)
	if passerby.scene == "porter":
		var stretcher := feet - Vector2(101 * scale, height * .44)
		var length := 122 * scale
		draw_line(stretcher, stretcher + Vector2.RIGHT * length, Color("#75432a", passerby.tint.a), 6 * scale, true)
		var prone := Rig.Pose.new()
		prone.rear_leg = Rig.street_leg(0, Vector2(135, -13), 0)
		prone.lead_leg = Rig.street_leg(1, Vector2(-122, -13), 0)
		prone.weapon_arm = Vector3(.51, .46, .05)
		prone.off_arm.x = -.36
		prone.head = -.28
		_avatar(stretcher - Vector2(0, length * .14), length, {"armor":{"chest":"mail_chest", "pants":"mail_pants"}},
			false, 1, 2, prone, {}, PI * .5, false, Rig.SkinPart.WHOLE, Color("#cfbbb1", passerby.tint.a))

func town_art_rect() -> Rect2:
	# Keep all four storefronts inside the visible band even on ultrawide screens.
	var art_scale := minf(size.x / TOWN_DESIGN_SIZE.x, size.y * 1.5 / TOWN_DESIGN_SIZE.y)
	var extent := TOWN_DESIGN_SIZE * art_scale
	return Rect2((size - extent) * .5, extent)

func preview_feet(index: int) -> Vector2:
	return size * Vector2(.18 if index == 0 else .82, .865)

func preview_fighter_height() -> float:
	return minf(size.y * .63, size.x * .285)

func _draw_arena_preview() -> void:
	# Keep the painted arena floor in frame even when a wide window crops out the sky.
	_draw_arena_backdrop(.5, 1.0)
	var height := preview_fighter_height()
	var feet := preview_feet(0)
	_draw_fighter_shadow(feet, height)
	_avatar(feet, height, left_loadout, false, skin, hair, _idle_pose(left_loadout, {}, idle_time))
	if show_rival:
		feet = preview_feet(1)
		_draw_fighter_shadow(feet, height)
		_avatar(feet, height, right_loadout, true, rival_skin, rival_hair, _idle_pose(right_loadout, rival_look, idle_time + 1.2), rival_look)

func _draw_arena_backdrop(pan: float, vertical: float = .50, close: float = 0.0) -> void:
	if size.y <= 0 or size.x <= 0 or _backdrop == null:
		return
	var region := Rect2(Vector2.ZERO, _backdrop.get_size())
	var view_shape := size.x / size.y
	var source_shape := region.size.x / region.size.y
	var extent := region.size
	if view_shape > source_shape:
		extent.y /= view_shape / source_shape
	else:
		extent.x *= view_shape / source_shape
	# Leave a crop margin for panning the backdrop as the arena camera moves.
	if full_arena:
		extent *= lerpf(.85, .81, close)
	var crop := Rect2(region.position + (region.size - extent) * Vector2(pan, vertical), extent)
	draw_texture_rect_region(_backdrop, Rect2(Vector2.ZERO, size), crop)
	if _arena_ambience != null:
		_arena_ambience.draw(self, _backdrop, crop, size, _ambient_time, ambience)

# Live previews use the catalog. A saved bout uses the equipment recorded when it began.
func _item(id: String) -> Dictionary:
	if id.is_empty():
		return {}
	var catalog: Dictionary = data.items if bout_items.is_empty() else bout_items
	return catalog.get(id, {})

func _casting_art(side: int) -> int:
	var kit := left_loadout if side == 0 else right_loadout
	var art := int(event.get("spell_art", _item(kit.get("spell", "")).get("art", 0)))
	return clampi(art, 0, SPELL_COLORS.size() - 1)

func _portrait_height() -> float:
	var height := minf(size.y * .89, size.x * (1.31 if open_preview else 1.25))
	var sprite := Content.weapon_art(left_loadout.get("weapon", ""))
	if sprite.is_empty():
		return height
	var bones := Rig.transforms(_rest_pose(left_loadout))
	var hand := bones[Rig.WEAPON_WRIST].translated_local(Rig.local(Rig.GRIP))
	hand = hand.rotated_local(_weapon_rotation(left_loadout))
	var tip: Vector2 = hand * ((sprite.tip - sprite.grip) * sprite.scale)
	# Leave room above an upright weapon as well as the fighter's head.
	var top := minf(-1024.0, tip.y - 20.0)
	var room := .57 if open_preview and _swing_style(left_loadout) in ["sabre", "long"] else (.53 if open_preview else .46)
	height = minf(height, size.x * room * 1024.0 / maxf(1, tip.x + 36))
	return minf(height, size.y * .46 / (-top / 1024.0 - .5))

func _weapon_rotation(gear: Dictionary) -> float:
	var weapon := _item(gear.get("weapon", ""))
	if weapon.is_empty():
		return 0.0
	var sprite := _player_weapon(weapon)
	return _grip_angle(weapon) - _grip_axis(sprite).angle()

static func _grip_angle(weapon: Dictionary) -> float:
	return BLUNT_GRIP_ANGLE if weapon.get("art", 0) == 1 else BLADE_GRIP_ANGLE

static func _grip_axis(sprite: Dictionary) -> Vector2:
	return sprite.get("handle_top", sprite.tip) - sprite.grip

func _uses_high_guard(gear: Dictionary) -> bool:
	return full_arena and _item(gear.get("weapon", "")).get("reach", 1) == 2

func _rest_hand(gear: Dictionary, look: Dictionary = {}) -> Vector3:
	var stance: Dictionary = look.get("stance", {})
	if stance.has("weapon_hand"):
		return stance.weapon_hand
	var weapon := _item(gear.get("weapon", ""))
	if weapon.is_empty():
		var wrist: Vector2 = Rig.PIVOTS[Rig.WEAPON_WRIST]
		return Vector3(wrist.x, wrist.y, 0.0)
	var blunt := int(weapon.art) == 1
	var hand := BLUNT_REST_HAND if blunt else BLADE_REST_HAND
	if _uses_high_guard(gear):
		var turn := deg_to_rad(-31.0 if blunt else -14.0)
		var elbow := Rig.PIVOTS[Rig.WEAPON_ELBOW]
		var point := elbow + (Vector2(hand.x, hand.y) - elbow).rotated(turn)
		return Vector3(point.x, point.y, hand.z + turn)
	return hand

func _rest_pose(gear: Dictionary, look: Dictionary = {}) -> Rig.Pose:
	var pose := Rig.Pose.new()
	var hand := _rest_hand(gear, look)
	pose.weapon_arm = Rig.aim_weapon_arm(Vector2(hand.x, hand.y), hand.z)
	var stance: Dictionary = look.get("stance", {})
	pose.off_arm = stance.get("shield_arm", Vector3.ZERO)
	if stance.has("feet"):
		var feet: Vector2 = stance.feet
		pose.rear_leg = Rig.walk_leg(0, Vector2(feet.x, 0), 0.0)
		pose.lead_leg = Rig.walk_leg(1, Vector2(feet.y, 0), 0.0)
	return pose

func _avatar(feet: Vector2, height: float, gear: Dictionary, facing_left: bool, skin_index: int = 0, hair_index: int = 0,
		pose: Rig.Pose = null, look: Dictionary = {}, root_tilt: float = 0.0, firm_weapon_arm: bool = false,
		skin_part: Rig.SkinPart = Rig.SkinPart.WHOLE, tint: Color = Color.WHITE, etching: float = 0.0,
		etching_rank: int = 1, ward: float = 0.0) -> FighterPoints:
	if height <= 0:
		return null
	var scale_value := height / 1024.0
	var width := scale_value * _build_scale(look)
	var body := Transform2D(-root_tilt if facing_left else root_tilt, feet).scaled_local(Vector2(-width if facing_left else width, scale_value))
	var rig_pose := _rest_pose(gear, look) if pose == null else pose
	var bones := Rig.transforms(rig_pose)
	var walking := rig_pose.hip_shift != Vector2.ZERO
	if skin_part == Rig.SkinPart.WHOLE and absf(root_tilt) < .2:
		for side in 2:
			var joint := Rig.REAR_ANKLE if side == 0 else Rig.LEAD_ANKLE
			var underfoot := Vector2(15 if side == 0 else 57, 145)
			if walking:
				var pitch := bones[joint].get_rotation()
				underfoot = STREET_HEEL.lerp(STREET_TOE, .5 * (smoothstep(-.21, 0, pitch) + smoothstep(0, .5, pitch)))
			var sole := Rig.local(Rig.ANKLES[side] + underfoot)
			var contact := body * bones[joint] * sole
			var rise := sole.y - (bones[joint] * sole).y
			var opacity := .29 * (1.0 - smoothstep(16, 70, rise)) * tint.a
			if not (event.get("action", "") in ["jump", "jump_back"] and event.side == int(facing_left) and elapsed > .5 * impact_time and elapsed < impact_time):
				draw_set_transform(contact, 0, Vector2(1, .19))
				draw_circle(Vector2.ZERO, height * (.064 if side == 0 else .091), Color("#1c1013", opacity), true, -1, true)
	var hand := body * bones[Rig.WEAPON_WRIST]
	var grip := hand.translated_local(Rig.local(Rig.GRIP))
	# The weapon draws behind the body and armor. Keep the tip position for impact effects.
	var tip := grip.origin
	if skin_part != Rig.SkinPart.WITHOUT_ARM:
		tip = _draw_weapon(gear, grip, tint, facing_left, etching, etching_rank, look.get("champion_weapon", {}))
	var armor: Dictionary = gear.get("armor", {})
	var boots := _armor_piece(armor, look, "shoes")
	var cuffs := Armor.boot_cuffs(boots)
	if walking and cuffs.size() == 2:
		cuffs = [cuffs[1] + Vector2(Rig.ANKLES[0].x - Rig.ANKLES[1].x, 0), cuffs[1]]
	var pants := _armor_piece(armor, look, "pants")
	var chest := _armor_piece(armor, look, "chest")
	var shield := _armor_piece(armor, look, "shield")
	var helmet := _armor_piece(armor, look, "helmet")
	var armor_tint := _armor_tint(look, tint)
	draw_set_transform_matrix(body)
	var near_arm := Rig.draw_skin(self, bones, skin_index, hair_index, firm_weapon_arm, skin_part, tint,
		not boots.is_empty(), not pants.is_empty(), helmet.get("closed", false), chest.has("weapon_arm"),
		rig_pose.rigid_feet, cuffs, walking, not chest.is_empty(), not shield.is_empty())
	var clock := elapsed if kind == "town" else idle_time
	var blink := fposmod(clock + 1.7 * skin_index + (.85 if facing_left else 0.0), 4.73)
	var closure := 0.0
	if ambience != Ambience.OFF and blink > 4.59 and skin_part == Rig.SkinPart.WHOLE:
		closure = sin((blink - 4.59) * PI / .14)
		if not helmet.get("closed", false):
			draw_set_transform_matrix(body * bones[Rig.HEAD])
			var eye := Rig.local(Vector2(560, 144))
			draw_line(eye - Vector2(7, -1), eye + Vector2(7, -1), Color("#39231f") * tint, 6.5 * closure, true)
	if not near_arm.is_valid():
		Armor.draw_shield_arm(self, chest, body, bones, armor_tint)
	# The pauldron covers the upper sleeve's opening as the arm swings.
	Armor.draw_weapon_arm(self, chest, body, bones, armor_tint, skin_part, true)
	draw_set_transform_matrix(body)
	Armor.draw(self, pants, "pants", bones, armor_tint, rig_pose.rigid_feet, cuffs, walking, not chest.is_empty())
	Armor.draw(self, boots, "shoes", bones, armor_tint, rig_pose.rigid_feet, [], walking)
	Armor.draw(self, chest, "chest", bones, armor_tint)
	if skin_part != Rig.SkinPart.BODY:
		draw_set_transform_matrix(body * bones[Rig.HEAD])
		_draw_helmet(helmet, bones, armor_tint, skin_index, tint, closure)
	if near_arm.is_valid():
		draw_set_transform_matrix(body)
		near_arm.call()
		Armor.draw_shield_arm(self, chest, body, bones, armor_tint)
	var crimson: bool = preview_spell.get("id", "") == "holdfast" if kind == "spell" else crimson_wards[int(facing_left)]
	var shield_in_front: bool = shield.get("foreground", false)
	if not shield_in_front:
		_draw_shield(shield, body, bones, armor_tint, ward * tint.a, crimson)
	var grip_turn := _grip_angle(_item(gear.get("weapon", ""))) - BLADE_GRIP_ANGLE
	Armor.draw_weapon_arm(self, chest, body, bones, armor_tint, skin_part, false, grip_turn)
	if shield_in_front:
		_draw_shield(shield, body, bones, armor_tint, ward * tint.a, crimson)
	if skin_part == Rig.SkinPart.BODY:
		draw_set_transform_matrix(body * bones[Rig.NECK])
		_draw_cut(Rig.local(Rig.NECK_CUT))
	elif skin_part == Rig.SkinPart.WITHOUT_ARM:
		draw_set_transform_matrix(body * bones[Rig.WEAPON_ELBOW])
		_draw_cut(Rig.local(Rig.ARM_CUT))
	draw_set_transform(Vector2.ZERO)
	var points := FighterPoints.new()
	points.hand = hand * Rig.local(Rig.GRIP)
	points.weapon_tip = tip
	points.chest = body * bones[Rig.SPINE] * Rig.local(Vector2(577, 606))
	points.shield = body * bones[Armor.shield_joint(shield)] * Armor.shield_center(shield)
	points.has_shield = not str(armor.get("shield", "")).is_empty()
	points.neck = body * bones[Rig.NECK] * Rig.local(Rig.NECK_CUT)
	points.elbow = body * bones[Rig.WEAPON_ELBOW] * Rig.local(Rig.ARM_CUT)
	return points

func _closed_helmet(armor: Dictionary, look: Dictionary) -> bool:
	return _armor_piece(armor, look, "helmet").get("closed", false)

func _armor_piece(armor: Dictionary, look: Dictionary, slot: String) -> Dictionary:
	var id: String = armor.get(slot, "")
	if id.is_empty():
		return {}
	# The rival look changes the art only for slots equipped in the duel loadout.
	var design: String = look.get("armor", {}).get(slot, "")
	var key := id if design.is_empty() else design + ":" + slot
	if not _armor_pieces.has(key):
		_armor_pieces[key] = Armor.equipped(_item(id)) if design.is_empty() else Armor.rival_piece(slot, design)
	return _armor_pieces[key]

func _armor_tint(look: Dictionary, tint: Color) -> Color:
	var palette := clampi(int(look.get("palette", 0)), 0, RIVAL_PALETTES.size() - 1)
	return look.get("tint", RIVAL_PALETTES[palette]) * tint

func _draw_helmet(helmet: Dictionary, bones: Array[Transform2D], armor_tint: Color,
		skin_index: int, tint: Color, closure: float = 0.0) -> void:
	if helmet.has("visor"):
		# Back transparent apertures with the dark lining inside the helm.
		var visor: Vector4 = helmet.visor
		var center := Rig.local(Vector2(visor.x, visor.y))
		draw_rect(Rect2(center - Vector2(27, 14), Vector2(54, 28)), Color("#140e0c") * tint)
	Armor.draw(self, helmet, "helmet", bones, armor_tint)
	if helmet.has("visor"):
		Rig.draw_visor(self, helmet.visor, skin_index, tint, closure, helmet.get("barred", false))

func _draw_shield(shield: Dictionary, body: Transform2D, bones: Array[Transform2D], tint: Color, ward: float, crimson: bool) -> void:
	draw_set_transform_matrix(body * bones[Armor.shield_joint(shield)])
	Armor.draw(self, shield, "shield", bones, Color(tint, tint.a * (1.0 - ward)))
	if ward > 0.0:
		var size_on_rig: Vector2 = shield.get("size", Vector2(230, 365))
		MagicEffects.ward(self, Armor.shield_center(shield), size_on_rig.y * 1.12, ward, crimson)

func _draw_weapon(gear: Dictionary, hand: Transform2D, tint: Color, rival: bool = false, etching: float = 0.0,
		etching_rank: int = 1, weapon_variant: Dictionary = {}) -> Vector2:
	var weapon := _item(gear.get("weapon", ""))
	if weapon.is_empty():
		return hand.origin
	var sprite := _player_weapon(weapon)
	var texture := _weapon_texture(sprite.texture)
	var source := Rect2(Vector2.ZERO, texture.get_size())
	var grip: Vector2 = sprite.grip
	var tip: Vector2 = sprite.tip
	var scale_value: float = sprite.scale
	var held := hand.rotated_local(_weapon_rotation(gear))
	var tip_offset: Vector2 = (sprite.tip - grip) * scale_value
	var art_tip := tip_offset
	var rival_sprite := weapon_variant
	if rival and use_rival_weapon_art and rival_sprite.is_empty():
		rival_sprite = Content.weapon_art(weapon.id, true)
	if not rival_sprite.is_empty():
		texture = _weapon_texture(rival_sprite.texture)
		source = Rect2(Vector2.ZERO, texture.get_size())
		grip = rival_sprite.grip
		tip = rival_sprite.tip
		# Align the handle inside the fist even when the striking face sits to one side of the shaft.
		scale_value = tip_offset.length() / (tip - grip).length()
		held = held.rotated_local(_grip_axis(rival_sprite).angle_to(_grip_axis(sprite)))
		art_tip = (tip - grip) * scale_value
	draw_set_transform_matrix(held)
	var bounds := Rect2(-grip * scale_value, source.size * scale_value)
	var halo: Dictionary = {}
	var heat := tint
	if etching > 0.0:
		if not _weapon_halos.has(texture):
			_weapon_halos[texture] = MagicEffects.weapon_halo(texture, grip, tip)
		halo = _weapon_halos[texture]
		var light_color: Color = MagicEffects.ETCHING_COLORS[etching_rank - 1]
		var heat_color: Color = MagicEffects.ETCHING_HEAT[etching_rank - 1]
		heat = tint.lerp(Color(heat_color, tint.a), etching * (.22 + etching_rank * .11))
		if not halo.is_empty():
			var margin: Vector2 = bounds.size * halo.padding
			var light := Rect2(bounds.position - margin, bounds.size + margin * 2.0)
			draw_texture_rect(halo.texture, light, false, Color(light_color, etching * tint.a * (.62 + etching_rank * .12)))
	draw_texture_rect_region(texture, bounds, source, heat)
	if not halo.is_empty():
		var rune_color := Color("#ffe2a0").lerp(Color("#fffdf1"), (etching_rank - 1) * .5)
		draw_texture_rect(halo.runes, bounds, false, Color(rune_color, etching * tint.a * (.26 + etching_rank * .21)))
		MagicEffects.weapon_embers(self, art_tip, elapsed if _spell_preview_casting() else idle_time, etching * tint.a, etching_rank)
	return held * art_tip

func _weapon_texture(path: String) -> Texture2D:
	if not _weapon_textures.has(path):
		_weapon_textures[path] = load(path)
	return _weapon_textures[path]

static func _player_weapon(item: Dictionary) -> Dictionary:
	var sprite := Content.weapon_art(item.id)
	if not sprite.is_empty():
		return sprite
	return Content.weapon_art("mace" if int(item.art) == 1 else "sword")

static func weapon_icon(item: Dictionary) -> AtlasTexture:
	var sprite := _player_weapon(item)
	var icon := AtlasTexture.new()
	icon.atlas = load(sprite.texture)
	icon.region = Rect2(Vector2.ZERO, icon.atlas.get_size())
	icon.filter_clip = true
	return icon

func fighter_height() -> float:
	return _fighter_height(_battle_view(positions))

func _fighter_height(view: Transform2D) -> float:
	return view.x.x / SPACE_PER_FIGHTER_HEIGHT if full_arena else minf(size.y * .76, size.x * .265)

func _build_scale(look: Dictionary) -> float:
	return clampf(float(look.get("build", 100)) / 100.0, .85, 1.2)

# Measure the resting silhouette once per loadout. Both fighters keep their
# usual grip, and short weapons no longer need the clearance of two hammers.
func _rest_width(gear: Dictionary, look: Dictionary = {}) -> float:
	var id: String = gear.get("weapon", "")
	if id.is_empty():
		return MIN_GUARD_WIDTH
	var width := _build_scale(look)
	var key: Variant = id
	if look.get("stance", {}).has("weapon_hand"):
		key = [id, look.stance.weapon_hand]
	if _rest_widths.has(key):
		return _rest_widths[key] * width
	var item := _item(id)
	if item.is_empty():
		return MIN_GUARD_WIDTH
	var sprite := _player_weapon(item)
	var wrist := Rig.transforms(_rest_pose(gear, look))[Rig.WEAPON_WRIST]
	var hand := wrist.translated_local(Rig.local(Rig.GRIP)).rotated_local(_weapon_rotation(gear))
	var tip: Vector2 = hand * ((sprite.tip - sprite.grip) * sprite.scale)
	var padding := .065 if item.get("art", 0) == 1 else .032
	var extent := maxf(MIN_GUARD_WIDTH, tip.x / 1024.0 + padding)
	_rest_widths[key] = extent
	return extent * width

func _stance_space() -> float:
	var adjacent := _rest_width(left_loadout) + _rest_width(right_loadout, rival_look)
	# An upright weapon clears a low hammer head. Leave room between
	# the grips without adding the hammer's entire horizontal reach.
	if _uses_high_guard(left_loadout) or _uses_high_guard(right_loadout):
		adjacent = minf(adjacent, .41 * (1.0 + _build_scale(rival_look)))
	return adjacent / SPACE_PER_FIGHTER_HEIGHT

func _close_height() -> float:
	# Reserve both side margins even in a narrow window.
	return minf(size.y * .387, size.x * (1.0 - OPENING_WIDTH) / (2.0 * EDGE_ROOM))

func _floor_stride() -> float:
	# Divide the ground between the opening and long reach evenly.
	# A jump across this floor always covers two walking strides.
	var height := _close_height()
	if not full_arena or height <= 0:
		return 1.0
	var target := size.x * OPENING_WIDTH / (height * SPACE_PER_FIGHTER_HEIGHT)
	var reference := maxi(5, opening_distance)
	return maxf(1.0, (target - 1.5 * _stance_space()) / (reference - 2))

func _arena_mark(position_x: float, side: int) -> float:
	if not full_arena:
		return position_x
	var floor_mark := clampf(position_x, 0.0, arena_width)
	var ground := (floor_mark - 2.0 * side) * _floor_stride()
	return ground + side * 1.5 * _stance_space() + (position_x - floor_mark) * PIT_SPACE

func _battle_marks(pair: Array) -> Vector2:
	var marks := Vector2(_arena_mark(pair[0], 0), _arena_mark(pair[1], 1))
	var gap: float = pair[1] - pair[0]
	if full_arena and gap < 2.0 and pair[0] >= 0 and pair[1] <= arena_width:
		# At adjacent range keep the outside fighter planted and use
		# the actual clearance of the two resting weapons.
		var correction := (2.0 - gap) * (_floor_stride() - .5 * _stance_space())
		if pair[0] + pair[1] <= arena_width:
			marks.y += correction
		else:
			marks.x -= correction
	return marks

func fighter_feet(index: int) -> Vector2:
	var marks := _battle_marks(positions)
	return _view_for_marks(marks) * Vector2(marks[index], 0)

func _battle_view(fighter_positions: Array) -> Transform2D:
	return _view_for_marks(_battle_marks(fighter_positions))

func _view_for_marks(marks: Vector2) -> Transform2D:
	if not full_arena:
		return Transform2D(Vector2(size.x * .70 / arena_width, 0), Vector2.DOWN, size * Vector2(.15, .88))
	var left := marks.x
	var right := marks.y
	var width := _arena_mark(arena_width, 1)
	# Hold the zoom through melee range. Pan near a pit without changing
	# the size of a step, and fit both pits when the arena is fully visible.
	var span := maxf(_stance_space(), right - left)
	var margin := lerpf(.86625 / SPACE_PER_FIGHTER_HEIGHT, ARENA_MARGIN, span / width)
	var scale_x := minf(_close_height() * SPACE_PER_FIGHTER_HEIGHT, size.x / (span + 2.0 * margin))
	var half_view := size.x / (2.0 * scale_x) if scale_x > 0 else 0.0
	var center := width * .5
	if half_view < center + ARENA_MARGIN:
		# Odd gaps start half a space off the middle of the grid. Mirror
		# that offset for the second seat and keep the same focus as they move.
		if (arena_width - opening_distance) % 2 != 0:
			center += (.5 if mirrored_arena else -.5) * _floor_stride()
		# Let a fighter take several steps without dragging a stationary rival
		# across the floor. Follow again when the pair leaves the central area.
		var slack := maxf(0, half_view - span * .5 - margin)
		var focus := (left + right) * .5
		center = clampf(center, focus - slack, focus + slack)
		center = clampf(center, half_view - ARENA_MARGIN, width + ARENA_MARGIN - half_view)
	return Transform2D(Vector2(scale_x, 0), Vector2.DOWN, Vector2(size.x * .5 - center * scale_x, size.y * .73))

func _lunge_progress(approach: float) -> float:
	return smoothstep(.12, .66, approach)

# A gathering step and a settling step each carry a quarter of the move.
# Their speeds match the constant horizontal speed of the airborne half.
func _jump_progress(approach: float, recovery: float) -> float:
	if approach < .5:
		return approach * approach
	return approach - .25 + .25 * recovery * (2.0 - recovery)

func _draw_battle() -> void:
	var feet: Array[Vector2] = []
	var side := int(event.get("side", -1))
	var action := str(event.get("action", ""))
	var utility := str(event.get("utility", ""))
	var phase := clampf(elapsed / action_time, 0, 1)
	var animating := side >= 0 and phase < 1
	var approach := clampf(elapsed / impact_time, 0, 1)
	var recovery := clampf((elapsed - impact_time) / (action_time - impact_time), 0, 1)
	var shift := smoothstep(.04, .90, phase)
	if action in ["jump", "jump_back"]:
		shift = _jump_progress(approach, recovery)
	if action in ["advance", "retreat"] and animating:
		var steps := walk_cycles
		var cycle := phase * steps
		shift = (floorf(cycle) + smoothstep(.04, .90, fposmod(cycle, 1.0))) / steps
	if action == "lunge":
		shift = _lunge_progress(approach)
	var stagger := _hit_recoil(clampf((elapsed - impact_time) / .34, 0.0, 1.0)) if animating else 0.0
	# Draw movement between the old and resolved positions. Knockback begins at contact.
	var pushed := false
	var marks := _battle_marks(positions)
	var visible_positions := Vector2(positions[0], positions[1])
	if animating and previous_positions.size() == 2:
		pushed = (action == "power" or utility in ["push", "pull"]) and positions[1 - side] != previous_positions[1 - side]
		if pushed:
			var push_progress := clampf((elapsed - impact_time) / _shove_time(1 - side), 0.0, 1.0)
			shift = 1.0 - pow(1.0 - push_progress, 2.0)
		# Interpolate the endpoints so crossing into reach never changes speed mid-leap.
		marks = _battle_marks(previous_positions).lerp(marks, shift)
		visible_positions = Vector2(previous_positions[0], previous_positions[1]).lerp(visible_positions, shift)
	var view := _view_for_marks(marks)
	var height := _fighter_height(view)
	if height <= 0.0:
		return
	if animating and full_arena and elapsed >= impact_time and (event.critical or action == "power" or _knockout()) and not event.miss:
		var age := elapsed - impact_time + contact_hold_elapsed
		var bump := sin(age * 31) * (1.0 - smoothstep(.0, .17, age))
		view.origin += Vector2(-1 if side == 0 else 1, .32) * height * .013 * bump
	var knocked_out := (animating or result_winner != -2) and _knockout()
	var topple := smoothstep(.32, .76, recovery) if knocked_out and finisher != "ash" else 0.0
	if topple > 0.0:
		var target_x := (view * Vector2(marks[1 - side], 0)).x
		var room := size.x - target_x if side == 0 else target_x
		var fall_room := 1.62 if finishing_spell_art < 0 and not finisher.is_empty() else 1.27
		if finisher == "arm":
			fall_room = 1.77
		view.origin.x -= (1.0 if side == 0 else -1.0) * maxf(0.0, height * fall_room * topple - room)
	var pan := .5
	if full_arena and view.x.x > 0.0:
		var center := (size.x * .5 - view.origin.x) / view.x.x
		pan = clampf(center / _arena_mark(arena_width, 1), 0.0, 1.0)
	var venue := Content.arena(arena)
	var backdrop_y: float = venue.get("fight_camera_y", .5)
	_draw_arena_backdrop(pan, backdrop_y, smoothstep(.24, .387, height / size.y))
	if animating and action == "power":
		# A brief shade over the arena holds the eye on the raised weapon and leaves the HUD alone.
		var strike_age := elapsed - impact_time + contact_hold_elapsed
		var focus := smoothstep(.36, .73, approach) * (1.0 - smoothstep(.06, .25, strike_age))
		draw_rect(Rect2(Vector2.ZERO, size), Color("#24182f", .38 * focus))
	if full_arena and ambience == Ambience.FULL:
		for scuff in _scuffs:
			var at := view * Vector2(scuff.x, scuff.y * height)
			draw_set_transform(at, scuff.y * 6, Vector2(1, .26))
			draw_circle(Vector2.ZERO, height * .047, Color("#29181d", .16), true, -1, true)
		draw_set_transform(Vector2.ZERO)
	if full_arena and has_pits:
		var flooded: bool = venue.get("flooded_pits", false)
		_draw_pit(view * Vector2(_arena_mark(-1, 0), 0), height, flooded)
		_draw_pit(view * Vector2(_arena_mark(arena_width + 1, 1), 0), height, flooded)
	var feet_marks := marks
	var step_length := 0.0
	if full_arena and animating and action in Duel.WEAPON_ACTIONS:
		# The animation meets the defender after a lunge and before knockback.
		# Keep contact in fighter proportions regardless of the camera scale.
		var contact := previous_positions if pushed else positions
		var gear := left_loadout if side == 0 else right_loadout
		var build := _build_scale(rival_look) if side == 1 else 1.0
		var spaces: int = contact[1] - contact[0]
		var at_hit := _battle_marks(contact)
		var distance := (at_hit.y - at_hit.x) * SPACE_PER_FIGHTER_HEIGHT
		step_length = _strike_travel(action, spaces, gear, distance / build)
		var direction := 1.0 if side == 0 else -1.0
		var advance := step_length * _strike_step(action, approach, recovery)
		feet_marks[side] += direction * advance * build / SPACE_PER_FIGHTER_HEIGHT
	for index in 2 if show_rival else 1:
		var distance := visible_positions[index]
		var foot := view * Vector2(feet_marks[index], 0)
		feet.append(foot)
		if distance < 0 or distance > arena_width:
			continue
		var shadow := foot + Vector2(.06, .008) * height
		var shadow_radius := height * .24
		if index == 1 - side and knocked_out:
			shadow += Vector2(.61 if side == 0 else -.71, .22) * (topple * height)
			shadow_radius = height * lerpf(.24, .48, topple)
		draw_set_transform(shadow, 0.0, Vector2(1, .24))
		var ash_fade := smoothstep(.17, .62, recovery) if index == 1 - side and finisher == "ash" else 0.0
		draw_circle(Vector2.ZERO, shadow_radius, Color(0.08, 0.07, 0.055, .26 * (1.0 - ash_fade)))
		draw_set_transform(Vector2.ZERO)
	if animating and (action in Duel.MOVEMENT or action == "lunge") and elapsed >= impact_time:
		_draw_dust(feet[side], height, recovery)
	if stagger > 0.0 or (pushed and recovery > 0.0):
		_draw_dust(feet[1 - side], height, clampf(recovery * 1.4, 0.0, 1.0))
	if animating and action == "lunge" and approach > .22 and approach < .97:
		_draw_lunge_lines(feet[side], height, 1.0 if side == 0 else -1.0, approach)
	if knocked_out and recovery > .70:
		_draw_fall_ground(feet[1 - side], height, 1.0 if side == 0 else -1.0, recovery)
	if full_arena and not animating and result_winner == -2 and not event.has("yielded") and not knocked_out:
		var marker := feet[0] + Vector2(0, 7)
		draw_set_transform(marker, 0.0, Vector2(1, .24))
		draw_arc(Vector2.ZERO, height * .24, 0, TAU, 40, Color(1.0, .75, .42, .8), 2.5, true)
		draw_set_transform(Vector2.ZERO)
	var points: Array[FighterPoints] = [null, null]
	var draw_order := range(feet.size())
	if feet.size() == 2 and animating:
		# Keep the blocking shield or parrying weapon in front of the incoming swing.
		draw_order = [side, 1 - side] if event.blocked else [1 - side, side]
	for index in draw_order:
		var loadout := left_loadout if index == 0 else right_loadout
		points[index] = _draw_fighter(feet[index], height, loadout, index, approach, recovery, phase, stagger, step_length)
	if animating and action in Duel.WEAPON_ACTIONS and approach >= float(STRIKE_RELEASE[action]) - .035:
		_draw_swing_trace(points[side], view, height, action)
	if action == "cast" and animating:
		var attack_art := _casting_art(side)
		var target := view * Vector2(marks[1 - side], 0)
		var direction := 1.0 if side == 0 else -1.0
		var defender := points[1 - side]
		var spell_phase := clampf(elapsed * SPELL_CONTACT / impact_time, 0.0, 1.0)
		var caster := points[side]
		if ambience == Ambience.FULL and _arena_ambience != null:
			var tone: Color = SPELL_COLORS[attack_art]
			var light := sin(PI * approach) * .16
			_arena_ambience.flash(self, caster.hand, height, tone, light)
			if utility.is_empty() and not event.miss and approach >= 1.0:
				_arena_ambience.flash(self, target - Vector2(0, height * .47), height, tone, .36 * (1 - smoothstep(0, .52, recovery)))
		if utility.is_empty():
			if attack_art in PROJECTILE_ART or attack_art == MURK_WAVE_ART:
				# Projectiles and hit sparks meet at the same point on the defender.
				if impact_anchor_set:
					target = view * (impact_anchor * Vector2(1.0, height))
				elif defender != null:
					target = _guard_contact(defender, height, direction) if event.blocked else defender.chest
				else:
					target.y -= height * .55
			elif event.blocked and defender != null and defender.has_shield:
				target.x = defender.shield.x - direction * height * .09
			_draw_spell(caster.hand, target, height, attack_art, spell_phase, direction, view.origin.y, event.miss)
			if attack_art not in PROJECTILE_ART and attack_art != MURK_WAVE_ART and approach < .65:
				var charge := sin(approach / .65 * PI)
				var color := Color("#7cbeff") if attack_art == 3 else Color("#ffd795")
				draw_arc(caster.hand, height * (.07 + .06 * charge), approach * TAU, approach * TAU + PI * 1.65,
					24, Color(color, charge), 3.0, true)
		elif utility != "shield" and defender != null:
			var cast_art := int(event.get("spell_art", 0))
			var anchor := feet[1 - side] if cast_art == Content.ROOT_SNARE_ART else defender.chest
			MagicEffects.cast(self, utility, caster.hand, anchor, height, approach, recovery, direction, etching_ranks[side], cast_art)
	if animating and elapsed >= impact_time:
		if event.get("ring_out", false) and venue.get("flooded_pits", false) and recovery > .55 and ambience != Ambience.OFF:
			_splash(feet[1 - side], height * .47, (recovery - .55) / .45)
		var contact_offset := 0.0
		if pushed:
			contact_offset = (_battle_marks(previous_positions)[1 - side] - marks[1 - side]) * view.x.x
		_draw_impact(feet, points[side], points[1 - side], height, side, recovery, contact_offset, view)
		if event.has("shield_absorbed") and points[1 - side] != null:
			MagicEffects.ward_break(self, points[1 - side].shield, height, -1.0 if side == 0 else 1.0, recovery, crimson_wards[1 - side])
		if event.get("enchant_used", false) and points[1 - side] != null:
			var rank := etching_ranks[side]
			MagicEffects.burst(self, points[1 - side].chest, height * (.55 + rank * .13), recovery, MagicEffects.ETCHING_COLORS[rank - 1])
	if not finisher.is_empty() and recovery >= .024:
		_draw_finisher(feet[1 - side], height, 1 - side, recovery, view)
	for splash in damage_splashes:
		splash.draw(self, feet, height, idle_time)

func _draw_fighter(feet: Vector2, height: float, loadout: Dictionary, index: int, approach: float, recovery: float,
		phase: float, recoil: float, step_length: float = 0.0) -> FighterPoints:
	var actor := int(event.get("side", -1))
	var action := str(event.get("action", ""))
	var utility := str(event.get("utility", ""))
	var skin_index := skin if index == 0 else rival_skin
	var hair_index := hair if index == 0 else rival_hair
	var facing_left := index == 1
	var direction := -1.0 if facing_left else 1.0
	var look := rival_look if facing_left else {}
	var pose := _rest_pose(loadout, look)
	var rest_hand := _rest_hand(loadout, look)
	var grip_angle := _weapon_rotation(loadout)
	var root_tilt := 0.0
	var pulse := sin(phase * PI)
	var shielded := not str(loadout.get("armor", {}).get("shield", "")).is_empty()
	var yielding := int(event.get("yielded", -1)) == index
	var skin_part := Rig.SkinPart.WHOLE
	var tint := Color.WHITE
	if actor == 1 - index and recovery >= .024:
		match finisher:
			"decapitation": skin_part = Rig.SkinPart.BODY
			"arm": skin_part = Rig.SkinPart.WITHOUT_ARM
			"burn": tint = tint.lerp(Color("#504651"), smoothstep(.025, .42, recovery))
			"ash":
				tint = tint.lerp(Color("#a3a2bb"), smoothstep(.03, .19, recovery))
				tint.a = 1.0 - smoothstep(.17, .62, recovery)
				if tint.a <= 0.0:
					return null
	var striking := actor == index and phase < 1.0 and action in Duel.WEAPON_ACTIONS
	if full_arena:
		var breath := sin(idle_time * 2.8 + index * 2.2)
		pose.spine = .017 * breath
		pose.head = -.018 * breath
		if not striking:
			pose.weapon_arm.y += .025 * breath
		pose.off_arm.x -= .024 * breath
	if result_winner == index:
		_victory_pose(pose, rest_hand, grip_angle)
	elif actor == index and phase < 1:
		match action:
			"lunge":
				var coil := smoothstep(.0, .22, approach) * (1.0 - smoothstep(.37, .66, approach))
				var release := smoothstep(STRIKE_RELEASE.lunge, 1.0, approach)
				var plant := smoothstep(.45, .93, approach) * (1.0 - smoothstep(.22, .92, recovery))
				var mace := int(_item(loadout.get("weapon", "")).get("art", 0)) == 1
				var shift := -.045 * coil - (.08 if event.miss else .019) * plant
				var sink := .065 * coil + .042 * plant
				feet += Vector2(direction * shift, sink) * height
				pose.spine += -.16 * coil + .17 * plant
				pose.head += .13 * coil - .15 * plant
				var travel := _move_length() / _build_scale(look) if full_arena else 0.0
				_strike_legs(pose, action, approach, recovery, step_length, Vector2(shift, sink), 0.0, travel)
				var ready_arm := Vector3(783, 369, -.81) if mace else Vector3(767, 568, .27)
				var hit_arm := Vector3(885, 575, 1.02) if mace else Vector3(907, 570, .72)
				var follow_arm := Vector3(830, 671, 1.40) if mace else Vector3(868, 606, .63)
				var swing_arc := Vector3(49, -55, 0) if mace else Vector3.ZERO
				if finisher == "decapitation":
					hit_arm = Vector3(889, 447, .22)
					follow_arm = Vector3(864, 604, .96)
				pose.weapon_arm = _swing_arm(ready_arm, hit_arm, follow_arm, swing_arc,
					smoothstep(.03, .32, approach), release, recovery, rest_hand, grip_angle)
				pose.off_arm += Vector3(-.20, -.32, .16) * coil + Vector3(.33, -.26, .19) * plant
			"attack", "quick", "power":
				var motion := _close_strike(pose, action, approach, recovery, loadout, rest_hand, grip_angle, step_length)
				feet += Vector2(motion.x * direction, motion.y) * height
			"advance", "retreat":
				var forward := action == "advance"
				var cycle := fposmod(phase * walk_cycles, 1.0)
				var root_progress := smoothstep(.04, .90, cycle)
				var stride := _move_length() / walk_cycles * 1536.0 / _build_scale(look) if full_arena else MAX_WALK_STEP
				feet.y += height * _walk_step(pose, cycle, root_progress, stride, forward)
			"jump", "jump_back":
				var launch := sin(PI * minf(1.0, 2.0 * approach))
				var flight := maxf(0.0, 2.0 * approach - 1.0)
				var airborne := 4.0 * flight * (1.0 - flight)
				var landing := sin(PI * recovery)
				var hop := .045 + .022 * mini(2, _step_count(index))
				feet.y += height * (.062 * launch + .074 * landing - hop * airborne)
				pose.pelvis = .065 * airborne
				pose.spine += -.12 * launch + .19 * airborne + .17 * landing
				pose.neck = -.15 * airborne - .10 * landing
				pose.head += -.10 * launch + .13 * airborne + .08 * landing
				pose.weapon_arm += Vector3(.29, -.71, -.17) * launch + Vector3(-.51, -.55, .40) * airborne
				pose.weapon_arm += Vector3(-.26, -.32, .19) * landing
				pose.off_arm += Vector3(.32, -.25, .19) * launch + Vector3(-.53, -.64, .29) * airborne
				pose.off_arm += Vector3(-.30, -.32, .13) * landing
				pose.rear_leg = Vector3(.49, -.56, .63) * airborne
				pose.lead_leg = Vector3(-.65, .97, -.48) * airborne
				if full_arena and (approach < .5 or recovery > 0.0):
					var cycle := approach * 2.0 if approach < .5 else recovery
					var progress := cycle * cycle if approach < .5 else cycle * (2.0 - cycle)
					var stride := .25 * _move_length() * 1536.0 / _build_scale(look)
					var sink := (.062 * launch + .074 * landing) * 1536.0
					_step_legs(pose, cycle, progress, stride, action == "jump", sink)
				if action == "jump_back":
					pose.spine -= .38 * airborne
					pose.weapon_arm += Vector3(.43, -.25, .26) * airborne
					pose.rear_leg += Vector3(.17, -.16, .08) * airborne
			"cast":
				var release := smoothstep(.44, 1.0, approach) * (1.0 - recovery)
				pose.spine += .17 * release
				pose.head -= .08 * release
				if utility.is_empty():
					_cast_arm(pose, loadout, _casting_art(actor), minf(1, elapsed * SPELL_CONTACT / impact_time))
				else:
					pose.weapon_arm += Vector3(-.57, -.41, .47) * release + Vector3(.31, -.70, -.28) * (pulse - release)
				pose.off_arm += Vector3(-.33, -.42, .25) * pulse
				pose.lead_leg = Vector3(-.15, .19, -.04) * release
				if utility == "pull":
					var reel := smoothstep(.0, .45, recovery) * (1.0 - smoothstep(.55, 1.0, recovery))
					pose.spine -= .23 * reel
					pose.weapon_arm += Vector3(.33, .37, -.45) * reel
				elif utility == "shield":
					var lift := .60 * smoothstep(.20, .84, approach) * (1.0 - recovery)
					_brace(pose, lift, true, grip_angle)
				elif event.get("guard_on_cast", false):
					var brace := smoothstep(.08, .42, recovery) * (1.0 - smoothstep(.76, 1.0, recovery))
					_brace(pose, brace, shielded, grip_angle)
			"guard":
				_brace(pose, smoothstep(.0, .32, phase) * (1.0 - smoothstep(.67, 1.0, phase)), shielded, grip_angle)
			"taunt", "sleep", "potion":
				pose.spine += pulse * (-.16 if action in ["guard", "sleep"] else .11)
				pose.head += pulse * (.26 if action == "sleep" else -.09)
				pose.weapon_arm += Vector3(-.24, -.47, .29) * pulse
				pose.off_arm += Vector3(-.32, -.56, .14) * pulse
				pose.rear_leg = Vector3(.08, -.14, .06) * pulse
				pose.lead_leg = Vector3(-.07, .15, -.08) * pulse
	elif actor >= 0 and index != actor and elapsed >= impact_time:
		# Let the shoulders take the hit while the boots stay on the ground.
		pose.spine -= .19 * recoil
		pose.head -= .06 * recoil
		pose.weapon_arm += Vector3(.09, .07, -.15) * recoil
		pose.off_arm += Vector3(.07, -.10, .06) * recoil
		if utility in ["push", "pull"]:
			var forced := smoothstep(.0, .15, recovery) * (1.0 - smoothstep(.42, .96, recovery))
			root_tilt = (.23 if utility == "pull" else -.27) * forced
			pose.lead_leg += Vector3(-.20, .33, -.18) * forced
		if event.get("ring_out", false):
			var fall := smoothstep(.46, .98, recovery)
			if fall >= .96:
				return null
			feet.y += height * .035 * fall
			root_tilt -= .25 * sin(PI * fall)
			height *= 1.0 - fall
			pose.rear_leg += Vector3(-.20, .37, -.11) * fall
			pose.lead_leg += Vector3(.18, .62, -.30) * fall
		elif finisher == "ash":
			var shock := sin(recovery * 62.0) * (1.0 - smoothstep(.20, .62, recovery))
			var slump := smoothstep(.08, .58, recovery)
			feet.y += height * (.24 * slump - .023 * shock)
			feet.x -= direction * height * .015 * shock
			root_tilt = -.37 * slump
			pose.spine += .21 * slump - .055 * shock
			pose.weapon_arm += Vector3(-.32, .61, -.20) * slump
			pose.lead_leg += Vector3(-.42, .81, -.32) * slump
			pose.rear_leg += Vector3(.30, -.69, .33) * slump
		elif _knockout():
			var buckle := smoothstep(.08, .36, recovery)
			var topple := smoothstep(.32, .76, recovery)
			var bounce := sin(PI * clampf((recovery - .72) / .21, 0.0, 1.0))
			feet.x -= direction * height * (.06 * buckle + .17 * topple)
			feet.y += height * (.15 * buckle + .035 * topple - .055 * bounce)
			root_tilt += -1.40 * topple + .10 * bounce
			pose.pelvis += -.12 * buckle + .17 * topple
			pose.spine += .40 * buckle - .26 * topple
			pose.neck += .23 * buckle + .14 * topple
			pose.head += -.14 * buckle + .30 * topple
			pose.rear_leg += Vector3(.30, -.69, .33) * buckle + Vector3(-.15, .30, -.13) * topple
			pose.lead_leg += Vector3(-.44, .82, -.30) * buckle + Vector3(.20, -.25, .11) * topple
			pose.weapon_arm += Vector3(.17, -.16, .08) * buckle + Vector3(.26, .51, -.48) * topple
			pose.weapon_arm.z += 1.15 * smoothstep(.74, .98, recovery)
			pose.off_arm += Vector3(-.16, -.35, .19) * buckle + Vector3(.34, .33, -.40) * topple
	if result_winner >= 0 and result_winner != index and not _knockout() and not yielding:
		var dejection := smoothstep(.05, .50, celebration_time)
		pose.spine += .11 * dejection
		pose.head += .22 * dejection
		pose.weapon_arm += Vector3(.20, .06, .31) * dejection
	if actor >= 0 and index != actor and phase < 1.0:
		if event.blocked:
			var catch_blow := smoothstep(.28, .92, approach) * (1.0 - smoothstep(.06, .41, recovery))
			_brace(pose, catch_blow, shielded, grip_angle)
		elif event.miss and action in Duel.WEAPON_ACTIONS:
			var dodge := smoothstep(.54, .98, approach) * (1.0 - smoothstep(.13, .82, recovery))
			feet.x -= direction * height * .08 * dodge
			feet.y += height * .065 * dodge
			pose.spine -= .28 * dodge
			pose.neck += .12 * dodge
			pose.head -= .10 * dodge
			pose.rear_leg += Vector3(.19, -.39, .12) * dodge
			pose.lead_leg += Vector3(-.20, .42, -.18) * dodge
	if yielding:
		var kneel := smoothstep(.05, .72, recovery)
		feet += Vector2(-direction * .14, .195) * (height * kneel)
		root_tilt = lerpf(root_tilt, 0.0, kneel)
		pose.spine = lerpf(pose.spine, .18, kneel)
		pose.neck = lerpf(pose.neck, .22, kneel)
		pose.head = lerpf(pose.head, .31, kneel)
		pose.rear_leg = pose.rear_leg.lerp(Vector3(-.49, 1.86, -.55), kneel)
		pose.lead_leg = pose.lead_leg.lerp(Vector3(-1.78, 1.88, -.10), kneel)
		pose.weapon_arm = pose.weapon_arm.lerp(Rig.aim_weapon_arm(Vector2(758, 754), 1.15 - grip_angle), kneel)
		pose.off_arm = pose.off_arm.lerp(Vector3(.18, -.06, -.01), kneel)
	var etching := .82 + sin(idle_time * 5.0) * .12 if enchantments[index] > 0 else 0.0
	var ward := 1.0 if wards[index] > 0 else 0.0
	if actor == index and phase < 1.0:
		if utility == "enchant":
			etching = maxf(etching, smoothstep(.38, .95, approach))
		elif utility == "shield":
			ward = maxf(ward, smoothstep(.26, .98, approach))
		elif event.get("enchant_used", false) and enchantments[index] == 0:
			etching = .82 * (1.0 - smoothstep(.04, .62, recovery))
	return _avatar(feet, height, loadout, facing_left, skin_index, hair_index, pose, look,
		root_tilt, striking or result_winner == index or yielding, skin_part, tint, etching, etching_ranks[index], ward)

func _victory_pose(pose: Rig.Pose, rest_hand: Vector3, grip_angle: float) -> void:
	var raise_weapon := smoothstep(.02, .40, celebration_time)
	var cheer := sin(PI * clampf((celebration_time - .36) / .38, 0.0, 1.0))
	var wrist := Vector2(rest_hand.x, rest_hand.y)
	var salute := Vector2(799 - cheer * 13.0, 304 - cheer * 28.0)
	pose.weapon_arm = Rig.aim_weapon_arm(wrist.lerp(salute, raise_weapon),
		lerpf(rest_hand.z, -.74 - .14 * cheer - grip_angle, raise_weapon))
	pose.off_arm = pose.off_arm.lerp(Vector3(.22, .09, -.12), raise_weapon)
	pose.spine += -.055 * raise_weapon
	pose.head -= (.14 + .07 * cheer) * raise_weapon

# Distance and travel are in the attacking fighter's heights. A long
# weapon reaches with an extended arm and one planted step.
func _strike_travel(action: String, spaces: int, gear: Dictionary, distance: float) -> float:
	var weapon := _item(gear.get("weapon", ""))
	if weapon.is_empty():
		return maxf(0.0, distance - CLOSE_CONTACT)
	var sprite := _player_weapon(weapon)
	var length: float = sprite.grip.distance_to(sprite.tip) * sprite.scale / 1024.0
	if _uses_high_guard(gear) and (action != "lunge" or spaces == 2):
		# The extended fist reaches .30 heights. Aim for the near side of the chest.
		return clampf(distance - length - .39, 0.0, MAX_REACH_STEP)
	var reach := .29 if spaces <= 1 else .31
	return maxf(0.0, distance - clampf(reach + length, CLOSE_CONTACT, .71))

func _strike_step(action: String, approach: float, recovery: float) -> float:
	var advance := smoothstep(.45 if action == "lunge" else .12, .94, approach)
	return advance * (1.0 - smoothstep(.12, .92, recovery))

func _close_strike(pose: Rig.Pose, action: String, approach: float, recovery: float, gear: Dictionary,
		rest_hand: Vector3, grip_angle: float, step_length: float = 0.0) -> Vector2:
	var style := _swing_style(gear)
	var mace := style in ["mace", "hammer"]
	var ready_arm := Vector3(752, 516, -1.31)
	var hit_arm := Vector3(891, 568, .94)
	var follow_arm := Vector3(825, 672, 1.48)
	var swing_arc := Vector3(63, -61, 0)
	var guard_windup := Vector3(-.15, -.43, .26)
	var weight := 1.0
	var release_start: float = STRIKE_RELEASE[action]
	match action:
		"quick":
			weight = .53
			ready_arm = Vector3(773, 562, -.39) if mace else Vector3(774, 588, .20)
			hit_arm = Vector3(876, 579, .98) if mace else Vector3(906, 581, .75)
			follow_arm = Vector3(837, 640, .89) if mace else Vector3(865, 615, .51)
			swing_arc = Vector3(39, -33, 0) if mace else Vector3.ZERO
		"power":
			weight = 1.42
			ready_arm = Vector3(808, 281, -.83)
			hit_arm = Vector3(886, 584, 1.04)
			follow_arm = Vector3(827, 700, 1.59)
			swing_arc = Vector3(105, -37, 0)
			guard_windup = Vector3(.39, -.59, .18)
	match style:
		"dagger":
			ready_arm = Vector3(743, 609, .56)
			follow_arm = Vector3(907, 564, .74)
			swing_arc = Vector3(4, -8, 0)
			weight *= .66
		"short":
			swing_arc *= .65
		"long":
			swing_arc += Vector3(32, -28, 0)
			guard_windup.x -= .16
		"sabre":
			ready_arm.y -= 62
			swing_arc += Vector3(47, -43, -.33)
			follow_arm = Vector3(798, 692, 1.58)
		"mace":
			ready_arm.y -= 54
			weight *= 1.09
		"hammer":
			ready_arm = Vector3(751, 294 if action != "quick" else 410, -.85)
			swing_arc = Vector3(112, -60, -.22)
			follow_arm = Vector3(785, 715, 1.55)
			weight *= 1.22
	if finisher == "decapitation":
		hit_arm = Vector3(895, 447, .27)
	elif finisher == "arm":
		hit_arm = Vector3(897, 550, .88)
	# Finish the windup early so the raised weapon has a readable pose before it snaps forward.
	var windup := smoothstep(.01, release_start - .15, approach)
	var release := smoothstep(release_start, 1.0, approach)
	# The planted body starts the turn, then the forearm and weapon come through.
	var turn := smoothstep(release_start - .13, release_start + .09, approach)
	var backswing := windup * (1.0 - turn)
	var drive := turn * (1.0 - smoothstep(.16, .85, recovery))
	var stride := 0.0
	if full_arena:
		stride = (.085 if style == "dagger" else .005) * drive * (.75 if event.get("miss", false) else 1.0)
	var shift := stride + (.016 * drive - .035 * backswing) * weight
	var sink := (.048 * backswing + .034 * drive) * weight
	pose.spine += (.10 * drive - .10 * backswing) * weight
	pose.neck += (.07 * backswing - .06 * drive) * weight
	pose.head += (.15 * backswing - .11 * drive) * weight
	if finisher.is_empty() and not _item(gear.get("weapon", "")).is_empty():
		# Aim in the painted wrist's coordinate system. A curved blade's
		# striking edge need not point in the same direction as its handle.
		var sprite := _player_weapon(_item(gear.weapon))
		var angle := .09 if style == "sabre" else (-.06 if style == "dagger" else .03)
		hit_arm.z = angle - pose.spine - (sprite.tip - sprite.grip).angle()
		hit_arm.x = 918 if _uses_high_guard(gear) else 858
		hit_arm.y = 514 - sink * 1536 - (weight - 1.0) * 35
		if event.get("blocked", false):
			hit_arm.y -= 78
			hit_arm.x -= 35
		elif event.get("miss", false):
			hit_arm.y -= 122
			follow_arm.y += 36
	pose.weapon_arm = _swing_arm(ready_arm, hit_arm, follow_arm, swing_arc, windup, release, recovery, rest_hand, grip_angle)
	pose.off_arm += guard_windup * backswing + Vector3(.39, -.35, .26) * drive
	var motion := Vector2(shift, sink)
	_strike_legs(pose, action, approach, recovery, step_length, motion, stride)
	return motion

func _strike_legs(pose: Rig.Pose, action: String, approach: float, recovery: float, step_length: float,
		motion: Vector2, stride: float, travel: float = 0.0) -> void:
	# Each boot has its own landing time. Subtract the body's actual travel
	# so a planted foot stays at its mark as the torso follows through.
	var step := _strike_step(action, approach, recovery)
	var lunge := action == "lunge"
	var lead := smoothstep(.40 if lunge else .055, .83, approach) * (1.0 - smoothstep(.22, .96, recovery))
	var trail := smoothstep(.54 if lunge else .22, 1.0, approach) * (1.0 - smoothstep(.05, .83, recovery))
	# For a long attack, transfer weight onto the leading boot before
	# bringing the rear foot through. Reverse that order on recovery.
	if not lunge and step_length > .25:
		lead = smoothstep(.04, .62, approach) * (1.0 - smoothstep(.40, .96, recovery))
		trail = smoothstep(.40, .98, approach) * (1.0 - smoothstep(.08, .66, recovery))
	var lift := minf(.045, step_length * .10)
	var front := Vector2((lead - step) * step_length + stride, -lift * sin(PI * lead))
	var back := Vector2((trail - step) * step_length, -lift * .8 * sin(PI * trail))
	if lunge:
		# A lunge first takes a running step to the new combat mark, then
		# makes the same short approach and recovery as a standing strike.
		var run := _lunge_progress(approach)
		var first := smoothstep(.06, .56, approach)
		var second := smoothstep(.20, .71, approach)
		front += Vector2((first - run) * travel, -.05 * sin(PI * first))
		back += Vector2((second - run) * travel, -.04 * sin(PI * second))
	pose.rear_leg = Rig.walk_leg(0, (back - motion) * 1536.0, 0.0)
	pose.lead_leg = Rig.walk_leg(1, (front - motion) * 1536.0, 0.0)

func _swing_arm(ready_arm: Vector3, hit_arm: Vector3, follow_arm: Vector3, swing_arc: Vector3,
		windup: float, release: float, recovery: float, rest: Vector3, grip_angle: float = 0.0) -> Vector3:
	ready_arm.z -= grip_angle
	hit_arm.z -= grip_angle
	follow_arm.z -= grip_angle
	var launch := rest.lerp(ready_arm, windup)
	var curve := (launch + hit_arm) * .5 + swing_arc
	var hand_pose := launch.lerp(curve, release).lerp(curve.lerp(hit_arm, release), release)
	hand_pose = hand_pose.lerp(follow_arm, smoothstep(.03, .35, recovery))
	hand_pose = hand_pose.lerp(rest, smoothstep(.38, .97, recovery))
	return Rig.aim_weapon_arm(Vector2(hand_pose.x, hand_pose.y), hand_pose.z)

func _walk_step(pose: Rig.Pose, phase: float, root_progress: float, step_size: float, forward: bool = true) -> float:
	# Step, transfer weight, then bring the trailing foot back into stance.
	var pulse := sin(phase * PI)
	var crouch := clampf(step_size * .35, 51.0, 90.0) * pulse
	_step_legs(pose, phase, root_progress, step_size, forward, crouch)
	var direction := 1.0 if forward else -1.0
	var arm_swing := sin(phase * TAU) * direction
	pose.spine += .13 * pulse * direction
	pose.neck = -.09 * pulse * direction
	pose.weapon_arm += Vector3(.29, -.36, .15) * arm_swing
	pose.off_arm += Vector3(-.32, -.19, .20) * arm_swing
	# The swinging boot already lifts through its own arc.
	return crouch / 1536.0

func _step_legs(pose: Rig.Pose, phase: float, root_progress: float, step_size: float, forward: bool, crouch: float) -> void:
	var direction := 1.0 if forward else -1.0
	var first_step := smoothstep(.04, .49, phase)
	var follow_step := smoothstep(.49, .94, phase)
	var first_lift := .5 - .5 * cos(first_step * TAU)
	var follow_lift := .5 - .5 * cos(follow_step * TAU)
	pose.head += .06 * (follow_lift - first_lift)
	var first := Vector2(step_size * direction * (first_step - root_progress), -crouch - 65.0 * first_lift)
	var second := Vector2(step_size * direction * (follow_step - root_progress), -crouch - 54.0 * follow_lift)
	var first_pitch := -.14 * first_lift
	var follow_pitch := .12 * follow_lift
	pose.lead_leg = Rig.walk_leg(1, first if forward else second, first_pitch if forward else follow_pitch)
	pose.rear_leg = Rig.walk_leg(0, second if forward else first, follow_pitch if forward else first_pitch)

func _cast_arm(pose: Rig.Pose, gear: Dictionary, art: int, phase: float) -> void:
	var hand := Vector3(888, 526, -.28)
	match art:
		FALLING_EMBER_ART, SPOREFALL_ART, 5:
			hand = Vector3(792, 321, -.48).lerp(Vector3(872, 585, .37), smoothstep(.35, .61, phase))
		3:
			hand = Vector3(846, 644, .27).lerp(Vector3(868, 421, -.44), smoothstep(.32, .60, phase))
		RED_RUPTURE_ART:
			hand = Vector3(751, 491, -.67).lerp(Vector3(915, 540, .28), smoothstep(.28, .50, phase))
	# Hold the wrist through contact so the projectile leaves an extended hand.
	var reach := smoothstep(.02, FIREBALL_RELEASE, phase) * (1.0 - smoothstep(.64, .95, phase))
	var gesture := _rest_hand(gear).lerp(hand, reach)
	pose.weapon_arm = Rig.aim_weapon_arm(Vector2(gesture.x, gesture.y), gesture.z)

func _brace(pose: Rig.Pose, amount: float, shielded: bool, grip_angle: float = 0.0) -> void:
	pose.spine += .10 * amount
	pose.neck -= .11 * amount
	pose.head += .14 * amount
	if shielded:
		pose.off_arm = pose.off_arm.lerp(Vector3(-.99, -.58, 1.46), amount)
		pose.weapon_arm += Vector3(.15, -.26, .17) * amount
	else:
		pose.weapon_arm = pose.weapon_arm.lerp(Vector3(-.44, -.57, .72 - grip_angle), amount)
		pose.off_arm += Vector3(-.31, -.50, .24) * amount
	pose.rear_leg += Vector3(.10, -.24, .12) * amount
	pose.lead_leg += Vector3(-.13, .26, -.11) * amount

func _hit_recoil(recovery: float) -> float:
	if event.damage + event.armor_hit <= 0:
		return .18 * sin(PI * recovery) if event.has("shield_absorbed") else 0.0
	var weight := .30 if event.blocked else (.58 if event.damage <= 0 else 1.12)
	if event.critical:
		weight *= 1.22
	return weight * smoothstep(.0, .09, recovery) * (1.0 - smoothstep(.22, .91, recovery))

func _splash(at: Vector2, radius: float, progress: float) -> void:
	draw_set_transform(at, 0, Vector2(1, .27))
	draw_arc(Vector2.ZERO, radius * (.36 + progress), 0, TAU, 40, Color("#c2fdf2", .84 * (1 - progress)), 3, true)
	draw_set_transform(Vector2.ZERO)
	for i in 19:
		var motion := Vector2(sin(i * 4.3) * 1.2, -(1.4 + sin(i * 1.7) * .66) + progress * 2.1)
		var drop := at + motion * radius * progress
		if drop.y < at.y:
			draw_circle(drop, radius * .038, Color("#baefe2", .85 * (1.0 - progress)), true, -1, true)

func _draw_dust(at: Vector2, height: float, progress: float) -> void:
	if ambience == Ambience.OFF:
		return
	var venue: String = Content.arena(arena).get("id", "")
	if venue == "hollowroot-vault":
		_splash(at, height * .18, progress)
		return
	var dust: Color = {"iron-court": Color("#acb4bf"), "glass-crucible": Color("#cbaff0"),
		"suncrest-bastion": Color("#ffdc86"), "crimson-reliquary": Color("#be8985")}.get(venue, Color("#ffddab"))
	for index in 6:
		var spread := float(index) - 2.5
		var x := spread * height * (.04 + progress * .08)
		var y := -height * progress * (.07 + (index % 3) * .045)
		var alpha := .86 * sin(progress * PI) * (1.0 - progress)
		var point := at + Vector2(x, y)
		var radius := height * (.022 + progress * .042)
		draw_circle(point, radius * 1.10, Color(dust.darkened(.54), alpha * .76), true, -1, true)
		draw_circle(point - Vector2(0, radius * .13), radius, Color(dust, alpha), true, -1, true)

func _draw_pit(at: Vector2, height: float, flooded: bool = false) -> void:
	var radius := height * .23
	draw_set_transform(at + Vector2(0, height * .018), 0.0, Vector2(1.0, .36))
	draw_circle(Vector2.ZERO, radius, Color("#555c47") if flooded else Color("#704530"), true, -1, true)
	draw_circle(Vector2(0, -radius * .06), radius * .88, Color("#1c4435") if flooded else Color("#321f2b"), true, -1, true)
	draw_circle(Vector2(0, radius * .02), radius * .67, Color("#122d28") if flooded else Color("#17151f"), true, -1, true)
	draw_arc(Vector2.ZERO, radius * .94, .1, PI - .1, 29, Color("#9eab89") if flooded else Color("#e3aa68"), height * .020, true)
	if flooded and ambience != Ambience.OFF:
		for index in 2:
			var phase := fposmod(idle_time * .44 + index * .5, 1.0)
			draw_arc(Vector2.ZERO, radius * lerpf(.22, .83, phase), .1, TAU - .1, 24,
				Color("#8dcbb1", .38 * sin(phase * PI)), maxf(1.0, height * .008), true)
	draw_set_transform(Vector2.ZERO)

func _draw_lunge_lines(feet: Vector2, height: float, direction: float, approach: float) -> void:
	var strength := smoothstep(.22, .49, approach) * (1.0 - smoothstep(.70, .97, approach))
	for index in 3:
		var tip := feet + Vector2(-direction * height * (.13 + index * .078), -height * (.14 + index * .14))
		var trail := Vector2(direction * height * (.27 + index * .085) * strength, 0)
		_draw_streak(tip, trail, height * .014 * strength, STRIKE_COLORS.lunge, strength * .68)

func _draw_streak(tip: Vector2, travel: Vector2, width: float, tint: Color, opacity: float) -> void:
	if opacity < .03:
		return
	var edge := travel.normalized().orthogonal() * width
	var streak := PackedVector2Array([tip, tip - travel * .29 + edge, tip - travel, tip - travel * .25 - edge])
	draw_polygon(streak, PackedColorArray([Color(tint, opacity), Color(tint, opacity), Color(tint, 0.0), Color(tint, opacity)]))
	draw_line(tip - travel * .62, tip - travel * .08, Color(tint.lightened(.65), opacity), width * .62, true)

func _draw_swing_trace(fighter: FighterPoints, view: Transform2D, height: float, action: String) -> void:
	if fighter == null or fighter.weapon_tip.is_equal_approx(fighter.hand):
		return
	var clock := elapsed + contact_hold_elapsed
	# Keep the mark in arena coordinates so it doesn't move with the weapon or the camera.
	var units := Vector2(1.0, height)
	var tip := fighter.hand.lerp(fighter.weapon_tip, 1.12)
	var anchor := (view.affine_inverse() * tip) / units
	if elapsed < impact_time + .078 and (swing_trace.is_empty()
			or anchor.distance_squared_to(Vector2(swing_trace.back().x, swing_trace.back().y)) > .0001):
		swing_trace.append(Vector3(anchor.x, anchor.y, clock))
	while swing_trace.size() > 1 and clock - swing_trace[0].z > SWING_TRACE_TIME:
		swing_trace.pop_front()
	var tint: Color = STRIKE_COLORS[action]
	var thickness := height * (.059 if action == "power" else .031)
	for index in range(1, swing_trace.size()):
		var past := swing_trace[index - 1]
		var sample := swing_trace[index]
		var start := view * (Vector2(past.x, past.y) * units)
		var end := view * (Vector2(sample.x, sample.y) * units)
		var travel := end - start
		if travel.length_squared() < 4.0:
			continue
		var tail := clampf(1.0 - (clock - past.z) / SWING_TRACE_TIME, 0.0, 1.0)
		var head := clampf(1.0 - (clock - sample.z) / SWING_TRACE_TIME, 0.0, 1.0)
		var normal := travel.normalized().orthogonal() * thickness
		var corners := PackedVector2Array([start - normal * tail * .5, end - normal * head * .5,
			end + normal * head * .5, start + normal * tail * .5])
		var colors := PackedColorArray([Color(tint, tail * .82), Color(tint.lightened(.48), head),
			Color(tint, head * .84), Color(tint, tail * .64)])
		draw_primitive(corners, colors, PackedVector2Array())

func _guard_contact(defender: FighterPoints, height: float, direction: float) -> Vector2:
	var guard := defender.shield if defender.has_shield else defender.hand
	return guard + Vector2(-direction * .085, -.015) * height

func _draw_impact(feet: Array[Vector2], attacker: FighterPoints, defender: FighterPoints, height: float, side: int, recovery: float,
		contact_offset: float, view: Transform2D) -> void:
	var symbol := ""
	var at := feet[1 - side]
	var direction := 1.0 if side == 0 else -1.0
	var spell: bool = event.action == "cast"
	var weapon: bool = event.action in Duel.WEAPON_ACTIONS
	if defender != null and (event.damage + event.armor_hit > 0 or event.get("first_blood", false)):
		if not impact_anchor_set:
			var chest_at_impact := defender.chest + Vector2(contact_offset, 0)
			var neck_at_impact := defender.neck + Vector2(contact_offset, 0)
			var elbow_at_impact := defender.elbow + Vector2(contact_offset, 0)
			var struck := neck_at_impact if finisher == "decapitation" else chest_at_impact
			if finisher == "arm":
				struck = elbow_at_impact
			if event.blocked:
				struck = _guard_contact(defender, height, direction)
			if weapon and finisher.is_empty() and attacker != null:
				struck = Geometry2D.get_closest_point_to_segment(struck, attacker.hand, attacker.weapon_tip)
			var inverse := view.affine_inverse()
			impact_anchor = inverse * struck / Vector2(1.0, height)
			wound_anchor = inverse * chest_at_impact / Vector2(1.0, height)
			neck_anchor = inverse * neck_at_impact / Vector2(1.0, height)
			elbow_anchor = inverse * elbow_at_impact / Vector2(1.0, height)
			impact_anchor_set = true
		# Let the debris stay at the impact as the defender recoils and the camera pans.
		var contact := view * (impact_anchor * Vector2(1.0, height))
		var chest := view * (wound_anchor * Vector2(1.0, height))
		var particle_phase := clampf((elapsed - impact_time + contact_hold_elapsed) / .43, 0.0, 1.0)
		var metal: bool = event.blocked or event.armor_hit > 0
		var tint := Color("#ffdc79") if metal else Color("#ffead1")
		if spell and not metal:
			tint = SPELL_COLORS[_casting_art(side)]
		if (spell and _casting_art(side) != MURK_WAVE_ART) or (not spell and not weapon and metal):
			_draw_sparks(contact, height * (.48 if event.critical else .36), tint, particle_phase)
		if weapon:
			var radius := .16
			match event.action:
				"quick": radius = .12
				"power": radius = .26
				"lunge": radius = .18
			if event.critical:
				radius *= 1.12
			var burst_tint: Color = Color("#a5e4ff") if event.blocked else STRIKE_COLORS.get(event.action, STRIKE_COLORS.attack)
			var heavy: bool = event.action == "power" or event.critical or event.blocked
			_draw_impact_burst(contact, height * radius, burst_tint, particle_phase, direction, heavy)
		if event.armor_hit > 0:
			var armor_after: Array = event.get("armor", [])
			var broken: bool = armor_after.size() == 2 and armor_after[1 - side] == 0
			_draw_armor_chips(contact, height, direction, particle_phase, broken)
		if _bloodied_hit() and finisher.is_empty():
			_draw_blood_drops(chest + Vector2(-direction * height * .045, 0), height, direction, particle_phase, _knockout())
	if event.miss:
		symbol = "miss"
	elif event.blocked and event.damage + event.armor_hit == 0:
		symbol = "armor"
	elif event.action in ["potion", "sleep", "guard"]:
		symbol = event.action
		at = feet[side]
	elif event.action == "taunt" and event.damage + event.armor_hit == 0:
		symbol = "taunt"
	if _knockout() and recovery > .55:
		return
	if event.get("guard_on_cast", false) and recovery >= .25:
		_draw_action_marker(feet[side], height, recovery, "guard")
	if symbol.is_empty():
		return
	_draw_action_marker(at, height, recovery, symbol)

func _draw_action_marker(at: Vector2, height: float, recovery: float, symbol: String) -> void:
	var extent := lerpf(42.0, 28.0, recovery)
	var center := Vector2(at.x, maxf(36.0, at.y - height * .94 - recovery * 30.0))
	draw_circle(center, extent * .58, Color("#392831"), true, -1, true)
	Symbol.paint(self, symbol, center - Vector2.ONE * extent * .5, extent)

func _draw_finisher(feet: Vector2, height: float, loser: int, recovery: float, view: Transform2D) -> void:
	if not impact_anchor_set:
		return
	var severed_head := finisher == "decapitation"
	var severed_arm := finisher == "arm"
	var anchor := neck_anchor if severed_head else elbow_anchor if severed_arm else wound_anchor
	var wound := view * (anchor * Vector2(1.0, height))
	var direction := 1.0 if loser == 1 else -1.0
	if finishing_spell_art >= 0:
		_draw_spell_finisher(feet, wound, height, direction, recovery)
		return
	var body_part := severed_head or severed_arm
	var flight := clampf((recovery - .024) / .75, 0.0, 1.0)
	var ground := feet + Vector2(direction * (1.43 if body_part else 1.22), -.026) * height
	var part := wound.lerp(ground, flight)
	part.y -= height * sin(PI * flight) * (.48 if body_part else .30)
	part.y -= height * .052 * sin(PI * clampf((recovery - .774) / .16, 0, 1))
	var part_angle := direction * (TAU + (.48 if severed_arm else 1.62)) * flight
	var splatter := clampf((recovery - .024) / .62, 0.0, 1.0)
	var spray_alpha := 1.0 - smoothstep(.36, 1.0, splatter)
	if spray_alpha > 0.0:
		for index in 18:
			var spread := float((index * 7) % 19) / 18.0
			var lift := .34 + .54 * float(index % 5) / 4.0
			var drop := wound + Vector2(direction * (-.28 + spread * 1.13) * splatter,
				-lift * splatter + .96 * splatter * splatter) * height
			var radius := (.009 + .004 * (index % 4)) * height
			var tint := Color("#e24859", spray_alpha) if index % 3 == 0 else Color("#912036", spray_alpha)
			draw_line(drop, drop - Vector2(direction * spread, .88 * splatter - lift) * radius * 2.5,
				tint, radius * 1.25, true)
			draw_circle(drop, radius, tint, true, -1, true)
	var pool := smoothstep(.73, 1.0, recovery)
	_draw_blood_pool(ground, height * (.14 if body_part else .085) * pool)
	if body_part:
		var look := rival_look if loser == 1 else {}
		var loadout := right_loadout if loser == 1 else left_loadout
		var armor: Dictionary = loadout.get("armor", {})
		var chest := _armor_piece(armor, look, "chest")
		var armor_tint := _armor_tint(look, Color.WHITE)
		var scale_value := height / 1024.0
		var width := scale_value * _build_scale(look)
		var scale_xy := Vector2(width * -direction, scale_value)
		var cut := Rig.local(Rig.NECK_CUT if severed_head else Rig.ARM_CUT)
		var piece := Transform2D(part_angle, part).scaled_local(scale_xy).translated_local(-cut)
		var bones := Rig.transforms(Rig.Pose.new())
		if severed_arm:
			var drop := smoothstep(.43, .91, recovery)
			var grip := (piece * Rig.local(Rig.GRIP)).lerp(ground + Vector2(direction * .20, .036) * height, drop)
			var dropped := Transform2D(lerp_angle(part_angle, -direction * .77, drop), grip).scaled_local(scale_xy)
			var weapon_variant: Dictionary = rival_look.get("champion_weapon", {}) if loser == 1 else {}
			_draw_weapon(loadout, dropped, Color.WHITE, loser == 1, 0.0, 1, weapon_variant)
		draw_set_transform_matrix(piece)
		Rig.draw_skin(self, bones, rival_skin if loser == 1 else skin, rival_hair if loser == 1 else hair,
			false, Rig.SkinPart.HEAD_ONLY if severed_head else Rig.SkinPart.ARM_ONLY, Color.WHITE, false, false,
			_closed_helmet(armor, look), chest.has("weapon_arm"))
		_draw_cut(cut)
		if severed_head:
			_draw_helmet(_armor_piece(armor, look, "helmet"), bones, armor_tint, rival_skin if loser == 1 else skin, Color.WHITE)
		else:
			Armor.draw_weapon_arm(self, chest, piece, bones, armor_tint, Rig.SkinPart.ARM_ONLY)
		draw_set_transform(Vector2.ZERO)
	else:
		_draw_heart(part, height * .075, part_angle)

func _draw_spell_finisher(feet: Vector2, wound: Vector2, height: float, direction: float, recovery: float) -> void:
	if finisher == "crush":
		_draw_dust(feet, height, clampf(recovery * 2.0, 0.0, 1.0))
		return
	var settling := smoothstep(.19, .71, recovery)
	var ash := finisher == "ash"
	var ground := feet + Vector2(direction * (.08 if ash else .91), .20) * height
	var source := wound.lerp(ground, settling)
	if ash:
		_draw_ash_pile(ground, height, settling)
		_draw_discharge(wound, height, recovery)
	else:
		var edge: Color = FIRE_EDGES[finishing_spell_art]
		var core: Color = FIRE_CORES[finishing_spell_art]
		var growth := smoothstep(.026, .18, recovery) * (1.0 - .82 * smoothstep(.35, .91, recovery))
		if growth > 0.0:
			draw_circle(source, height * .33 * growth, Color(edge, .15 * growth), true, -1, true)
			for index in 8:
				var flicker := sin(idle_time * 19.0 + index * 3.7)
				var lift := (.32 + .14 * (index % 3)) * growth * (.86 + .14 * flicker)
				var width := (.07 + .04 * (index % 3)) * (.68 + growth * .32)
				var curl := .11 * sin(idle_time * 10.0 + index * 2.2)
				var base := source + Vector2((float(index * 5 % 9) - 4.0) * .074, .075 + .042 * (index % 4)) * height
				var flare := PackedVector2Array([base + Vector2(-width * .58, .077) * height,
					base + Vector2(-width, -lift * .21) * height,
					base + Vector2(-width * .37 + curl * .24, -lift * .59) * height,
					base + Vector2(curl, -lift) * height,
					base + Vector2(width * .41 + curl * .44, -lift * .67) * height,
					base + Vector2(width * .71, -lift * .23) * height, base + Vector2(width * .59, .047) * height])
				draw_polygon(flare, PackedColorArray([Color(edge, 0), Color(edge, growth * .60), Color(edge, growth * .80),
					Color(edge, 0), Color(edge, growth * .65), Color(core, growth), Color(core, 0)]))
	var smoke := smoothstep(.04, .23, recovery) * (1.0 - .50 * smoothstep(.56, 1.0, recovery))
	var smoke_tint := Color("#605a69") if ash else Color("#3a3037")
	for index in 10:
		var drift := fposmod(idle_time * (.74 if ash else .58) + index * .21, 1.0)
		var curl := sin(index * 3.7 + drift * 4.3)
		var point := source + Vector2(curl * (.04 + drift * .22), -drift * .67) * height
		var alpha := smoke * smoothstep(0.0, .12, drift) * (1.0 - drift)
		draw_circle(point, height * (.037 + drift * .095), Color(smoke_tint, alpha * .67), true, -1, true)
		var spark: Color = Color("#d3cdde") if ash else FIRE_CORES[finishing_spell_art]
		draw_circle(point + Vector2(.06 * curl, -.065) * height, height * (.006 + .004 * (index % 3)),
			Color(spark, alpha), true, -1, true)

func _draw_discharge(wound: Vector2, height: float, recovery: float) -> void:
	var fade := 1.0 - smoothstep(.095, .37, recovery)
	if fade <= 0.0:
		return
	var flicker := floorf(idle_time * 38.0)
	for index in 5:
		var ray := Vector2.from_angle(index * TAU / 5.0 + .37) * height * (.28 + recovery)
		var bend := ray.orthogonal() * sin(index * 5.3 + flicker) * .52
		var bolt := PackedVector2Array([wound, wound + ray * .29 + bend,
			wound + ray * .63 - bend * .31, wound + ray])
		draw_polyline(bolt, Color("#ae83fc", fade * .77), height * .025, true)
		draw_polyline(bolt, Color("#f5ebff", fade), height * .009, true)

func _draw_ash_pile(at: Vector2, height: float, settled: float) -> void:
	if settled <= 0.0:
		return
	var scale_value := height * settled
	draw_set_transform(at + Vector2(0, .02) * scale_value, 0.0, Vector2(1.0, .31) * scale_value)
	draw_circle(Vector2.ZERO, .34, Color("#504751"), true, -1, true)
	draw_set_transform(at, 0.0, Vector2.ONE * scale_value)
	var pile := PackedVector2Array([Vector2(-.33, 0), Vector2(-.23, -.08), Vector2(-.12, -.095), Vector2(-.044, -.19),
		Vector2(.04, -.15), Vector2(.11, -.16), Vector2(.17, -.09), Vector2(.31, -.03), Vector2(.37, .035),
		Vector2(.12, .075), Vector2(-.14, .070)])
	var shades := PackedColorArray()
	for point in pile:
		shades.append(Color("#514851").lerp(Color("#a3979d"), clampf(-point.y * 5.0, 0.0, 1.0)))
	draw_polygon(pile, shades)
	for index in 21:
		var x := float((index * 13) % 23) / 22.0 - .5
		var y := float((index * 9) % 23) / 22.0 - .5
		draw_circle(Vector2(x * .61, y * .16 - .039 + absf(x) * .09), .008 + .004 * (index % 3),
			Color("#c3bbc1") if index % 4 == 0 else Color("#6a6168"), true, -1, true)
	draw_set_transform(Vector2.ZERO)

func _draw_cut(at: Vector2) -> void:
	var rim := PackedVector2Array([at + Vector2(-47, 1), at + Vector2(-33, -9), at + Vector2(24, -9),
		at + Vector2(45, -2), at + Vector2(25, 12), at + Vector2(-19, 13)])
	draw_colored_polygon(rim, Color("#67192a"))
	draw_line(at + Vector2(-30, -4), at + Vector2(27, -4), Color("#d84955"), 6.0, true)

func _draw_heart(at: Vector2, radius: float, angle: float) -> void:
	draw_set_transform(at, angle, Vector2.ONE * radius)
	var outline := PackedVector2Array([Vector2(-.69, -.05), Vector2(-.68, -.45), Vector2(-.37, -.69),
		Vector2(-.06, -.57), Vector2(-.09, -.89), Vector2(.21, -.97), Vector2(.38, -.54),
		Vector2(.57, -.56), Vector2(.79, -.26), Vector2(.74, .17), Vector2(.31, .78), Vector2(.04, .89),
		Vector2(-.38, .59), Vector2(-.61, .28)])
	draw_colored_polygon(outline, Color("#b42f45"))
	outline.append(outline[0])
	draw_polyline(outline, Color("#5c1929"), .11, true)
	draw_line(Vector2(-.25, -.35), Vector2(.17, .46), Color("#761f31"), .15, true)
	draw_line(Vector2(-.43, -.29), Vector2(-.37, -.04), Color("#fa6870"), .14, true)
	draw_set_transform(Vector2.ZERO)

func _draw_blood_pool(at: Vector2, radius: float) -> void:
	if radius <= 0.0:
		return
	draw_set_transform(at, 0.0, Vector2(1.0, .30))
	draw_circle(Vector2.ZERO, radius, Color("#7f2033"), true, -1, true)
	draw_circle(Vector2(-.47, .27) * radius, radius * .60, Color("#a62e43"), true, -1, true)
	draw_circle(Vector2(.98, -.35) * radius, radius * .28, Color("#7f2033"), true, -1, true)
	draw_circle(Vector2(-1.25, -.37) * radius, radius * .18, Color("#7f2033"), true, -1, true)
	draw_set_transform(Vector2.ZERO)

func _draw_fall_ground(feet: Vector2, height: float, direction: float, recovery: float) -> void:
	if finishing_spell_art >= 0:
		return
	var ground := feet + Vector2(direction * .99, .27) * height
	_draw_dust(ground, height, clampf((recovery - .70) / .25, 0, 1))
	if _bloodied_hit() or not finisher.is_empty():
		var spread := smoothstep(.80, .97, recovery) * height * (.24 if lethal_bout else .063)
		_draw_blood_pool(ground, spread)

func _draw_impact_burst(at: Vector2, radius: float, tint: Color, recovery: float, direction: float, heavy: bool) -> void:
	var fade := 1.0 - smoothstep(.035, .20, recovery)
	if fade > .0:
		var slash := Vector2(direction * .68, .73) * radius
		var arm := slash.orthogonal() * .48
		var flash := PackedVector2Array([at - slash, at - slash * .19 - arm * .19, at - arm, at + slash * .08 - arm * .25,
			at + slash, at + slash * .13 + arm * .19, at + arm, at - slash * .17 + arm * .22])
		draw_colored_polygon(flash, Color(tint.lightened(.75), fade))
		flash.append(flash[0])
		draw_polyline(flash, Color(tint.darkened(.22), fade), 2.5 if heavy else 1.6, true)
	if heavy:
		var spread := smoothstep(.03, .42, recovery)
		var spark_fade := smoothstep(.03, .10, recovery) * (1.0 - smoothstep(.18, .42, recovery))
		for index in 3:
			var ray := Vector2(direction, -.66 + index * .44).normalized()
			var tip := at + ray * radius * lerpf(.44, 1.5, spread)
			_draw_streak(tip, ray * radius * (.55 - .16 * spread), radius * .044, tint, spark_fade)

func _draw_armor_chips(at: Vector2, height: float, direction: float, recovery: float, broken: bool) -> void:
	var flight := clampf(recovery / .82, 0, 1)
	var fade := 1.0 - smoothstep(.34, 1.0, flight)
	for index in (7 if broken else 4):
		var speed := float(index) * .104 - .29
		var lift := .33 + (index % 3) * .18
		var point := at + Vector2(direction * speed * flight, -.03 - lift * flight + .74 * flight * flight) * height
		var sliver := Vector2.from_angle(index * 1.93 + flight * 6.0) * height * (.024 if broken else .016)
		var across := sliver.orthogonal() * .46
		var tint := Color("#fff6ce") if index % 2 == 0 else Color("#e2a66d")
		var chip := PackedVector2Array([point - sliver, point + across, point + sliver, point - across])
		draw_colored_polygon(chip, Color(tint, fade))
		chip.append(chip[0])
		draw_polyline(chip, Color("#673b31", fade), 1.5, true)

func _draw_blood_drops(at: Vector2, height: float, direction: float, recovery: float, finishing: bool) -> void:
	var flight := clampf(recovery / (.48 if finishing else .65), 0, 1)
	var fade := 1.0 - smoothstep(.18, 1.0, flight)
	for index in (5 if finishing else 3):
		var spread := float(index) * .065 + .13
		var point := at + Vector2(direction * spread * flight, -.018 - (.10 + spread * .56) * flight + .32 * flight * flight) * height
		var radius := height * (.013 - .001 * (index % 3))
		draw_circle(point, radius * 1.17, Color("#591c30", fade), true, -1, true)
		draw_circle(point, radius, Color("#c54553", fade), true, -1, true)

func _draw_sparks(at: Vector2, radius: float, tint: Color, recovery: float) -> void:
	var progress := clampf(recovery / .92, 0, 1)
	var fade := 1.0 - smoothstep(.03, 1.0, progress)
	var spread := lerpf(.31, 1.23, progress) * radius
	for index in 10:
		var ray := Vector2.from_angle(float(index) * TAU / 10.0 + .31)
		var point := at + ray * spread * (1.0 if index % 2 == 0 else .66)
		var length := radius * (.26 if index % 3 == 0 else .17)
		draw_line(point - ray * length, point, Color("#673b31", fade), 5.0, true)
		draw_line(point - ray * length, point, Color(tint, fade), 3.0, true)
		if index % 2 == 0:
			draw_circle(point, 2.5 + fade, Color(tint.lightened(.38), fade), true, -1, true)

func _draw_flying_spell(hand: Vector2, target: Vector2, height: float, art: int, phase: float, direction: float, missed: bool) -> void:
	var fireball := art == FIREBALL_ART
	var tint: Color = SPELL_COLORS[art]
	var contact := target - Vector2(0, height * .28) if missed else target
	# Fireball launches from the wrist. Falling Ember enters from above the target.
	var launch := hand if fireball else contact + Vector2(-direction * .45, -.98) * height
	var released_at := FIREBALL_RELEASE if fireball else .23
	if fireball and phase < released_at:
		var charge := smoothstep(.04, released_at, phase)
		for spark in 8:
			var ray := Vector2.from_angle(spark * TAU / 8.0 + charge * 3.8)
			draw_circle(hand + ray * height * (.21 - .17 * charge), height * .01, Color(tint, charge), true, -1, true)
		draw_circle(hand, height * (.025 + .043 * charge), Color(tint, charge * .28), true, -1, true)
		draw_circle(hand, height * .025 * charge, Color(tint.lightened(.62), charge), true, -1, true)
		return
	var flight := clampf((phase - released_at) / (SPELL_CONTACT - released_at), 0.0, 1.0)
	var travel := contact - launch
	var distance := flight if fireball else flight * (.45 + .55 * flight)
	var center := launch + travel * distance
	var opacity := smoothstep(released_at, released_at + .055, phase)
	opacity *= 1.0 - smoothstep(SPELL_CONTACT, .73, phase)
	if opacity > 0.0:
		if art != SPOREFALL_ART:
			MagicEffects.ember_trail(self, center, travel, height, flight, opacity)
		var extent := Vector2(.78, .52) * height if fireball else Vector2(.90, .60) * height
		if fireball:
			extent *= lerpf(.22, 1.0, smoothstep(0.0, .60, flight))
		# Anchor the luminous core in the atlas sprite instead of its transparent center.
		var core := Vector2(.82, .54) if fireball else Vector2(.73, .73)
		var sporefall := art == SPOREFALL_ART
		var art_angle := 0.0 if fireball else (.72 if sporefall else .59)
		var rotation := (Vector2(travel.x * direction, travel.y).angle() - art_angle) * direction
		if fireball:
			rotation += .09 * sin(flight * TAU * 2)
		draw_set_transform(center, rotation, Vector2(direction, 1))
		if sporefall:
			extent = Vector2(.64, .61) * height
			draw_texture_rect(Content.MAGIC_ICONS.sporefall, Rect2(-extent * Vector2(.80, .80), extent), false, Color(Color.WHITE, opacity))
		else:
			draw_texture_rect_region(SPELLS, Rect2(-extent * core, extent), _cell(SPELLS, 2, 2, art), Color(1, 1, 1, opacity))
		draw_set_transform(Vector2.ZERO)
	if not missed and phase >= SPELL_CONTACT:
		if art == SPOREFALL_ART:
			var spread := (phase - SPELL_CONTACT) / (1.0 - SPELL_CONTACT)
			for index in 15:
				var ray := Vector2.from_angle(index * TAU / 15.0)
				var drift := (ray * (.08 + .38 * sqrt(spread)) + Vector2(.09 * sin(index + spread * 5), -.34) * spread) * height
				draw_circle(contact + drift, height * (.012 + .002 * (index % 3)),
					Color(tint.lightened(.22), (1.0 - spread) * .82), true, -1, true)
		elif open_preview:
			_draw_impact_burst(contact, height * (.16 if fireball else .24), tint, phase - SPELL_CONTACT, direction, not fireball)

func _draw_spell(start: Vector2, target: Vector2, height: float, art: int, phase: float, direction: float,
		floor_y: float, missed: bool = false) -> void:
	art = clampi(art, 0, SPELL_COLORS.size() - 1)
	if art == MURK_WAVE_ART:
		MagicEffects.murk_wave(self, start, target, height, phase, SPELL_CONTACT, direction, missed)
		return
	if art in PROJECTILE_ART:
		if art == FALLING_EMBER_ART:
			MagicEffects.warning_ring(self, Vector2(target.x, floor_y), height, phase)
		_draw_flying_spell(start, target, height, art, phase, direction, missed)
		return
	var tint: Color = SPELL_COLORS[art]
	var charge := smoothstep(.01, .23, phase) * (1.0 - smoothstep(.24, .43, phase))
	if charge > 0.0:
		draw_circle(start, height * (.02 + .085 * charge), Color(tint, charge * .24), true, -1, true)
		draw_circle(start, height * (.01 + .031 * charge), Color(tint.lightened(.5), charge * .91), true, -1, true)
	var fade := 1.0 - smoothstep(SPELL_CONTACT, .97, phase)
	var flight := smoothstep(.24, SPELL_CONTACT, phase)
	if art >= 4:
		_draw_advanced_spell(start, target, height, art, phase, flight, fade, missed)
		return
	var extent := Vector2(1.35, .90) * height
	var aim := target - Vector2(0, extent.y * .48)
	var alpha := fade * smoothstep(.21, .38, phase)
	match art:
		1:
			extent *= 1.29
			aim = target - Vector2(0, extent.y * .48)
			alpha = smoothstep(.50, SPELL_CONTACT, phase) * (1.0 - smoothstep(.65, .91, phase))
		3:
			for column in [-1, 1]:
				var rise := smoothstep(.28 if column == -1 else .36, .62, phase)
				var jet := extent * Vector2(.48, .78 * rise)
				var base := target + Vector2(column * height * .21, 0)
				if rise > 0:
					draw_texture_rect_region(SPELLS, Rect2(base - jet * Vector2(.5, .95), jet),
						_cell(SPELLS, 2, 2, art), Color(1, 1, 1, rise * fade * (.23 if missed else .66)))
			extent.y *= lerpf(.26, 1.12, smoothstep(.40, .67, phase))
			aim = target - Vector2(0, extent.y * .46)
			alpha = fade * smoothstep(.39, SPELL_CONTACT, phase)
	if missed:
		alpha *= 1.0 - smoothstep(.50, .71, phase)
	if alpha <= 0.0:
		return
	draw_texture_rect_region(SPELLS, Rect2(aim - extent * .5, extent), _cell(SPELLS, 2, 2, art), Color(1, 1, 1, alpha))

func _draw_advanced_spell(start: Vector2, target: Vector2, height: float, art: int, phase: float, flight: float,
		fade: float, missed: bool) -> void:
	if phase < .24 or fade <= 0.0:
		return
	var color: Color = SPELL_COLORS[art]
	var aim := target - Vector2(0, height * .55)
	var opacity := fade * smoothstep(.24, .33, phase)
	if missed:
		opacity *= 1.0 - smoothstep(.48, .70, phase)
	var contact := smoothstep(SPELL_CONTACT, .90, phase)
	match art:
		4:
			var center := start.lerp(aim, flight)
			var trail := start.lerp(aim, maxf(0.0, flight - .22))
			draw_line(trail, center, Color(color, opacity * .60), height * .042, true)
			for index in 6:
				var hue := Color.from_hsv(float(index) / 6.0, .55, 1.0, opacity)
				var ray := Vector2.from_angle(index * TAU / 6.0 + phase * 8.0)
				var point := center + ray * height * (.052 + contact * .45)
				var size_hint := height * (.034 + index * .002)
				var wing := ray.orthogonal() * size_hint * .48
				draw_colored_polygon(PackedVector2Array([point + ray * size_hint, point + wing,
					point - ray * size_hint, point - wing]), hue)
		5:
			_draw_fighter_shadow(target, height * (.36 + .83 * flight), opacity)
			var extent := height * Vector2(.88, .88)
			var center := aim - Vector2(0, height * (1.48 * (1.0 - flight * flight) - .42 * contact))
			draw_texture_rect(POCKET_ANVIL, Rect2(center - extent * .5, extent), false, Color(1, 1, 1, opacity))
			if phase >= SPELL_CONTACT and not missed:
				_draw_dust(target, height, contact)
		6:
			var scale_hint := height * (.35 + .64 * flight + .24 * contact)
			var crown := PackedVector2Array([Vector2(-.56, .28), Vector2(-.64, -.38), Vector2(-.29, -.12),
				Vector2(0, -.63), Vector2(.29, -.12), Vector2(.64, -.38), Vector2(.56, .28)])
			var center := aim - Vector2(0, height * .29 * (1.0 - flight))
			for index in crown.size():
				crown[index] = center + crown[index] * scale_hint
			draw_colored_polygon(crown, Color(color, opacity * .34))
			crown.append(crown[0])
			draw_polyline(crown, Color("#ffe594", opacity), maxf(2.0, height * .028), true)
			if phase >= SPELL_CONTACT and not missed:
				for index in 9:
					var flare := Vector2.from_angle(float(index) * TAU / 9.0)
					var point := center + flare * height * (.29 + .66 * contact)
					draw_line(point, point + flare * height * .14, Color(color, opacity), height * .016, true)
		7:
			var point := start.lerp(aim, flight)
			var trail := start.lerp(aim, maxf(0.0, flight - .35))
			var sparks := PackedVector2Array([trail])
			var across := (aim - start).normalized().orthogonal()
			for index in range(1, 5):
				sparks.append(trail.lerp(point, index / 5.0) + across * sin(index * 4.2 + phase * 27.0) * height * .058)
			sparks.append(point)
			draw_polyline(sparks, Color(color, opacity * .6), height * .063, true)
			draw_polyline(sparks, Color("#fff8dd", opacity), height * .016, true)
			if phase >= SPELL_CONTACT and not missed:
				_draw_impact_burst(aim, height * .23, color, phase - SPELL_CONTACT, signf(aim.x - start.x), false)
		8:
			var center := start.lerp(aim, flight)
			var extent := Vector2.ONE * height * (.21 + .47 * flight + .25 * contact)
			draw_texture_rect(BASTION_SPELLS[art], Rect2(center - extent * .5, extent), false, Color(1, 1, 1, opacity))
			if phase >= SPELL_CONTACT and not missed:
				draw_arc(aim, height * (.23 + .48 * contact), 0, TAU, 32,
					Color(color, opacity * contact), height * .018, true)
		RED_RUPTURE_ART:
			var texture: Texture2D = Content.MAGIC_ICONS.red_rupture
			var center := start.lerp(aim, flight)
			var extent := texture.get_size().normalized() * height * (.34 + .67 * flight + .31 * contact)
			draw_set_transform(center, 0.0, Vector2(signf(aim.x - start.x), 1))
			draw_texture_rect(texture, Rect2(-extent * .5, extent), false, Color(Color.WHITE, opacity))
			draw_set_transform(Vector2.ZERO)
			if phase >= SPELL_CONTACT and not missed:
				MagicEffects.rupture(self, aim, height, contact)

static func _cell(texture: Texture2D, columns: int, rows: int, index: int) -> Rect2:
	var width := float(texture.get_width()) / columns
	var height := float(texture.get_height()) / rows
	return Rect2((index % columns) * width, floori(float(index) / columns) * height, width, height)
