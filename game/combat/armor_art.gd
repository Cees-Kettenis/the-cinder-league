extends RefCounted
## Loads gear sprites and maps their placement data onto FighterRig joints.

const Data = preload("res://game/catalog/data.gd")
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
const ICON_SETS := LEGACY_SETS + ["court", "glassguard", "bastion", "crimson", "briarplate"]
const ICON_SIZE := 96
const DEFAULT_PALM := Vector3(426, 284, -.035)
# The bracer ends just inside the glove, in the cuff's local frame.
const GLOVE_CUFF := Rig.PIVOTS[Rig.WEAPON_WRIST] + Vector2(-25, 36)
const BRACER_END := GLOVE_CUFF + Vector2(30, -15)
const SHIELD_CENTER := Rig.ORIGIN + Vector2(196, 658) * Rig.PIXEL_SCALE

# Shared by the shop and tools/build_armor_icons.gd.
static func icon_region(item: Dictionary) -> Rect2i:
	var row := ICON_SETS.find(str(item.id).get_slice("_", 0))
	if row < 0:
		row = clampi(int(item.get("tier", 0)), 0, LEGACY_SETS.size() - 1)
	return Rect2i(Vector2i(Data.SLOTS.find(item.slot), row) * ICON_SIZE, Vector2i.ONE * ICON_SIZE)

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
	for part in piece.get("mesh", []):
		_fit_opening(piece, part)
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
	# Fit the two sides independently after mirroring the original artwork.
	for section in piece.get("weapon_arm", []):
		match section.joint:
			Rig.WEAPON_SHOULDER:
				# Fill the shoulder cap and carry the sleeve down to the bend.
				var shoulder_overlap := Vector2(22, 37)
				section.fit.origin -= shoulder_overlap
				section.fit.y += (shoulder_overlap + Vector2(18, 6)) / section.texture.get_height()
				section.fit.origin -= section.fit.x * section.texture.get_width() * .085
				section.fit.x *= 1.25
			Rig.WEAPON_ELBOW:
				_fit_forearm(section, piece.bracer_lip)
			Rig.WEAPON_WRIST:
				_fit_glove(section, piece.glove_cuff, piece.get("glove_lip", []))
	for section in piece.get("shield_arm", []):
		if section.joint == Rig.OFF_SHOULDER:
			var middle: Vector2 = section.fit.x * section.texture.get_width() * .5
			section.fit.origin -= middle * .32
			section.fit.x *= 1.32
			if not definition.has("shield_arm"):
				_fit_upper_arm(section)
		if section.joint == Rig.OFF_ELBOW and piece.has("wrist"):
			_fit_bracer(section, piece.wrist, not definition.has("shield_arm"), piece.get("forearm_bow", 29.0))
	return piece

# Keep the painted opening under the shoulder cap, then widen the
# mirrored sleeve around the arm as it approaches the elbow.
static func _fit_upper_arm(section: Dictionary) -> void:
	var size: Vector2 = section.texture.get_size()
	var shoulder := Rig.local(Rig.PIVOTS[Rig.OFF_SHOULDER])
	var elbow := Rig.local(Rig.PIVOTS[Rig.OFF_ELBOW])
	var fit: Transform2D = section.fit
	section.vertices = PackedVector2Array()
	section.uv = PackedVector2Array()
	var inverse := fit.affine_inverse()
	for row in 7:
		for col in 5:
			var uv := Vector2(col / 4.0, row / 6.0)
			var point := fit * (uv * size)
			var depth := inverse_lerp(shoulder.y, elbow.y, point.y)
			point.x += ((point.x - shoulder.x) * .24 - 7 * depth) * smoothstep(.39, .71, depth)
			section.vertices.append(inverse * point)
			section.uv.append(uv)
	_index_sleeve(section, 5)

