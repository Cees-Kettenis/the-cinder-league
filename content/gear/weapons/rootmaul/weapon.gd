extends RefCounted

const ASSETS := "res://content/gear/weapons/rootmaul/"
const ITEM := {"id": "rootmaul", "name": "Rootmaul", "kind": "weapon", "level": 23, "price": 222, "minimum": 30, "damage": 55, "reach": 1, "energy": 13, "art": 1, "tier": 6, "order": 62}

const PLAYER := {"texture": ASSETS + "player.webp", "grip": Vector2(124, 358),
	"handle_top": Vector2(296, 203), "tip": Vector2(375, 114), "scale": .64}
const RIVAL := {"texture": ASSETS + "rival.webp", "grip": Vector2(123, 357),
	"handle_top": Vector2(272, 225), "tip": Vector2(378, 118)}
