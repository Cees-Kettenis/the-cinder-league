extends RefCounted
## The last hit stays readable through recovery and the next turn's windup.

const BLOOD_SPLAT = preload("res://game/combat/blood_splat.svg")
const GUARD_SHIELD = preload("res://game/combat/guard_shield.svg")
const GOLD := Color("#ffcf62")
const IVORY := Color("#fff1ce")
const STEEL := Color("#bfe5ff")
const INK := Color("#21161c")

var font := FontVariation.new()
var amount := 0
var bloodied := false
var guarded := false
var bounds := Rect2()
var _target := 0
var _started := 0.0
var _origin := Vector2.INF
var _critical := false
var _size := 0
var _caption := ""
var _color := IVORY

func _init() -> void:
	font.variation_embolden = .7

func show_hit(hit: Dictionary, time: float, blood: bool) -> void:
	var damage: int = hit.get("hit_damage", hit.get("damage", 0) + hit.get("armor_hit", 0))
	if damage <= 0:
		return
	amount = damage
	guarded = hit.blocked
	bloodied = blood and not guarded
	_target = 1 - int(hit.side)
	_started = time
	_origin = Vector2.INF
	_critical = hit.critical
	_caption = ""
	_color = IVORY
	if _critical:
		_caption = "CRITICAL"
		_color = GOLD
	elif guarded or hit.armor_hit >= amount:
		_caption = "GUARD" if guarded else "ARMOR"
		_color = STEEL

func duration() -> float:
	return 2.0 if _critical else 1.65

func opacity_at(time: float) -> float:
	if amount <= 0 or time < _started:
		return 0.0
	return 1.0 - smoothstep(duration() - .35, duration(), time - _started)

func draw(canvas: Control, feet: Array[Vector2], height: float, time: float) -> void:
	var opacity := opacity_at(time)
	if opacity <= 0 or _target >= feet.size():
		return
	var age := time - _started
	# Keep the number at the point of impact even if the camera follows a shove.
	if _origin == Vector2.INF:
		_size = roundi(clampf(height * .135, 32, 50) * (1.24 if _critical else 1.0))
		_origin = feet[_target] - Vector2.DOWN * height * 1.02
	var number := str(amount)
	var width := font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, _size).x
	var small := maxi(14, roundi(_size * .35))
	var caption_width := font.get_string_size(_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
	var text_width := maxf(width, caption_width)
	var splat_size := Vector2(maxf(text_width + _size * .7, _size * 1.55) * 1.8, _size * (1.85 if _caption.is_empty() else 2.4))
	var margin := splat_size.x * .55 if bloodied else maxf(text_width * .62, 48.0) + 8
	var center := _origin
	var area := bounds if bounds.has_area() else Rect2(Vector2.ZERO, canvas.size)
	margin = minf(margin, area.size.x * .5)
	center.x = clampf(center.x, area.position.x + margin, area.end.x - margin)
	center.y = minf(center.y, area.end.y - _size * .72)
	center.y -= _size * .45 * smoothstep(0, .48, age)
	center.y = maxf(center.y, _size * (1.88 if bloodied or guarded else 1.4))
	# A quick pop at contact, then a slower rise and fade.
	var pop := 1.0 + .15 * (1.0 - smoothstep(0, .14, age))
	if bloodied:
		# Let the spray spread out from behind the digits, away from the attacker.
		var spread := .85 + .15 * smoothstep(0, .09, age)
		var direction := 1 if _target == 1 else -1
		var stain := center - Vector2.DOWN * _size * (.35 if _caption.is_empty() else .54) * pop
		canvas.draw_set_transform(stain.round(), 0, Vector2(direction, 1) * spread * pop)
		canvas.draw_texture_rect(BLOOD_SPLAT, Rect2(-splat_size * .5, splat_size), false, Color(Color.WHITE, opacity))
	canvas.draw_set_transform(center.round(), 0, Vector2.ONE * pop)
	if guarded:
		var shield_size := Vector2(maxf(text_width + _size * .6, _size * 2.12), _size * 2.25)
		var shield_at := -shield_size * .5 - Vector2.DOWN * _size * .5
		canvas.draw_texture_rect(GUARD_SHIELD, Rect2(shield_at, shield_size), false, Color(Color.WHITE, opacity))
	var baseline := Vector2(-width * .5, 0)
	canvas.draw_string_outline(font, baseline + Vector2(0, 2), number, HORIZONTAL_ALIGNMENT_LEFT, -1, _size, 7, Color(INK, .55 * opacity))
	canvas.draw_string_outline(font, baseline, number, HORIZONTAL_ALIGNMENT_LEFT, -1, _size, 4, Color(INK, opacity))
	canvas.draw_string(font, baseline, number, HORIZONTAL_ALIGNMENT_LEFT, -1, _size, Color(_color, opacity))
	if not _caption.is_empty():
		var above := Vector2(-caption_width * .5, -_size * .82)
		canvas.draw_string_outline(font, above, _caption, HORIZONTAL_ALIGNMENT_LEFT, -1, small, 4, Color(INK, opacity))
		canvas.draw_string(font, above, _caption, HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color(_color, opacity))
	canvas.draw_set_transform(Vector2.ZERO)
