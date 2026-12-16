extends VBoxContainer
## Shared lobby and build controls. The session validates and commits their requests.

signal back

const Session = preload("res://game/multiplayer/lan_session.gd")
const Match = preload("res://game/multiplayer/versus_match.gd")
const ShopView = preload("res://game/screens/shops/shop_view.gd")
const CharacterView = preload("res://game/screens/character/character_view.gd")
const Content = preload("res://game/catalog/content_catalog.gd")
const Stage = preload("res://game/combat/stage.gd")
const Symbol = preload("res://game/screens/ui_symbol.gd")
const SLOT_NAMES := {"helmet": "Helmet", "chest": "Chest", "pants": "Legs", "shoes": "Boots", "shield": "Shield"}
const STAT_ICONS := {"Attack": "attack", "Strength": "power", "Defence": "armor", "Magic": "cast",
	"Vitality": "health", "Stamina": "stamina", "Charisma": "taunt"}
const TOAST_DURATION := 3.5
const TOAST_BG := Color("#15110e")
const TOAST_TEXT := Color("#fff6e8")

var ambient_level := Stage.Ambience.FULL
var session: Session
var player_name := ""
var serif: Font
var item_icon: Callable
var _palette := ShopView.new("amber-ring")
var _view := -2
var _draft := {}
var _listed_lobbies := {}
var _password_address := ""
var _setup_match := ""
var _waited_for_guest := false
var _opponent_ready := false
var _name: LineEdit
var _title_field: LineEdit
var _league_field: OptionButton
var _arena_field: OptionButton
var _host_password: LineEdit
var _join_password: LineEdit
var _password_row: HBoxContainer
var _lobby_list: VBoxContainer
var _lobby_status: Label
var _refresh_button: Button
var _ready_button: Button
var _toast_layer: CanvasLayer
var _toasts: VBoxContainer
var _clock: Label
var _players: Label
var _host_ip: Label
var _points: Label
var _preset: OptionButton
var _preset_builds: Array[Dictionary] = []
var _preset_pending := false
var _gear_panel: VBoxContainer
var _spell_panel: VBoxContainer
var _portrait: Stage
var _metrics: Dictionary
var _spin := {}
var _save_timer: Timer

func _ready() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	session.lobbies_changed.connect(_refresh_browser)
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = .18
	add_child(_save_timer)
	_save_timer.timeout.connect(_submit_draft)
	_build_toast_layer()
	show_state(session.state)

func show_state(state: Dictionary) -> void:
	var phase := int(state.get("phase", -1))
	if phase in [Match.Phase.TOSS, Match.Phase.FIGHT, Match.Phase.RESULT]:
		return
	# The host sees the same setup form while waiting and during the countdown.
	var next_view := Match.Phase.SETUP if phase == Match.Phase.LOBBY else phase
	if next_view != _view:
		_view = next_view
		_setup_match = ""
		_waited_for_guest = phase == Match.Phase.LOBBY
		_save_timer.stop()
		for child in get_children():
			if child != _save_timer and child != _toast_layer:
				remove_child(child)
				child.queue_free()
		match _view:
			Match.Phase.SETUP: _setup(state)
			_:
				_palette = ShopView.new("amber-ring")
				theme = null
				_browser()
	if state.is_empty():
		return
	if phase in [Match.Phase.LOBBY, Match.Phase.SETUP]:
		_refresh_match(state)
	if phase == Match.Phase.SETUP:
		_notify_setup(state)

func show_error(message: String) -> void:
	_toast(message, Color("#ffad98"))

func _build_toast_layer() -> void:
	_toast_layer = CanvasLayer.new()
	add_child(_toast_layer)
	_toasts = VBoxContainer.new()
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.add_theme_constant_override("separation", 6)
	_toast_layer.add_child(_toasts)
	# Keep the clock and setup controls visible behind the notification.
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_toasts.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toasts.offset_left = -180
	_toasts.offset_right = 180
	_toasts.offset_top = -145
	_toasts.offset_bottom = -145

