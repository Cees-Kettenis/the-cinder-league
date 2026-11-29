extends RefCounted
## Loads gear sprites and maps their placement data onto FighterRig joints.

const Rig = preload("res://game/combat/fighter_rig.gd")
const Content = preload("res://game/catalog/content_catalog.gd")
const ANCHORS := {
	"helmet": Rig.HEAD,
	"chest": Rig.SPINE,
	"shield": Rig.OFF_WRIST,
	"pants": Rig.PELVIS,
	"shoes": Rig.PELVIS,
}
const LEGACY_SETS := ["leather", "studded", "mail"]
const SHIELD_CENTER := Rig.ORIGIN + Vector2(196, 658) * Rig.PIXEL_SCALE

static func equipped(item: Dictionary) -> Dictionary:
	if item.is_empty():
		return {}
	var family := str(item.id).trim_suffix("_" + str(item.slot))
	var parts := Content.armor_parts(family)
	if parts.is_empty():
		family = str(item.id).get_slice("_", 0)
		parts = Content.armor_parts(family)
	# Older armor IDs can still select the original art through their tier.
	if family == "rival" or parts.is_empty():
		parts = Content.armor_parts(LEGACY_SETS[clampi(int(item.get("tier", 0)), 0, LEGACY_SETS.size() - 1)])
	return load_piece(parts.get(item.slot, {}))

static func rival_piece(slot: String, design: String) -> Dictionary:
	if design.begins_with("rival_"):
		return load_piece(Content.armor_parts("rival").get("%s_%s" % [slot, design.trim_prefix("rival_")], {}))
	return load_piece(Content.armor_parts(design).get(slot, {}))

static func load_piece(definition: Dictionary) -> Dictionary:
	if definition.is_empty():
		return {}
	# The catalog retains resource paths. Each loaded piece resolves its own texture references.
	var piece := definition.duplicate(true)
	piece.texture = load(piece.texture)
	for arm in ["weapon_arm", "shield_arm"]:
		for section in piece.get(arm, []):
			section.texture = load(section.texture)
	return piece

static func draw_shield_arm(canvas: CanvasItem, chest: Dictionary, body: Transform2D,
		bones: Array[Transform2D], tint: Color) -> void:
	for piece in chest.get("shield_arm", []):
		canvas.draw_set_transform_matrix(body * bones[piece.joint] * piece.fit)
		canvas.draw_texture(piece.texture, Vector2.ZERO, tint)

static func draw_weapon_arm(canvas: CanvasItem, chest: Dictionary, body: Transform2D,
		bones: Array[Transform2D], tint: Color, skin_part: Rig.SkinPart = Rig.SkinPart.WHOLE) -> void:
	for piece in chest.get("weapon_arm", []):
		var joint: int = piece.joint
		var texture: Texture2D = piece.texture
		var fit: Transform2D = piece.fit
		var source := Rect2(Vector2.ZERO, texture.get_size())
		if joint == Rig.WEAPON_SHOULDER and skin_part in [Rig.SkinPart.WITHOUT_ARM, Rig.SkinPart.ARM_ONLY]:
			# The upper sleeve crosses the elbow cut used by the blade finisher.
			var cut := clampf((fit.affine_inverse() * Rig.local(Rig.ARM_CUT)).y / source.size.y, 0.0, 1.0)
			if skin_part == Rig.SkinPart.WITHOUT_ARM:
				source.size.y *= cut
			else:
				source.position.y = source.size.y * cut
				source.size.y *= 1.0 - cut
		elif skin_part == Rig.SkinPart.WITHOUT_ARM:
			continue
		# Apply the sprite fit in joint coordinates, then place that joint in the scene.
		canvas.draw_set_transform_matrix(body * bones[joint] * fit)
		canvas.draw_texture_rect_region(texture, source, source, tint)

static func draw(canvas: CanvasItem, sprite: Dictionary, slot: String, bones: Array[Transform2D],
		tint: Color, rigid_feet: bool = false) -> void:
	if sprite.is_empty():
		return
	var texture: Texture2D = sprite.texture
	if not sprite.has("mesh"):
		var size: Vector2 = sprite.get("size", texture.get_size())
		if slot == "shield":
			canvas.draw_texture_rect(texture, Rect2(shield_center(sprite) - size * .5, size), false, tint)
			return
		var origin: Vector2 = Rig.local(Rig.PIVOTS[ANCHORS[slot]]) + sprite.offset
		canvas.draw_texture_rect(texture, Rect2(origin, size), false, tint)
		return
	for part in sprite.mesh:
		_draw_leg(canvas, texture, part, bones, tint, rigid_feet)

static func shield_center(sprite: Dictionary) -> Vector2:
	return sprite.get("center", SHIELD_CENTER)

static func shield_joint(sprite: Dictionary) -> int:
	return sprite.get("joint", Rig.OFF_WRIST)

static func _draw_leg(canvas: CanvasItem, texture: Texture2D, part: Dictionary, bones: Array[Transform2D],
		tint: Color, rigid_feet: bool) -> void:
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var extent := texture.get_size()
	var side: int = part.leg
	var joined_rows: int = part.get("joined_rows", 0)
	for row_index in part.rows.size():
		# Each row pairs two edges in the armor texture with two edges in the base fighter pose.
		# A Vector3 stores the left and right X coordinates followed by their shared Y.
		var source: Vector3 = part.rows[row_index][0]
		var rest: Vector3 = part.rows[row_index][1]
		for edge in 2:
			var point := Rig.local(Vector2(rest[edge], rest.z))
			# The inner edges of the waistband meet on the pelvis as the legs move apart.
			vertices.append(bones[Rig.PELVIS] * point if row_index < joined_rows and edge != side else Rig.bend_armor(point, bones, side, rigid_feet))
			uv.append(Vector2(source[edge], source.z) / extent)
		if row_index > 0:
			var corner: int = row_index * 2
			indices.append_array([corner - 2, corner - 1, corner, corner - 1, corner + 1, corner])
	var cuff: Array = part.get("front_cuff", [])
	if not cuff.is_empty():
		var start := vertices.size()
		var source: Vector3 = part.rows[0][0]
		var rest: Vector3 = part.rows[0][1]
		var source_next: Vector3 = part.rows[1][0]
		var rest_next: Vector3 = part.rows[1][1]
		var height_scale := (rest_next.z - rest.z) / (source_next.z - source.z)
		# Join the curved front rim to the first horizontal row of the boot.
		for edge: Vector2 in cuff:
			var x := lerpf(rest.x, rest.y, inverse_lerp(source.x, source.y, edge.x))
			var top := rest.z + (edge.y - source.z) * height_scale
			vertices.append(Rig.bend_armor(Rig.local(Vector2(x, top)), bones, side, rigid_feet))
			vertices.append(Rig.bend_armor(Rig.local(Vector2(x, rest.z)), bones, side, rigid_feet))
			uv.append(edge / extent)
			uv.append(Vector2(edge.x, source.z) / extent)
		for index in cuff.size() - 1:
			var corner := start + index * 2
			indices.append_array([corner, corner + 2, corner + 1, corner + 2, corner + 3, corner + 1])
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, vertices,
		PackedColorArray([tint]), uv, PackedInt32Array(), PackedFloat32Array(), texture.get_rid())
