extends RefCounted

const Rig = preload("res://game/combat/fighter_rig.gd")
# This set joins the seeded pool of rival looks at this player level. Armor stats come from the rival loadout.
const RIVAL_LEVEL := 13
const RIVAL_ORDER := 5

const PARTS := {
	"chest": {
		"bracer_lip": [749, 317, 686, 475, 23],
		"glove_cuff": Vector2(69, 559),
		"glove_lip": [455, 687, 12, 47, 65, 77, 84, 86, 83, 76, 61],
		"wrist": Vector4(171, 755, 0.18, 1.2),
		"texture": "res://content/gear/armor/verdant/chest.webp",
		"offset": Vector2(-212.000, -291.333),
		"size": Vector2(375.333, 403.333),
		# Map the sleeve and plate textures onto shoulder, elbow, and wrist joints.
		"weapon_arm": [
			{"joint": Rig.WEAPON_SHOULDER, "under_pauldron": true, "texture": "res://content/gear/armor/verdant/upper-arm.webp",
				"fit": Transform2D(Vector2(0.165187, -0.004587), Vector2(0.019690, 0.105174), Vector2(57.558667, -711.313333))},
			{"joint": Rig.WEAPON_ELBOW, "texture": "res://content/gear/armor/verdant/forearm.webp",
				"fit": Transform2D(Vector2(0.190782, -0.044229), Vector2(-0.048989, 0.263995), Vector2(77.248667, -672.746667))},
			{"joint": Rig.WEAPON_WRIST, "texture": "res://content/gear/armor/verdant/gauntlet.webp", "trim_top": 10},
		],
	},
	"helmet": {
		"texture": "res://content/gear/armor/verdant/helmet.webp",
		"offset": Vector2(-119, -200),
		"size": Vector2(247, 249),
		"closed": true,
		"visor": Vector4(579, 117, 0.22, 16),
	},
	"pants": {
		"tucked_shins": [Vector3(18, 142, 650), Vector3(458, 607, 650)],
		"waist": [12, 22, 34, 41, 41, 28, 26, 31, 15],
		"texture": "res://content/gear/armor/verdant/pants.webp",
		# Sections map armor pixel rows onto the leg pose so the armor bends with the fighter.
		"mesh": [
			{"leg": 0, "rows": [
				[Vector3(213, 373, 10), Vector3(286, 484, 796)],
				[Vector3(202, 373, 62), Vector3(267, 484, 846)],
				[Vector3(168, 373, 126), Vector3(263, 484, 894)],
				[Vector3(126, 373, 191), Vector3(250, 484, 932)],
				[Vector3(113, 373, 245), Vector3(231, 484, 974)],
				[Vector3(107, 346, 311), Vector3(223, 453, 1022)],
				[Vector3(78, 304, 377), Vector3(191, 414, 1075)],
				[Vector3(79, 262, 449), Vector3(161, 378, 1130)],
				[Vector3(37, 223, 526), Vector3(153, 353, 1188)],
				[Vector3(18, 189, 606), Vector3(146, 318, 1243)],
				[Vector3(8, 126, 685), Vector3(140, 258, 1304)],
				[Vector3(8, 100, 754), Vector3(138, 245, 1362)],
			], "joined_rows": 5},
			{"leg": 1, "rows": [
				[Vector3(373, 518, 10), Vector3(484, 687, 796)],
				[Vector3(373, 532, 62), Vector3(484, 711, 846)],
				[Vector3(373, 566, 126), Vector3(484, 714, 894)],
				[Vector3(373, 595, 191), Vector3(484, 724, 932)],
				[Vector3(373, 608, 245), Vector3(484, 737, 974)],
				[Vector3(375, 608, 311), Vector3(503, 748, 1022)],
				[Vector3(411, 619, 377), Vector3(535, 745, 1075)],
				[Vector3(434, 614, 449), Vector3(529, 747, 1130)],
				[Vector3(413, 619, 526), Vector3(551, 763, 1188)],
				[Vector3(451, 614, 606), Vector3(573, 739, 1243)],
				[Vector3(476, 615, 685), Vector3(609, 739, 1304)],
				[Vector3(498, 615, 754), Vector3(619, 735, 1362)],
			], "joined_rows": 5},
		],
	},
	"shield": {
		"texture": "res://content/gear/armor/verdant/shield.webp",
		"size": Vector2(283, 374),
	},
	"shoes": {
		"openings": [
			{"span": Vector2(16, 120), "lip": [7, 23, 31, 40, 30]},
			{"span": Vector2(466, 594), "lip": [14, 19, 26, 35, 20]},
		],
		"texture": "res://content/gear/armor/verdant/shoes.webp",
		"mesh": [
			{"leg": 0, "rows": [
				[Vector3(0, 147, 3), Vector3(112, 264, 1277)],
				[Vector3(0, 147, 65), Vector3(112, 264, 1339)],
				[Vector3(0, 147, 125), Vector3(112, 264, 1400)],
				[Vector3(0, 147, 176), Vector3(112, 264, 1452)],
				[Vector3(0, 147, 234), Vector3(112, 264, 1511)],
			], "joined_rows": 0},
			{"leg": 1, "rows": [
				[Vector3(450, 768, 2), Vector3(612, 875, 1288)],
				[Vector3(450, 768, 57), Vector3(612, 875, 1338)],
				[Vector3(450, 768, 119), Vector3(612, 875, 1395)],
				[Vector3(450, 768, 172), Vector3(612, 875, 1443)],
				[Vector3(450, 768, 232), Vector3(612, 875, 1497)],
			], "joined_rows": 0},
		],
	},
}
