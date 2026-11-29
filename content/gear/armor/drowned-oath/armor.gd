extends RefCounted

const BASE := preload("res://content/gear/armor/crimson/armor.gd").PARTS
const ASSETS := "res://content/gear/armor/drowned-oath/"

const RIVAL_LEVEL := 21
const RIVAL_ORDER := 8

# These sprites use the same source dimensions and seams as the Crimson plate.
const PARTS := {
	"helmet": {"texture": ASSETS + "helmet.webp", "offset": BASE.helmet.offset, "size": BASE.helmet.size, "closed": true},
	"chest": {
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
	"pants": {"texture": ASSETS + "pants.webp", "mesh": BASE.pants.mesh},
	"shoes": {"texture": ASSETS + "shoes.webp", "mesh": BASE.shoes.mesh},
	"shield": {"texture": ASSETS + "shield.webp", "size": BASE.shield.size},
}
