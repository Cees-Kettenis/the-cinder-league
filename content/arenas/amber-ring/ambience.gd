extends RefCounted

# All anchors are measured on the painting resized to 1000px wide.
const DESIGN_SIZE := Vector2(1000, 331)
# The view through the town gate, measured on the 1536 x 1024 square.
const GATE := {
	"projection": Rect2(1223.5, 438.5, 402, 174),
	"haze": Color("#ffdfa4", 0.15),
	"fade": Vector2(568.5, 590),
	"opening": [
		Vector2(1342.5, 471), Vector2(1349.5, 458.5), Vector2(1357.5, 448.5), Vector2(1360, 455.5),
		Vector2(1362.5, 451.5), Vector2(1363.5, 444), Vector2(1372, 443.5), Vector2(1373, 449.5),
		Vector2(1375, 454.5), Vector2(1378, 448), Vector2(1379, 442.5), Vector2(1388.5, 442),
		Vector2(1389, 447.5), Vector2(1391.5, 452.5), Vector2(1394.5, 446), Vector2(1394.5, 440.5),
		Vector2(1403, 440), Vector2(1404, 447), Vector2(1406, 451.5), Vector2(1409.5, 444.5),
		Vector2(1410.5, 439), Vector2(1419, 443), Vector2(1420.5, 448.5), Vector2(1423, 450),
		Vector2(1424.5, 446.5), Vector2(1432.5, 456), Vector2(1438, 468.5), Vector2(1439.5, 587.5),
		Vector2(1344.5, 591),
	],
}

const BANNERS := [[Rect2(352, 56, 26, 53), -13], [Rect2(428, 67, 21, 47), -10]]
const DRAPES := [
	[Vector3(32, 27, 44), Vector3(97, 27, 54), Vector3(168, 5, 57), Vector3(219, 7, 38), Vector3(240, 17, 23)],
	[Vector3(175, 59, 63), Vector3(222, 43, 71), Vector3(262, 31, 69), Vector3(300, 37, 55), Vector3(321, 37, 40)],
]
