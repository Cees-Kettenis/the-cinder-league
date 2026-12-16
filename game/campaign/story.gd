extends RefCounted
## Presentation content is independent of the combat profile and saved bout rules.

const Content = preload("res://game/catalog/content_catalog.gd")
const DIRECTORY := "res://content/journeys"
static var _stories: Dictionary = {}

static func chapter(id: String) -> Dictionary:
	if not _stories.has(id):
		var path := DIRECTORY.path_join(id).path_join("story.json")
		if not FileAccess.file_exists(path):
			return {}
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not parsed is Dictionary or not parsed.get("sections") is Array:
			return {}
		_stories[id] = parsed
	return _stories[id]

static func arena_id(index: int) -> String:
	return str(Content.arena(index).get("id", ""))

static func town_backdrop(index: int) -> String:
	if index == 0:
		return "res://game/screens/town/backdrop"
	var stem := "res://content/arenas/%s/town/backdrop" % arena_id(index)
	return stem if ResourceLoader.exists(stem + ".webp") else "res://game/screens/town/backdrop"
