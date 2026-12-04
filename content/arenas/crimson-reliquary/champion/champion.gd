extends RefCounted
## Maera uses the same equipped-gear rig and combat rules as the other fighters.

const ASSETS := "res://content/arenas/crimson-reliquary/champion/"

const DESIGN := {
	"name": "Maera Venn",
	"epithet": "The Last Warden",
	"lore": "When famine reached the hills, Maera broke the city's seal and gave the Reliquary's winter stores to the town. Now the city sends its best fighters to take her post. She keeps the broken seal on her shield.",
	"armor_name": "Outer Warden plate",
	"weapon_name": "The Gate Oath",
	"scouting": "Maera can lunge across a retreat. Keep enough stamina to answer, and use the opening when she stops to recover.",
	"armor_family": "outer_warden",
	"build": 100,
	"weapon_art": {"texture": ASSETS + "weapon.webp", "grip": Vector2(105, 409), "tip": Vector2(469, 16)},
	"music": ASSETS + "fight.ogg",
	"announcement": ASSETS + "announcement.ogg",
}
