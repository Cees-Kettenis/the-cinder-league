extends RefCounted
## Animation anchors measured on the 1536 x 1024 town painting.
const LAYOUT := {
	"bastion": preload("res://content/arenas/suncrest-bastion/town/bastion.gd"),
	"kind": "fountain", "job": "gardener", "lamps": [Vector2(367, 553), Vector2(972, 566)],
	"fires": [Rect2(142, 569, 44, 51)],
	"braziers": [Rect2(1234, 564, 29, 29), Rect2(1475, 554, 33, 33)],
	"drapes": [
		[Vector3(59, 464, 546), Vector3(68, 465, 554), Vector3(76, 466, 559), Vector3(90, 467, 548)],
		[Vector3(237, 284, 332), Vector3(243, 286, 346), Vector3(248, 288, 355), Vector3(256, 290, 338)],
		[Vector3(1219, 395, 516), Vector3(1227, 393, 534), Vector3(1236, 393, 547), Vector3(1244, 391, 532), Vector3(1250, 391, 516)],
		[Vector3(1478, 381, 497), Vector3(1489, 381, 522), Vector3(1500, 381, 537), Vector3(1510, 381, 516), Vector3(1519, 381, 495)],
	],
	"falls": [[Vector2(750, 548), Vector2(737, 583)], [Vector2(817, 549), Vector2(827, 583)], [Vector2(715, 586), Vector2(700, 640)], [Vector2(650, 644), Vector2(647, 681)], [Vector2(921, 644), Vector2(927, 681)], [Vector2(852, 586), Vector2(863, 640)],
		[Vector2(766, 267), Vector2(776, 337)], [Vector2(782, 268), Vector2(790, 337)]],
	"smoke": [Vector2(101, 288)],
	"route": [Vector2(1352, 774), Vector2(367, 774)], "tint": Color("#fcdda5"),
	"doors": [Rect2(37, 394, 322, 302), Rect2(410, 437, 294, 247), Rect2(863, 419, 308, 272), Rect2(1244, 352, 255, 325)],
}
