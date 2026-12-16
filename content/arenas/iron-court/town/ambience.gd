extends RefCounted
## Animation anchors measured on the 1536 x 1024 town painting.
const LAYOUT := {
	"watch": preload("res://content/arenas/iron-court/town/watch.gd"),
	"kind": "rain", "job": "lamplighter", "lamps": [Vector2(134, 315), Vector2(640, 455), Vector2(1126, 474)],
	"lightning": preload("res://content/arenas/iron-court/town/lightning.gd"),
	"castle": preload("res://content/arenas/iron-court/town/castle.gd"),
	# Each column gives x, top and hem inside the cloth. The stone and finials stay fixed.
	"billow": 1.6,
	"drapes": [
		# Three standards on the upper curtain wall.
		[Vector3(1038, 187, 228), Vector3(1042, 187, 238), Vector3(1047, 186, 249), Vector3(1052, 185, 237), Vector3(1056, 183, 225)],
		[Vector3(1231, 128, 181), Vector3(1237, 128, 194), Vector3(1244, 126, 205), Vector3(1250, 124, 190), Vector3(1255, 120, 175)],
		[Vector3(1456, 72, 125), Vector3(1462, 71, 137), Vector3(1471, 69, 148), Vector3(1477, 67, 134), Vector3(1481, 64, 122)],
		# Shop and gate banners.
		[Vector3(410, 342, 412), Vector3(418, 343, 424), Vector3(427, 344, 435), Vector3(435, 345, 424), Vector3(442, 346, 414)],
		[Vector3(1203, 385, 504), Vector3(1211, 384, 518), Vector3(1219, 382, 532), Vector3(1227, 381, 517), Vector3(1234, 380, 502)],
		[Vector3(1484, 353, 488), Vector3(1493, 351, 501), Vector3(1504, 349, 519), Vector3(1511, 348, 506), Vector3(1517, 346, 496)],
	],
	"chimney": Vector2(373, 199),
	"route": [Vector2(213, 707), Vector2(1125, 707)], "tint": Color("#bfc6d9"),
	"doors": [Rect2(47, 420, 344, 299), Rect2(416, 456, 280, 250), Rect2(786, 426, 311, 273), Rect2(1180, 350, 310, 360)],
}
