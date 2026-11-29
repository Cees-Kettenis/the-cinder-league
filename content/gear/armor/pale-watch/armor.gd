extends RefCounted

const Crimson = preload("res://content/gear/armor/crimson-vow/armor.gd")
const BASE = Crimson.PARTS
const ASSETS := "res://content/gear/armor/pale-watch/"
const RIVAL_LEVEL := 18
const RIVAL_ORDER := 7

# Each set uses the same rig attachment points. The fit follows the articulated sleeve.
const PARTS := {
	"helmet": {"texture": ASSETS + "helmet.webp", "offset": BASE.helmet.offset, "size": BASE.helmet.size, "closed": true},
	"chest": {
		"texture": ASSETS + "chest.webp", "offset": BASE.chest.offset, "size": BASE.chest.size,
		"sleeve_tint": Color(.20, .18, .19),
		"weapon_arm": [
			{"joint": BASE.chest.weapon_arm[0].joint, "fit": BASE.chest.weapon_arm[0].fit, "texture": ASSETS + "upper-arm.webp"},
			{"joint": BASE.chest.weapon_arm[1].joint, "fit": BASE.chest.weapon_arm[1].fit, "texture": ASSETS + "forearm.webp"},
			{"joint": BASE.chest.weapon_arm[2].joint, "fit": Crimson.RIVAL_GAUNTLET_FIT, "texture": ASSETS + "gauntlet.webp"},
		],
	},
	"pants": {"texture": ASSETS + "pants.webp", "mesh": BASE.pants.mesh},
	"shoes": {"texture": ASSETS + "shoes.webp", "mesh": BASE.shoes.mesh},
	"shield": {"texture": ASSETS + "shield.webp", "size": Vector2(290, 312)},
}
