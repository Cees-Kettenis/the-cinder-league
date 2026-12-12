extends SceneTree
## Run from a source checkout with godot --path . --script tools/inspect_fighter.gd.

const Data = preload("res://game/catalog/data.gd")
const FighterInspector = preload("res://game/screens/fighter_inspector.gd")

func _initialize() -> void:
	_build.call_deferred()

func _build() -> void:
	var data := Data.new()
	var error := data.load_profile()
	if not error.is_empty():
		printerr(error)
		quit(1)
		return
	root.title = "The Cinder League | Fighter inspector"
	var inspector := FighterInspector.new(data)
	root.add_child(inspector)
	inspector.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
