extends RefCounted

const BASE := preload("res://content/gear/armor/crimson/armor.gd").PARTS
const ASSETS := "res://content/gear/armor/briarplate/"

const ITEMS := [
	{"id": "briarplate_helmet", "name": "Briarplate helmet", "kind": "armor", "slot": "helmet", "level": 22, "price": 122, "minimum": 21, "armor": 20, "tier": 6, "order": 64},
	{"id": "briarplate_pants", "name": "Briarplate greaves", "kind": "armor", "slot": "pants", "level": 23, "price": 124, "minimum": 21, "armor": 20, "tier": 6, "order": 65},
	{"id": "briarplate_chest", "name": "Briarplate cuirass", "kind": "armor", "slot": "chest", "level": 23, "price": 148, "minimum": 22, "armor": 27, "tier": 6, "order": 66},
	{"id": "briarplate_shield", "name": "Briarplate shield", "kind": "armor", "slot": "shield", "level": 22, "price": 131, "minimum": 22, "armor": 24, "tier": 6, "order": 67},
	{"id": "briarplate_shoes", "name": "Briarplate boots", "kind": "armor", "slot": "shoes", "level": 21, "price": 115, "minimum": 22, "armor": 19, "tier": 6, "order": 68},
]

# These sprites use the same source dimensions and seams as the Crimson plate.
const PARTS := {
	"helmet": {"texture": ASSETS + "helmet.webp", "offset": BASE.helmet.offset, "size": BASE.helmet.size, "closed": true,
		"visor": Vector4(577, 133, 0.15, 13)},
	"chest": {
		"bracer_lip": BASE.chest.bracer_lip,
		"glove_cuff": BASE.chest.glove_cuff,
		"glove_lip": BASE.chest.glove_lip,
		"wrist": Vector4(171, 756, 0.23, 1.2),
		"texture": ASSETS + "chest.webp",
		"offset": BASE.chest.offset,
		"size": BASE.chest.size,
		"weapon_arm": [
			{"joint": BASE.chest.weapon_arm[0].joint, "under_pauldron": true, "fit": BASE.chest.weapon_arm[0].fit, "texture": ASSETS + "upper-arm.webp"},
			{"joint": BASE.chest.weapon_arm[1].joint, "fit": BASE.chest.weapon_arm[1].fit, "texture": ASSETS + "forearm.webp"},
			{"joint": BASE.chest.weapon_arm[2].joint, "texture": ASSETS + "gauntlet.webp"},
		],
	},
	"pants": {
		"tucked_shins": [Vector3(24, 123, 650), Vector3(500, 602, 650)],"texture": ASSETS + "pants.webp", "waist": BASE.pants.waist, "mesh": BASE.pants.mesh,
	},
	"shoes": {
		"texture": ASSETS + "shoes.webp", "mesh": BASE.shoes.mesh,
		"openings": [
			{"span": Vector2(75, 145), "lip": [11, 32, 43, 48, 41]},
			{"span": Vector2(463, 601), "lip": [11, 16, 24, 27, 15]},
		],
	},
	"shield": {"texture": ASSETS + "shield.webp", "size": BASE.shield.size},
}
