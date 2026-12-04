extends RefCounted
## Presentation for the tournament final. Equipment stats come from the arena roster.

const ASSETS := "res://content/arenas/suncrest-bastion/champion/"

const DESIGN := {
	"name": "Garran Stoneward",
	"epithet": "Keeper of the Dawn Gate",
	"lore": "Garran melted his first champion's purse into hinge pins for the Dawn Gate. The last uncast piece of gold still hangs above his heart.",
	"armor_name": "Dawn Gate plate",
	"weapon_name": "The First Hinge",
	"scouting": "Garran brings Magic Shield and Push. Account for his ward and leave room to step away.",
	"armor_family": "dawn_gate",
	"armor_tint": Color(.96, .79, .57),
	"build": 113,
	"stance": {"shield_arm": Vector3(-.28, -.36, .63)},
	"weapon_art": {"texture": ASSETS + "weapon.webp", "grip": Vector2(145, 431), "tip": Vector2(436, 113)},
	"music": ASSETS + "fight.ogg",
	"announcement": ASSETS + "announcement.ogg",
}