func _toast(message: String, accent: Color = ShopView.GOLD) -> void:
	if message.is_empty():
		return
	if _toasts.get_child_count() >= 3:
		var oldest := _toasts.get_child(0)
		_toasts.remove_child(oldest)
		oldest.queue_free()
	var card := _palette.card(_toasts, 0)
	var text := _palette.label(card, message, 18, TOAST_TEXT)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var panel: PanelContainer = card.get_parent()
	var style := _palette.frame(TOAST_BG, accent, 12)
	style.border_width_left = 5
	style.shadow_color = Color(0, 0, 0, .7)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 3)
	panel.add_theme_stylebox_override("panel", style)
	_palette.ignore_mouse(panel)
	panel.modulate.a = 0.0
	var fade := panel.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_property(panel, "modulate:a", 1.0, .15)
	fade.tween_interval(TOAST_DURATION)
	fade.tween_property(panel, "modulate:a", 0.0, .2)
	fade.tween_callback(panel.queue_free)

func _notify_setup(state: Dictionary) -> void:
	var opponent := 1 - int(state.seat)
	if state.match != _setup_match:
		if _waited_for_guest:
			_toast("%s joined the lobby." % state.names[opponent])
			_waited_for_guest = false
		_setup_match = state.match
		_opponent_ready = false
		_acknowledge_setup.call_deferred(_setup_match)
	notify_opponent_ready(state)

func notify_opponent_ready(state: Dictionary) -> void:
	var opponent := 1 - int(state.seat)
	if state.ready[opponent] and not _opponent_ready:
		_toast("%s is ready." % state.names[opponent])
	_opponent_ready = state.ready[opponent]

func _browser() -> void:
	var name_row := HBoxContainer.new()
	add_child(name_row)
	_label(name_row, "Gladiator name", 17)
	_name = _field(name_row, "Your name", 24)
	_name.text = player_name
	_name.text_changed.connect(func(value: String) -> void: player_name = value)
	var grid := HBoxContainer.new()
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("separation", 14)
	add_child(grid)
	var listing := _pane(grid)
	listing.get_parent().size_flags_stretch_ratio = .60
	var list_header := HBoxContainer.new()
	listing.add_child(list_header)
	_heading(list_header, "Network lobbies", 25).size_flags_horizontal = SIZE_EXPAND_FILL
	_refresh_button = _button(list_header, "Refresh", session.refresh_lobbies)
	_refresh_button.name = "RefreshLobbies"
	_refresh_button.size_flags_horizontal = SIZE_SHRINK_END
	var lobby_scroll := ScrollContainer.new()
	lobby_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	lobby_scroll.custom_minimum_size = Vector2(290, 190)
	lobby_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lobby_scroll.follow_focus = true
	listing.add_child(lobby_scroll)
	_lobby_list = VBoxContainer.new()
	_lobby_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_lobby_list.add_theme_constant_override("separation", 6)
	lobby_scroll.add_child(_lobby_list)
	_lobby_status = _palette.label(_lobby_list, "", 16, ShopView.MUTED)
	_listed_lobbies.clear()
	_password_address = ""
	_password_row = HBoxContainer.new()
	listing.add_child(_password_row)
	_join_password = _field(_password_row, "Lobby password", 64, true)
	_join_password.text_submitted.connect(func(_text: String) -> void: _join(_password_address))
	_button(_password_row, "Join", func() -> void: _join(_password_address), true)
	_password_row.hide()
	var direct := HBoxContainer.new()
	listing.add_child(direct)
	var address := _field(direct, "Host’s network IP", 15)
	_button(direct, "Find by IP", func() -> void: session.find_lobby(address.text.strip_edges()))
	address.text_submitted.connect(func(value: String) -> void: session.find_lobby(value.strip_edges()))
	var hosting := _pane(grid)
	hosting.get_parent().size_flags_stretch_ratio = .40
	_heading(hosting, "Host a lobby", 25)
	_title_field = _field(hosting, "Lobby name", 36)
	_label(hosting, "Build cap", 17)
	_league_field = OptionButton.new()
	_league_field.accessibility_name = "Build cap"
	_league_field.custom_minimum_size.y = 40
	_league_field.fit_to_longest_item = false
	hosting.add_child(_league_field)
	_palette.style_button(_league_field)
	for index in session.rules.data.arenas.size():
		_league_field.add_item(_league_caption(index))
	_league_field.select(_league_field.item_count - 1)
	_label(hosting, "Fight arena", 17)
	_arena_field = OptionButton.new()
	_arena_field.accessibility_name = "Fight arena"
	_arena_field.custom_minimum_size.y = 40
	_arena_field.fit_to_longest_item = false
	hosting.add_child(_arena_field)
	_palette.style_button(_arena_field)
	_arena_field.add_item("Random arena")
	for arena in session.rules.data.arenas:
		_arena_field.add_item(arena.name)
	_arena_field.select(0)
	var venue := _arena_art(0)
	venue.custom_minimum_size.y = 110
	hosting.add_child(venue)
	venue.hide()
	_arena_field.item_selected.connect(func(index: int) -> void:
		venue.visible = index > 0
		if index > 0:
			venue.texture = _arena_texture(index - 1))
	_host_password = _field(hosting, "Password for a locked lobby", 64, true)
	_button(hosting, "Host", _host, true)
	_button(self, "Back", back.emit)
	_refresh_browser()

