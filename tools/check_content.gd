extends SceneTree
## Checks the assembled balance and imported asset references before desktop export.

const Data = preload("res://game/catalog/data.gd")
const Content = preload("res://game/catalog/content_catalog.gd")
const Backdrops = preload("res://game/screens/backdrop_art.gd")
const Story = preload("res://game/campaign/story.gd")

var _errors: Array[String] = []

func _initialize() -> void:
	var data := Data.new()
	var problem := data.load_profile()
	if not problem.is_empty():
		printerr(problem)
		quit(1)
		return
	for index in data.arenas.size():
		var arena := Content.arena(index)
		_check_backdrops(arena.backdrop)
		_check_journey(arena.id)
		if index > 0:
			_check_backdrops("res://content/arenas/%s/town/backdrop" % arena.id)
			var folder := "res://content/arenas/%s/town/" % arena.id
			if _require_resource(folder + "ambience.gd", "Script"):
				var layout: Dictionary = load(folder + "ambience.gd").get_script_constant_map().get("LAYOUT", {})
				if layout.get("doors", []).size() != 4 or not layout.has_all(["kind", "job", "route"]):
					_errors.append("Missing storefronts or town activity for " + arena.id)
			if _require_resource(folder + "theme.ogg", "AudioStreamOggVorbis") and not load(folder + "theme.ogg").loop:
				_errors.append("Town theme must loop for " + arena.id)
		_require_resource(arena.music, "AudioStream")
		var champion: Dictionary = Content.champion(index, data.arenas[index].tournament.back().name)
		if not champion.is_empty():
			if not Content.armor_parts(champion.armor_family).has_all(data.SLOTS):
				_errors.append("Incomplete armor set for " + champion.name)
			_check_weapon_art(champion.weapon_art)
			if champion.has("announcement"):
				_require_resource(champion.announcement, "AudioStream")
			_require_resource(champion.music, "AudioStream")
	_check_backdrops(Backdrops.TOWN)
	_check_backdrops(Backdrops.TITLE)
	_check_journey("ending")
	for folder in DirAccess.get_directories_at(Content.ARMOR_DIR):
		_check_armor(folder)
	for item in data.items.values():
		if item.kind == "weapon":
			_check_weapon(item.id)
	for message in _errors:
		printerr(message)
	if _errors.is_empty():
		print("Content check passed for %d arenas and %d items." % [data.arenas.size(), data.items.size()])
	quit(0 if _errors.is_empty() else 1)

func _check_backdrops(stem: String) -> void:
	# Exercise both paths selected by the same backdrop helper the game uses.
	for size in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		_require_resource(Backdrops.texture_path(stem, size), "Texture2D")

func _check_journey(id: String) -> void:
	var story := Story.chapter(id)
	if story.get("id") != id or not story.has_all(["title", "route", "sections"]):
		_errors.append("Missing campaign story: " + id)
		return
	if story.sections.size() != 3:
		_errors.append("A campaign journey needs three passages: " + id)
	for section in story.sections:
		if not section is Dictionary or not section.has_all(["title", "text", "duration", "backdrop", "music"]):
			_errors.append("Incomplete journey passage: " + id)
			continue
		if float(section.duration) < 20 or str(section.text).is_empty():
			_errors.append("Journey passages need text and at least twenty seconds: " + id)
		_check_backdrops(section.backdrop)
		if _require_resource(section.music, "AudioStream"):
			var music: AudioStream = load(section.music)
			if music.get_length() < float(section.duration):
				_errors.append("Journey music ends before its passage: " + section.music)

func _check_armor(folder: String) -> void:
	var directory := Content.ARMOR_DIR.path_join(folder)
	var parts := Content.armor_parts(folder)
	if parts.is_empty():
		_errors.append("No armor parts in " + directory)
	for piece in parts.values():
		_require_resource(piece.texture, "Texture2D")
		for arm in ["weapon_arm", "shield_arm"]:
			for section in piece.get(arm, []):
				_require_resource(section.texture, "Texture2D")

func _check_weapon(id: String) -> void:
	var directory := Content.WEAPON_DIR.path_join(id.replace("_", "-"))
	for rival in [false, true]:
		var path := directory.path_join("rival.webp" if rival else "player.webp")
		var art := Content.weapon_art(id, rival)
		if art.get("texture", "") != path:
			_errors.append("Weapon %s must reference %s." % [id, path])
		else:
			_check_weapon_art(art)

func _check_weapon_art(art: Dictionary) -> void:
	var path: String = art.texture
	if _require_resource(path, "Texture2D"):
		var texture: Texture2D = load(path)
		# Grip and tip need distinct points in source pixels for the rival sprite to map onto the player animation.
		var bounds := Rect2(Vector2.ZERO, texture.get_size())
		if (not bounds.has_point(art.grip) or not bounds.has_point(art.tip)
				or art.grip == art.tip):
			_errors.append("Invalid grip or striking point in " + path)
		if art.has("handle_top") and (not bounds.has_point(art.handle_top) or art.handle_top == art.grip):
			_errors.append("Invalid handle direction in " + path)

func _require_resource(path: String, type: String) -> bool:
	if ResourceLoader.exists(path, type):
		return true
	_errors.append("Missing %s: %s" % [type, path])
	return false
