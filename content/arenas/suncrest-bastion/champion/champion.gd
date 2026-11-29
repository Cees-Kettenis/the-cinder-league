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
	"armor_family": "blackened",
	"build": 113,
	"armor_art": {
		"helmet": {"texture": ASSETS + "helmet.webp", "offset": Vector2(-114, -186), "size": Vector2(239, 235), "closed": true},
		"chest": {"texture": ASSETS + "chest.webp", "offset": Vector2(-230, -291.333), "size": Vector2(408, 403)},
		"shield": {"texture": ASSETS + "shield.webp", "size": Vector2(250, 421)},
	},
	"weapon_art": {"texture": ASSETS + "weapon.webp", "grip": Vector2(145, 431), "tip": Vector2(436, 113)},
	"music": ASSETS + "fight.ogg",
	"entrance": ASSETS + "entrance.ogg",
}
