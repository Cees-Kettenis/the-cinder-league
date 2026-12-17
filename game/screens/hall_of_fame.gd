extends MarginContainer
## Presents the saved career rankings with space to feature the leading champions.

signal podium_requested(parent: Control, record: Dictionary, rank: int)
signal inspect_requested(parent: Control, record: Dictionary)

const Campaign = preload("res://game/campaign/campaign.gd")
const ShopView = preload("res://game/screens/shops/shop_view.gd")
const Symbol = preload("res://game/screens/ui_symbol.gd")
const ARENA_ART = preload("res://content/arenas/suncrest-bastion/backdrop-compact.webp")
const TROPHIES = preload("res://game/screens/title/trophies.webp")
const METALS := [Color("#f4c464"), Color("#c5d5e4"), Color("#dc9461")]
const GOLD := Color("#eac281")
const TEXT := Color("#f4e8d4")
const MUTED := Color("#bfb29f")
const LINE := Color("#584534")
const UNKNOWN_TIME := "--:--:---"
const STATUS_COLORS := {
	"Champion": GOLD, "Active": Color("#9bd4b2"),
	"Retired": MUTED, "Fallen": Color("#e7a095"),
}

var _rankings: VBoxContainer
var _board: ScrollContainer
var _sheet: VBoxContainer
var _inspect_button: Button
var _personal_bests: Array = []
var _serif: Font
var _palette := ShopView.new("suncrest-bastion")

func build(records: Array, serif: Font) -> HBoxContainer:
	_serif = serif
	size_flags_vertical = SIZE_EXPAND_FILL
	_rankings = VBoxContainer.new()
	_rankings.add_theme_constant_override("separation", 14)
	add_child(_rankings)
	var navigation := _masthead(_rankings)
	var careers := _button(navigation, "Careers")
	var fastest := _button(navigation, "Fastest times")
	var finishers := Campaign.fastest_times(records)
	if not finishers.is_empty():
		_personal_bests = finishers.filter(func(record): return record.elapsed_ms == finishers[0].elapsed_ms)
	var help := _button(navigation, "?")
	help.custom_minimum_size.x = 42
	help.accessibility_name = "How rankings work"
	help.tooltip_text = help.accessibility_name
	var rules := _panel(_rankings, Color("#281f19"), LINE, 12)
	var explanation := _label(rules, "", 16, TEXT)
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules.hide()
	help.toggle_mode = true
	help.toggled.connect(func(open: bool) -> void:
		rules.visible = open
		_palette.style_button(help, open))
	var group := ButtonGroup.new()
	for tab in [careers, fastest]:
		tab.toggle_mode = true
		tab.button_group = group
		tab.toggled.connect(func(selected: bool) -> void: _palette.style_button(tab, selected))
	careers.toggled.connect(func(selected: bool) -> void:
		if selected:
			explanation.text = "More tournament wins rank higher. If both gladiators have the same number of wins above zero, Hardcore comes first. Higher level, fewer revivals and faster champion times break further ties."
		else:
			explanation.text = "Standard and Hardcore champions share one board. The fastest finish wins. The timer can stay hidden. Pauses count toward your time."
		_show_board(records if selected else finishers, selected))
	careers.button_pressed = true
	return navigation

func _show_board(records: Array, careers_selected: bool) -> void:
	if _board != null:
		_rankings.remove_child(_board)
		_board.queue_free()
	_board = ScrollContainer.new()
	_board.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_board.size_flags_vertical = SIZE_EXPAND_FILL
	_rankings.add_child(_board)
	var ledger := VBoxContainer.new()
	ledger.add_theme_constant_override("separation", 16)
	ledger.size_flags_horizontal = SIZE_EXPAND_FILL
	_board.add_child(ledger)
	if records.is_empty():
		var empty := _panel(ledger, Color("#221b19"), LINE, 22)
		_label(empty, "No gladiators yet" if careers_selected else "Finish a full career to set the first time.", 24, MUTED, true)
		return

	_podium(ledger, records)
	if records.size() > 3:
		var careers := VBoxContainer.new()
		careers.add_theme_constant_override("separation", 7)
		ledger.add_child(careers)
		_label(careers, "Career records" if careers_selected else "More finishers", 25, TEXT, true)
		var rows := VBoxContainer.new()
		rows.add_theme_constant_override("separation", 3)
		careers.add_child(rows)
		_row(rows)
		for index in range(3, records.size()):
			_row(rows, records[index], index + 1)

func _button(parent: Control, caption: String) -> Button:
	var button := Button.new()
	button.text = caption
	_palette.style_button(button)
	parent.add_child(button)
	return button

func _inspect_action(parent: Control, record: Dictionary, rank: int) -> void:
	var button := _button(parent, "Inspect")
	button.accessibility_name = "Inspect " + record.name
	button.custom_minimum_size.x = 88
	button.pressed.connect(_inspect.bind(record, rank, button))

