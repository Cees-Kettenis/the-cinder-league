extends Node
## Plays interface and combat cues. The fight controller calls it at windup and contact.

const Duel = preload("res://game/combat/duel.gd")
const Content = preload("res://game/catalog/content_catalog.gd")

const CLIPS := {
	"step": preload("res://game/audio/sfx/combat/step.wav"),
	"step_scuff": preload("res://game/audio/sfx/combat/step-scuff.wav"),
	"leap": preload("res://game/audio/sfx/combat/leap.wav"),
	"land": preload("res://game/audio/sfx/combat/land.wav"),
	"swing": preload("res://game/audio/sfx/combat/swing.wav"),
	"blunt_swing": preload("res://game/audio/sfx/combat/blunt-swing.wav"),
	"blade_hit": preload("res://game/audio/sfx/combat/blade_hit.wav"),
	"blade_armor": preload("res://game/audio/sfx/combat/blade-armor.wav"),
	"mace_hit": preload("res://game/audio/sfx/combat/mace_hit.wav"),
	"mace_armor": preload("res://game/audio/sfx/combat/mace-armor.wav"),
	"block": preload("res://game/audio/sfx/combat/block.wav"),
	"heavy_block": preload("res://game/audio/sfx/combat/heavy-block.wav"),
	"ward_break": preload("res://game/audio/sfx/combat/ward-break.wav"),
	"guard": preload("res://game/audio/sfx/combat/guard.wav"),
	"rest": preload("res://game/audio/sfx/combat/rest.wav"),
	"taunt": preload("res://game/audio/sfx/combat/taunt.wav"),
	"potion": preload("res://game/audio/sfx/combat/potion.wav"),
	"armor_potion": preload("res://game/audio/sfx/combat/armor-potion.wav"),
	"fireball": preload("res://content/spells/fireball/cast.wav"),
	"lightning": preload("res://content/spells/lightning/cast.wav"),
	"meteor": preload("res://content/spells/meteor/cast.wav"),
	"hellfire": preload("res://content/spells/hellfire/cast.wav"),
	"prism-pop": preload("res://content/spells/prism-pop/cast.wav"),
	"pocket-anvil": preload("res://content/spells/pocket-anvil/cast.wav"),
	"royal-tantrum": preload("res://content/spells/royal-tantrum/cast.wav"),
	"dawnbolt": preload("res://content/spells/dawnbolt/cast.wav"),
	"sunseal": preload("res://content/spells/sunseal/cast.wav"),
	"red-rupture": preload("res://content/spells/red-rupture/cast.wav"),
	"sporefall": preload("res://content/spells/sporefall/cast.wav"),
	"root-snare": preload("res://content/spells/root-snare/cast.wav"),
	"murk-wave": preload("res://content/spells/murk-wave/cast.wav"),
	"magic-shield": preload("res://content/spells/magic-shield/cast.wav"),
	"holdfast": preload("res://content/spells/holdfast/cast.wav"),
	"push": preload("res://content/spells/push/cast.wav"),
	"pull": preload("res://content/spells/pull/cast.wav"),
	"ember-etching": preload("res://content/spells/ember-etching/cast.wav"),
	"buy": preload("res://game/audio/sfx/ui/buy.wav"),
	"equip": preload("res://game/audio/sfx/ui/equip.wav"),
	"armory_window": preload("res://game/audio/sfx/town/armory-window.wav"),
	"armor_landing": preload("res://game/audio/sfx/town/armor-landing.wav"),
	"victory": preload("res://game/audio/sfx/ui/victory.wav"),
	"defeat": preload("res://game/audio/sfx/ui/defeat.wav"),
	"level_up": preload("res://game/audio/sfx/ui/level_up.wav"),
}
const SPELL_IMPACTS := {
	"fireball": preload("res://content/spells/fireball/impact.wav"),
	"meteor": preload("res://content/spells/meteor/impact.wav"),
	"hellfire": preload("res://content/spells/hellfire/impact.wav"),
	"pocket-anvil": preload("res://content/spells/pocket-anvil/impact.wav"),
	"red-rupture": preload("res://content/spells/red-rupture/impact.wav"),
	"sporefall": preload("res://content/spells/sporefall/impact.wav"),
	"murk-wave": preload("res://content/spells/murk-wave/impact.wav"),
	"magic-shield": preload("res://content/spells/magic-shield/impact.wav"),
	"holdfast": preload("res://content/spells/holdfast/impact.wav"),
	"push": preload("res://content/spells/push/impact.wav"),
	"pull": preload("res://content/spells/pull/impact.wav"),
	"ember-etching": preload("res://content/spells/ember-etching/impact.wav"),
}
const FIRE_ON_METAL = preload("res://content/spells/fireball/armor-impact.wav")
const UTILITY_CUES := {"shield": "magic-shield", "push": "push", "pull": "pull", "enchant": "ember-etching"}
const STRIKE_PITCH := {"quick": 1.16, "lunge": 1.06, "power": .86}
const TAUNT_CALLS := [
	preload("res://game/audio/sfx/combat/taunt-call-1.wav"),
	preload("res://game/audio/sfx/combat/taunt-call-2.wav"),
	preload("res://game/audio/sfx/combat/taunt-call-3.wav"),
]
const TAUNT_ANGRY := [
	preload("res://game/audio/sfx/combat/taunt-angry-1.wav"),
	preload("res://game/audio/sfx/combat/taunt-angry-2.wav"),
]
const TAUNT_HURT := [
	preload("res://game/audio/sfx/combat/taunt-hurt-1.wav"),
	preload("res://game/audio/sfx/combat/taunt-hurt-2.wav"),
]
# Art indexes let older saved bouts use their original cast cues.
const SPELLS: Array[String] = ["fireball", "lightning", "meteor", "hellfire", "prism-pop", "pocket-anvil", "royal-tantrum",
	"dawnbolt", "sunseal", "red-rupture", "sporefall", "root-snare", "murk-wave"]
