extends RefCounted
## Animation anchors measured on the 1536 x 1024 town painting.
const LAYOUT := {
	"wards": preload("res://content/arenas/glass-crucible/town/wards.gd"),
	"workers": preload("res://content/arenas/glass-crucible/town/workshops.gd"),
	"kind": "wards", "job": "wardkeeper", "lamps": [Vector2(472, 461), Vector2(801, 488), Vector2(1151, 491)],
	"fires": [Rect2(141, 565, 67, 63), Rect2(1220, 596, 53, 49), Rect2(1474, 596, 53, 49)],
	"banners": [[Rect2(1192, 396, 51, 191), -16], [Rect2(401, 455, 31, 116), -10]],
	"ward_lights": [Vector2(552, 50), Vector2(599, 30), Vector2(636, 85), Vector2(722, 110),
		Vector2(806, 152), Vector2(874, 191), Vector2(968, 194), Vector2(1048, 232),
		Vector2(1100, 265), Vector2(1142, 247), Vector2(1184, 265), Vector2(1232, 264),
		Vector2(1274, 247), Vector2(1316, 244), Vector2(1374, 218), Vector2(1453, 209)],
	"glass": [Rect2(615, 14, 42, 119), Rect2(678, 59, 90, 98), Rect2(846, 135, 56, 92)],
	"smoke": [Vector2(485, 16)],
	"route": [Vector2(674, 732), Vector2(1365, 736)], "tint": Color("#ccabd8"),
	"doors": [Rect2(70, 389, 309, 296), Rect2(460, 435, 312, 263), Rect2(812, 425, 316, 263), Rect2(1239, 367, 256, 326)],
}
