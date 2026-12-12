extends RefCounted

const DESIGN_SIZE := Vector2(1000, 331)
const BANNERS := [
	[Rect2(397, 67, 36, 89), 23],
	[Rect2(595, 67, 36, 88), 23],
	[Rect2(327, 49, 9, 40), 8],
	[Rect2(696, 49, 10, 40), 8],
]
const DRAPES := [
	[Vector3(135, 113, 116), Vector3(158, 120, 136), Vector3(186, 125, 145), Vector3(209, 126, 138), Vector3(224, 123, 127)],
	[Vector3(253, 126, 129), Vector3(274, 133, 145), Vector3(298, 136, 151), Vector3(324, 135, 145), Vector3(339, 132, 135)],
	[Vector3(688, 132, 135), Vector3(713, 136, 150), Vector3(739, 136, 151), Vector3(770, 128, 137), Vector3(777, 126, 129)],
]
const FLAMES := [
	Rect2(367, 151, 21, 22), Rect2(640, 151, 25, 22),
	Rect2(57, 54, 14, 17), Rect2(935, 58, 14, 18),
	Rect2(296, 96, 9, 13), Rect2(732, 95, 10, 13),
]
# Walkway endpoints follow the top of the parapet. Height is the part of a spectator visible above it.
const WALKWAYS := [
	[Vector2(150, 102), Vector2(222, 113), 7.0, Color("#363232")],
	[Vector2(793, 113), Vector2(881, 101), 8.0, Color("#303335")],
]
