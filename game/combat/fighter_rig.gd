extends RefCounted
## Animates the painted base sprite with a joint hierarchy and a weighted 2D mesh.

const Appearance = preload("res://game/catalog/appearance.gd")

class Pose:
	var pelvis := 0.0
	var spine := 0.0
	var neck := 0.0
	var head := 0.0
	# Each chain stores rotations relative to its parent joint.
	var weapon_arm := Vector3.ZERO
	var off_arm := Vector3.ZERO
	var rear_leg := Vector3.ZERO
	var lead_leg := Vector3.ZERO
	var rigid_feet := true
	var kneel := 0.0
	var rear_profile := false
	# The painted arena stance is wide. Pedestrians turn their hips into profile.
	var hip_shift := Vector2.ZERO
	var ground_depth := Vector2.ZERO

enum {PELVIS, SPINE, NECK, HEAD, WEAPON_SHOULDER, WEAPON_ELBOW, WEAPON_WRIST,
	OFF_SHOULDER, OFF_ELBOW, OFF_WRIST, REAR_HIP, REAR_KNEE, REAR_ANKLE, LEAD_HIP, LEAD_KNEE, LEAD_ANKLE}

const SPRITE_PATH := "res://game/combat/rig/gladiator-base.png"
const ORIGIN := Vector2(-341, -1024)
const PIXEL_SCALE := 2.0 / 3.0
const GRIP := Vector2(855, 649)
const HIPS := [Vector2(362, 935), Vector2(592, 932)]
const KNEES := [Vector2(259, 1127), Vector2(648, 1122)]
const ANKLES := [Vector2(179, 1362), Vector2(679, 1359)]
const KNEEL_SHIFT := Vector2(-96, 284)
const KNEEL_BOOT_TURN := .17
const SOLE_Y := 1497.0
const KNEEL_TOE_DROP := 153.0
const PIVOTS := [
	Vector2(493, 709), Vector2(493, 675), Vector2(490, 311), Vector2(494, 251),
	Vector2(672, 462), Vector2(665, 575), Vector2(801, 642),
	Vector2(285, 368), Vector2(211, 560), Vector2(178, 766),
	HIPS[0], KNEES[0], ANKLES[0], HIPS[1], KNEES[1], ANKLES[1],
]
const PARENTS := [-1, PELVIS, SPINE, NECK, SPINE, WEAPON_SHOULDER, WEAPON_ELBOW,
	SPINE, OFF_SHOULDER, OFF_ELBOW, PELVIS, REAR_HIP, REAR_KNEE, PELVIS, LEAD_HIP, LEAD_KNEE]
const ROW_HEIGHT := 24
const BOOT_REPLACEMENT_LINE := 1368
const NECK_CUT := Vector2(482, 264)
const ARM_CUT := Vector2(665, 552)
const ARM_END := 744
const HAIR_BOUNDS := Rect2i(348, 0, 320, 264)
# The head crop contains the forehead, cheek, neck, and ear inside the hair silhouette.
const HAIR_FACE := [
	Vector2(214, 96), Vector2(229, 115), Vector2(249, 122), Vector2(269, 134),
	Vector2(274, 155), Vector2(304, 185), Vector2(319, 263), Vector2(42, 265),
	Vector2(67, 251), Vector2(84, 240), Vector2(102, 223), Vector2(117, 205),
	Vector2(133, 193), Vector2(142, 200), Vector2(154, 188), Vector2(160, 171),
	Vector2(159, 154), Vector2(171, 143), Vector2(183, 132), Vector2(198, 117),
]
const HAIR_EAR := [
	Vector2(99, 159), Vector2(107, 152), Vector2(119, 150), Vector2(128, 155),
	Vector2(128, 165), Vector2(136, 177), Vector2(132, 191), Vector2(124, 196), Vector2(108, 187),
]
const NECK_SKIN := [
	Vector2(40, 263), Vector2(202, 254), Vector2(197, 292), Vector2(224, 306),
	Vector2(237, 317), Vector2(239, 327), Vector2(230, 335), Vector2(215, 340),
	Vector2(214, 373), Vector2(207, 395), Vector2(196, 368), Vector2(178, 337),
	Vector2(152, 329), Vector2(119, 316), Vector2(88, 296), Vector2(63, 280),
]
const EYE_WHITE := [
	Vector2(201, 143), Vector2(207, 138), Vector2(221, 139),
	Vector2(221, 150), Vector2(215, 150),
]
const TEETH := [
	Vector2(208, 191), Vector2(220, 193), Vector2(237, 199), Vector2(248, 201),
	Vector2(250, 213), Vector2(232, 209), Vector2(217, 205),
]
enum SkinPart { WHOLE, BODY, HEAD_ONLY, WITHOUT_ARM, ARM_ONLY }
# These cuts run through the spaces between the arms and the coat.
const OFF_ARM_CUT := [
	Vector2(365, 0), Vector2(365, 480), Vector2(334, 521), Vector2(303, 544), Vector2(300, 624),
	Vector2(275, 720), Vector2(270, 816), Vector2(269, 848), Vector2(264, 867), Vector2(258, 880),
	Vector2(245, 900),
]
const WEAPON_ARM_CUT := [
	Vector2(662, 0), Vector2(662, 472), Vector2(633, 531), Vector2(611, 577), Vector2(610, 592),
	Vector2(621, 610), Vector2(627, 637), Vector2(657, 672), Vector2(711, 704), Vector2(759, 740),
]

