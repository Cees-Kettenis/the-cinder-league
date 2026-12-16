extends RefCounted

const DESIGN_SIZE := Vector2(2172, 724)
# The view through the town gate, measured on the 1536 x 1024 square.
const GATE := {
	"projection": Rect2(1159.5, 427.5, 421, 242),
	"haze": Color("#b1a5bf", 0.21),
	"fade": Vector2(628, 644.5),
	"opening": [
		Vector2(1308.5, 465), Vector2(1313.5, 453), Vector2(1318.5, 444.5), Vector2(1321, 453.5),
		Vector2(1323.5, 447), Vector2(1324.5, 438), Vector2(1334, 434.5), Vector2(1334.5, 445),
		Vector2(1337.5, 450.5), Vector2(1340.5, 441), Vector2(1340.5, 433.5), Vector2(1350, 433),
		Vector2(1350.5, 440.5), Vector2(1353, 449), Vector2(1356, 439.5), Vector2(1356, 432.5),
		Vector2(1365.5, 431.5), Vector2(1366, 439.5), Vector2(1368.5, 447), Vector2(1372, 438.5),
		Vector2(1372, 431), Vector2(1382, 430), Vector2(1383, 439.5), Vector2(1385.5, 446.5),
		Vector2(1389, 437), Vector2(1389, 429.5), Vector2(1399, 429), Vector2(1399.5, 438),
		Vector2(1402.5, 445.5), Vector2(1405.5, 437), Vector2(1405.5, 428.5), Vector2(1414, 431.5),
		Vector2(1415, 439.5), Vector2(1418, 447), Vector2(1421, 440), Vector2(1421.5, 432.5),
		Vector2(1429.5, 437), Vector2(1436, 446), Vector2(1437.5, 469.5), Vector2(1441, 601.5),
		Vector2(1442, 641), Vector2(1438.5, 641), Vector2(1437, 627.5), Vector2(1432.5, 621.5),
		Vector2(1430.5, 619.5), Vector2(1431, 614), Vector2(1428, 609.5), Vector2(1424, 614.5),
		Vector2(1423, 620), Vector2(1418.5, 623), Vector2(1418, 613.5), Vector2(1417, 609.5),
		Vector2(1415.5, 611.5), Vector2(1415.5, 615.5), Vector2(1416, 642), Vector2(1360.5, 642),
		Vector2(1358.5, 631), Vector2(1356, 630), Vector2(1354.5, 625), Vector2(1352, 624),
		Vector2(1350, 626), Vector2(1350, 630.5), Vector2(1346.5, 634), Vector2(1345.5, 642.5),
		Vector2(1344, 632), Vector2(1341.5, 628), Vector2(1341.5, 624.5), Vector2(1340, 622.5),
		Vector2(1337, 623), Vector2(1335.5, 628), Vector2(1333, 629), Vector2(1331.5, 638.5),
		Vector2(1330, 642.5), Vector2(1313.5, 642.5), Vector2(1312, 511.5), Vector2(1312.5, 466),
	],
}

const BANNERS := [
	[Rect2(862, 150, 79, 244), -76],
	[Rect2(1294, 150, 77, 244), -76],
	[Rect2(431, 47, 20, 112), 30],
	[Rect2(710, 106, 21, 93), 27],
	[Rect2(1511, 107, 21, 92), 27],
	[Rect2(1790, 48, 21, 111), 30],
]
# Follow the inside of each swag, keeping the stonework and pins fixed.
const DRAPES := [
	[Vector3(539, 9, 38), Vector3(610, 26, 61), Vector3(690, 43, 75), Vector3(762, 47, 64), Vector3(813, 40, 46)],
	[Vector3(307, 251, 257), Vector3(359, 269, 303), Vector3(411, 280, 323), Vector3(455, 276, 300), Vector3(478, 270, 274)],
	[Vector3(565, 280, 286), Vector3(612, 296, 327), Vector3(658, 305, 340), Vector3(707, 301, 321), Vector3(739, 292, 296)],
	[Vector3(1490, 293, 298), Vector3(1534, 301, 328), Vector3(1575, 304, 341), Vector3(1621, 294, 323), Vector3(1665, 279, 283)],
	[Vector3(1752, 273, 279), Vector3(1797, 282, 317), Vector3(1840, 280, 325), Vector3(1880, 271, 305), Vector3(1923, 253, 259)],
]
const FLAMES := [
	Rect2(805, 330, 51, 65), Rect2(1373, 331, 51, 64),
	Rect2(130, 127, 19, 28), Rect2(368, 186, 14, 18),
	Rect2(564, 199, 17, 24), Rect2(646, 215, 15, 20),
	Rect2(1572, 213, 17, 22), Rect2(1759, 192, 16, 22),
	Rect2(1886, 169, 17, 25), Rect2(2033, 141, 19, 26),
]
# Pools of light beneath the two gate braziers.
const LIGHTS := [
	[Vector2(832, 516), Vector2(126, 134), Color("#ff9d39")],
	[Vector2(1400, 516), Vector2(126, 134), Color("#ff9d39")],
]
const WALKWAYS := [
	[Vector2(324, 207), Vector2(486, 231), 19.0, Color("#382b38")],
	[Vector2(555, 235), Vector2(706, 253), 18.0, Color("#302637")],
	[Vector2(1495, 255), Vector2(1672, 233), 18.0, Color("#302637")],
	[Vector2(1746, 228), Vector2(1917, 201), 19.0, Color("#382b38")],
]