# Measure along the arm, since the painted plates sit at different angles.
# Keep the cap on the hinge and bring the fullest part forward like the bare arm.
static func _fit_forearm(section: Dictionary, lip: Array) -> void:
	var size: Vector2 = section.texture.get_size()
	var start := Vector2(lip[0], lip[1])
	var end := Vector2(lip[2], lip[3])
	var fit: Transform2D = section.fit
	section.socket = start.lerp(end, .5) - Vector2(lip[4], 0)
	var elbow := Rig.local(Rig.PIVOTS[Rig.WEAPON_ELBOW])
	var arm: Vector2 = fit * section.socket - elbow
	var length := arm.length()
	var axis := arm / length
	var inverse := fit.affine_inverse()
	var forward := inverse.basis_xform(axis)
	# Width multiplier and offset across the forearm in rig units.
	var profile: Vector2 = section.get("profile", Vector2(1.14, -4))
	var normal := Vector2(-axis.y, axis.x)
	var across := inverse.basis_xform(normal)
	section.vertices = PackedVector2Array()
	section.uv = PackedVector2Array()
	const COLUMNS := 15
	for row in 25:
		var y := size.y * row / 24.0
		var t := clampf(inverse_lerp(start.y, end.y, y), 0, 1)
		var edge := lerpf(start.x, end.x, t) - float(lip[4]) * 4.0 * t * (1.0 - t)
		for col in COLUMNS:
			var u := float(col) / (COLUMNS - 1)
			var texel := Vector2(edge * u, y)
			var point := fit * texel - elbow
			var distance := normal.dot(point)
			var along := axis.dot(point) / length
			var cap := 1.0 - smoothstep(.04, .36, along)
			var cuff := smoothstep(.62, .96, along)
			var middle := 1.0 - cap - cuff
			var width_change := (profile.x - 1.0) * (1.0 - cuff) - .50 * cap - .55 * cuff
			var center := (12 + .5 * profile.y) * cap + profile.y * middle
			var offset := forward * (8 * middle) + across * (width_change * distance + center)
			section.uv.append(texel / size)
			section.vertices.append(texel + offset)
	_index_sleeve(section, COLUMNS)

static func _index_sleeve(section: Dictionary, columns: int) -> void:
	section.columns = columns
	section.indices = PackedInt32Array()
	for i in range(columns, section.vertices.size()):
		if i % columns != 0:
			_quad(section.indices, i - columns - 1, columns)

# Anchor the painted knuckles to the same grip as the bare fist. Both
# the rest adjustment and the wrist bend fade out before the fingers.
static func _fit_glove(section: Dictionary, cuff: Vector2, lip: Array) -> void:
	var size: Vector2 = section.texture.get_size()
	var extent: Vector2 = section.get("size", Vector2(102, 108))
	var grip := Rig.local(Rig.GRIP)
	var palm: Vector3 = section.get("palm", DEFAULT_PALM)
	var center := Vector2(palm.x, palm.y)
	var hand := Transform2D(palm.z, grip).scaled_local(extent / size)
	section.fit = hand.translated_local(-center)
	var rim: Vector2 = section.fit * cuff
	var delta := Rig.local(GLOVE_CUFF) - rim
	var normal := (Rig.local(GLOVE_CUFF) - grip).orthogonal().normalized()
	var toward := Vector2(-1, .36)
	toward /= (cuff - center).dot(toward)
	var top: float = section.get("trim_top", 0.0)
	var rows := PackedVector2Array()
	var lip_top: float = size.y if lip.is_empty() else lip[0]
	for i in 12:
		rows.append(Vector2(0, lerpf(top, lip_top, i / 12.0)))
	if lip.is_empty():
		rows.append(Vector2(0, size.y))
	else:
		var intervals := lip.size() - 3
		for i in intervals + 1:
			rows.append(Vector2(lip[i + 2], lerpf(lip[0], lip[1], float(i) / intervals)))
		rows.append(Vector2(lip[-1], size.y))
	section.vertices = PackedVector2Array()
	section.weights = PackedFloat32Array()
	section.uv = PackedVector2Array()
	for edge in rows:
		for i in 17:
			var texel := Vector2(lerpf(edge.x, size.x, i / 16.0), edge.y)
			var point: Vector2 = section.fit * texel
			var depth := clampf((texel - center).dot(toward), 0.0, 1.0)
			var spread := normal * normal.dot(point - rim) * .24
			section.vertices.append(point + (delta + spread) * depth)
			section.weights.append(depth)
			section.uv.append(texel / size)
	_index_sleeve(section, 17)