# Build and cache the mesh on first draw so headless balance tools can use joint constants without importing textures.
static var _sprite: Texture2D
static var _points := PackedVector2Array()
static var _uv := PackedVector2Array()
static var _indices := PackedInt32Array()
static var _street_colors := PackedColorArray()
static var _street_indices := PackedInt32Array()
static var _street_arm := PackedInt32Array()
static var _head_indices := PackedInt32Array()
static var _body_indices := PackedInt32Array()
static var _arm_indices := PackedInt32Array()
static var _without_arm_indices := PackedInt32Array()
static var _bindings := PackedVector3Array()
static var _rigid_feet_bindings := PackedVector3Array()
static var _vertex_colors := PackedColorArray()
static var _hair_uv := PackedVector2Array()
static var _hair_pixels := PackedByteArray()
static var _hair_textures: Dictionary = {}
static var _head_skin_regions: Array[PackedVector2Array] = []
static var _base_pixels := PackedByteArray()
static var _skin_offsets := PackedInt32Array()
static var _skin_weights := PackedFloat32Array()
static var _skin_textures: Dictionary = {}
static var _ankle_vertices := PackedInt32Array()
static var _starter_shoe_vertices := PackedInt32Array()
static var _waist_vertices := PackedInt32Array()
static var _trouser_vertices := PackedInt32Array()
static var _covered_head_vertices := PackedInt32Array()
static var _sleeve_vertices := PackedInt32Array()
static var _off_wrist_vertices := PackedInt32Array()
static var _off_hand_vertices := PackedInt32Array()

## Convert a point in the base sprite's source pixels to fighter-local coordinates with the feet near the origin.
static func local(point: Vector2) -> Vector2:
	return ORIGIN + point * PIXEL_SCALE

static func transforms(pose: Pose) -> Array[Transform2D]:
	var angles := [pose.pelvis, pose.spine, pose.neck, pose.head,
		pose.weapon_arm.x, pose.weapon_arm.y, pose.weapon_arm.z, pose.off_arm.x, pose.off_arm.y, pose.off_arm.z,
		pose.rear_leg.x, pose.rear_leg.y, pose.rear_leg.z, pose.lead_leg.x, pose.lead_leg.y, pose.lead_leg.z]
	var bones: Array[Transform2D] = []
	for bone in PIVOTS.size():
		var pivot := local(PIVOTS[bone])
		var angle: float = angles[bone]
		# Rotate around the painted joint position before composing with its parent.
		var joint := Transform2D(angle, pivot - pivot.rotated(angle))
		if bone == PELVIS and pose.kneel > 0.0:
			joint.origin += KNEEL_SHIFT * (pose.kneel * PIXEL_SCALE)
		elif bone == REAR_ANKLE and pose.kneel > 0.0:
			# Foreshorten the boot as it turns through the front view.
			joint.x *= lerpf(.6, 1.0, smoothstep(0, .14, absf(pose.kneel - KNEEL_BOOT_TURN)))
			joint.origin = pivot - joint.basis_xform(pivot)
		bones.append(joint if PARENTS[bone] < 0 else bones[PARENTS[bone]] * joint)
	if pose.hip_shift != Vector2.ZERO:
		for side in 2:
			var hip := REAR_HIP if side == 0 else LEAD_HIP
			var shift := Vector2(pose.hip_shift[side], 0) * PIXEL_SCALE
			var depth := pose.ground_depth[side] * PIXEL_SCALE
			var pivot := local(HIPS[side])
			var ankle := bones[hip + 2] * local(ANKLES[side])
			# Project the leg toward the contact point on the sloping street.
			# Keep the shoe rigid and let the shin and thigh share the change.
			var projection := Transform2D.IDENTITY
			projection.y.y += depth / (ankle.y - pivot.y)
			projection.origin = pivot + shift - projection * pivot
			bones[hip] = projection * bones[hip]
			bones[hip + 1] = projection * bones[hip + 1]
			bones[hip + 2].origin += shift + Vector2(0, depth)
	return bones

