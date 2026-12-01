extends RefCounted
## Combines the arena and gear definitions with the shared balance rules.

const BALANCE_PATH := "res://content/balance.json"
const ARENA_DIR := "res://content/arenas"
const ARMOR_DIR := "res://content/gear/armor"
const WEAPON_DIR := "res://content/gear/weapons"
const SPOREFALL_ART := 10
const ROOT_SNARE_ART := 11
const MURK_WAVE_ART := 12
const ROOT_SNARE_ICON := preload("res://content/spells/root-snare/icon.webp")
const MAGIC_ICONS := {
	"magic_shield": preload("res://content/spells/magic-shield/icon.webp"),
	"push": preload("res://content/spells/push/icon.webp"),
	"pull": preload("res://content/spells/pull/icon.webp"),
	"ember_etching": preload("res://content/spells/ember-etching/icon.webp"),
	"red_rupture": preload("res://content/spells/red-rupture/icon.webp"),
	"holdfast": preload("res://content/spells/holdfast/icon.webp"),
	"sporefall": preload("res://content/spells/sporefall/icon.webp"),
	"root_snare": preload("res://content/spells/murk-wave/icon.webp"),
	"potion": preload("res://content/gear/potions/health-potion/icon.webp"),
	"armor_potion": preload("res://content/gear/potions/armor-potion/icon.webp"),
}

static var _arena_definitions: Array[Dictionary] = []
static var _champion_designs: Dictionary = {}
static var _armor_definitions: Dictionary = {}
static var _weapon_definitions: Dictionary = {}
static var _rival_levels: Dictionary = {}
static var _profile: Dictionary = {}

## Return a separate copy for the game or simulator to validate and edit.
static func bundled_profile() -> Dictionary:
	if not _profile.is_empty():
		return _profile.duplicate(true)
	var base = JSON.parse_string(FileAccess.get_file_as_string(BALANCE_PATH))
	var arenas := _arenas()
	if not base is Dictionary or arenas.is_empty():
		return {}
	base.arenas = []
	base.rules.arena_caps = []
	base.rules.xp_levels = []
	for entry in arenas:
		base.arenas.append(entry.balance)
		base.rules.arena_caps.append(entry.balance.cap)
		base.rules.xp_levels.append_array(entry.xp_levels)
	_load_armor()
	for definition in _armor_definitions.values():
		base.items.append_array(definition.get("ITEMS", []).duplicate(true))
	for definition in _weapons().values():
		base.items.append(definition.ITEM.duplicate(true))
	# Preserve the existing order when automatic loadouts compare equally ranked items.
	base.items.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		var left_order: int = int(left.get("order", 9999))
		var right_order: int = int(right.get("order", 9999))
		return str(left.id) < str(right.id) if left_order == right_order else left_order < right_order)
	for item in base.items:
		item.erase("order")
	# Bundled content and externally edited profiles share JSON's numeric types.
	_profile = JSON.parse_string(JSON.stringify(base, "", false))
	return _profile.duplicate(true)

static func arena(index: int) -> Dictionary:
	var entries := _arenas()
	return entries[index] if index >= 0 and index < entries.size() else {}

## Champion art and lore are separate from the opponent data frozen in a bout save.
static func champion(index: int, fighter_name: String) -> Dictionary:
	var design := _champion_design(index)
	return design if design.get("name", "") == fighter_name else {}

static func champion_music(index: int) -> String:
	return _champion_design(index).get("music", "")

static func _champion_design(index: int) -> Dictionary:
	if not _champion_designs.has(index):
		var venue := arena(index)
		if venue.is_empty():
			return {}
		var folder := str(venue.backdrop).get_base_dir().path_join("champion")
		var path := folder.path_join("champion.gd")
		var design := {}
		if ResourceLoader.exists(path):
			var script: Script = load(path)
			design = script.get_script_constant_map().get("DESIGN", {})
		_champion_designs[index] = design
	return _champion_designs[index]

static func armor_parts(family: String) -> Dictionary:
	_load_armor()
	return _armor_definitions.get(family.replace("-", "_"), {}).get("PARTS", {})

static func weapon_art(id: String, rival: bool = false) -> Dictionary:
	return _weapons().get(id, {}).get("RIVAL" if rival else "PLAYER", {})

static func rival_armor_levels() -> Dictionary:
	_load_armor()
	return _rival_levels.duplicate()

static func _arenas() -> Array[Dictionary]:
	if not _arena_definitions.is_empty():
		return _arena_definitions
	var entries: Array[Dictionary] = []
	for folder in DirAccess.get_directories_at(ARENA_DIR):
		var directory := ARENA_DIR.path_join(folder)
		var entry = JSON.parse_string(FileAccess.get_file_as_string(directory.path_join("arena.json")))
		if (not entry is Dictionary or not entry.has_all(["order", "xp_levels", "balance"])
				or not entry.order is float or not entry.xp_levels is Array or not entry.balance is Dictionary):
			push_error("Invalid arena definition: " + directory.path_join("arena.json"))
			return []
		# Each arena folder uses the same asset names, so its manifest can omit resource paths.
		entry.id = folder
		entry.backdrop = directory.path_join("backdrop")
		entry.music = directory.path_join("fight.ogg")
		for outcome in ["victory", "defeat"]:
			var track := directory.path_join(outcome + ".ogg")
			if ResourceLoader.exists(track):
				entry[outcome] = track
		entries.append(entry)
	# Saves store the arena's position and tournament seeds depend on it. Append new arenas.
	entries.sort_custom(func(left: Dictionary, right: Dictionary) -> bool: return left.order < right.order)
	for index in entries.size():
		if entries[index].order != index:
			push_error("Arena definitions must have consecutive, unique order values starting at 0.")
			return []
	_arena_definitions = entries
	return _arena_definitions

static func _load_armor() -> void:
	if not _armor_definitions.is_empty():
		return
	_armor_definitions = _load_definitions(ARMOR_DIR, "armor.gd")
	var rivals: Array[String] = []
	for family in _armor_definitions:
		if _armor_definitions[family].has("RIVAL_LEVEL"):
			rivals.append(family)
	# The seeded outfit roll favors the later sets in this order.
	rivals.sort_custom(func(left: String, right: String) -> bool:
		return _armor_definitions[left].RIVAL_ORDER < _armor_definitions[right].RIVAL_ORDER)
	for family in rivals:
		_rival_levels[family] = _armor_definitions[family].RIVAL_LEVEL

static func _weapons() -> Dictionary:
	if _weapon_definitions.is_empty():
		_weapon_definitions = _load_definitions(WEAPON_DIR, "weapon.gd")
	return _weapon_definitions

static func _load_definitions(directory: String, filename: String) -> Dictionary:
	var definitions := {}
	for folder in DirAccess.get_directories_at(directory):
		var path := directory.path_join(folder).path_join(filename)
		# File names use hyphens. Loadouts and saves use the original underscore item IDs.
		var id := folder.replace("-", "_")
		if definitions.has(id):
			push_error("Duplicate gear folder ID: " + path)
			return {}
		var definition: Script = load(path)
		if definition != null:
			definitions[id] = definition.get_script_constant_map()
	return definitions