func _refresh_browser() -> void:
	if _view != -1 or not is_instance_valid(_lobby_list):
		return
	_refresh_button.text = "Refreshing…" if session.searching else "Refresh"
	var listings := {}
	for address in session.lobby_addresses():
		var lobby: Dictionary = session.lobbies[address]
		listings[address] = [lobby.name, lobby.get("host"), lobby.get("league"), lobby.get("arena"),
			lobby.locked, lobby.get("changed", false)]
	_lobby_status.text = "Searching for lobbies…" if session.searching else "No lobbies found."
	_lobby_status.visible = listings.is_empty()
	if not listings.has(_password_address) or not session.lobbies[_password_address].locked:
		_password_address = ""
		_join_password.clear()
		_password_row.hide()
	if listings == _listed_lobbies:
		return
	_listed_lobbies = listings
	for child in _lobby_list.get_children():
		if child != _lobby_status:
			_lobby_list.remove_child(child)
			child.queue_free()
	for address in listings:
		_lobby_row(address, session.lobbies[address])

func _lobby_row(address: String, lobby: Dictionary) -> void:
	var changed: bool = lobby.get("changed", false)
	var palette := _palette if changed else _arena_palette(int(lobby.arena))
	var card := palette.card(_lobby_list, 0)
	var header := _row(card, 12)
	if not changed:
		var thumbnail := _arena_art(int(lobby.arena))
		thumbnail.custom_minimum_size = Vector2(110, 74)
		header.add_child(thumbnail)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = SIZE_EXPAND_FILL
	details.size_flags_vertical = SIZE_SHRINK_CENTER
	details.add_theme_constant_override("separation", 2)
	header.add_child(details)
	var title := _heading(details, lobby.name, 23)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.tooltip_text = lobby.name
	if changed:
		_palette.label(details, "%s  ·  Certificate changed" % address, 14, ShopView.MUTED)
		_button(header, "Join", _join.bind(address)).disabled = true
		return
	var arena_name: String = session.rules.data.arenas[int(lobby.arena)].name
	var venue := _palette.label(details, arena_name, 16, ShopView.GOLD)
	venue.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	venue.tooltip_text = venue.text
	var cap := _palette.label(details, "Build cap  ·  " + _league_caption(int(lobby.league)), 14, ShopView.MUTED)
	cap.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cap.tooltip_text = cap.text
	var host_details := _palette.label(details, "Hosted by %s  ·  %s" % [lobby.host, address], 14, ShopView.MUTED)
	host_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var action := VBoxContainer.new()
	action.size_flags_vertical = SIZE_SHRINK_CENTER
	header.add_child(action)
	var join := _button(action, "Join", _join_lobby.bind(address), true)
	join.custom_minimum_size.x = 82
	palette.style_button(join, false, true)
	join.accessibility_name = "Join " + str(lobby.name)
	if lobby.locked:
		_palette.label(action, "Locked", 13, ShopView.MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _league_caption(index: int) -> String:
	return "%s  ·  Lv. %d" % [session.rules.data.arenas[index].name, int(session.rules.data.rules.arena_caps[index])]

func _join_lobby(address: String) -> void:
	if not Match.short_text(player_name.strip_edges(), 24):
		show_error("Enter your gladiator name before joining.")
		_name.grab_focus()
		return
	if session.lobbies[address].locked:
		_join_password.clear()
		_password_address = address
		_join_password.placeholder_text = "Password for " + session.lobbies[address].name
		_password_row.show()
		_join_password.grab_focus()
	else:
		_join(address)

func _host() -> void:
	var title := _title_field.text.strip_edges()
	var password := _host_password.text
	_host_password.clear()
	session.host(title, player_name.strip_edges(), password, "", _league_field.selected, _arena_field.selected - 1)

func _join(address: String) -> void:
	if not session.lobbies.has(address):
		return
	if not Match.short_text(player_name.strip_edges(), 24):
		show_error("Enter your gladiator name before joining.")
		_name.grab_focus()
		return
	var password := _join_password.text if address == _password_address else ""
	_join_password.clear()
	_password_address = ""
	_password_row.hide()
	session.join(address, player_name.strip_edges(), password)

func _refresh_match(state: Dictionary) -> void:
	var waiting: bool = state.phase == Match.Phase.LOBBY
	var seconds := int(state.seconds)
	var opponent := int(1 - state.seat)
	_host_ip.visible = waiting
	if waiting:
		_clock.text = "Starts on join"
		_players.text = "Waiting for an opponent"
	else:
		_clock.text = "%d:%02d" % [seconds / 60, seconds % 60] if seconds > 0 else "Loading setup…"
		_players.text = "%s  ·  %s" % [state.names[opponent], "Ready" if state.ready[opponent] else "Preparing"]
	_clock.add_theme_color_override("font_color", Color("#ffad98") if seconds > 0 and seconds <= 15 else ShopView.GOLD)
	_refresh_setup_controls()
	# A host can preview a preset in the lobby. Submit it only once both players have loaded.
	if _preset_pending and _can_edit():
		_preset_pending = false
		_save_timer.start()

func _setup(state: Dictionary) -> void:
	_draft = state.build.duplicate(true)
	# JSON delivers whole numbers as floats. Match the integer stats in local presets.
	for stat in Match.Data.STATS:
		_draft.stats[stat] = int(_draft.stats[stat])
	_preset_pending = false
	var arena := int(state.arena)
	_palette = _arena_palette(arena)
	theme = Theme.new()
	_palette.style_popups(theme)
	var heading := _row(_palette.card(self, 0), 12)
	var title := VBoxContainer.new()
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.add_theme_constant_override("separation", 1)
	heading.add_child(title)
	_heading(title, session.rules.data.arenas[arena].name, 27)
	_palette.label(title, "Build cap  ·  " + _league_caption(int(state.league)), 15, ShopView.GOLD)
	_players = _palette.label(title, "", 16, ShopView.MUTED)
	_players.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_clock = _heading(heading, "", 27)
	var grid := _row(self, 12)
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	_setup_attributes(grid)
	_setup_portrait(grid, str(state.names[int(state.seat)]), arena)
	_setup_loadout(grid)
	var footer := _row(self, 12)
	_button(footer, "Leave lobby", session.leave_lobby)
	_host_ip = _palette.label(footer, "Hosting on %s" % ", ".join(session.host_addresses), 14, ShopView.MUTED)
	_host_ip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_host_ip.size_flags_horizontal = SIZE_EXPAND_FILL
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	footer.add_child(spacer)
	_host_ip.visibility_changed.connect(func() -> void: spacer.visible = not _host_ip.visible)
	spacer.hide()
	_ready_button = _button(footer, "Ready", func() -> void: _send_build("ready"), true)
	_ready_button.custom_minimum_size.x = 152
	_refresh_draft()

func _setup_attributes(grid: Control) -> void:
	var attributes := _pane(grid)
	attributes.get_parent().custom_minimum_size.x = 248
	attributes.get_parent().size_flags_stretch_ratio = .27
	var header := _row(attributes, 8)
	_heading(header, "Attributes", 23).size_flags_horizontal = SIZE_EXPAND_FILL
	_points = _palette.label(header, "", 15, ShopView.GOLD)
	var selector := _row(attributes, 8)
	_label(selector, "Build preset", 16)
	_preset = OptionButton.new()
	_preset.name = "BuildPresets"
	_preset.accessibility_name = "Build preset"
	_preset.custom_minimum_size.y = 40
	_preset.size_flags_horizontal = SIZE_EXPAND_FILL
	selector.add_child(_preset)
	_palette.style_button(_preset)
	_preset_builds.clear()
	for style in Match.PRESETS:
		_preset.add_item(Match.PRESETS[style])
		_preset_builds.append(session.rules.preset(style))
	_preset.item_selected.connect(_apply_preset)
	var stats := VBoxContainer.new()
	stats.size_flags_vertical = SIZE_EXPAND_FILL
	stats.add_theme_constant_override("separation", 5)
	attributes.add_child(stats)
	_spin.clear()
	for stat in Match.Data.STATS:
		var plate := PanelContainer.new()
		plate.size_flags_vertical = SIZE_EXPAND_FILL
		plate.add_theme_stylebox_override("panel", _palette.frame(_palette.base.darkened(.14), _palette.edge.darkened(.32), 6))
		stats.add_child(plate)
		var row := _row(plate, 8)
		var icon := Symbol.make(STAT_ICONS[stat], 22)
		icon.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(icon)
		var name := _label(row, stat, 17)
		name.size_flags_horizontal = SIZE_EXPAND_FILL
		var input := SpinBox.new()
		input.accessibility_name = stat
		input.custom_minimum_size.x = 68
		input.size_flags_vertical = SIZE_SHRINK_CENTER
		var value := input.get_line_edit()
		value.alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.add_theme_color_override("font_color", ShopView.GOLD)
		value.add_theme_color_override("font_uneditable_color", ShopView.MUTED)
		input.max_value = session.rules.budget()
		input.value = _draft.stats[stat]
		row.add_child(input)
		_spin[stat] = input
		input.value_changed.connect(_set_stat.bind(stat))

func _setup_portrait(grid: Control, gladiator: String, arena: int) -> void:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 240
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = .39
	column.add_theme_constant_override("separation", 8)
	grid.add_child(column)
	var frame := _palette.card(column, 6)
	frame.get_parent().size_flags_vertical = SIZE_EXPAND_FILL
	var name := _heading(frame, gladiator, 28)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var view := CharacterView.new(_palette, serif)
	var figure := view.portrait_slot(frame)
	var artwork := _arena_art(arena)
	artwork.self_modulate = Color(.63, .58, .53)
	figure.get_parent().add_child(artwork)
	figure.get_parent().move_child(artwork, 0)
	artwork.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_portrait = Stage.new()
	_portrait.kind = "avatar"
	_portrait.ambience = ambient_level
	_portrait.open_preview = true
	_portrait.data = session.rules.data
	_portrait.size_flags_vertical = SIZE_EXPAND_FILL
	figure.add_child(_portrait)
	var metrics := _row(column, 6)
	_metrics = {
		"health": view.metric(metrics, "health", "Health"),
		"armor": view.metric(metrics, "armor", "Armor"),
		"stamina": view.metric(metrics, "stamina", "Stamina"),
	}

func _setup_loadout(grid: Control) -> void:
	var gear := _pane(grid)
	gear.get_parent().custom_minimum_size.x = 296
	gear.get_parent().size_flags_stretch_ratio = .34
	_heading(gear, "Loadout", 23)
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = SIZE_EXPAND_FILL
	tabs.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	tabs.add_theme_stylebox_override("tab_selected", _palette.frame(_palette.base.lightened(.1), ShopView.GOLD, 10))
	tabs.add_theme_stylebox_override("tab_unselected", _palette.frame(_palette.base.darkened(.1), _palette.edge, 10))
	gear.add_child(tabs)
	_gear_panel = _loadout_tab(tabs, "Equipment")
	_spell_panel = _loadout_tab(tabs, "Spells")

func _loadout_tab(tabs: TabContainer, caption: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = caption
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 7)
	scroll.add_child(rows)
	return rows

func _acknowledge_setup(match_id: String) -> void:
	if not session.state.is_empty() and session.state.match == match_id and session.state.phase == Match.Phase.SETUP:
		session.send({"type": "loaded", "match": match_id})

func _can_edit() -> bool:
	var state := session.state
	return state.get("phase") == Match.Phase.SETUP and state.seconds > 0 and not state.ready[int(state.seat)]

func _refresh_setup_controls() -> void:
	var locked := not _can_edit()
	_preset.disabled = locked and session.state.phase != Match.Phase.LOBBY
	var at_spell_capacity: bool = _draft.gear.spells.size() >= session.rules.data.spell_slots(int(_draft.stats.Magic))
	for input in _spin.values():
		input.editable = not locked
	for control in find_children("*", "BaseButton", true, false):
		if control.is_in_group("build_controls"):
			control.disabled = locked or (control is CheckButton and not control.button_pressed and at_spell_capacity)
	_ready_button.disabled = locked or not session.rules.build_error(_draft).is_empty()
	_ready_button.text = "Ready ✓" if session.state.ready[int(session.state.seat)] else "Ready"

func _set_stat(value: float, stat: String) -> void:
	_draft.stats[stat] = int(value)
	_refresh_draft()

func _apply_preset(index: int) -> void:
	if _preset.disabled:
		return
	_preset_pending = session.state.phase == Match.Phase.LOBBY
	_draft = _preset_builds[index].duplicate(true)
	for stat in _spin:
		# The old build's remaining budget can cap an increase before the other stats drop.
		_spin[stat].max_value = session.rules.budget()
		_spin[stat].set_value_no_signal(_draft.stats[stat])
	_refresh_draft()

func _refresh_draft() -> void:
	var points := session.rules.budget()
	for value in _draft.stats.values():
		points -= int(value)
	_points.text = "%d points left" % points
	for stat in _spin:
		var input: SpinBox = _spin[stat]
		input.max_value = int(_draft.stats[stat]) + points
	for panel in [_gear_panel, _spell_panel]:
		for child in panel.get_children():
			panel.remove_child(child)
			child.queue_free()
	_palette.label(_gear_panel, "Weapon and potion", 15, ShopView.GOLD)
	_inventory_row("Weapon", "weapon", "weapon", "attack")
	_inventory_row("Potion", "potion", "draught", "potion")
	_palette.label(_gear_panel, "Armor", 15, ShopView.GOLD)
	for slot in SLOT_NAMES:
		_inventory_row(SLOT_NAMES[slot], "armor", slot, "armor")
	var spells := _stock("spell")
	_draft.gear.spells = _draft.gear.spells.filter(func(id: String) -> bool:
		return spells.any(func(item: Dictionary) -> bool: return item.id == id))
	var capacity := session.rules.data.spell_slots(int(_draft.stats.Magic))
	_draft.gear.spells.resize(mini(capacity, _draft.gear.spells.size()))
	_heading(_spell_panel, "Prepared spells  ·  %d / %d" % [_draft.gear.spells.size(), capacity], 18)
	if spells.is_empty():
		var notice := _palette.label(_spell_panel, "Raise Magic to unlock spells for this build.", 15, ShopView.MUTED)
		notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for item in spells:
		var toggle := CheckButton.new()
		toggle.text = item.name
		toggle.button_pressed = item.id in _draft.gear.spells
		toggle.toggled.connect(_set_spell.bind(item.id))
		_spell_panel.add_child(toggle)
		_palette.style_button(toggle)
		toggle.add_to_group("build_controls")
	_refresh_portrait()
	_refresh_setup_controls()
	if _can_edit():
		_save_timer.start()

func _stock(kind: String, slot: String = "") -> Array[Dictionary]:
	var player := {"level": session.rules.level_cap, "stats": _draft.stats}
	var result: Array[Dictionary] = []
	for item: Dictionary in session.rules.data.items.values():
		var matches: bool = session.rules.data.is_prepared_spell(item) if kind == "spell" else item.kind == kind
		if (matches and (kind != "armor" or item.slot == slot) and not item.get("retired", false)
				and session.rules.data.lock_reason(player, item).is_empty()):
			result.append(item)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("order", 0)) < int(b.get("order", 0)))
	return result