static func kneel_legs(pose: Pose, amount: float, toe: Vector2) -> void:
	if amount <= 0.0:
		return
	pose.kneel = amount
	pose.rear_profile = amount >= KNEEL_BOOT_TURN
	var shift := KNEEL_SHIFT * amount
	# Keep the front sole flat while the hips descend.
	pose.lead_leg = pose.lead_leg * (1.0 - amount) + walk_leg(1, -shift, 0.0)
	# Lift the heel as the knee folds, then land on the toe. Longer boots
	# need a little more roll to reach the same floor with the same shin.
	var thigh := -.49 * amount
	var knee: Vector2 = HIPS[0] + (KNEES[0] - HIPS[0]).rotated(thigh)
	var calf: Vector2 = ANKLES[0] - KNEES[0]
	var lift := (86.0 + .65 * (toe.x - KNEEL_TOE_DROP)) * sin(PI * amount)
	var ankle_y := lerpf(ANKLES[0].y, SOLE_Y - KNEEL_TOE_DROP, amount) - lift
	var turn := acos(clampf((ankle_y - shift.y - knee.y) / calf.length(), -1.0, 1.0)) - calf.angle() + PI / 2.0
	var pitch := PI / 2.0 - toe.angle() + acos(clampf(KNEEL_TOE_DROP / toe.length(), 0.0, 1.0))
	pose.rear_leg = pose.rear_leg * (1.0 - amount) + Vector3(thigh, turn - thigh, pitch * amount - turn)

static func walk_leg(side: int, offset: Vector2, foot_angle: float) -> Vector3:
	var thigh: Vector2 = KNEES[side] - HIPS[side]
	var calf: Vector2 = ANKLES[side] - KNEES[side]
	var target: Vector2 = ANKLES[side] - HIPS[side] + offset
	var longest := thigh.length() + calf.length() - 1.0
	# Shorten an overlong stride horizontally so the planted foot stays at floor level.
	var horizontal_room := sqrt(maxf(0.0, longest * longest - target.y * target.y))
	target.x = clampf(target.x, -horizontal_room, horizontal_room)
	return _solve_chain(thigh, calf, target, foot_angle)

# In the painted fighting stance the far knee faces outwards. Walking
# uses a forward bend on both legs and a little less foreshortening.
static func street_leg(side: int, offset: Vector2, pitch: float) -> Vector3:
	var thigh: Vector2 = KNEES[side] - HIPS[side]
	var calf: Vector2 = ANKLES[side] - KNEES[side]
	var target: Vector2 = ANKLES[side] - HIPS[side] + offset
	return _solve_chain(thigh, calf, target, pitch, true)

# Pose the knees in profile, then account for the ground plane in transforms().
# The two painted legs have different lengths, so use the same amount of flex
# on each side instead of making the longer one walk in a permanent crouch.
static func pedestrian_leg(pose: Pose, side: int, ankle: Vector2, flex: float, pitch: float) -> Vector3:
	# The pelvis turns a little with the reaching thigh.
	var hip := lerpf(447.0 if side == 0 else 506.0, ankle.x, .245)
	pose.hip_shift[side] = hip - HIPS[side].x
	var length: float = HIPS[side].distance_to(KNEES[side]) + KNEES[side].distance_to(ANKLES[side])
	var dx := clampf(ankle.x - hip, -290, 290)
	var dy := sqrt(pow(length - flex, 2) - dx * dx)
	pose.ground_depth[side] = ankle.y - HIPS[side].y - dy
	return street_leg(side, HIPS[side] + Vector2(dx, dy) - ANKLES[side], pitch)

static func aim_weapon_arm(wrist: Vector2, weapon_angle: float) -> Vector3:
	var shoulder: Vector2 = PIVOTS[WEAPON_SHOULDER]
	var elbow: Vector2 = PIVOTS[WEAPON_ELBOW]
	return _solve_chain(elbow - shoulder, PIVOTS[WEAPON_WRIST] - elbow, wrist - shoulder, weapon_angle)

# Solve two joints toward the target while preserving the painted bend direction.
# The last rotation makes the wrist or foot land at the requested angle.
static func _solve_chain(upper: Vector2, lower: Vector2, target: Vector2, end_angle: float, forward_knee: bool = false) -> Vector3:
	var length_a := upper.length()
	var length_b := lower.length()
	var reach := clampf(target.length(), absf(length_a - length_b) + 1.0, length_a + length_b - 1.0)
	var bend := 1.0 if forward_knee else signf(upper.angle_to(lower))
	var first := target.angle() - bend * acos(clampf(
		(length_a * length_a + reach * reach - length_b * length_b) / (2.0 * length_a * reach), -1.0, 1.0)) - upper.angle()
	var second := bend * acos(clampf(
		(reach * reach - length_a * length_a - length_b * length_b) / (2.0 * length_a * length_b), -1.0, 1.0)) - upper.angle_to(lower)
	return Vector3(first, second, end_angle - first - second)