# The bracer and glove share this pivot at the heel of the hand. Bend
# toward the elbow without dragging the knuckles off the grip. Limit
# the inward bend so the thumb cannot fold over the cuff.
static func _cuff_transform(bones: Array[Transform2D]) -> Transform2D:
	var wrist := bones[Rig.WEAPON_WRIST]
	var elbow := bones[Rig.WEAPON_ELBOW] * Rig.local(Rig.PIVOTS[Rig.WEAPON_ELBOW])
	var cuff := Rig.local(GLOVE_CUFF)
	var heel := Rig.local(Rig.GRIP).lerp(cuff, .48)
	var angle := wrist.basis_xform(cuff - heel).angle_to(elbow - wrist * heel)
	var bend := clampf(sin(angle), -.60, .70)
	return wrist * Transform2D(bend, heel).translated_local(-heel)

static func glove_vertices(section: Dictionary, bones: Array[Transform2D], grip_turn: float = 0.0) -> PackedVector2Array:
	var rest: PackedVector2Array = section.vertices
	# Turn the fingers around the same point as the handle. The cuff
	# stays on the bracer as the angle changes between weapon types.
	var hand := bones[Rig.WEAPON_WRIST]
	if grip_turn != 0.0:
		var grip := Rig.local(Rig.GRIP)
		hand *= Transform2D(grip_turn, grip).translated_local(-grip)
	var points := hand * rest
	var bent := _cuff_transform(bones) * rest
	var weights: PackedFloat32Array = section.weights
	for i in points.size():
		points[i] = points[i].lerp(bent[i], weights[i])
	return points

static func forearm_transform(section: Dictionary, bones: Array[Transform2D]) -> Transform2D:
	var elbow := Rig.local(Rig.PIVOTS[Rig.WEAPON_ELBOW])
	var start := bones[Rig.WEAPON_ELBOW] * elbow
	var end := _cuff_transform(bones) * Rig.local(BRACER_END)
	var arm: Vector2 = section.fit * section.socket - elbow
	var posed := Transform2D((end - start).angle(), start)
	posed = posed.scaled_local(Vector2(start.distance_to(end) / arm.length(), 1))
	return posed * Transform2D(arm.angle(), elbow).affine_inverse() * section.fit

# The off hand is bare. Cut away the inside of the mirrored bracer and
# center the lip over the wrist. Shorten the mirrored plate from that
# fixed point so the elbow cap clears the underside of the pauldron.
# Fit values are the lip center, slope and width multiplier in the rest pose.
static func _fit_bracer(section: Dictionary, wrist: Vector4, mirrored: bool, bow: float) -> void:
	var size: Vector2 = section.texture.get_size()
	var fit: Transform2D = section.fit
	var elbow: Vector2 = Rig.PIVOTS[Rig.OFF_ELBOW]
	var width := wrist.w * (.90 if mirrored else 1.0)
	var shear := (182 - elbow.x - width * (wrist.x - elbow.x)) / (wrist.y - elbow.y)
	var adjust := Transform2D(Vector2(width, 0), Vector2(shear, .87 if mirrored else 1.0), Vector2.ZERO)
	adjust.origin = Rig.local(Vector2(182, wrist.y)) - adjust * Rig.local(Vector2(wrist.x, wrist.y))
	var bounds := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
	var front := PackedVector2Array([Rig.local(Vector2(0, 350)), Rig.local(Vector2(420, 350))])
	for dx in [180, 36, 24, 12, 0, -12, -24, -36, -120]:
		var y: float = wrist.y + wrist.z * dx + minf(8, dx * dx * .005)
		front.append(Rig.local(Vector2(wrist.x + dx, y)))
	var clipped := Geometry2D.intersect_polygons(bounds, fit.affine_inverse() * front)
	if clipped.is_empty():
		return
	section.fit = adjust * fit
	# The cut runs down the right edge of the source texture. Keep its
	# corners as mesh rows and subdivide the solid part above the wrist.
	var edge: Array[Vector2] = []
	for point in clipped[0]:
		if point.x > 0:
			edge.append(point)
	edge.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	var inverse: Transform2D = section.fit.affine_inverse()
	section.vertices = PackedVector2Array()
	section.uv = PackedVector2Array()
	const COLUMNS := 17
	for i in edge.size():
		var start := edge[maxi(0, i - 1)]
		var steps := maxi(1, ceili((edge[i].y - start.y) / 28))
		for j in range(1, steps + 1):
			var rim := start.lerp(edge[i], float(j) / steps)
			for col in COLUMNS:
				var texel := Vector2(rim.x * col / (COLUMNS - 1), rim.y)
				var pixel: Vector2 = (section.fit * texel - Rig.ORIGIN) / Rig.PIXEL_SCALE
				var cap := 1.0 - smoothstep(558, 690, pixel.y)
				pixel.x = lerpf(pixel.x, elbow.x, .32 * cap)
				# The mirrored plate curves inwards. Bring it back over the
				# forearm between the elbow cap and the bare wrist.
				var middle := smoothstep(535, 635, pixel.y) * (1.0 - smoothstep(678, wrist.y + 8, pixel.y))
				pixel.x -= bow * middle
				section.vertices.append(inverse * Rig.local(pixel))
				section.uv.append(texel / size)
	_index_sleeve(section, COLUMNS)