func _inventory_row(caption: String, kind: String, field: String, fallback: String) -> void:
	var row := _row(_gear_panel, 8)
	var preview := Control.new()
	preview.custom_minimum_size = Vector2(27, 27)
	preview.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(preview)
	var heading := _label(row, caption, 16)
	heading.custom_minimum_size.x = 80
	var pick := OptionButton.new()
	pick.size_flags_horizontal = SIZE_EXPAND_FILL
	pick.fit_to_longest_item = false
	row.add_child(pick)
	_palette.style_button(pick)
	pick.add_to_group("build_controls")
	var equipped: String = _draft.gear.armor.get(field, "") if kind == "armor" else _draft.gear[field]
	var options := _stock(kind, field)
	if kind != "weapon":
		options.push_front({"id": "", "name": "None"})
	var selected := 0
	for index in options.size():
		pick.add_item(options[index].name)
		pick.set_item_metadata(index, options[index].id)
		if options[index].id == equipped:
			selected = index
	pick.select(selected)
	var selected_id: String = pick.get_item_metadata(selected)
	_set_gear(field, kind, selected_id)
	_equipment_icon(preview, selected_id, fallback)
	pick.item_selected.connect(func(index: int) -> void:
		var id: String = pick.get_item_metadata(index)
		_set_gear(field, kind, id)
		_equipment_icon(preview, id, fallback)
		_refresh_portrait()
		_save_timer.start())