static func draw_skin(canvas: CanvasItem, bones: Array[Transform2D], skin: int, hair: int,
		firm_weapon_arm: bool = false, part: SkinPart = SkinPart.WHOLE, tint: Color = Color.WHITE,
		wearing_boots: bool = false, wearing_pants: bool = false, closed_helmet: bool = false,
		plated_arms: bool = false, rigid_feet: bool = false, cuffs: Array = [], walking: bool = false,
		wearing_chest: bool = false, holding_shield: bool = false, rear_profile: bool = false) -> Callable:
	if _points.is_empty():
		_build_mesh()
	var vertices := PackedVector2Array()
	vertices.resize(_points.size())
	var weapon_turns := PackedFloat32Array()
	if firm_weapon_arm:
		for bone in [WEAPON_SHOULDER, WEAPON_ELBOW, WEAPON_WRIST]:
			weapon_turns.append(angle_difference(bones[PARENTS[bone]].get_rotation(), bones[bone].get_rotation()))
	var bindings := _rigid_feet_bindings if rigid_feet else _bindings
	for index in _points.size():
		var point := _points[index]
		var binding := bindings[index]
		var joint := int(binding.y)
		if firm_weapon_arm and binding.z > 0.0 and binding.z < 1.0 and joint >= WEAPON_SHOULDER and joint <= WEAPON_WRIST:
			# Rotate blended vertices around the hinge so the bend doesn't pinch the painted arm.
			var pivot := local(PIVOTS[joint])
			point = pivot + (point - pivot).rotated(weapon_turns[joint - WEAPON_SHOULDER] * binding.z)
			vertices[index] = bones[int(binding.x)] * point
		else:
			vertices[index] = _deform(point, binding, bones)
	if wearing_chest and (wearing_pants or plated_arms):
		# Draw in the flared sides of the shirt beneath the breastplate.
		for index in _waist_vertices:
			var pixel := (_points[index] - ORIGIN) / PIXEL_SCALE
			var tuck := .30 * smoothstep(660, 790, pixel.y) if wearing_pants else 0.0
			if plated_arms:
				# Keep the loose shirt fold inside the metal breastplate.
				tuck += .16 * (1.0 - smoothstep(0, 99, absf(pixel.y - 635)))
			pixel.x = lerpf(pixel.x, 484, tuck)
			vertices[index] = _deform(local(pixel), bindings[index], bones)
	if wearing_boots and cuffs.size() == 2:
		for index in _ankle_vertices:
			var source := (_points[index] - ORIGIN) / PIXEL_SCALE
			var side := int(source.x >= 485)
			var cuff: Vector2 = cuffs[side]
			var center := 207.0 if side == 0 else 670.0
			var tucked := cuff.x + (source.x - center) * cuff.y / 110.0
			source.x = lerpf(source.x, tucked, smoothstep(1248, 1296, source.y))
			vertices[index] = _deform(local(source), bindings[index], bones)
	var indices := _street_indices if walking else _indices
	match part:
		SkinPart.BODY: indices = _body_indices
		SkinPart.HEAD_ONLY: indices = _head_indices
		SkinPart.WITHOUT_ARM: indices = _without_arm_indices
		SkinPart.ARM_ONLY: indices = _arm_indices
	var colors := _street_colors if walking else _vertex_colors
	if tint != Color.WHITE or wearing_boots or wearing_pants or closed_helmet or plated_arms or holding_shield or rear_profile:
		colors = colors.duplicate()
	# The articulated pieces supply the arm silhouettes, including the
	# closed gauntlet. Only an empty off hand needs the painted fist.
	if plated_arms:
		for index in _sleeve_vertices:
			colors[index] = Color.TRANSPARENT
		if not holding_shield:
			# Tuck the base of the hand inside the narrow part of the
			# bracer. Leave the fist below the wrist at its painted width.
			for index in _off_wrist_vertices:
				var pixel := (_points[index] - ORIGIN) / PIXEL_SCALE
				var tuck := 1.0 - smoothstep(712, PIVOTS[OFF_WRIST].y, pixel.y)
				pixel.x = lerpf(pixel.x, 182, .50 * tuck)
				vertices[index] = _deform(local(pixel), bindings[index], bones)
	if holding_shield:
		for index in _off_hand_vertices:
			colors[index] = Color.TRANSPARENT
	if tint != Color.WHITE:
		for index in colors.size():
			colors[index] *= tint
	if wearing_boots or rear_profile:
		for index in _starter_shoe_vertices:
			if wearing_boots or _points[index].x < 0.0:
				colors[index] = Color(colors[index], 0.0)
	if wearing_pants:
		if wearing_chest:
			for index in _waist_vertices:
				var y := (_points[index].y - ORIGIN.y) / PIXEL_SCALE
				colors[index] = Color.TRANSPARENT if y >= 816 else tint.darkened(.48 * smoothstep(630, 790, y))
		if wearing_boots:
			for index in _ankle_vertices:
				colors[index] = Color(colors[index], 0.0)
		for index in _trouser_vertices:
			colors[index] = Color(colors[index], 0.0)
	if closed_helmet:
		for index in _covered_head_vertices:
			colors[index] = Color(colors[index], 0.0)
	var texture := _skin_texture(skin)
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, vertices, colors, _uv,
		PackedInt32Array(), PackedFloat32Array(), texture.get_rid())
	if (walking or rear_profile) and not wearing_boots:
		# The original near shoe points at the camera. Fit the profile shoe
		# to this ankle too, with its own UV seam across the cuff.
		var shoe := PackedVector2Array()
		var uv := PackedVector2Array()
		for corner in [Vector2(590, 1362), Vector2(914, 1362), Vector2(914, 1536), Vector2(590, 1536)]:
			shoe.append(bones[REAR_ANKLE] * local(corner - ANKLES[1] + ANKLES[0]))
			uv.append(corner / texture.get_size())
		canvas.draw_polygon(shoe, PackedColorArray([tint]), uv, texture)
	if hair > 0 and not closed_helmet and part != SkinPart.BODY and part != SkinPart.ARM_ONLY:
		var hair_texture := _hair_texture(hair)
		RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), _head_indices, vertices,
			colors, _hair_uv, PackedInt32Array(), PackedFloat32Array(), hair_texture.get_rid())

	# Reuse the posed mesh for the near arm after the town walker is dressed.
	if walking:
		return func() -> void:
			RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), _street_arm, vertices,
				colors, _uv, PackedInt32Array(), PackedFloat32Array(), texture.get_rid())
	return Callable()

