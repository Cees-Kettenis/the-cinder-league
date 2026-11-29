extends RefCounted
## Presentation for the tournament final. Equipment stats come from the arena roster.

const ASSETS := "res://content/arenas/glass-crucible/champion/"

const DESIGN := {
	"name": "Veyra Ashglass",
	"epithet": "The Glasswright",
	"lore": "Veyra set the Crucible's ward-lamps after the first eruption. She still checks every violet seam in the wall before she steps onto the sand.",
	"armor_name": "Kilnwarden armor",
	"weapon_name": "Faultline",
	"scouting": "Veyra uses Push to reopen casting distance. Leave room to step back.",
	"armor_family": "ashmail",
	"build": 99,
	"armor_art": {
		"helmet": {"texture": ASSETS + "helmet.webp", "offset": Vector2(-114, -186), "size": Vector2(239, 235), "closed": true},
		"chest": {"texture": ASSETS + "chest.webp", "offset": Vector2(-231, -291.333), "size": Vector2(416, 403)},
		"shield": {"texture": ASSETS + "shield.webp", "size": Vector2(206, 360)},
	},
	"weapon_art": {"texture": ASSETS + "weapon.webp", "grip": Vector2(128, 506), "tip": Vector2(592, 6)},
	"music": ASSETS + "fight.ogg",
	"entrance": ASSETS + "entrance.ogg",
}
