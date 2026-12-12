extends RefCounted
## Idra Vale's fitted kit. It is selected by her champion profile.

const Rig = preload("res://game/combat/fighter_rig.gd")
const SANDHIDE = preload("res://content/gear/armor/sandhide/armor.gd").PARTS
const ASSETS := "res://content/gear/armor/quarry-watch/"

const PARTS := {
	"helmet": {
		"texture": ASSETS + "open-helmet.webp",
		"offset": Vector2(-79, -175), "size": Vector2(158, 198),
		# This open helmet sprite includes Idra's face, so it replaces the base head.
		"closed": true,
	},
	"chest": {
		"bracer_lip": [745, 349, 652, 475, 25],
		"glove_cuff": Vector2(56, 550),
		"forearm_bow": 12.0,
		"wrist": Vector4(156, 754, 0.41, 1.62),
		"texture": SANDHIDE.chest.texture,
		"offset": SANDHIDE.chest.offset,
		"size": SANDHIDE.chest.size,
		"weapon_arm": [
			{"joint": Rig.WEAPON_SHOULDER, "under_pauldron": true, "texture": ASSETS + "upper-arm.webp",
				"fit": Transform2D(Vector2(.157, -.0046), Vector2(.0197, .1052), Vector2(59, -711))},
			{"joint": Rig.WEAPON_ELBOW, "texture": ASSETS + "forearm.webp", "profile": Vector2(1.30, 4),
				"fit": Transform2D(Vector2(.178, -.0442), Vector2(-.0489, .244), Vector2(80, -664))},
			{"joint": Rig.WEAPON_WRIST, "texture": ASSETS + "gauntlet.webp", "palm": Vector3(422, 290, .13), "size": Vector2(87, 99)},
		],
		"shield_arm": [
			{"joint": Rig.OFF_SHOULDER, "texture": ASSETS + "upper-arm.webp",
				"fit": Transform2D(Vector2(.18, 0), Vector2(-.025, .145), Vector2(-217, -750))},
			{"joint": Rig.OFF_ELBOW, "texture": ASSETS + "forearm.webp",
				"fit": Transform2D(Vector2(.04, .20), Vector2(-.20, .04), Vector2(-181, -669))},
		],
	},
	"pants": SANDHIDE.pants,
	"shoes": SANDHIDE.shoes,
	"shield": {
		"texture": ASSETS + "guard-shield.webp", "size": Vector2(312, 322),
	},
}