# A closed helm replaces the head. Sample just the painted eye and cheek
# through its slit, in head space, with the same complexion as the body.
# The visor stores center X/Y, slope and aperture height in base sprite pixels.
static func draw_visor(canvas: CanvasItem, visor: Vector4, skin: int, tint: Color, blink: float, barred: bool) -> void:
	var texture := _skin_texture(skin)
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var center := Vector2(visor.x, visor.y)
	var columns := [-10.0, -6.0, 0.0, 6.0, 9.0] if barred else [-30.0, -15.0, 0.0, 13.0, 26.0]
	for x in columns:
		var shade := 1.0 - smoothstep(6, 25, absf(x))
		for level in [-.5, 0.0, .5]:
			var delta := Vector2(x, x * visor.z + level * visor.w)
			vertices.append(local(center + delta))
			uv.append((Vector2(560, 144) + delta) / texture.get_size())
			var light := .92 if level == 0 else (.08 if level < 0 else .38)
			colors.append(Color(tint.darkened(1.0 - light * shade), tint.a * shade))
		var i := vertices.size() - 6
		if i >= 0:
			indices.append_array([i, i + 3, i + 1, i + 1, i + 3, i + 4, i + 1, i + 4, i + 2, i + 2, i + 4, i + 5])
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, vertices, colors,
		uv, PackedInt32Array(), PackedFloat32Array(), texture.get_rid())
	if blink > 0:
		canvas.draw_line(local(center - Vector2(10, 1)), local(center + Vector2(10, 1)),
			Color("#251713") * tint, 6.0 * blink, true)

static func bend_torso(point: Vector2, bones: Array[Transform2D]) -> Vector2:
	var y := (point.y - ORIGIN.y) / PIXEL_SCALE
	return _deform(point, _torso_binding(y), bones)

static func _torso_binding(y: float) -> Vector3:
	return Vector3(SPINE, PELVIS, clampf(inverse_lerp(594, 808, y), 0, 1))

static func armor_knee_blend(bones: Array[Transform2D], side: int, width: float) -> float:
	# Spread a deep bend across enough fabric to keep the compressed side
	# of a plate from folding over itself.
	var hip := REAR_HIP if side == 0 else LEAD_HIP
	var bend := absf(angle_difference(bones[hip].get_rotation(), bones[hip + 1].get_rotation()))
	return maxf(width, minf(116, bend * 135.0))

