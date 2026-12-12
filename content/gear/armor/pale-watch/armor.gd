extends RefCounted

const BASE = preload("res://content/gear/armor/crimson/armor.gd").PARTS
const ASSETS := "res://content/gear/armor/pale-watch/"
const RIVAL_LEVEL := 18
const RIVAL_ORDER := 7

# Each set uses the same rig attachment points. The fit follows the articulated sleeve.
const PARTS := {
	"helmet": {"texture": ASSETS + "helmet.webp", "offset": BASE.helmet.offset, "size": BASE.helmet.size, "closed": true,
		"visor": Vector4(570, 115, 0.18, 15)},
	"chest": {
		"bracer_lip": [749, 390, 595, 480, 22],
		"glove_cuff": Vector2(30, 555),
		"forearm_bow": 0.0,
		"wrist": Vector4(192, 751, -0.34, 1.16),
		"texture": ASSETS + "chest.webp", "offset": BASE.chest.offset, "size": BASE.chest.size,
		"weapon_arm": [
			{"joint": BASE.chest.weapon_arm[0].joint, "under_pauldron": true, "fit": BASE.chest.weapon_arm[0].fit, "texture": ASSETS + "upper-arm.webp"},
			{"joint": BASE.chest.weapon_arm[1].joint, "fit": BASE.chest.weapon_arm[1].fit, "texture": ASSETS + "forearm.webp",
				"profile": Vector2(1.32, 15)},
			{"joint": BASE.chest.weapon_arm[2].joint, "texture": ASSETS + "gauntlet.webp", "palm": Vector3(475, 310, .36)},
		],
	},
	"pants": {
		"texture": ASSETS + "pants.webp", "waist": BASE.pants.waist, "mesh": BASE.pants.mesh,
		"tucked_shins": BASE.pants.tucked_shins,
	},
	"shoes": {"texture": ASSETS + "shoes.webp", "openings": BASE.shoes.openings, "mesh": BASE.shoes.mesh},
	"shield": {"texture": ASSETS + "shield.webp", "size": Vector2(290, 312)},
}
