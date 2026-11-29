extends RefCounted
## Presentation for the tournament final. Equipment stats come from the arena roster.

const ASSETS := "res://content/arenas/amber-ring/champion/"

const DESIGN := {
	"name": "Idra Vale",
	"epithet": "The Last Bell",
	"lore": "Idra bought her first shield with three winters' pay hauling stone for the Ring. When the old champion retired, the masons rang their hammers against the wall until the judges called her name.",
	"armor_name": "Quarry Watch armor",
	"weapon_name": "Bellkeeper",
	"scouting": "Idra likes to guard. Make her spend stamina before committing to a heavy strike.",
	"armor_family": "quarry_watch",
	"armor_tint": Color.WHITE,
	"build": 93,
	"stance": {
		"weapon_hand": Vector3(769, 620, -.22),
		"shield_arm": Vector3(-.38, -.53, .90),
		"feet": Vector2(24, -26),
	},
	"weapon_art": {"texture": ASSETS + "weapon.webp", "grip": Vector2(207, 310), "tip": Vector2(409, 92)},
	"music": ASSETS + "fight.ogg",
	"entrance": ASSETS + "entrance.ogg",
}
