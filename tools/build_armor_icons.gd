extends SceneTree
## Run with godot --headless --script tools/build_armor_icons.gd after changing armor art.

const Data = preload("res://game/catalog/data.gd")
const Armor = preload("res://game/combat/armor_art.gd")

func _initialize() -> void:
	var data := Data.new()
	data.load_profile()
	var sheet := Image.create_empty(Data.SLOTS.size() * Armor.ICON_SIZE, Armor.ICON_SETS.size() * Armor.ICON_SIZE, false, Image.FORMAT_RGBA8)
	for item in data.items.values():
		if item.kind != "armor":
			continue
		var piece := Armor.equipped(item)
		var image: Image = piece.texture.get_image()
		if image.is_compressed():
			image.decompress()
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGBA8)
		if item.slot == "shoes":
			# Show only the side profile from the pair of boots.
			var rows: Array = piece.mesh[1].rows
			var top: Vector3 = rows[0][0]
			var bottom: Vector3 = rows.back()[0]
			image = image.get_region(Rect2i(top.x, top.z, top.y - top.x, bottom.z - top.z))
		var cell := Armor.icon_region(item)
		var scale := (Armor.ICON_SIZE - 4.0) / maxi(image.get_width(), image.get_height())
		image.resize(roundi(image.get_width() * scale), roundi(image.get_height() * scale), Image.INTERPOLATE_LANCZOS)
		var offset := ((cell.size - image.get_size()) * 0.5).round()
		sheet.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), cell.position + Vector2i(offset))
	quit(sheet.save_webp("res://game/screens/shops/armor-icons.webp", false, .94))
