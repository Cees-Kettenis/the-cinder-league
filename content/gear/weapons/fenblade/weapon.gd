extends RefCounted

const ASSETS := "res://content/gear/weapons/fenblade/"
const ITEM := {"id": "fenblade", "name": "Fenblade", "kind": "weapon", "level": 21, "price": 195, "minimum": 24, "damage": 49, "reach": 2, "energy": 10, "art": 0, "tier": 6, "order": 60}

const PLAYER := {"texture": ASSETS + "player.webp",
	"grip": Vector2(115, 393), "handle_top": Vector2(168, 334),
	"tip": Vector2(508, 20), "scale": .65}
const RIVAL := {"texture": ASSETS + "rival.webp",
	"grip": Vector2(112, 395), "handle_top": Vector2(187, 322),
	"tip": Vector2(495, 20)}
