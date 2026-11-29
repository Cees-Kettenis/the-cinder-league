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
		"texture": SANDHIDE.chest.texture,
		"offset": SANDHIDE.chest.offset,
		"size": SANDHIDE.chest.size,
		"sleeve_tint": Color(.40, .33, .25),
		"weapon_arm": [
			{"joint": Rig.WEAPON_SHOULDER, "texture": ASSETS + "upper-arm.webp",
				"fit": Transform2D(Vector2(.157, -.0046), Vector2(.0197, .1052), Vector2(59, -711))},
			{"joint": Rig.WEAPON_ELBOW, "texture": ASSETS + "forearm.webp",
				"fit": Transform2D(Vector2(.178, -.0442), Vector2(-.0489, .244), Vector2(80, -664))},
			{"joint": Rig.WEAPON_WRIST, "texture": ASSETS + "gauntlet.webp",
				"fit": Transform2D(Vector2(.106, 0), Vector2(.020, .132), Vector2(176, -635))},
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
		"texture": ASSETS + "guard-shield.webp", "size": Vector2(249, 257),
		# The straps hold the round shield to the forearm, between elbow and wrist.
		"joint": Rig.OFF_ELBOW,
		"center": Rig.ORIGIN + Vector2(185, 700) * Rig.PIXEL_SCALE,
		"foreground": true,
	},
}