# Belt and boot lip heights are sampled at equal intervals in the painted
# texture. Start the mesh on the near rim, leaving the tucked layer visible.
static func _fit_opening(piece: Dictionary, part: Dictionary) -> void:
	var side: int = part.leg
	var top: Array = part.rows[0]
	var next: Array = part.rows[1]
	var boot := piece.has("openings")
	var span := Vector2.ZERO
	var lip: Array
	if boot:
		var opening: Dictionary = piece.openings[side]
		span = opening.span
		lip = opening.lip
	else:
		var middle := int(piece.waist.size() / 2)
		lip = piece.waist.slice(side * middle, (side + 1) * middle + 1)
	# Include the material outside a boot opening, e.g. flared metal trim.
	part.rim = []
	var margin := 1 if boot else 0
	for i in range(-margin, lip.size() + margin):
		var y := maxf(top[0].z, lip[clampi(i, 0, lip.size() - 1)])
		var depth := inverse_lerp(top[0].z, next[0].z, y)
		var source: Vector3 = top[0].lerp(next[0], depth)
		var rest: Vector3 = top[1].lerp(next[1], depth)
		var across := clampf(float(i) / (lip.size() - 1), 0.0, 1.0)
		if boot and i >= 0 and i < lip.size():
			across = inverse_lerp(source.x, source.y, lerpf(span.x, span.y, across))
		var point := Vector2(lerpf(rest.x, rest.y, across), rest.z)
		var uv := Vector2(lerpf(source.x, source.y, across), source.z)
		part.rim.append({"point": point, "uv": uv, "across": across})
	# All poses share texture coordinates and topology.
	var columns: int = part.rim.size()
	part.uv = PackedVector2Array()
	part.indices = PackedInt32Array()
	var extent: Vector2 = piece.texture.get_size()
	for row in part.rows.size():
		var source: Vector3 = part.rows[row][0]
		for column in columns:
			var rim: Dictionary = part.rim[column]
			var texel := Vector2(lerpf(source.x, source.y, rim.across), source.z)
			part.uv.append((rim.uv if row == 0 else texel) / extent)
			if row > 0 and column > 0:
				_quad(part.indices, part.uv.size() - columns - 2, columns)

	# Some shin plates have a painted lower rim. Keep it inside the boot
	# while preserving the full hem when the fighter wears trousers alone.
	if piece.has("tucked_shins"):
		part.tucked_uv = part.uv.duplicate()
		for row in range(part.rows.size() - 2, part.rows.size()):
			var source: Vector3 = piece.tucked_shins[side] if row == part.rows.size() - 2 else part.rows[-2][0]
			for column in columns:
				var x := lerpf(source.x, source.y, part.rim[column].across)
				part.tucked_uv[row * columns + column] = Vector2(x, source.z) / extent

# The right edge of the profile mesh marks the toe, just above the sole.
static func profile_toe(boots: Dictionary) -> Vector2:
	var edge: float = boots.mesh[1].rows[-1][1].y if boots.has("mesh") else 890.0
	return Vector2(edge - Rig.ANKLES[1].x, 105.0)

static func boot_cuffs(boots: Dictionary, rear_profile: bool = false) -> Array:
	var cuffs := []
	for part in boots.get("mesh", []):
		var left: float = part.rim[1].point.x
		var right: float = part.rim[-2].point.x
		cuffs.append(Vector2((left + right) * .5, right - left))
	if rear_profile and cuffs.size() == 2:
		cuffs[0] = cuffs[1] + Vector2(Rig.ANKLES[0].x - Rig.ANKLES[1].x, 0)
	return cuffs

