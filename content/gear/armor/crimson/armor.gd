extends RefCounted

const SUNCREST_ARM := preload("res://content/gear/armor/bastion/armor.gd").PARTS.chest.weapon_arm

const ITEMS := [
	{"id": "crimson_vow_helmet", "name": "Crimson Vow helmet", "kind": "armor", "slot": "helmet", "level": 19, "price": 103, "minimum": 17, "armor": 18, "tier": 5, "order": 54},
	{"id": "crimson_vow_pants", "name": "Crimson Vow greaves", "kind": "armor", "slot": "pants", "level": 19, "price": 106, "minimum": 17, "armor": 18, "tier": 5, "order": 55},
	{"id": "crimson_vow_chest", "name": "Crimson Vow plate", "kind": "armor", "slot": "chest", "level": 17, "price": 126, "minimum": 18, "armor": 24, "tier": 5, "order": 56},
	{"id": "crimson_vow_shield", "name": "Crimson Vow shield", "kind": "armor", "slot": "shield", "level": 17, "price": 112, "minimum": 18, "armor": 21, "tier": 5, "order": 57},
	{"id": "crimson_vow_shoes", "name": "Crimson Vow boots", "kind": "armor", "slot": "shoes", "level": 18, "price": 97, "minimum": 18, "armor": 17, "tier": 5, "order": 58},
]

const PARTS := {
	"chest": {
		"bracer_lip": [746, 325, 695, 478, 23],
		"glove_cuff": Vector2(81, 560),
		"glove_lip": [439, 679, 16, 60, 78, 90, 96, 99, 95, 85, 68],
		"wrist": Vector4(171, 757, 0.23, 1.2),
		"texture": "res://content/gear/armor/crimson/chest.webp",
		"offset": Vector2(-212.000, -291.333),
		"size": Vector2(375.333, 403.333),
		# The plates follow Suncrest's shoulder, elbow, and closed-fist templates.
		"weapon_arm": [
			{"joint": SUNCREST_ARM[0].joint, "under_pauldron": true, "fit": SUNCREST_ARM[0].fit, "texture": "res://content/gear/armor/crimson/upper-arm.webp"},
			{"joint": SUNCREST_ARM[1].joint, "fit": SUNCREST_ARM[1].fit, "texture": "res://content/gear/armor/crimson/forearm.webp"},
			{"joint": SUNCREST_ARM[2].joint, "texture": "res://content/gear/armor/crimson/gauntlet.webp"},
		],
	},
	"helmet": {
		"texture": "res://content/gear/armor/crimson/helmet.webp",
		# Seat the lower edge inside the raised collar.
		"offset": Vector2(-118, -203),
		"size": Vector2(232, 269),
		"closed": true,
		"visor": Vector4(574, 122, 0.18, 17),
	},
	"pants": {
		"tucked_shins": [Vector3(28, 117, 650), Vector3(519, 606, 650)],
		"waist": [8, 16, 25, 34, 42, 40, 36, 31, 14],
		"texture": "res://content/gear/armor/crimson/pants.webp",
		# Sections map armor pixel rows onto the leg pose so the armor bends with the fighter.
		"mesh": [
			{"leg": 0, "rows": [
				[Vector3(208, 330, 7), Vector3(286, 484, 796)],
				[Vector3(207, 330, 62), Vector3(267, 484, 846)],
				[Vector3(170, 330, 126), Vector3(263, 484, 894)],
				[Vector3(150, 330, 191), Vector3(250, 484, 932)],
				[Vector3(135, 330, 245), Vector3(231, 484, 974)],
				[Vector3(130, 288, 311), Vector3(223, 453, 1022)],
				[Vector3(108, 258, 377), Vector3(191, 414, 1075)],
				[Vector3(81, 215, 449), Vector3(161, 378, 1130)],
				[Vector3(46, 173, 526), Vector3(153, 353, 1188)],
				[Vector3(28, 159, 606), Vector3(146, 318, 1243)],
				[Vector3(18, 95, 685), Vector3(140, 258, 1304)],
				[Vector3(2, 78, 755), Vector3(138, 245, 1362)],
			], "joined_rows": 5},
			{"leg": 1, "rows": [
				[Vector3(330, 421, 7), Vector3(484, 687, 796)],
				[Vector3(330, 430, 62), Vector3(484, 711, 846)],
				[Vector3(330, 469, 126), Vector3(484, 714, 894)],
				[Vector3(330, 497, 191), Vector3(484, 724, 932)],
				[Vector3(330, 521, 245), Vector3(484, 737, 974)],
				[Vector3(349, 544, 311), Vector3(503, 748, 1022)],
				[Vector3(391, 586, 377), Vector3(535, 745, 1075)],
				[Vector3(451, 593, 449), Vector3(529, 747, 1130)],
				[Vector3(474, 593, 526), Vector3(551, 763, 1188)],
				[Vector3(466, 605, 606), Vector3(573, 739, 1243)],
				[Vector3(532, 616, 685), Vector3(609, 739, 1304)],
				[Vector3(538, 622, 755), Vector3(619, 735, 1362)],
			], "joined_rows": 5},
		],
	},
	"shield": {
		"texture": "res://content/gear/armor/crimson/shield.webp",
		"size": Vector2(263, 374),
	},
	"shoes": {
		"openings": [
			{"span": Vector2(75, 145), "lip": [3, 26, 40, 48, 44]},
			{"span": Vector2(460, 601), "lip": [9, 16, 25, 25, 13]},
		],
		"texture": "res://content/gear/armor/crimson/shoes.webp",
		# Fit the cuffs to the shins and shape the toes below the ankle.
		"mesh": [
			{"leg": 0, "rows": [
				[Vector3(0, 153, 1), Vector3(65, 265, 1279)],
				[Vector3(0, 153, 65), Vector3(53, 255, 1339)],
				[Vector3(0, 147, 125), Vector3(60, 253, 1400)],
				[Vector3(0, 147, 176), Vector3(56, 257, 1452)],
				[Vector3(0, 147, 234), Vector3(51, 264, 1511)],
			], "joined_rows": 0},
			{"leg": 1, "rows": [
				[Vector3(450, 768, 2), Vector3(612, 875, 1288)],
				[Vector3(450, 768, 57), Vector3(612, 875, 1338)],
				[Vector3(450, 768, 119), Vector3(610, 850, 1395)],
				[Vector3(450, 768, 172), Vector3(610, 832, 1443)],
				[Vector3(450, 768, 232), Vector3(610, 832, 1497)],
			], "joined_rows": 0},
		],
	},
}
