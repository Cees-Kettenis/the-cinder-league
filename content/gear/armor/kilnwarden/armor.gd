extends RefCounted
## Fitted champion kit with articulated armor on the weapon arm.

const BASE = preload("res://content/gear/armor/ashmail/armor.gd").PARTS
const ARM = preload("res://content/gear/armor/riveted/armor.gd").PARTS.chest.weapon_arm
const ASSETS := "res://content/gear/armor/kilnwarden/"

const PARTS := {
	"helmet": BASE.helmet,
	"chest": {
		"wrist": Vector4(168, 749, 0.22, 1.15),
		"texture": BASE.chest.texture,
		"offset": BASE.chest.offset,
		"size": BASE.chest.size,
		"sleeve_tint": Color(.19, .17, .23),
		"weapon_arm": [
			{"joint": ARM[0].joint, "fit": ARM[0].fit, "texture": ASSETS + "upper-arm.webp"},
			{"joint": ARM[1].joint, "fit": ARM[1].fit, "texture": ASSETS + "forearm.webp"},
			{"joint": ARM[2].joint, "fit": ARM[2].fit, "texture": ASSETS + "gauntlet.webp"},
		],
	},
	"pants": BASE.pants,
	"shoes": BASE.shoes,
	"shield": BASE.shield,
}
