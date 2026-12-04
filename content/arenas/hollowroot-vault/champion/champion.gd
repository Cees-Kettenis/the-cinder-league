extends RefCounted

const ASSETS := "res://content/arenas/hollowroot-vault/champion/"

const DESIGN := {
	"name": "Sera Fenward",
	"epithet": "Keeper of the Drowned Oath",
	"lore": "The league sent Sera to seal the vault after the flood. Under the silt, she found the names of fighters the league had struck from its rolls. She stayed and copied those names into her blade and armor. She still scrapes the moss away by hand.",
	"armor_name": "Drowned Oath plate",
	"weapon_name": "The Names Below",
	"scouting": "Sera fights behind her shield and can strike from two spaces away. Make her spend stamina before you close in.",
	"armor_family": "drowned_oath",
	"build": 97,
	"weapon_art": {"texture": ASSETS + "weapon.webp", "grip": Vector2(130, 375), "tip": Vector2(495, 17)},
	"music": ASSETS + "fight.ogg",
	"announcement": ASSETS + "announcement.ogg",
}
