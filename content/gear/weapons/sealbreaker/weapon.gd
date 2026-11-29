extends RefCounted

const ASSETS := "res://content/gear/weapons/sealbreaker/"
const ITEM := {"id": "sealbreaker", "name": "Sealbreaker", "kind": "weapon", "level": 19, "price": 185, "minimum": 25, "damage": 51, "reach": 1, "energy": 12, "art": 1, "tier": 5, "order": 52}

const PLAYER := {
	"texture": ASSETS + "player.webp",
	"scale": .64,
	"grip": Vector2(120, 362),
	"handle_top": Vector2(262, 225),
	"tip": Vector2(411, 91),
}
const RIVAL := {"texture": ASSETS + "rival.webp", "grip": Vector2(95, 394),
	"handle_top": Vector2(279, 212), "tip": Vector2(385, 98)}
