extends RefCounted
## Animation anchors measured on the 1536 x 1024 town painting.
const LAYOUT := {
	"kind": "water", "job": "archivist", "lamps": [Vector2(153, 493), Vector2(945, 516), Vector2(706, 600), Vector2(1189, 599)],
	# Anchor the forge behind the coals and stop each brazier at its inner lip.
	"fires": [Rect2(173, 518, 50, 36)],
	"braziers": [Rect2(1227, 484, 35, 44), Rect2(1451, 482, 35, 44)],
	"banners": [[Rect2(308, 371, 48, 133), -32], [Rect2(553, 405, 41, 101), -17],
		[Rect2(1167, 268, 65, 234), -66], [Rect2(1450, 256, 66, 235), -65]],
	"drapes": [
		[Vector3(12, 331, 370), Vector3(26, 335, 374), Vector3(44, 340, 377)],
		[Vector3(325, 318, 357), Vector3(340, 325, 362), Vector3(353, 329, 365)],
		[Vector3(358, 331, 366), Vector3(371, 335, 369), Vector3(385, 334, 370)],
		[Vector3(404, 340, 381), Vector3(418, 348, 386), Vector3(434, 354, 390)],
		[Vector3(439, 354, 391), Vector3(452, 360, 395), Vector3(465, 363, 399)],
		[Vector3(474, 365, 401), Vector3(487, 368, 403), Vector3(499, 369, 402)],
		[Vector3(503, 368, 401), Vector3(518, 365, 399), Vector3(531, 361, 393)],
		[Vector3(584, 360, 389), Vector3(598, 357, 393), Vector3(611, 354, 390)],
	],
	"grove": preload("res://content/arenas/hollowroot-vault/town/hollowroot.gd"),
	"player_x": 397.0,
	"route": [Vector2(176, 708), Vector2(962, 705)], "tint": Color("#a4c9bc"),
	"doors": [Rect2(41, 406, 289, 244), Rect2(400, 449, 264, 204), Rect2(830, 423, 305, 240), Rect2(1215, 347, 288, 330)],
}
