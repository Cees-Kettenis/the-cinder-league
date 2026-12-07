extends MarginContainer
## Presents the saved career rankings with space to feature the leading champions.

const ShopView = preload("res://game/screens/shops/shop_view.gd")
const Symbol = preload("res://game/screens/ui_symbol.gd")
const ARENA_ART = preload("res://content/arenas/suncrest-bastion/backdrop-compact.webp")
const GOLD := Color("#eac281")
const TEXT := Color("#f4e8d4")
const MUTED := Color("#bfb29f")
const LINE := Color("#584534")
const STATUS_COLORS := {
	"Champion": GOLD, "Active": Color("#9bd4b2"),
	"Retired": MUTED, "Fallen": Color("#e7a095"),
}

var _serif: Font
var _palette := ShopView.new("suncrest-bastion")

func build(records: Array, serif: Font) -> HBoxContainer:
	_serif = serif
	size_flags_vertical = SIZE_EXPAND_FILL
	resized.connect(_fit_width)
	_fit_width()
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	add_child(layout)
	var navigation := _masthead(layout)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var ledger := VBoxContainer.new()
	ledger.add_theme_constant_override("separation", 16)
	ledger.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(ledger)
	if records.is_empty():
		var empty := _panel(ledger, Color("#221b19"), LINE, 22)
		_label(empty, "No gladiators yet", 24, MUTED, true)
		return navigation

	var champions := HFlowContainer.new()
	champions.add_theme_constant_override("h_separation", 12)
	champions.add_theme_constant_override("v_separation", 12)
	ledger.add_child(champions)
	var careers := VBoxContainer.new()
	careers.add_theme_constant_override("separation", 7)
	ledger.add_child(careers)
	var rows: VBoxContainer
	for index in records.size():
		var record: Dictionary = records[index]
		if record.status == "Champion" and champions.get_child_count() < 3:
			_champion(champions, record, index + 1)
			continue
		if rows == null:
			_label(careers, "Career records", 25, TEXT, true)
			rows = VBoxContainer.new()
			rows.add_theme_constant_override("separation", 3)
			careers.add_child(rows)
			_row(rows, "Rank", "Gladiator", "Level", "Tournaments won", "Revivals", "Status", true)
		_row(rows, str(index + 1), record.name, str(record.level), str(record.crowns), str(record.revivals),
			record.status, false, record.get("hardcore", false))
	champions.visible = champions.get_child_count() > 0
	careers.visible = rows != null
	return navigation

func _fit_width() -> void:
	var inset := maxi(0, roundi((size.x - 1120.0) * .5))
	add_theme_constant_override("margin_left", inset)
	add_theme_constant_override("margin_right", inset)

func _masthead(parent: Control) -> HBoxContainer:
	var banner := _panel(parent, Color("#241a13"), Color("#796041"), 0)
	var face := Control.new()
	face.custom_minimum_size.y = 126
	banner.add_child(face)
	var art := TextureRect.new()
	art.texture = ARENA_ART
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = MOUSE_FILTER_IGNORE
	face.add_child(art)
	art.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 1)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, .37, .70, 1.0])
	gradient.colors = PackedColorArray([
		Color("#1b1410"), Color("#1b1410ee"), Color("#26190c51"), Color("#1a1008b3"),
	])
	var shade := GradientTexture2D.new()
	shade.gradient = gradient
	shade.width = 256
	shade.height = 2
	var veil := TextureRect.new()
	veil.texture = shade
	veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	face.add_child(veil)
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 1)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	face.add_child(line)
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 18)
	var emblem := _panel(line, Color("#3e2f1f"), Color("#9a7646"), 11)
	emblem.size_flags_vertical = SIZE_SHRINK_CENTER
	emblem.add_child(Symbol.make("trophy", 34))
	var heading := _label(line, "Hall of Fame", 40, TEXT, true)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	var navigation := HBoxContainer.new()
	navigation.add_theme_constant_override("separation", 8)
	navigation.size_flags_vertical = SIZE_SHRINK_BEGIN
	line.add_child(navigation)
	return navigation

func _champion(parent: Control, record: Dictionary, rank: int) -> void:
	var card := _panel(parent, Color("#302419") if rank == 1 else Color("#261e19"),
		Color("#b38b54") if rank == 1 else LINE, 14)
	card.custom_minimum_size.x = 230
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 5)
	card.add_child(details)
	var line := HBoxContainer.new()
	details.add_child(line)
	var badge := _label(line, "#%d" % rank, 14, GOLD)
	badge.size_flags_horizontal = SIZE_EXPAND_FILL
	_label(line, "Champion", 14, GOLD)
	_gladiator_name(details, record.name, record.get("hardcore", false), 29, TEXT, true)
	var rule := ColorRect.new()
	rule.color = LINE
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

func _row(parent: Control, rank: String, gladiator: String, level: String, wins: String,
		revivals: String, status: String, heading: bool = false, hardcore: bool = false) -> void:
	var panel := _panel(parent, Color("#2c231c") if heading else Color("#221c19"), Color.TRANSPARENT, 6)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	var color := MUTED if heading else TEXT
	var font_size := 15 if heading else 17
	_cell(row, rank, 56, font_size, MUTED)
	_gladiator_name(row, gladiator, hardcore, font_size, color)
	_cell(row, level, 56, font_size, color)
	_cell(row, wins, 122, font_size, color)
	_cell(row, revivals, 77, font_size, color)
	var status_color: Color = STATUS_COLORS.get(status, MUTED)
	var status_panel := _panel(row, Color(status_color, .10) if not heading else Color.TRANSPARENT, Color.TRANSPARENT, 4)
	status_panel.custom_minimum_size.x = 104
	var status_label := _label(status_panel, status, 15, status_color)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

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

func _cell(parent: Control, caption: String, width: int, font_size: int, color: Color) -> Label:
	var label := _label(parent, caption, font_size, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size.x = width
	return label

func _label(parent: Control, caption: String, font_size: int, color: Color, serif: bool = false) -> Label:
	var label := _palette.label(parent, caption, font_size, color)
	if serif:
		label.add_theme_font_override("font", _serif)
	return label