func _equipment_icon(parent: Control, item_id: String, fallback: String) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
	var item: Dictionary = session.rules.data.items.get(item_id, {})
	var icon: Texture2D = item_icon.call(item) if not item.is_empty() and item_icon.is_valid() else null
	if icon != null:
		_palette.icon(parent, icon, 27)
	else:
		parent.add_child(Symbol.make(fallback, 27))

func _refresh_portrait() -> void:
	_preset.select(_preset_builds.find(_draft))
	if _preset.selected == -1:
		_preset.text = "Custom"
	_portrait.left_loadout = _draft.gear.duplicate(true)
	_portrait.queue_redraw()
	var fighter := session.rules.data.fighter("", _draft.stats, _draft.gear)
	_metrics.health.text = str(fighter.max_hp)
	_metrics.armor.text = str(fighter.max_armor)
	_metrics.stamina.text = str(fighter.max_energy)

func _set_gear(field: String, kind: String, id: String) -> void:
	if kind == "armor":
		if id.is_empty():
			_draft.gear.armor.erase(field)
		else:
			_draft.gear.armor[field] = id
	else:
		_draft.gear[field] = id

func _set_spell(enabled: bool, id: String) -> void:
	if enabled:
		_draft.gear.spells.append(id)
	else:
		_draft.gear.spells.erase(id)
	_refresh_draft()