func _inspect(record: Dictionary, rank: int, source: Button) -> void:
	_inspect_button = source
	_rankings.hide()
	_rankings.process_mode = PROCESS_MODE_DISABLED
	_sheet = VBoxContainer.new()
	_sheet.add_theme_constant_override("separation", 14)
	add_child(_sheet)
	var border: Color = METALS[rank - 1].darkened(.42) if rank <= 3 else LINE
	var banner := _panel(_sheet, Color("#231b16"), border, 12)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 16)
	banner.add_child(heading)
	if rank <= 3:
		_trophy(heading, rank, 72)
	else:
		_cell(heading, "#%d" % rank, 72, 26, GOLD)
	var hero := VBoxContainer.new()
	hero.size_flags_horizontal = SIZE_EXPAND_FILL
	hero.size_flags_stretch_ratio = 2.3
	hero.size_flags_vertical = SIZE_SHRINK_CENTER
	hero.add_theme_constant_override("separation", 2)
	heading.add_child(hero)
	_gladiator_name(hero, record.name, false, 34, TEXT, true)
	var mode := HBoxContainer.new()
	mode.add_theme_constant_override("separation", 8)
	hero.add_child(mode)
	_label(mode, record.status, 16, STATUS_COLORS.get(record.status, TEXT))
	_label(mode, "·", 16, MUTED)
	if record.get("hardcore", false):
		mode.add_child(Symbol.make("skull", 19))
		_label(mode, "Hardcore", 16, Color("#f7a095"))
	else:
		_label(mode, "Standard", 16, MUTED)
	_summary_stat(heading, "Level", str(record.level))
	_summary_stat(heading, "Tournaments won", str(record.crowns))
	_summary_stat(heading, "Revivals", str(record.revivals))
	var caption := "Finish time" if record.status == "Champion" else "Time played"
	if record in _personal_bests:
		caption = "Personal best"
	var time := _time(record)
	_summary_stat(heading, caption, time, MUTED if time == UNKNOWN_TIME else GOLD, 1.6)
	var back := _button(heading, "Back to rankings")
	back.size_flags_vertical = SIZE_SHRINK_CENTER
	back.pressed.connect(close_inspection)
	inspect_requested.emit(_sheet, record)
	back.grab_focus()

func _summary_stat(parent: Control, caption: String, value: String, color: Color = TEXT, weight := 1.0) -> void:
	var line := ColorRect.new()
	line.color = LINE
	line.custom_minimum_size = Vector2(1, 48)
	line.size_flags_vertical = SIZE_SHRINK_CENTER
	parent.add_child(line)
	var pair := VBoxContainer.new()
	pair.size_flags_horizontal = SIZE_EXPAND_FILL
	pair.size_flags_stretch_ratio = weight
	pair.size_flags_vertical = SIZE_SHRINK_CENTER
	pair.add_theme_constant_override("separation", 2)
	parent.add_child(pair)
	_label(pair, caption, 15, MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(pair, value, 24, color).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _trophy(parent: Control, rank: int, pixels: int) -> void:
	var sprite := AtlasTexture.new()
	sprite.atlas = TROPHIES
	var side := TROPHIES.get_height()
	sprite.region = Rect2((rank - 1) * side, 0, side, side)
	sprite.filter_clip = true
	var cup := _palette.icon(parent, sprite, pixels)
	cup.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cup.accessibility_name = "Rank %d" % rank

func close_inspection() -> bool:
	if _sheet == null:
		return false
	remove_child(_sheet)
	_sheet.queue_free()
	_sheet = null
	_rankings.show()
	_rankings.process_mode = PROCESS_MODE_INHERIT
	_inspect_button.grab_focus()
	return true

func _time(record: Dictionary) -> String:
	return Campaign.format_time(record.elapsed_ms) if record.get("elapsed_ms", -1) >= 0 else UNKNOWN_TIME

func _masthead(parent: Control) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	parent.add_child(line)
	_trophy(line, 1, 56)
	var heading := _label(line, "Hall of Fame", 40, TEXT, true)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	var navigation := HBoxContainer.new()
	navigation.add_theme_constant_override("separation", 8)
	navigation.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(navigation)
	return navigation

func _podium(parent: Control, records: Array) -> void:
	var podium := _panel(parent, Color("#201714"), LINE, 1)
	podium.name = "Podium"
	var art := TextureRect.new()
	art.texture = ARENA_ART
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.modulate = Color("#5d5350")
	art.mouse_filter = MOUSE_FILTER_IGNORE
	podium.add_child(art)
	var steps := HBoxContainer.new()
	steps.add_theme_constant_override("separation", 2)
	podium.add_child(steps)
	for rank in [3, 1, 2]:
		if rank <= records.size():
			_podium_step(steps, records[rank - 1], rank)

func _podium_step(parent: Control, record: Dictionary, rank: int) -> void:
	var metal: Color = METALS[rank - 1]
	var column := VBoxContainer.new()
	column.name = "Place%d" % rank
	column.add_theme_constant_override("separation", 0)
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(column)
	var figure := Control.new()
	figure.custom_minimum_size.y = 158 + (rank - 1) * 32
	column.add_child(figure)
	podium_requested.emit(figure, record, rank)
	var face := _panel(column, Color("#211b18").lerp(metal, .08), metal.darkened(.15), 14)
	face.size_flags_vertical = SIZE_EXPAND_FILL
	var edge := face.get_theme_stylebox("panel") as StyleBoxFlat
	edge.set_corner_radius_all(2)
	edge.border_width_top = 5
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 9)
	face.add_child(details)
	var line := HBoxContainer.new()
	line.size_flags_vertical = SIZE_EXPAND_FILL
	line.add_theme_constant_override("separation", 12)
	details.add_child(line)
	var identity := VBoxContainer.new()
	identity.size_flags_horizontal = SIZE_EXPAND_FILL
	identity.size_flags_vertical = SIZE_SHRINK_CENTER
	identity.add_theme_constant_override("separation", 1)
	line.add_child(identity)
	_label(identity, record.status, 14, metal)
	_gladiator_name(identity, record.name, record.get("hardcore", false), 29 if rank == 1 else 27, TEXT, true)
	var finish := _time(record)
	_label(identity, finish, 20, MUTED if finish == UNKNOWN_TIME else metal)
	_trophy(line, rank, [118, 98, 84][rank - 1])
	var rule := ColorRect.new()
	rule.color = Color(metal, .3)
	rule.custom_minimum_size.y = 1
	details.add_child(rule)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 14)
	details.add_child(stats)
	var values := [record.level, record.crowns, record.revivals]
	for index in values.size():
		var stat := VBoxContainer.new()
		stat.add_theme_constant_override("separation", 0)
		stat.size_flags_horizontal = SIZE_EXPAND_FILL
		stats.add_child(stat)
		_label(stat, ["Level", "Tournaments won", "Revivals"][index], 14, MUTED)
		_label(stat, str(values[index]), 20, GOLD if index == 2 and record.revivals == 0 else TEXT)
	_inspect_action(details, record, rank)

