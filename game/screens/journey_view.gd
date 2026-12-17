extends Control
## Three readable passages, each with its own score and a saved advance boundary.

signal advance_requested(skip: bool)
signal music_changed

const ShopView = preload("res://game/screens/shops/shop_view.gd")
const Story = preload("res://game/campaign/story.gd")
const Backdrops = preload("res://game/screens/backdrop_art.gd")
const Traveller = preload("res://game/screens/journey_traveller.gd")
const ArenaAmbience = preload("res://game/screens/arena/arena_ambience.gd")
const TownAmbience = preload("res://game/screens/town/town_ambience.gd")
const VenueTownAmbience = preload("res://game/screens/town/venue_town_ambience.gd")
const Effects = preload("res://game/screens/backdrop_effects.gd")

var chapter: Dictionary
var section := 0
var player: Dictionary
var data: RefCounted
var heading_font: Font
var motion := true
var elapsed := 0.0
var reading_paused := false
var _waiting := false
var _painting: Texture2D
var _arena: ArenaAmbience
var _town: TownAmbience
var _traveller: Traveller
var _heading: Label
var _text: Label
var _counter: Label
var _palette: ShopView
var _pause: Button
var _next_key := "N"
var _pause_key := "Space"
var _next: Button
var _error: Label
var _progress: ProgressBar
var _effects := Effects.new()
var _footer: MarginContainer

func _ready() -> void:
	clip_contents = true
	_traveller = Traveller.new()
	_traveller.data = data
	_traveller.left_loadout = player.loadout.duplicate(true)
	_traveller.skin = int(player.skin)
	_traveller.hair = int(player.hair)
	add_child(_traveller)
	var top := MarginContainer.new()
	add_child(top)
	top.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	_insets(top, 30, 22)
	var titles := VBoxContainer.new()
	top.add_child(titles)
	var route := Label.new()
	route.text = chapter.route.to_upper()
	route.add_theme_font_size_override("font_size", 15)
	route.add_theme_color_override("font_color", Color("#d8b779"))
	titles.add_child(route)
	_counter = Label.new()
	_counter.add_theme_font_size_override("font_size", 13)
	titles.add_child(_counter)
	_footer = MarginContainer.new()
	add_child(_footer)
	_footer.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_footer.grow_vertical = GROW_DIRECTION_BEGIN
	_footer.resized.connect(queue_redraw)
	_insets(_footer, 30, 20)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_footer.add_child(column)
	_heading = Label.new()
	_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_heading.add_theme_font_size_override("font_size", 28)
	if heading_font != null:
		_heading.add_theme_font_override("font", heading_font)
	_heading.add_theme_color_override("font_color", Color("#ecd5aa"))
	column.add_child(_heading)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 22)
	_text.add_theme_constant_override("line_spacing", 5)
	_text.add_theme_color_override("font_color", Color("#f4eee0"))
	column.add_child(_text)
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	for role in ["background", "fill"]:
		var bar := StyleBoxFlat.new()
		bar.bg_color = Color("#d8b779") if role == "fill" else Color("#594c39")
		_progress.add_theme_stylebox_override(role, bar)
	_progress.custom_minimum_size.y = 3
	_progress.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(_progress)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 12)
	column.add_child(controls)
	for label in [route, _counter, _heading, _text]:
		label.add_theme_constant_override("outline_size", 4)
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, .68))
	_palette = ShopView.new(Story.arena_id(player.arena))
	_pause = _button(controls, "Pause reading", toggle_pause)
	_next = _button(controls, "Continue", request_advance.bind(false), true)
	var space := Control.new()
	space.size_flags_horizontal = SIZE_EXPAND_FILL
	controls.add_child(space)
	_button(controls, "Skip story", request_advance.bind(true))
	_error = Label.new()
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error.add_theme_color_override("font_color", Color("#ffb19d"))
	_error.hide()
	column.add_child(_error)
	resized.connect(_layout)
	get_window().size_changed.connect(_load_painting)
	show_section(section)
	_layout()

func _insets(node: MarginContainer, horizontal: int, vertical: int) -> void:
	for edge in ["left", "right"]:
		node.add_theme_constant_override("margin_" + edge, horizontal)
	for edge in ["top", "bottom"]:
		node.add_theme_constant_override("margin_" + edge, vertical)

