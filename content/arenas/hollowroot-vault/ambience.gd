extends RefCounted

const DESIGN_SIZE := Vector2(1000, 563)
# The view through the town gate, measured on the 1536 x 1024 square.
const GATE := {
	"projection": Rect2(1156.5, 322.5, 402, 285),
	"haze": Color("#ecdbb4", 0.13),
	"fade": Vector2(534, 541.5),
	"opening": [
		Vector2(1267.5, 432.5), Vector2(1271.5, 410), Vector2(1278.5, 390.5), Vector2(1291, 371),
		Vector2(1306, 353), Vector2(1325, 336.5), Vector2(1341, 328), Vector2(1355.5, 323.5),
		Vector2(1367, 326), Vector2(1382, 333), Vector2(1398.5, 344), Vector2(1412, 356),
		Vector2(1426.5, 375.5), Vector2(1437, 397), Vector2(1445, 420.5), Vector2(1447.5, 435.5),
		Vector2(1450, 541), Vector2(1437.5, 542.5), Vector2(1436.5, 536), Vector2(1429, 536),
		Vector2(1425, 524), Vector2(1421.5, 536.5), Vector2(1415.5, 539), Vector2(1413, 549),
		Vector2(1395, 539.5), Vector2(1336.5, 538.5), Vector2(1314, 549), Vector2(1304, 545),
		Vector2(1301.5, 539.5), Vector2(1297, 539), Vector2(1293.5, 525), Vector2(1290, 538.5),
		Vector2(1283.5, 540), Vector2(1268, 534),
	],
}

# The small texture bends stay within fronds painted above the pools.
const FRONDS := [Rect2(130, 323, 22, 28), Rect2(814, 329, 26, 27)]
const LIGHTS := [
	[Vector2(47, 326), Vector2(32, 43), Color("#5fdab6")],
	[Vector2(163, 331), Vector2(52, 50), Color("#71ffd1")],
	[Vector2(331, 347), Vector2(33, 45), Color("#7aefd2")],
	[Vector2(632, 350), Vector2(34, 40), Color("#7aefd2")],
	[Vector2(862, 326), Vector2(52, 45), Color("#67f3c7")],
	[Vector2(959, 324), Vector2(33, 42), Color("#76e5c7")],
]
const DRIPS := [
	[Vector2(109, 253), Vector2(109, 367)],
	[Vector2(460, 247), Vector2(460, 360)],
	[Vector2(535, 225), Vector2(535, 353)],
	[Vector2(897, 256), Vector2(897, 370)],
]
