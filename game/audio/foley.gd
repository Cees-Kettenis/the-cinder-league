extends Node
## Plays interface and combat cues. The fight controller calls it at windup and contact.

const Duel = preload("res://game/combat/duel.gd")
const Content = preload("res://game/catalog/content_catalog.gd")

const CLIPS := {
	"step": preload("res://game/audio/sfx/combat/step.wav"),
	"leap": preload("res://game/audio/sfx/combat/leap.wav"),
	"swing": preload("res://game/audio/sfx/combat/swing.wav"),
	"blade_hit": preload("res://game/audio/sfx/combat/blade_hit.wav"),
	"mace_hit": preload("res://game/audio/sfx/combat/mace_hit.wav"),
	"block": preload("res://game/audio/sfx/combat/block.wav"),
	"guard": preload("res://game/audio/sfx/combat/guard.wav"),
	"rest": preload("res://game/audio/sfx/combat/rest.wav"),
	"taunt": preload("res://game/audio/sfx/combat/taunt.wav"),
	"potion": preload("res://game/audio/sfx/combat/potion.wav"),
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
	"buy": preload("res://game/audio/sfx/ui/buy.wav"),
	"equip": preload("res://game/audio/sfx/ui/equip.wav"),
	"armory_window": preload("res://game/audio/sfx/town/armory-window.wav"),
	"armor_landing": preload("res://game/audio/sfx/town/armor-landing.wav"),
	"victory": preload("res://game/audio/sfx/ui/victory.wav"),
	"defeat": preload("res://game/audio/sfx/ui/defeat.wav"),
	"level_up": preload("res://game/audio/sfx/ui/level_up.wav"),
}
# Spell art indexes are stored in bout events and select the same entry for sound.
const SPELLS: Array[String] = ["fireball", "lightning", "meteor", "hellfire", "prism-pop", "pocket-anvil", "royal-tantrum",
	"dawnbolt", "sunseal", "red-rupture", "sporefall", "root-snare", "murk-wave"]
const CROWD_LOOP = preload("res://game/audio/ambience/arena-crowd.ogg")
const TOWN_LOOP = preload("res://game/audio/ambience/town-avenue.ogg")
var enabled := true
var _effects: AudioStreamPlayer
var _contact: AudioStreamPlayer
var _crowd: AudioStreamPlayer
var _town: AudioStreamPlayer
var _ambience_requested: AudioStreamPlayer
var _ambience_fade: Tween

func _ready() -> void:
	# Separate the swing and contact players so an impact can overlap the swing.
	_effects = _player(-9.0)
	_contact = _player(-12.0)
	_crowd = _player(-80.0)
	_crowd.stream = CROWD_LOOP
	_town = _player(-80.0)
	_town.stream = TOWN_LOOP

func _player(volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.volume_db = volume
	add_child(player)
	return player

func stop() -> void:
	_effects.stop()
	_contact.stop()
	if _ambience_fade != null:
		_ambience_fade.kill()
	_ambience_requested = null
	for player: AudioStreamPlayer in [_crowd, _town]:
		player.stop()
		player.volume_linear = 0.0

func set_ambience(in_bout: bool, in_town: bool) -> void:
	var wanted: AudioStreamPlayer
	if enabled:
		if in_bout:
			wanted = _crowd
		elif in_town:
			wanted = _town
	if wanted == _ambience_requested:
		return
	# A street animation cue should end when its source leaves the screen.
	if _ambience_requested == _town and _effects.stream in [CLIPS.armory_window, CLIPS.armor_landing]:
		_effects.stop()
	_ambience_requested = wanted
	if _ambience_fade != null:
		_ambience_fade.kill()
	_ambience_fade = create_tween().set_parallel()
	# Cancel any pending stop when a screen starts fading its ambience back in.
	for player: AudioStreamPlayer in [_crowd, _town]:
		if player == wanted:
			if not player.playing:
				player.play()
			var volume := -16.0 if player == _crowd else -8.0
			_ambience_fade.tween_property(player, "volume_linear", db_to_linear(volume), .42)
		elif player.playing:
			_ambience_fade.tween_property(player, "volume_linear", 0.0, .42)
			_ambience_fade.finished.connect(player.stop)

func play(cue: String) -> void:
	_play_on(_effects, cue, 1.0)

func play_victory() -> void:
	# Raise the cue two semitones so its fanfare lands in the key of the victory music.
	_play_on(_effects, "victory", pow(2.0, 2.0 / 12.0))

func _play_on(player: AudioStreamPlayer, cue: String, pitch: float) -> void:
	if enabled and CLIPS.has(cue):
		player.stop()
		player.stream = CLIPS[cue]
		player.pitch_scale = pitch
		player.play()

func cast(art_index: int, utility: String = "") -> void:
	if utility == "pull" and art_index == Content.ROOT_SNARE_ART:
		play("root-snare")
		return
	if not utility.is_empty():
		play({"shield": "guard", "push": "leap", "pull": "lightning", "enchant": "equip"}.get(utility, ""))
		return
	if art_index >= 0 and art_index < SPELLS.size():
		play(SPELLS[art_index])

func begin_turn(event: Dictionary, spell_art: int) -> void:
	if event.action == "cast":
		cast(spell_art, event.get("utility", ""))
	else:
		play({
			"advance": "step", "retreat": "step", "jump": "leap", "jump_back": "leap", "lunge": "step",
			"guard": "guard", "sleep": "rest", "taunt": "taunt", "potion": "potion",
		}.get(event.action, ""))

func impact(event: Dictionary, weapon_art: int) -> void:
	var weapon_attack: bool = event.action in Duel.WEAPON_ACTIONS
	if weapon_attack:
		_play_on(_effects, "swing", .88 if weapon_art == 1 else 1.1)
	if event.has("shield_absorbed"):
		_play_on(_contact, "block", 1.25)
		return
	if event.miss or (event.damage + event.armor_hit == 0 and not event.get("first_blood", false)):
		return
	if event.blocked or (event.armor_hit > 0 and weapon_attack):
		_play_on(_contact, "block", .87 if event.critical else 1.0)
	elif int(event.get("spell_art", -1)) == 5:
		_play_on(_contact, "mace_hit", .74)
	elif weapon_attack:
		_play_on(_contact, "mace_hit" if weapon_art == 1 else "blade_hit", .86 if event.critical else 1.0)
