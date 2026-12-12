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
	var family := str(item.id).get_slice("_", 0)
	var parts := Content.armor_parts(family)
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
	if piece.has("weapon_arm") and not piece.has("shield_arm"):
		# Mirror the two sleeve plates into the off-arm rest pose. Keep the
		# painted fist and any bespoke shield sleeve supplied by a champion.
		piece.shield_arm = []
		for section in piece.weapon_arm:
			var joint: int = section.joint
			if joint == Rig.WEAPON_WRIST:
				continue
			var other := joint + Rig.OFF_SHOULDER - Rig.WEAPON_SHOULDER
			var a := Rig.local(Rig.PIVOTS[joint])
			var b := Rig.local(Rig.PIVOTS[other])
			var arm: Vector2 = Rig.PIVOTS[joint + 1] - Rig.PIVOTS[joint]
			var off: Vector2 = Rig.PIVOTS[other + 1] - Rig.PIVOTS[other]
			var mirror := Transform2D(off.angle(), b).scaled_local(Vector2(off.length() / arm.length(), -1.0))
			var fit: Transform2D = mirror * Transform2D(arm.angle(), a).affine_inverse() * section.fit
			piece.shield_arm.append({"joint": other, "texture": section.texture, "fit": fit})
	return piece

## Sample the inside width of each boot once, in base fighter pixels.
## This also works when a rival wears trousers and boots from different sets.
static func boot_cuffs(boots: Dictionary) -> Array:
	if boots.is_empty():
		return []
	if boots.has("cuffs"):
		return boots.cuffs
	var image: Image = boots.texture.get_image()
	var cuffs := []
	if image == null or (image.is_compressed() and image.decompress() != OK):
		return cuffs
	for part in boots.mesh:
		for index in range(1, part.rows.size()):
			var above: Array = part.rows[index - 1]
			var below: Array = part.rows[index]
			if below[1].z < 1350:
				continue
			var t := clampf(inverse_lerp(above[1].z, below[1].z, 1350), 0, 1)
			var uv: Vector3 = above[0].lerp(below[0], t)
			var rest: Vector3 = above[1].lerp(below[1], t)
			var left := int(uv.x)
			var right := mini(int(uv.y) - 1, image.get_width() - 1)
			while left < right and image.get_pixel(left, int(uv.z)).a < .6:
				left += 1
			while right > left and image.get_pixel(right, int(uv.z)).a < .6:
				right -= 1
			if right <= left:
				return []
			var scale_x := (rest.y - rest.x) / (uv.y - uv.x)
			var center := rest.x + ((left + right) * .5 - uv.x) * scale_x
			cuffs.append(Vector2(center, maxf(42, (right - left) * scale_x - 14)))
			break
	boots.cuffs = cuffs
	return cuffs

static func draw_shield_arm(canvas: CanvasItem, chest: Dictionary, body: Transform2D,
		bones: Array[Transform2D], tint: Color) -> void:
	for piece in chest.get("shield_arm", []):
		canvas.draw_set_transform_matrix(body * bones[piece.joint] * piece.fit)
		canvas.draw_texture(piece.texture, Vector2.ZERO, tint)

static func draw_weapon_arm(canvas: CanvasItem, chest: Dictionary, body: Transform2D,
		bones: Array[Transform2D], tint: Color, skin_part: Rig.SkinPart = Rig.SkinPart.WHOLE,
		under_chest: bool = false) -> void:
	for piece in chest.get("weapon_arm", []):
		if skin_part != Rig.SkinPart.ARM_ONLY and piece.get("under_pauldron", false) != under_chest:
			continue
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
		tint: Color, rigid_feet: bool = false, cuffs: Array = [], walking: bool = false) -> void:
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
	var blend: float = sprite.get("knee_blend", 46.0)
	if walking:
		# Draw the far leg first. Use the profile boot mesh for both ankles.
		for side in [1, 0]:
			var part: Dictionary = sprite.mesh[1 if slot == "shoes" else side]
			_draw_leg(canvas, texture, part, bones, tint.darkened(.24) if side == 1 else tint,
				rigid_feet, cuffs, blend, side)
	else:
		for part in sprite.mesh:
			_draw_leg(canvas, texture, part, bones, tint, rigid_feet, cuffs, blend, part.leg)

static func shield_center(sprite: Dictionary) -> Vector2:
	return sprite.get("center", SHIELD_CENTER)

static func shield_joint(sprite: Dictionary) -> int:
	return sprite.get("joint", Rig.OFF_WRIST)

static func _draw_leg(canvas: CanvasItem, texture: Texture2D, part: Dictionary, bones: Array[Transform2D],
		tint: Color, rigid_feet: bool, cuffs: Array, knee_blend: float, side: int) -> void:
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var extent := texture.get_size()
	var offset: Vector2 = Rig.ANKLES[side] - Rig.ANKLES[part.leg]
	var joined_rows: int = part.get("joined_rows", 0)
	for row_index in part.rows.size():
		# Each row pairs two edges in the armor texture with two edges in the base fighter pose.
		# A Vector3 stores the left and right X coordinates followed by their shared Y.
		var source: Vector3 = part.rows[row_index][0]
		var rest: Vector3 = part.rows[row_index][1]
		for edge in 2:
			var x: float = rest[edge]
			if cuffs.size() == 2 and rest.z > 1270:
				var cuff: Vector2 = cuffs[side]
				x = lerpf(x, cuff.x + (edge - .5) * cuff.y, smoothstep(1270, 1345, rest.z))
			var point := Rig.local(Vector2(x, rest.z) + offset)
			# The inner edges of the waistband meet on the pelvis as the legs move apart.
			var vertex := Rig.bend_armor(point, bones, side, rigid_feet, knee_blend)
			if row_index < joined_rows and edge != side:
				vertex = bones[Rig.PELVIS] * point
			# Tuck the top of the belt under the moving chest plate.
			if rest.z < 890:
				vertex = (bones[Rig.SPINE] * point).lerp(vertex, smoothstep(775, 890, rest.z))
			vertices.append(vertex)
			uv.append(Vector2(source[edge], source.z) / extent)
		if row_index > 0:
			var corner: int = row_index * 2
			indices.append_array([corner - 2, corner - 1, corner, corner - 1, corner + 1, corner])
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, vertices,
		PackedColorArray([tint]), uv, PackedInt32Array(), PackedFloat32Array(), texture.get_rid())