static func bend_armor(point: Vector2, bones: Array[Transform2D], side: int, rigid_feet: bool, knee_blend: float) -> Vector2:
	var pixel := (point - ORIGIN) / PIXEL_SCALE
	var hip := REAR_HIP if side == 0 else LEAD_HIP
	if pixel.y < 1030:
		return _deform(point, Vector3(PELVIS, hip, clampf(inverse_lerp(846, 1040, pixel.y), 0, 1)), bones)
	if pixel.y < 1250:
		var weight := clampf(.5 + (pixel.y - KNEES[side].y - 2) / (2 * knee_blend), 0, 1)
		return _deform(point, Vector3(hip, hip + 1, weight), bones)
	var binding := _leg_binding(pixel, side)
	return _deform(point, _rigid_foot_binding(pixel.y, binding) if rigid_feet else binding, bones)

static func _rigid_foot_binding(source_y: float, binding: Vector3) -> Vector3:
	var ankle := int(binding.y)
	if ankle == REAR_ANKLE or ankle == LEAD_ANKLE:
		# Blend across the lower shin and leave the shape of the shoe attached to the ankle.
		var y: float = PIVOTS[ankle].y
		return Vector3(binding.x, binding.y, smoothstep(y - 72.0, y, source_y))
	return binding

static func _deform(point: Vector2, binding: Vector3, bones: Array[Transform2D]) -> Vector2:
	var first := bones[int(binding.x)] * point
	if binding.z <= 0.0:
		return first
	return first.lerp(bones[int(binding.y)] * point, binding.z)

static func _build_mesh() -> void:
	_sprite = load(SPRITE_PATH)
	var extent := _sprite.get_size()
	var image := _sprite.get_image()
	var rows := floori(extent.y / ROW_HEIGHT) + 1
	var strips := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	for strip in 3:
		var columns: int = [12, 19, 12][strip]
		var first_vertex := _points.size()
		for row in rows:
			var y := float(row * ROW_HEIGHT)
			var edges := [0.0, _cut_at(OFF_ARM_CUT, y), _cut_at(WEAPON_ARM_CUT, y), extent.x]
			for column in columns:
				var pixel := Vector2(lerpf(edges[strip], edges[strip + 1], float(column) / (columns - 1)), y)
				var binding := _skin_binding(pixel, strip, edges)
				if (strip == 2 and y >= 456 and y <= ARM_END) or (strip == 0 and y >= 408 and y <= 696):
					_sleeve_vertices.append(_points.size())
				if strip == 0 and y >= 696 and y < PIVOTS[OFF_WRIST].y:
					_off_wrist_vertices.append(_points.size())
				if strip == 0 and y >= 720 and y <= 912:
					_off_hand_vertices.append(_points.size())
				if y >= 1272 and y < BOOT_REPLACEMENT_LINE:
					_ankle_vertices.append(_points.size())
				if y >= BOOT_REPLACEMENT_LINE:
					_starter_shoe_vertices.append(_points.size())
				# The armor replaces the starter trousers. Keep the shirt under
				# the belt, the free hand at its side, and the unarmored ankles.
				if y >= 552 and y < 864 and (strip == 1 or (strip == 2 and y >= ARM_END)):
					_waist_vertices.append(_points.size())
				if y >= 864 and y <= 1296 and (strip != 0 or y > 912):
					_trouser_vertices.append(_points.size())
				_points.append(local(pixel))
				_uv.append(pixel / extent)
				var shade := .24 * smoothstep(912, 1060, y) if pixel.x >= 485 else 0.0
				_street_colors.append(Color.WHITE.darkened(shade))
				_hair_uv.append((pixel - Vector2(HAIR_BOUNDS.position)) / Vector2(HAIR_BOUNDS.size))
				_vertex_colors.append(Color.WHITE)
				_bindings.append(binding)
				_rigid_feet_bindings.append(_rigid_foot_binding(y, binding))
				var color := image.get_pixel(mini(int(pixel.x), image.get_width() - 1), mini(int(pixel.y), image.get_height() - 1))
				# Hide the head and trailing hair, preserving the neck and shirt under a closed helmet.
				if y <= 264 or (y <= 336 and pixel.x < 450 and color.r > color.b + .03):
					_covered_head_vertices.append(_points.size() - 1)
		for row in rows - 1:
			for column in columns - 1:
				var corner := first_vertex + row * columns + column
				var triangles := PackedInt32Array([corner, corner + 1, corner + columns,
					corner + 1, corner + columns + 1, corner + columns])
				_indices.append_array(triangles)
				# Keep the two legs on separate layers below the hem. The strip
				# bridging the gap in the arena stance folds over when feet pass.
				if strip == 0 and row * ROW_HEIGHT >= 480 and row * ROW_HEIGHT < 912:
					_street_arm.append_array(triangles)
				elif row * ROW_HEIGHT >= 960:
					var split := 485.0 / extent.x
					if _uv[corner + 1].x < split:
						if row * ROW_HEIGHT < BOOT_REPLACEMENT_LINE:
							strips[0].append_array(triangles)
					elif _uv[corner].x >= split:
						strips[2].append_array(triangles)
				else:
					strips[strip].append_array(triangles)
				if row * ROW_HEIGHT < NECK_CUT.y:
					_head_indices.append_array(triangles)
				else:
					_body_indices.append_array(triangles)
				if strip == 2 and row * ROW_HEIGHT >= ARM_CUT.y and row * ROW_HEIGHT < ARM_END:
					_arm_indices.append_array(triangles)
				else:
					_without_arm_indices.append_array(triangles)

	# In profile the free hand swings across the tunic and the far arm passes behind it.
	for strip in [2, 1, 0]:
		_street_indices.append_array(strips[strip])