func _row(parent: Control, record: Dictionary = {}, rank: int = 0) -> void:
	var heading := record.is_empty()
	var panel := _panel(parent, Color("#2c231c") if heading else Color("#221c19"), Color.TRANSPARENT, 6)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	var color := MUTED if heading else TEXT
	var font_size := 15 if heading else 17
	_cell(row, "Rank" if heading else str(rank), 56, font_size, MUTED)
	_gladiator_name(row, record.get("name", "Gladiator"), record.get("hardcore", false), font_size, color)
	_cell(row, "Level" if heading else str(record.level), 56, font_size, color, .30)
	_cell(row, "Tournaments won" if heading else str(record.crowns), 136, font_size, color, .52)
	_cell(row, "Revivals" if heading else str(record.revivals), 77, font_size, color, .38)
	_cell(row, "Time" if heading else _time(record), 132, font_size, color, .52)
	var status: String = record.get("status", "Status")
	var status_color: Color = STATUS_COLORS.get(status, MUTED)
	var status_panel := _panel(row, Color(status_color, .10) if not heading else Color.TRANSPARENT, Color.TRANSPARENT, 4)
	status_panel.custom_minimum_size.x = 104
	var status_label := _label(status_panel, status, 15, status_color)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if heading:
		_cell(row, "", 88, font_size, color)
	else:
		_inspect_action(row, record, rank)

func _gladiator_name(parent: Control, gladiator: String, hardcore: bool, font_size: int, color: Color,
		serif: bool = false) -> void:
	var identity := HBoxContainer.new()
	identity.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(identity)
	if hardcore:
		var skull := Symbol.make("skull", 24 if serif else 19)
		skull.size_flags_vertical = SIZE_SHRINK_CENTER
		skull.accessibility_name = "Hardcore"
		identity.add_child(skull)
	var title := _label(identity, gladiator, font_size, color, serif)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.tooltip_text = "%s · Hardcore" % gladiator if hardcore else gladiator

func _panel(parent: Control, fill: Color, border: Color, padding: int) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := _palette.frame(fill, border, padding)
	style.set_corner_radius_all(7)
	if border == Color.TRANSPARENT:
		style.set_border_width_all(0)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	return panel

func _cell(parent: Control, caption: String, width: int, font_size: int, color: Color, weight: float = 0) -> Label:
	var label := _label(parent, caption, font_size, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size.x = width
	if weight > 0:
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.size_flags_stretch_ratio = weight
	return label

func _label(parent: Control, caption: String, font_size: int, color: Color, serif: bool = false) -> Label:
	var label := _palette.label(parent, caption, font_size, color)
	if serif:
		label.add_theme_font_override("font", _serif)
	return label