static func draw_shield_arm(canvas: CanvasItem, chest: Dictionary, body: Transform2D,
		bones: Array[Transform2D], tint: Color) -> void:
	for piece in chest.get("shield_arm", []):
		canvas.draw_set_transform_matrix(body * bones[piece.joint] * piece.fit)
		_draw_sleeve(canvas, piece, Rect2(Vector2.ZERO, piece.texture.get_size()), tint)

static func draw_weapon_arm(canvas: CanvasItem, chest: Dictionary, body: Transform2D,
		bones: Array[Transform2D], tint: Color, skin_part: Rig.SkinPart = Rig.SkinPart.WHOLE,
		under_chest: bool = false, grip_turn: float = 0.0) -> void:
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
		if joint == Rig.WEAPON_WRIST:
			canvas.draw_set_transform_matrix(body)
			_draw_mesh(canvas, texture, glove_vertices(piece, bones, grip_turn), piece.uv, piece.indices, tint)
			continue
		var transform := forearm_transform(piece, bones) if joint == Rig.WEAPON_ELBOW else bones[joint] * fit
		canvas.draw_set_transform_matrix(body * transform)
		_draw_sleeve(canvas, piece, source, tint)

static func _draw_sleeve(canvas: CanvasItem, piece: Dictionary, source: Rect2, tint: Color) -> void:
	if piece.has("vertices"):
		_draw_mesh(canvas, piece.texture, piece.vertices, piece.uv, piece.indices, tint)
	else:
		canvas.draw_texture_rect_region(piece.texture, source, source, tint)

static func draw(canvas: CanvasItem, sprite: Dictionary, slot: String, bones: Array[Transform2D],
		tint: Color, rigid_feet: bool = false, cuffs: Array = [], walking: bool = false, under_chest: bool = false,
		rear_profile: bool = false) -> void:
	if sprite.is_empty():
		return
	var texture: Texture2D = sprite.texture
	if not sprite.has("mesh"):
		var size: Vector2 = sprite.get("size", texture.get_size())
		if slot == "shield":
			canvas.draw_texture_rect(texture, Rect2(shield_center(sprite) - size * .5, size), false, tint)
			return
		var origin: Vector2 = Rig.local(Rig.PIVOTS[ANCHORS[slot]]) + sprite.offset
		if slot == "chest":
			_draw_chest(canvas, texture, origin, size, bones, tint)
		else:
			canvas.draw_texture_rect(texture, Rect2(origin, size), false, tint)
		return
	var blend: float = sprite.get("knee_blend", 46.0)
	if walking:
		# Draw the far leg first. Use the profile boot mesh for both ankles.
		for side in [1, 0]:
			var part: Dictionary = sprite.mesh[1 if slot == "shoes" else side]
			_draw_leg(canvas, texture, part, bones, tint.darkened(.24) if side == 1 else tint,
				rigid_feet, cuffs, blend, side, under_chest)
	else:
		for part in sprite.mesh:
			var mesh: Dictionary = sprite.mesh[1] if rear_profile and slot == "shoes" else part
			_draw_leg(canvas, texture, mesh, bones, tint, rigid_feet, cuffs, blend, part.leg, under_chest)

static func shield_center(sprite: Dictionary) -> Vector2:
	return sprite.get("center", SHIELD_CENTER)

static func shield_joint(sprite: Dictionary) -> int:
	return sprite.get("joint", Rig.OFF_WRIST)

static func _draw_chest(canvas: CanvasItem, texture: Texture2D, origin: Vector2, size: Vector2,
		bones: Array[Transform2D], tint: Color) -> void:
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	# Keep the shoulders rigid. The lower rows return to the belt as the spine leans.
	for row in 9:
		var v := 0.0 if row == 0 else .5 + (row - 1) / 14.0
		for edge in 2:
			var coord := Vector2(edge, v)
			vertices.append(Rig.bend_torso(origin + coord * size, bones))
			uv.append(coord)
		if row > 0:
			_quad(indices, row * 2 - 2, 2)
	_draw_mesh(canvas, texture, vertices, uv, indices, tint)

static func _draw_leg(canvas: CanvasItem, texture: Texture2D, part: Dictionary, bones: Array[Transform2D],
		tint: Color, rigid_feet: bool, cuffs: Array, knee_blend: float, side: int, under_chest: bool) -> void:
	var vertices := leg_vertices(part, bones, rigid_feet, cuffs, knee_blend, side, under_chest)
	var uv: PackedVector2Array = part.tucked_uv if not cuffs.is_empty() and part.has("tucked_uv") else part.uv
	_draw_mesh(canvas, texture, vertices, uv, part.indices, tint)

