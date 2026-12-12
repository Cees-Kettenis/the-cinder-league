extends RefCounted

const BASE := preload("res://content/gear/armor/crimson/armor.gd").PARTS
const ASSETS := "res://content/gear/armor/drowned-oath/"

const RIVAL_LEVEL := 21
const RIVAL_ORDER := 8

# These sprites use the same source dimensions and seams as the Crimson plate.
const PARTS := {
	"helmet": {"texture": ASSETS + "helmet.webp", "offset": BASE.helmet.offset, "size": BASE.helmet.size, "closed": true,
		"visor": Vector4(574, 122, 0.18, 17)},
	"chest": {
		"wrist": Vector4(171, 756, 0.23, 1.2),
		"texture": ASSETS + "chest.webp",
		"offset": BASE.chest.offset,
		"size": BASE.chest.size,
		"sleeve_tint": Color(.16, .20, .17),
		"weapon_arm": [
			{"joint": BASE.chest.weapon_arm[0].joint, "under_pauldron": true, "fit": BASE.chest.weapon_arm[0].fit, "texture": ASSETS + "upper-arm.webp"},
			{"joint": BASE.chest.weapon_arm[1].joint, "fit": BASE.chest.weapon_arm[1].fit, "texture": ASSETS + "forearm.webp"},
			{"joint": BASE.chest.weapon_arm[2].joint, "fit": BASE.chest.weapon_arm[2].fit, "texture": ASSETS + "gauntlet.webp"},
		],
	},
	"pants": {"texture": ASSETS + "pants.webp", "waist": BASE.pants.waist, "mesh": BASE.pants.mesh},
	"shoes": {"texture": ASSETS + "shoes.webp", "mesh": BASE.shoes.mesh,
		"openings": [
			{"span": Vector2(76, 134), "lip": [20, 34, 44, 49, 45]},
			{"span": Vector2(463, 600), "lip": [11, 16, 24, 27, 14]},
		],
	},
	"shield": {"texture": ASSETS + "shield.webp", "size": BASE.shield.size},
}
