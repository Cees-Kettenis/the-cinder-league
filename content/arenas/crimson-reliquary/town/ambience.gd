extends RefCounted
## Animation anchors measured on the 1536 x 1024 town painting.
const LAYOUT := {
	"player_x": 390.0,
	"kind": "embers", "job": "provisions", "lamps": [Vector2(427, 555), Vector2(634, 561)],
	"foundry": preload("res://content/arenas/crimson-reliquary/town/foundry.gd"),
	"fires": [Rect2(135, 607, 28, 56), Rect2(707, 673, 57, 19)],
	"braziers": [Rect2(1202, 559, 29, 34), Rect2(1497, 552, 32, 36),
		Rect2(1197, 212, 41, 47), Rect2(1487, 164, 39, 42)],
	"pennants": [[Vector2(520, 281), Vector2(446, 314)], [Vector2(1023, 351), Vector2(948, 386)],
		[Vector2(858, 392), Vector2(833, 409)], [Vector2(936, 399), Vector2(927, 404)],
		[Vector2(1273, 127), Vector2(1242, 148)], [Vector2(1345, 58), Vector2(1266, 101)]],
	"drapes": [
		[Vector3(220, 426, 508), Vector3(232, 427, 526), Vector3(238, 428, 539), Vector3(246, 429, 522), Vector3(254, 430, 507)],
		[Vector3(1116, 487, 567), Vector3(1127, 486, 581), Vector3(1138, 486, 592), Vector3(1147, 485, 577), Vector3(1155, 484, 562)],
		[Vector3(1197, 343, 473), Vector3(1208, 344, 499), Vector3(1214, 343, 513), Vector3(1222, 343, 495), Vector3(1229, 342, 470)],
		[Vector3(1484, 265, 452), Vector3(1497, 261, 480), Vector3(1505, 259, 497), Vector3(1515, 257, 474), Vector3(1531, 256, 434)],
		[Vector3(453, 492, 529), Vector3(502, 510, 540), Vector3(560, 517, 550), Vector3(612, 509, 538)],
	],
	"route": [Vector2(727, 735), Vector2(214, 742)], "tint": Color("#e3a47b"),
	"doors": [Rect2(32, 417, 331, 286), Rect2(412, 443, 276, 261), Rect2(852, 430, 286, 274), Rect2(1260, 350, 231, 355)],
}
