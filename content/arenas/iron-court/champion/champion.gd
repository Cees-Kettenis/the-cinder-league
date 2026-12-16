extends RefCounted
## Presentation for the tournament final. Equipment stats come from the arena roster.

const ASSETS := "res://content/arenas/iron-court/champion/"

const DESIGN := {
	"name": "Oren Voss",
	"epithet": "The Iron Measure",
	"lore": "Oren led the city's night watch. Each time a patrol returned, he marked the post beneath the watchfire. When the watch disbanded, he brought its tally marks into the arena.",
	"armor_name": "Night Watch mail",
	"weapon_name": "Tallymark",
	"scouting": "His blade reaches two spaces. Account for his lunge when retreating.",
	"armor_family": "riveted",
	"armor_tint": Color(.80, .87, .98),
	"build": 96,
	"stance": {"shield_arm": Vector3(-.16, -.37, .51)},
	"weapon_art": {"texture": ASSETS + "weapon.webp", "grip": Vector2(123, 510), "tip": Vector2(590, 6)},
	"music": ASSETS + "fight.ogg",
	"announcement": ASSETS + "announcement.ogg",
}