const CROWD_LOOP = preload("res://game/audio/ambience/arena-crowd.ogg")
const SMITH = preload("res://game/audio/sfx/town/smith.wav")
const FORGE_LOOP = preload("res://game/audio/ambience/forge.ogg")
const THUNDER = preload("res://game/audio/sfx/town/thunder.ogg")
const TOWN_EVENTS := {
	"drowned-oath": preload("res://game/audio/sfx/town/drowned-oath.ogg"),
	"great-bloom": preload("res://game/audio/sfx/town/great-bloom.ogg"),
	"missing-name": preload("res://game/audio/sfx/town/missing-name.ogg"),
	"river-surge": preload("res://game/audio/sfx/town/river-surge.ogg"),
	"white-stag": preload("res://game/audio/sfx/town/white-stag.ogg"),
	"winter-stores": preload("res://game/audio/sfx/town/winter-stores.ogg"),
	"hoist": preload("res://game/audio/sfx/town/hoist.ogg"),
	"furnace-run": preload("res://game/audio/sfx/town/furnace-run.ogg"),
	"cinderbird": preload("res://game/audio/sfx/town/cinderbird.ogg"),
	"sunrise": preload("res://game/audio/sfx/town/sunrise.ogg"),
	"griffins": preload("res://game/audio/sfx/town/griffins.ogg"),
	"cloud-sea": preload("res://game/audio/sfx/town/cloud-sea.ogg"),
	"offering": preload("res://game/audio/sfx/town/offering.ogg"),
	"eruption": preload("res://game/audio/sfx/town/eruption.ogg"),
	"inspection": preload("res://game/audio/sfx/town/ward.ogg"),
	"glasswing": preload("res://game/audio/sfx/town/glasswing.ogg"),
}
const RAIN_LOOP = preload("res://game/audio/ambience/iron-rain.ogg")
const TOWN_LOOP = preload("res://game/audio/ambience/town-avenue.ogg")
var enabled := true
var _effects: AudioStreamPlayer
var _contact: AudioStreamPlayer
var _surface: AudioStreamPlayer
var _crowd: AudioStreamPlayer
var _town: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _rain_requested := false
var _town_event: AudioStreamPlayer
var _forge: AudioStreamPlayer
var _smith: AudioStreamPlayer
var _ambience_requested: AudioStreamPlayer
var _ambience_fade: Tween
var _cheer: Tween
var _cue_random := RandomNumberGenerator.new()

