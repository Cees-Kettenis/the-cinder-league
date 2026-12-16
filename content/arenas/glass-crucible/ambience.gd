extends RefCounted

const DESIGN_SIZE := Vector2(1000, 563)
# The view through the town gate, measured on the 1536 x 1024 square.
const GATE := {
	"projection": Rect2(1230.5, 461, 295, 225),
	"haze": Color("#f8bed0", 0.14),
	"fade": Vector2(654.5, 662),
	"opening": [
		Vector2(1298, 532), Vector2(1303, 512), Vector2(1314, 493), Vector2(1327, 478),
		Vector2(1345, 468), Vector2(1366, 462), Vector2(1387, 461), Vector2(1406, 464),
		Vector2(1427, 472), Vector2(1444, 488), Vector2(1455, 509), Vector2(1459, 534),
		Vector2(1456, 628), Vector2(1454, 655), Vector2(1454, 662), Vector2(1312, 662),
		Vector2(1312, 655), Vector2(1309, 599), Vector2(1299, 594),
	],
}

const BANNERS := [
	[Rect2(351, 173, 47, 122), 30],
	[Rect2(602, 173, 47, 122), 30],
	[Rect2(118, 160, 15, 65), 11],
	[Rect2(866, 160, 15, 65), 11],
]
const FLAMES := [Rect2(307, 259, 41, 57), Rect2(651, 258, 46, 58)]
# Center, size, and color of each painted lantern's glow.
const LIGHTS := [
	[Vector2(48, 125), Vector2(39, 55), Color("#e674ff")],
	[Vector2(260, 126), Vector2(46, 62), Color("#e674ff")],
	[Vector2(739, 126), Vector2(46, 62), Color("#e674ff")],
	[Vector2(952, 125), Vector2(39, 55), Color("#e674ff")],
]
const WALKWAYS := [
	[Vector2(150, 164), Vector2(224, 171), 11.0, Color("#33242a")],
	[Vector2(798, 102), Vector2(838, 94), 8.0, Color("#342638")],
	[Vector2(685, 175), Vector2(716, 171), 9.0, Color("#32252f")],
	[Vector2(798, 172), Vector2(854, 163), 10.0, Color("#352429")],
]
