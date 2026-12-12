extends RefCounted
## The last hit stays readable through recovery and the next turn's windup.

const GOLD := Color("#ffcf62")
const IVORY := Color("#fff1ce")
const STEEL := Color("#bfe5ff")
const INK := Color("#21161c")

var font := FontVariation.new()
var amount := 0
var _target := 0
var _started := 0.0
var _origin := Vector2.INF
var _critical := false
var _size := 0
var _caption := ""
var _color := IVORY

func _init() -> void:
	font.variation_embolden = .7

func show_hit(hit: Dictionary, time: float) -> void:
	amount = hit.get("hit_damage", hit.get("damage", 0) + hit.get("armor_hit", 0))
	if amount <= 0:
		return
	_target = 1 - int(hit.side)
	_started = time
	_origin = Vector2.INF
	_critical = hit.critical
	_caption = ""
	_color = IVORY
	if _critical:
		_caption = "CRITICAL"
		_color = GOLD
	elif hit.blocked or hit.armor_hit >= amount:
		_caption = "GUARD" if hit.blocked else "ARMOR"
		_color = STEEL

func draw(canvas: Control, feet: Array[Vector2], height: float, time: float) -> void:
	if amount <= 0 or _target >= feet.size():
		return
	var age := time - _started
	var progress := age / (.94 if _critical else .76)
	if progress < 0.0 or progress >= 1.0:
		return
	var opacity := 1.0 - smoothstep(.60, 1.0, progress)
	# Keep the number at the point of impact even if the camera follows a shove.
	if _origin == Vector2.INF:
		_size = roundi(clampf(height * .135, 32, 50) * (1.24 if _critical else 1.0))
		_origin = feet[_target] - Vector2.DOWN * height * 1.02
	var number := str(amount)
	var width := font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, _size).x
	var margin := maxf(width * .62, 48.0) + 8
	var center := _origin
	center.x = clampf(center.x, margin, canvas.size.x - margin)
	center.y -= _size * (.14 + .75 * (1.0 - pow(1.0 - progress, 2)))
	center.y = maxf(center.y, _size * 1.4)
	# A quick pop at contact, then a slower rise and fade.
	var pop := 1.0 + .15 * (1.0 - smoothstep(0, .14, age))
	canvas.draw_set_transform(center.round(), 0, Vector2.ONE * pop)
	var baseline := Vector2(-width * .5, 0)
	canvas.draw_string_outline(font, baseline + Vector2(0, 2), number, HORIZONTAL_ALIGNMENT_LEFT, -1, _size, 7, Color(INK, .55 * opacity))
	canvas.draw_string_outline(font, baseline, number, HORIZONTAL_ALIGNMENT_LEFT, -1, _size, 4, Color(INK, opacity))
	canvas.draw_string(font, baseline, number, HORIZONTAL_ALIGNMENT_LEFT, -1, _size, Color(_color, opacity))
	if not _caption.is_empty():
		var small := maxi(14, roundi(_size * .35))
		var caption_width := font.get_string_size(_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
		var above := Vector2(-caption_width * .5, -_size * .82)
		canvas.draw_string_outline(font, above, _caption, HORIZONTAL_ALIGNMENT_LEFT, -1, small, 4, Color(INK, opacity))
		canvas.draw_string(font, above, _caption, HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color(_color, opacity))
	canvas.draw_set_transform(Vector2.ZERO)