static func _cut_at(cut: Array, y: float) -> float:
	for index in range(1, cut.size()):
		var end: Vector2 = cut[index]
		if y <= end.y:
			var start: Vector2 = cut[index - 1]
			return lerpf(start.x, end.x, inverse_lerp(start.y, end.y, y))
	return cut.back().x

static func _skin_binding(point: Vector2, strip: int, edges: Array) -> Vector3:
	var y := point.y
	var x := point.x
	if y < 298:
		return Vector3(HEAD, NECK, smoothstep(245.0, 298.0, y))
	if y < 358:
		return Vector3(NECK, SPINE, smoothstep(298.0, 352.0, y))
	# Keep the transparent row just below the fingertips on the wrist.
	# Otherwise the last triangles stretch all the way back to the tunic.
	if strip == 0 and y <= 912:
		if y < 554:
			var shoulder := maxf(smoothstep(0.0, 68.0, edges[1] - x), smoothstep(529.0, 554.0, y))
			var blend := smoothstep(356.0, 469.0, y) * shoulder
			return Vector3(SPINE, OFF_SHOULDER, blend)
		if y < 635:
			return Vector3(OFF_SHOULDER, OFF_ELBOW, smoothstep(554.0, 620.0, y))
		return Vector3(OFF_ELBOW, OFF_WRIST, smoothstep(722.0, 808.0, y))
	if strip == 2 and y < 746:
		if y < 585 and x < 705:
			var shoulder := maxf(smoothstep(0.0, 55.0, x - edges[2]), smoothstep(548.0, 585.0, y))
			return Vector3(SPINE, WEAPON_SHOULDER, smoothstep(412.0, 495.0, y) * shoulder)
		if x < 741:
			var elbow_progress := (point - PIVOTS[WEAPON_ELBOW]).dot(Vector2(.65, .76))
			return Vector3(WEAPON_SHOULDER, WEAPON_ELBOW, smoothstep(-12.0, 67.0, elbow_progress))
		return Vector3(WEAPON_ELBOW, WEAPON_WRIST, smoothstep(762.0, 832.0, x))
	if y < 827:
		return _torso_binding(y)
	return _leg_binding(point, int(x >= 485.0))

static func _leg_binding(point: Vector2, side: int, knee_blend: float = 60.0) -> Vector3:
	var hip_bone := REAR_HIP if side == 0 else LEAD_HIP
	var knee: Vector2 = KNEES[side]
	var ankle: Vector2 = ANKLES[side]
	if point.y < 1010:
		return Vector3(PELVIS, hip_bone, smoothstep(890.0, 1010.0, point.y))
	if point.y < 1250:
		return Vector3(hip_bone, hip_bone + 1, smoothstep(knee.y + 2.0 - knee_blend, knee.y + 2.0 + knee_blend, point.y))
	return Vector3(hip_bone + 1, hip_bone + 2, smoothstep(ankle.y - 45.0, ankle.y + 50.0, point.y))

static func _skin_texture(skin: int) -> Texture2D:
	if _sprite == null:
		_build_mesh()
	skin = clampi(skin, 0, Appearance.SKIN.size() - 1)
	if skin == 0:
		return _sprite
	if not _skin_textures.has(skin):
		if _base_pixels.is_empty():
			_collect_skin_pixels()
		var pixels := _base_pixels.duplicate()
		var shade: Color = Appearance.SKIN[skin].tint
		for index in _skin_offsets.size():
			var offset := _skin_offsets[index]
			var weight := _skin_weights[index]
			pixels[offset] = mini(255, roundi(pixels[offset] * lerpf(1.0, shade.r, weight)))
			pixels[offset + 1] = mini(255, roundi(pixels[offset + 1] * lerpf(1.0, shade.g, weight)))
			pixels[offset + 2] = mini(255, roundi(pixels[offset + 2] * lerpf(1.0, shade.b, weight)))
		var image := Image.create_from_data(_sprite.get_width(), _sprite.get_height(), false, Image.FORMAT_RGBA8, pixels)
		image.generate_mipmaps()
		_skin_textures[skin] = ImageTexture.create_from_image(image)
	return _skin_textures[skin]

