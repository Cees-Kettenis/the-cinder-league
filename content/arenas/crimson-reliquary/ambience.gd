extends RefCounted

const DESIGN_SIZE := Vector2(1000, 563)
# The view through the town gate, measured on the 1536 x 1024 square.
const GATE := {
	# The narrow gaps above the teeth and beside the right door also face the red vault.
	"grille": [
		[Vector2(1319, 503.5), Vector2(1330.5, 494.5), Vector2(1330.5, 503)],
		[Vector2(1338, 493), Vector2(1340.5, 491), Vector2(1349, 489.5), Vector2(1349, 502.5), Vector2(1338, 503)],
		[Vector2(1356.5, 488.5), Vector2(1362.5, 488.5), Vector2(1368.5, 491.5), Vector2(1368.5, 501.5), Vector2(1356.5, 502)],
		[Vector2(1375.5, 492), Vector2(1386.5, 488.5), Vector2(1386.5, 500), Vector2(1375.5, 500.5)],
		[Vector2(1394, 485), Vector2(1405.5, 484.5), Vector2(1406, 499), Vector2(1394, 500)],
		[Vector2(1413, 485.5), Vector2(1425.5, 492.5), Vector2(1425.5, 498), Vector2(1413, 498.5)],
		[Vector2(1432.5, 477.5), Vector2(1439.5, 479.5), Vector2(1444, 483), Vector2(1444, 490), Vector2(1432.5, 484.5)],
		[Vector2(1458, 487.5), Vector2(1460, 490.5), Vector2(1460, 497), Vector2(1458, 496)],
		[Vector2(1458, 521), Vector2(1461, 522), Vector2(1461.5, 543.5), Vector2(1458.5, 545.5)],
		[Vector2(1459, 551), Vector2(1462, 552), Vector2(1462.5, 609.5), Vector2(1460, 607.5)],
	],
	"projection": Rect2(1261, 516, 241, 176.5),
	"haze": Color("#ff713b", 0.12),
	"fade": Vector2(655.5, 675),
	"opening": [
		Vector2(1314, 527.5), Vector2(1318, 509.5), Vector2(1331.5, 509), Vector2(1332.5, 521),
		Vector2(1334, 527), Vector2(1336.5, 517.5), Vector2(1337, 508.5), Vector2(1351, 507.5),
		Vector2(1351.5, 519.5), Vector2(1353, 526.5), Vector2(1355.5, 517), Vector2(1356, 507),
		Vector2(1369.5, 506.5), Vector2(1370, 517.5), Vector2(1372, 525.5), Vector2(1374.5, 516),
		Vector2(1375, 506), Vector2(1388.5, 505), Vector2(1389, 517.5), Vector2(1391, 524.5),
		Vector2(1393.5, 515), Vector2(1394, 504.5), Vector2(1407.5, 504), Vector2(1408, 516),
		Vector2(1410, 523.5), Vector2(1412, 514), Vector2(1412.5, 503.5), Vector2(1427, 503),
		Vector2(1427, 515), Vector2(1429.5, 523), Vector2(1432, 513), Vector2(1432.5, 502.5),
		Vector2(1445, 502), Vector2(1448.5, 518.5), Vector2(1450.5, 624), Vector2(1445.5, 634),
		Vector2(1445, 639), Vector2(1442.5, 634), Vector2(1441.5, 617), Vector2(1439, 596),
		Vector2(1437.5, 593.5), Vector2(1436.5, 601), Vector2(1437, 611), Vector2(1438.5, 615),
		Vector2(1440.5, 657), Vector2(1422, 657.5), Vector2(1418.5, 678), Vector2(1354.5, 678),
		Vector2(1353, 657.5), Vector2(1329.5, 656), Vector2(1327, 638.5), Vector2(1315.5, 633.5),
	],
}

const BANNERS := [
	[Rect2(195, 104, 71, 257), -90],
	[Rect2(738, 104, 71, 257), -90],
]
const FLAMES := [Rect2(112, 233, 64, 64), Rect2(821, 233, 68, 64)]
const LIGHTS := [
	[Vector2(500, 164), Vector2(176, 124), Color("#c63a3a")],
	[Vector2(22, 317), Vector2(48, 95), Color("#d23a3e")],
	[Vector2(978, 316), Vector2(48, 95), Color("#d23a3e")],
]
const WALKWAYS := [
	[Vector2(104, 183), Vector2(168, 190), 11.0, Color("#29191f")],
	[Vector2(835, 191), Vector2(900, 182), 11.0, Color("#27181d")],
]
const SMOKE := [Vector2(143, 275), Vector2(855, 275)]
