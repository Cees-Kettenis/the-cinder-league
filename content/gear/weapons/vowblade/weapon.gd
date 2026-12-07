extends RefCounted

const ASSETS := "res://content/gear/weapons/vowblade/"
const ITEM := {"id": "vowblade", "name": "Vowblade", "kind": "weapon", "level": 18, "price": 157, "minimum": 21, "damage": 40, "reach": 2, "energy": 9, "art": 0, "tier": 5, "order": 51}

const PLAYER := {"texture": ASSETS + "player.webp", "scale": .64,
	"grip": Vector2(76, 384), "handle_top": Vector2(134, 328),
	"tip": Vector2(455, 13)}
const RIVAL := {"texture": ASSETS + "rival.webp", "scale": .64,
	"grip": Vector2(85, 399), "handle_top": Vector2(141, 322),
	"tip": Vector2(442, 16)}
