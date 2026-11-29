extends RefCounted

const ASSETS := "res://content/gear/weapons/sealbreaker/"
const ITEM := {"id": "sealbreaker", "name": "Sealbreaker", "kind": "weapon", "level": 19, "price": 185, "minimum": 25, "damage": 51, "reach": 1, "energy": 12, "art": 1, "tier": 5, "order": 52}

# Center each grip on the leather wrap so the pommel extends below the fist.
const PLAYER := {"texture": ASSETS + "player.webp", "scale": .64, "grip": Vector2(140, 348), "tip": Vector2(411, 91)}
const RIVAL := {"texture": ASSETS + "rival.webp", "scale": .64, "grip": Vector2(103, 383), "tip": Vector2(385, 98)}
