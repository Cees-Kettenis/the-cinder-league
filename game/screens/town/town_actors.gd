extends RefCounted
## The shop counters are part of the painting. Draw the tradespeople,
## then restore the foreground silhouettes over their lower bodies.

const Rig = preload("res://game/combat/fighter_rig.gd")
const Town = preload("res://game/screens/town/town_ambience.gd")
const HAMMER = preload("res://game/screens/town/forge-hammer.webp")
const ANVIL := [
	Vector2(234, 667), Vector2(294, 659), Vector2(383, 666), Vector2(356, 683),
	Vector2(330, 690), Vector2(333, 713), Vector2(374, 737), Vector2(374, 803),
	Vector2(236, 803), Vector2(240, 732), Vector2(277, 713), Vector2(279, 689)]
const COUNTER := [Vector2(842, 614), Vector2(1042, 614), Vector2(1037, 674), Vector2(843, 677)]
const ARMORY := [Vector2(435, 618), Vector2(587, 618), Vector2(586, 691), Vector2(435, 694)]

static func _cover(stage: Control, texture: Texture2D, art: Rect2, contour: Array) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for point: Vector2 in contour:
		uv.append(point / Town.DESIGN_SIZE)
		points.append(art.position + point / Town.DESIGN_SIZE * art.size)
	stage.draw_polygon(points, PackedColorArray([Color.WHITE]), uv, texture)

static func draw(stage: Control, painting: Texture2D, art: Rect2, time: float, daylight: int) -> void:
	var scale := art.size.x / Town.DESIGN_SIZE.x
	if daylight != 3:
		_smith(stage, art.position, scale, time)
		_cover(stage, painting, art, ANVIL)
	var shift := fposmod(time + daylight * 7, 28)
	var magic := shift > 14
	var visit := fposmod(shift, 14)
	if visit > 8 or (not magic and daylight == 3):
		return
	var rise := smoothstep(0, 1.1, visit) * (1 - smoothstep(6.9, 8, visit))
	var at := Vector2(926, 658) if magic else Vector2(500, 673)
	var pose := Rig.Pose.new()
	pose.spine = .12 + .08 * sin(time * 2)
	pose.head = -.18 * sin(visit * 1.9)
	pose.weapon_arm = Vector3(.34, -.64, .04) * sin(visit * PI / 4)
	stage._avatar(art.position + scale * at, 127 * scale, {}, false, 1 if magic else 3,
		3 if magic else 1, pose, {}, 0, false, Rig.SkinPart.WHOLE, Color("#c2b7d9" if magic else "#ddbf9f", rise))
	_cover(stage, painting, art, COUNTER if magic else ARMORY)

static func _smith(stage: Control, origin: Vector2, scale: float, time: float) -> void:
	var clock := fposmod(time, Town.SMITH_PERIOD)
	var lift := 0.0
	var since := 10.0
	for beat in Town.SMITH_BEATS:
		var t: float = clock - beat
		lift += smoothstep(-.84, -.33, t) * (1 - smoothstep(-.28, 0, t))
		if t >= 0:
			since = minf(since, t)
	var pose := Rig.Pose.new()
	pose.spine = .13 - .17 * lift
	pose.head = .08 + .08 * lift
	pose.weapon_arm = Rig.aim_weapon_arm(Vector2(853, 657 - 229 * lift), -.62 * lift)
	var feet := origin + Vector2(380, 744) * scale
	stage._draw_fighter_shadow(feet, 177 * scale)
	var hand: Vector2 = stage._avatar(feet, 177 * scale, {}, true, 2, 1, pose, {}, 0,
		false, Rig.SkinPart.WHOLE, Color("#efc399")).hand
	# The flat face touches the work just above the lip of the anvil.
	var target := origin + Vector2(307, 658) * scale
	var heat := .46 + .54 * exp(-since * 3.0)
	stage.draw_line(target - Vector2(18, 0) * scale, target + Vector2(12, 0) * scale,
		Color("#89301e"), 4 * scale, true)
	stage.draw_line(target - Vector2(14, 1) * scale, target + Vector2(11, 1) * scale,
		Color("#ff7423").lerp(Color("#ffeda5"), heat), 2.4 * scale, true)
	var head := target - Vector2(0, 7) * scale
	var axis := Vector2.LEFT.rotated(lerp_angle((hand - head).angle(), 1.31, lift))
	head = hand + axis * lerpf(hand.distance_to(head), 30 * scale, lift)
	draw_hammer(stage, hand, head, false)
	if since < .38:
		for i in 12:
			var velocity := Vector2((i - 5.5) * 27, -76 - (i * 53 % 147))
			var spark := target + (velocity + Vector2.DOWN * 485 * since) * since * scale
			if spark.y < target.y:
				var tail := (velocity + Vector2.DOWN * 970 * since) * .018 * scale
				stage.draw_line(spark, spark + tail, Color("#ffce63", 1 - since / .38), 1.3 * scale, true)

# Both smiths use the same painted tool. Split the handle under the fingers so
# the grip stays behind the moving hand, including when the sprite is mirrored.
static func draw_hammer(canvas: CanvasItem, hand: Vector2, head: Vector2, facing_right: bool) -> void:
	var along := (hand - head) / 266
	var down := along.orthogonal() * (-1 if facing_right else 1)
	for section in [Rect2(5, 54, 270, 148), Rect2(347, 106, 35, 56)]:
		var points := PackedVector2Array()
		var uv := PackedVector2Array()
		for corner: Vector2 in [section.position, Vector2(section.end.x, section.position.y),
				section.end, Vector2(section.position.x, section.end.y)]:
			var offset := corner - Vector2(43, 134)
			points.append(head + along * offset.x + down * offset.y)
			uv.append(corner / HAMMER.get_size())
		canvas.draw_polygon(points, PackedColorArray([Color.WHITE]), uv, HAMMER)
