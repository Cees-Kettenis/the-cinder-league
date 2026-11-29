extends RefCounted
## Presentation for the tournament final. Equipment stats come from the arena roster.

const ASSETS := "res://content/arenas/iron-court/champion/"

const DESIGN := {
	"name": "Oren Voss",
	"epithet": "The Iron Measure",
	"lore": "Oren set the pace of the city's night watch by the bells along the court wall. When the watch disbanded, he brought its tally marks into the arena.",
	"armor_name": "Night Watch mail",
	"weapon_name": "Tallymark",
	"scouting": "His blade reaches two spaces. Account for his lunge when retreating.",
	"armor_family": "riveted",
	"build": 96,
	"armor_art": {
		"helmet": {"texture": ASSETS + "helmet.webp", "offset": Vector2(-114, -186), "size": Vector2(239, 235), "closed": true},
		"chest": {"texture": ASSETS + "chest.webp", "offset": Vector2(-212, -291.333), "size": Vector2(375, 403)},
		"shield": {"texture": ASSETS + "shield.webp", "size": Vector2(183, 230)},
	},
	"weapon_art": {"texture": ASSETS + "weapon.webp", "grip": Vector2(123, 510), "tip": Vector2(590, 6)},
	"music": ASSETS + "fight.ogg",
	"entrance": ASSETS + "entrance.ogg",
}