func _button(parent: Node, caption: String, action: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 40
	button.pressed.connect(action)
	parent.add_child(button)
	_palette.style_button(button, false, primary)
	return button

func set_shortcuts(next_key: String, pause_key: String) -> void:
	_next_key = next_key
	_pause_key = pause_key
	if is_node_ready():
		_update_buttons()

func _update_buttons() -> void:
	var advance := "Continue"
	if section == chapter.sections.size() - 1:
		advance = "Finish" if chapter.id == "ending" else "Arrive"
	_caption(_next, advance, _next_key)
	_caption(_pause, "Resume reading" if reading_paused else "Pause reading", _pause_key)

func _caption(button: Button, caption: String, key: String) -> void:
	for child in button.get_children():
		button.remove_child(child)
		child.queue_free()
	button.accessibility_name = caption
	_palette.button_copy(button, caption, key)

func show_section(index: int) -> void:
	section = clampi(index, 0, chapter.sections.size() - 1)
	elapsed = 0
	_waiting = false
	reading_paused = false
	_error.hide()
	var passage: Dictionary = chapter.sections[section]
	_heading.text = passage.title
	_text.text = str(passage.text).replace("{name}", str(player.name))
	_counter.text = "%s  /  %d of %d" % [chapter.title, section + 1, chapter.sections.size()]
	_update_buttons()
	_progress.max_value = float(passage.duration)
	_progress.value = 0
	_traveller.cast_section(passage, player.arena)
	_town = null
	_arena = null
	if passage.backdrop == Backdrops.TOWN:
		_town = TownAmbience.new(data)
	elif passage.backdrop.ends_with("/town/backdrop"):
		for venue in data.arenas.size():
			if Story.town_backdrop(venue) == passage.backdrop:
				_town = VenueTownAmbience.new(data, venue)
				break
	elif passage.backdrop.begins_with("res://content/arenas/"):
		_arena = ArenaAmbience.new(passage.backdrop)
	_load_painting()
	music_changed.emit()
	queue_redraw()

func _load_painting() -> void:
	# The window can resize after a page is removed but before it is freed.
	if not is_inside_tree():
		return
	_painting = load(Backdrops.texture_path(chapter.sections[section].backdrop, get_window().size))

func _layout() -> void:
	var inset := maxi(22, int((size.x - 1040) * .5))
	_insets(_footer, inset, 20)
	_text.add_theme_font_size_override("font_size", 19 if size.y < 650 else 22)
	_heading.add_theme_font_size_override("font_size", 24 if size.y < 650 else 28)
	queue_redraw()

func toggle_pause() -> void:
	reading_paused = not reading_paused
	_update_buttons()
	queue_redraw()
	music_changed.emit()

func request_advance(skip: bool) -> void:
	if _waiting:
		return
	_waiting = true
	advance_requested.emit(skip)

func save_failed(message: String) -> void:
	_waiting = false
	reading_paused = true
	_update_buttons()
	_error.text = message + " Retry with Continue."
	_error.show()
	music_changed.emit()

func music() -> AudioStream:
	return load(chapter.sections[section].music)

func _process(delta: float) -> void:
	if reading_paused or _waiting:
		return
	elapsed = minf(elapsed + delta, _progress.max_value)
	_progress.value = elapsed
	queue_redraw()
	if elapsed >= _progress.max_value:
		request_advance(false)

func _draw() -> void:
	if _painting == null or size.x <= 0:
		return
	var progress := elapsed / float(chapter.sections[section].duration) if motion else .4
	var zoom := 1.04 + .055 * progress if motion else 1.04
	var extent := _painting.get_size() * maxf(size.x / _painting.get_width(), size.y / _painting.get_height()) * zoom
	var origin := (size - extent) * .5 + Vector2((progress - .5) * size.x * .025 if motion else 0.0, 0)
	var passage: Dictionary = chapter.sections[section]
	var stage_height := size.y - _footer.size.y
	if passage.get("travel", false):
		origin.y -= size.y * .12
	elif _traveller.show_rival or _traveller.victory:
		# Keep the arena floor or the front of the square beneath their feet.
		var ground := .62 if _arena != null else .79
		origin.y = minf(origin.y, stage_height - 14 - extent.y * ground)
	draw_rect(Rect2(Vector2.ZERO, size), Color("#080b10"))
	draw_texture_rect(_painting, Rect2(origin, extent), false)
	if _town != null:
		_town.draw_details(self, _painting, Rect2(origin, extent), Rect2(Vector2.ZERO, size), elapsed, 2 if motion else 0)
	elif motion:
		var view := Rect2(Vector2.ZERO, size)
		if _arena != null:
			var crop := Rect2(-origin / extent * _painting.get_size(), size / extent * _painting.get_size())
			_arena.draw(self, _painting, crop, size, elapsed, 2)
		else:
			_effects.motes(self, view, elapsed, Color(1, .84, .57, .27), 28, Vector2(.5, -.3), 1.3)
	_traveller.travel_clock = elapsed if motion else 2.0
	if _traveller.show_rival or _traveller.victory:
		_traveller.size = Vector2(size.x, stage_height)
		_traveller.position = Vector2.ZERO
	elif _traveller.visible:
		var path: Array = passage.path
		var start := Vector2(path[0][0], path[0][1])
		var end := Vector2(path[1][0], path[1][1])
		var feet := origin + start.lerp(end, progress) * extent
		var height: float = extent.y * lerpf(.15, .10, progress)
		_traveller.size = Vector2(height * .9, height)
		_traveller.position = feet - _traveller.size * Vector2(.5, .96)
		_traveller.velocity_x = (end.x - start.x) * extent.x / float(passage.duration)
	_traveller.queue_redraw()
	_traveller.modulate.a = smoothstep(0, 1.1, elapsed) if motion else 1.0
	# Continuous gradients protect the text without putting it in a floating card.
	var footer_height := maxf(_footer.size.y + 90, size.y * .40)
	var start_y := size.y - footer_height
	draw_polygon(PackedVector2Array([Vector2(0, start_y), Vector2(size.x, start_y), size, Vector2(0, size.y)]),
		PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(.015, .021, .028, .98), Color(.015, .021, .028, .98)]))
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, 128), Vector2(0, 128)]),
		PackedColorArray([Color(0, 0, 0, .72), Color(0, 0, 0, .72), Color(0, 0, 0, 0), Color(0, 0, 0, 0)]))
	var fade := 1.0 - smoothstep(0, 1.1, elapsed) if motion and not reading_paused else 0.0
	if fade > 0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, fade))