func _submit_draft() -> void:
	if _can_edit() and session.rules.build_error(_draft).is_empty():
		_send_build("build")

func _send_build(type: String) -> void:
	_save_timer.stop()
	if _can_edit():
		session.send({"type": type, "match": session.state.match, "build": _draft.duplicate(true)})

func _pane(parent: Control) -> VBoxContainer:
	var pane := _palette.card(parent, 12)
	pane.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
	return pane

func _arena_texture(arena: int) -> Texture2D:
	# The preview stays compact even on a large display.
	return load(str(Content.arena(arena).backdrop) + "-compact.webp")

func _arena_art(arena: int) -> TextureRect:
	var art := TextureRect.new()
	art.texture = _arena_texture(arena)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = MOUSE_FILTER_IGNORE
	return art

func _arena_palette(arena: int) -> ShopView:
	return ShopView.new(str(Content.arena(arena).id))

func _row(parent: Control, spacing: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", spacing)
	parent.add_child(row)
	return row

func _heading(parent: Control, value: String, font_size: int) -> Label:
	var heading := _label(parent, value, font_size)
	if serif != null:
		heading.add_theme_font_override("font", serif)
	return heading

func _label(parent: Control, value: String, font_size: int) -> Label:
	return _palette.label(parent, value, font_size)

func _button(parent: Control, caption: String, action: Callable, accent: bool = false) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 40
	parent.add_child(button)
	button.pressed.connect(action)
	_palette.style_button(button, false, accent)
	return button

func _field(parent: Control, caption: String, limit: int, secret: bool = false) -> LineEdit:
	var input := LineEdit.new()
	input.placeholder_text = caption
	input.accessibility_name = caption
	input.max_length = limit
	input.secret = secret
	input.size_flags_horizontal = SIZE_EXPAND_FILL
	input.custom_minimum_size.y = 40
	parent.add_child(input)
	return input
