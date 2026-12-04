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
	"armor_family": "kilnwarden",
	"armor_tint": Color(.79, .69, .93),
	"build": 94,
	"stance": {"shield_arm": Vector3(-.15, -.28, .41)},
	"weapon_art": {"texture": ASSETS + "weapon.webp", "grip": Vector2(128, 506), "tip": Vector2(592, 6)},
	"music": ASSETS + "fight.ogg",
	"announcement": ASSETS + "announcement.ogg",
}