static func _collect_skin_pixels() -> void:
	# Sample the source texture itself so tint coverage follows the painted seams through every pose.
	var image := _sprite.get_image()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	_base_pixels = image.get_data()
	var width := image.get_width()
	var eye := PackedVector2Array(EYE_WHITE)
	var teeth := PackedVector2Array(TEETH)
	for y in range(92, 400):
		for x in range(38, 310):
			var offset := 4 * (y * width + HAIR_BOUNDS.position.x + x)
			if _base_pixels[offset + 3] == 0:
				continue
			var point := Vector2(x, y)
			if not _head_skin_at(point):
				continue
			var warm: int = _base_pixels[offset] - _base_pixels[offset + 2]
			if warm <= 34 and (Geometry2D.is_point_in_polygon(point, eye) or Geometry2D.is_point_in_polygon(point, teeth)):
				continue
			_skin_offsets.append(offset)
			_skin_weights.append(1.0)
	for y in range(418, 910):
		_collect_skin_row(width, y, 110, ceili(_cut_at(OFF_ARM_CUT, y)))
	for y in range(485, ARM_END):
		_collect_skin_row(width, y, floori(_cut_at(WEAPON_ARM_CUT, y)), 955)
	# Below the hems, the muted starter shoes are screened out by the same warmth mask.
	for y in range(1359, 1438):
		_collect_skin_row(width, y, 128, 224)
		_collect_skin_row(width, y, 638, 768)

static func _collect_skin_row(width: int, y: int, left: int, right: int) -> void:
	for x in range(left, right):
		var offset := 4 * (y * width + x)
		if _base_pixels[offset + 3] == 0:
			continue
		var warmth: int = _base_pixels[offset] - _base_pixels[offset + 2]
		var weight := smoothstep(6.0, 30.0, warmth)
		if weight > 0.0:
			_skin_offsets.append(offset)
			_skin_weights.append(weight)

static func _head_skin_at(point: Vector2) -> bool:
	if _head_skin_regions.is_empty():
		for region in [HAIR_FACE, HAIR_EAR, NECK_SKIN]:
			# Cover antialiased skin pixels just beyond the painted seam.
			_head_skin_regions.append_array(Geometry2D.offset_polygon(PackedVector2Array(region), 2.0))
	for region in _head_skin_regions:
		if Geometry2D.is_point_in_polygon(point, region):
			return true
	return false

static func _hair_texture(hair: int) -> Texture2D:
	if _sprite == null:
		_build_mesh()
	hair = clampi(hair, 0, Appearance.HAIR.size() - 1)
	if not _hair_textures.has(hair):
		if _hair_pixels.is_empty():
			var crop := _sprite.get_image().get_region(HAIR_BOUNDS)
			crop.clear_mipmaps()
			crop.convert(Image.FORMAT_RGBA8)
			_hair_pixels = crop.get_data()
			for y in HAIR_BOUNDS.size.y:
				for x in HAIR_BOUNDS.size.x:
					var offset := 4 * (y * HAIR_BOUNDS.size.x + x)
					if _hair_pixels[offset + 3] == 0:
						continue
					var point := Vector2(x, y)
					if (x == 0 or y == 0 or x == HAIR_BOUNDS.size.x - 1 or y == HAIR_BOUNDS.size.y - 1
							or _head_skin_at(point)):
						_hair_pixels[offset + 3] = 0
						continue
					var warm: int = _hair_pixels[offset] - _hair_pixels[offset + 2]
					_hair_pixels[offset + 3] = roundi(_hair_pixels[offset + 3] * smoothstep(6.0, 38.0, warm))
		var pixels := _hair_pixels.duplicate()
		var tint: Color = Appearance.HAIR[hair].tint
		for offset in range(0, pixels.size(), 4):
			if pixels[offset + 3] == 0:
				continue
			pixels[offset] = mini(255, roundi(pixels[offset] * tint.r))
			pixels[offset + 1] = mini(255, roundi(pixels[offset + 1] * tint.g))
			pixels[offset + 2] = mini(255, roundi(pixels[offset + 2] * tint.b))
		var image := Image.create_from_data(HAIR_BOUNDS.size.x, HAIR_BOUNDS.size.y, false, Image.FORMAT_RGBA8, pixels)
		image.generate_mipmaps()
		_hair_textures[hair] = ImageTexture.create_from_image(image)
	return _hair_textures[hair]
