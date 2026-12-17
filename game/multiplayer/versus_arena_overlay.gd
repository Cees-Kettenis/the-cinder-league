extends MarginContainer
## Keeps coin toss and rematch decisions on top of the live arena scene.

signal decision(action: String)

const ShopView = preload("res://game/screens/shops/shop_view.gd")
const Symbol = preload("res://game/screens/ui_symbol.gd")

var _palette: ShopView
var _card: VBoxContainer
var _status: Label
var _clock: Label
var _buttons := {}
var _keycaps := {}
var _key_name: Callable
var _toss_revealed := false
var _seconds := 0

func _init(palette: ShopView) -> void:
	_palette = palette

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	grow_vertical = GROW_DIRECTION_BEGIN
	add_theme_constant_override("margin_bottom", 18)
	var center := CenterContainer.new()
	center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(center)
	_card = _palette.card(center, 7)
	_card.custom_minimum_size.x = 320

func show_toss(names: Array, seat: int, winner: int, key_name: Callable) -> void:
	_key_name = key_name
	_center_label("Coin toss", 21)
	_center_label("%s · Heads   /   %s · Tails" % [names[0], names[1]], 16)
	var coin := Symbol.make("coin", 38)
	coin.size_flags_horizontal = SIZE_SHRINK_CENTER
	_card.add_child(coin)
	var face := _palette.label(coin, "H", 14, Color("#673b23"))
	face.mouse_filter = MOUSE_FILTER_IGNORE
	face.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	face.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	face.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	face.offset_right = -5
	face.offset_bottom = -5
	_status = _center_label("Flipping…", 17)
	_clock = _center_label("", 14)
	var controls := _controls()
	if winner == seat:
		_add_button(controls, "Go first", "versus_first", true).disabled = true
		_add_button(controls, "Go second", "versus_second").disabled = true
	var pivot := func() -> void: coin.pivot_offset = coin.size * .5
	coin.resized.connect(pivot)
	pivot.call()
	var flip := create_tween().set_trans(Tween.TRANS_SINE)
	for index in 4:
		flip.tween_property(coin, "scale:x", .06, .09)
		var show_heads := winner == 0 if index == 3 else index % 2 == 1
		flip.tween_callback(face.set_text.bind("H" if show_heads else "T"))
		flip.tween_property(coin, "scale:x", 1.0, .09)
	flip.tween_callback(func() -> void:
		_toss_revealed = true
		_status.text = ("%s · You won. Choose who starts." % ("Heads" if winner == 0 else "Tails")
			if winner == seat else "%s won the toss and is choosing who starts." % names[winner])
		update_toss(_seconds))
	flip.tween_interval(.35)
	flip.tween_callback(func() -> void:
		for button: Button in _buttons.values():
			button.disabled = false)

func show_rematch() -> void:
	for child in _card.get_children():
		_card.remove_child(child)
		child.queue_free()
	_buttons.clear()
	_keycaps.clear()
	_status = _center_label("Play again?", 21)
	_clock = _center_label("", 14)
	var controls := _controls()
	_add_button(controls, "Rematch", "versus_rematch", true)
	_add_button(controls, "Leave", "versus_leave")
	show()

func update_toss(seconds: int) -> void:
	_seconds = seconds
	_clock.text = "%d seconds to choose" % seconds if _toss_revealed else ""

func update_rematch(seconds: int, voted: bool, opponent_voted: bool) -> void:
	_status.text = "Waiting for opponent" if voted else ("Opponent wants a rematch" if opponent_voted else "Play again?")
	_clock.text = "%d seconds to decide" % seconds
	_buttons.versus_rematch.disabled = voted or seconds <= 0
	_buttons.versus_leave.disabled = seconds <= 0

func update_keycaps() -> void:
	for action in _keycaps:
		_keycaps[action].text = _key_name.call(action)

func play_shortcut(code: int, bindings: Dictionary) -> bool:
	if not is_visible_in_tree():
		return false
	for action in _buttons:
		if bindings[action] == code:
			var button: Button = _buttons[action]
			if not button.disabled:
				button.pressed.emit()
			return true
	return false

func _center_label(caption: String, font_size: int) -> Label:
	var label := _palette.label(_card, caption, font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label

func _controls() -> HBoxContainer:
	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 8)
	_card.add_child(controls)
	return controls

func _add_button(parent: Control, caption: String, action: String, primary: bool = false) -> Button:
	var button := Button.new()
	parent.add_child(button)
	button.accessibility_name = caption
	button.custom_minimum_size.y = 42
	_palette.style_button(button, false, primary)
	_keycaps[action] = _palette.button_copy(button, caption, _key_name.call(action))
	_buttons[action] = button
	button.pressed.connect(decision.emit.bind(action))
	return button