func _ready() -> void:
	# Let cast and swing tails overlap contact, armor, and ward cues.
	_effects = _player(-9.0)
	_contact = _player(-9.0)
	_surface = _player(-13.0)
	_crowd = _player(-80.0)
	_crowd.stream = CROWD_LOOP
	_town = _player(-80.0)
	_town.stream = TOWN_LOOP
	_rain = _player(-80.0)
	_rain.stream = RAIN_LOOP
	_town_event = _player(-8.0)
	_forge = _player(-80.0)
	_forge.stream = FORGE_LOOP
	_smith = _player(-18.0)

func _player(volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.volume_db = volume
	add_child(player)
	return player

func stop() -> void:
	_effects.stop()
	_contact.stop()
	_surface.stop()
	_smith.stop()
	_town_event.stop()
	if _cheer != null:
		_cheer.kill()
	if _ambience_fade != null:
		_ambience_fade.kill()
	_ambience_requested = null
	_rain_requested = false
	for player: AudioStreamPlayer in [_crowd, _town, _forge, _rain]:
		player.stop()
		player.volume_linear = 0.0

func footstep(armored: bool) -> void:
	_play_on(_contact, CLIPS.step if armored else CLIPS.step_scuff,
		_cue_random.randf_range(.88, .99) if armored else _cue_random.randf_range(1.0, 1.12))

func _crowd_reaction(event: Dictionary) -> void:
	if not enabled or _ambience_requested != _crowd or not event.has("health"):
		return
	var hp := int(event.health[1 - int(event.side)])
	var win: bool = hp <= 0 or event.has("yielded") or event.get("first_blood", false)
	if not win and not event.critical and not (hp <= 8 and event.damage > 0):
		return
	if _cheer != null:
		_cheer.kill()
	_cheer = create_tween()
	_cheer.tween_property(_crowd, "volume_db", -7.0 if win else -10.5, .15)
	_cheer.tween_interval(.52 if win else .18)
	_cheer.tween_property(_crowd, "volume_db", -16.0, .8)

func set_ambience(in_bout: bool, in_town: bool, town_fade_in: float = .42, forge: bool = false, rain: bool = false) -> void:
	var wanted: AudioStreamPlayer
	if enabled:
		if in_bout:
			wanted = _crowd
		elif in_town:
			wanted = _town
		elif forge:
			wanted = _forge
	if not in_town and not forge:
		_smith.stop()
	var raining := enabled and rain
	if wanted == _ambience_requested and raining == _rain_requested:
		return
	# A street animation cue should end when its source leaves the screen.
	if _ambience_requested == _town and _effects.stream in [CLIPS.armory_window, CLIPS.armor_landing]:
		_effects.stop()
	_ambience_requested = wanted
	_rain_requested = raining
	_town_event.stop()
	if _cheer != null:
		_cheer.kill()
	if _ambience_fade != null:
		_ambience_fade.kill()
	_ambience_fade = create_tween().set_parallel()
	# Cancel any pending stop when a screen starts fading its ambience back in.
	for player: AudioStreamPlayer in [_crowd, _town, _forge, _rain]:
		if player == wanted or (player == _rain and raining):
			if not player.playing:
				player.play()
			var town_layer := player == _town or player == _rain
			var volume := -12.0 if town_layer else -16.0
			var duration := town_fade_in if town_layer else .42
			_ambience_fade.tween_property(player, "volume_linear", db_to_linear(volume), duration)
		elif player.playing:
			_ambience_fade.tween_property(player, "volume_linear", 0.0, .42)
			_ambience_fade.finished.connect(player.stop)

func play_town_event(cue: String, elapsed: float = 0.0) -> void:
	if not enabled or _ambience_requested != _town:
		return
	var clip: AudioStream = TOWN_EVENTS.get(cue)
	if clip == null or elapsed >= clip.get_length():
		return
	if elapsed > 0 and _town_event.playing and _town_event.stream == clip:
		return
	_town_event.stream = clip
	_town_event.pitch_scale = 1
	_town_event.play(elapsed)

func play(cue: String) -> void:
	if TOWN_EVENTS.has(cue):
		play_town_event(cue)
		return
	if cue == "thunder":
		if _rain_requested:
			_play_on(_town_event, THUNDER, _cue_random.randf_range(.94, 1.04))
		return
	if cue == "smith":
		_play_on(_smith, SMITH, _cue_random.randf_range(.93, 1.04))
		return
	_play_on(_effects, CLIPS.get(cue))

func _play_on(player: AudioStreamPlayer, clip: AudioStream, pitch: float = 1.0) -> void:
	if enabled and clip != null:
		player.stop()
		player.stream = clip
		player.pitch_scale = pitch
		player.play()

func _spell_cue(event: Dictionary, spell_id: String) -> String:
	var utility: String = event.get("utility", "")
	var art_index := int(event.get("spell_art", -1))
	if art_index == Content.MURK_WAVE_ART:
		return "murk-wave"
	if utility == "pull" and art_index == Content.ROOT_SNARE_ART:
		return "root-snare"
	if utility == "shield" and spell_id == "holdfast":
		return "holdfast"
	if not utility.is_empty():
		return UTILITY_CUES.get(utility, "")
	return SPELLS[art_index] if art_index >= 0 and art_index < SPELLS.size() else ""

func begin_turn(event: Dictionary, spell_id: String, draught: String) -> void:
	var cue: String
	match event.action:
		"cast": cue = _spell_cue(event, spell_id)
		"jump", "jump_back": cue = "leap"
		"lunge": cue = "step_scuff"
		"guard": cue = "guard"
		"taunt":
			_play_on(_surface, CLIPS.taunt)
			_play_on(_effects, TAUNT_CALLS[_cue_random.randi_range(0, TAUNT_CALLS.size() - 1)])
			return
		"sleep": cue = "rest"
		"potion": cue = "armor_potion" if draught == "armor_potion" else "potion"
	_play_on(_effects, CLIPS.get(cue), _cue_random.randf_range(.96, 1.04))

func swing(action: String, weapon_art: int) -> void:
	var pitch: float = STRIKE_PITCH.get(action, 1.0) * _cue_random.randf_range(.94, 1.06)
	_play_on(_effects, CLIPS.blunt_swing if weapon_art == 1 else CLIPS.swing, pitch)

func impact(event: Dictionary, weapon_art: int, spell_id: String) -> void:
	_crowd_reaction(event)
	var hit_pitch := _cue_random.randf_range(.94, 1.06)
	match event.action:
		"jump", "jump_back":
			_play_on(_contact, CLIPS.land, hit_pitch)
			return
	if event.has("shield_absorbed"):
		_play_on(_surface, CLIPS.ward_break, hit_pitch)
	var landed: bool = not event.miss and (event.damage + event.armor_hit > 0 or event.get("first_blood", false))
	if event.action == "cast":
		_spell_impact(event, spell_id, landed, hit_pitch)
		return
	if event.action == "taunt":
		if event.get("taunt_provoked", false):
			_play_on(_contact, TAUNT_ANGRY[_cue_random.randi_range(0, TAUNT_ANGRY.size() - 1)])
		elif landed:
			_play_on(_contact, TAUNT_HURT[_cue_random.randi_range(0, TAUNT_HURT.size() - 1)])
		return
	if event.action not in Duel.WEAPON_ACTIONS or not landed:
		return
	var blunt := weapon_art == 1
	var weight: float = STRIKE_PITCH.get(event.action, 1.0)
	var cue: String
	if event.blocked:
		cue = "heavy_block" if blunt else "block"
	elif event.armor_hit > 0:
		cue = "mace_armor" if blunt else "blade_armor"
	else:
		cue = "mace_hit" if blunt else "blade_hit"
	_play_on(_contact, CLIPS[cue], hit_pitch * (weight - .08 if event.critical else weight))

func _spell_impact(event: Dictionary, spell_id: String, landed: bool, pitch: float) -> void:
	var ward_hit := event.has("shield_absorbed")
	if event.get("utility", "").is_empty() and not landed and not ward_hit:
		return
	var cue := _spell_cue(event, spell_id)
	var clip: AudioStream = SPELL_IMPACTS.get(cue)
	if clip == null and landed:
		clip = CLIPS.blade_armor if event.armor_hit > 0 else CLIPS.blade_hit
	_play_on(_contact, clip, pitch)
	if event.armor_hit > 0 and not ward_hit:
		if cue == "fireball":
			_play_on(_surface, FIRE_ON_METAL, pitch)
		elif event.blocked:
			_play_on(_surface, CLIPS.block, pitch)