static func leg_vertices(part: Dictionary, bones: Array[Transform2D], rigid_feet: bool,
		cuffs: Array, knee_blend: float, side: int, under_chest: bool = false) -> PackedVector2Array:
	var vertices := PackedVector2Array()
	var offset: Vector2 = Rig.ANKLES[side] - Rig.ANKLES[part.leg]
	var joined_rows: int = part.get("joined_rows", 0)
	var blend := Rig.armor_knee_blend(bones, side, knee_blend)
	for row in part.rows.size():
		var rest: Vector3 = part.rows[row][1]
		if cuffs.size() == 2 and rest.z > 1243:
			# Narrow the hidden end as well, so it stays inside a fitted boot.
			var cuff: Vector2 = cuffs[side]
			var half_width := cuff.y * lerpf(.5, .24, smoothstep(1304, 1362, rest.z))
			var tuck := smoothstep(1243, 1304, rest.z)
			rest.x = lerpf(rest.x, cuff.x - half_width, tuck)
			rest.y = lerpf(rest.y, cuff.x + half_width, tuck)
		for rim in part.rim:
			var across: float = rim.across
			var pixel := Vector2(lerpf(rest.x, rest.y, across), rest.z)
			if row == 0:
				pixel = rim.point
			if under_chest and pixel.y < 908:
				# The breastplate hem rises at the hips. Tuck the sides
				# farther underneath and fade the lift above the thighs.
				var edge := smoothstep(0, 200, absf(pixel.x - 484))
				var weight := 1.0 - smoothstep(790, 908, pixel.y)
				pixel.y -= (30 + 17 * edge) * weight
				if row == 0:
					pixel.y = minf(pixel.y, 788 - 29 * edge)
				pixel.x = lerpf(pixel.x, 484, .22 * weight)
			var point := Rig.local(pixel + offset)
			var vertex := Rig.bend_armor(point, bones, side, rigid_feet, blend)
			if row < joined_rows:
				# Keep the crotch seam shared while allowing the outer plates to swing.
				var inner := across if side == 0 else 1.0 - across
				vertex = vertex.lerp(bones[Rig.PELVIS] * point, inner)
			vertices.append(vertex)
	if joined_rows > 0:
		_relax_folds(vertices, part)
	return vertices

# At extreme flexion (kneeling or crossing the legs), even blended rows
# can fold over. Separate the corners of a compressed triangle along the
# normals of their opposite edges, leaving the shared pelvis seam fixed.
static func _relax_folds(vertices: PackedVector2Array, part: Dictionary) -> void:
	var indices: PackedInt32Array = part.indices
	var columns: int = part.rim.size()
	var seam := columns - 1 if part.leg == 0 else 0
	for pass_index in 5:
		var changed := false
		for i in range(0, indices.size(), 3):
			var a := indices[i]
			var b := indices[i + 1]
			var c := indices[i + 2]
			var area := (vertices[b] - vertices[a]).cross(vertices[c] - vertices[a])
			if area >= 32:
				continue
			var da := (vertices[b] - vertices[c]).orthogonal()
			var db := (vertices[c] - vertices[a]).orthogonal()
			var dc := (vertices[a] - vertices[b]).orthogonal()
			if a < columns * part.joined_rows and a % columns == seam:
				da = Vector2.ZERO
			if b < columns * part.joined_rows and b % columns == seam:
				db = Vector2.ZERO
			if c < columns * part.joined_rows and c % columns == seam:
				dc = Vector2.ZERO
			var step := (48 - area) / maxf(1, da.length_squared() + db.length_squared() + dc.length_squared())
			vertices[a] += step * da
			vertices[b] += step * db
			vertices[c] += step * dc
			changed = true
		if not changed:
			break

static func _quad(indices: PackedInt32Array, i: int, stride: int) -> void:
	indices.append_array([i, i + 1, i + stride, i + 1, i + stride + 1, i + stride])

static func _draw_mesh(canvas: CanvasItem, texture: Texture2D, vertices: PackedVector2Array,
		uv: PackedVector2Array, indices: PackedInt32Array, tint: Color) -> void:
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, vertices,
		PackedColorArray([tint]), uv, PackedInt32Array(), PackedFloat32Array(), texture.get_rid())
