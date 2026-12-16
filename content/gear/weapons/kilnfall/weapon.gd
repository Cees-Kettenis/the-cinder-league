extends RefCounted

# Keep the item ID stable across art or balance edits so existing loadouts still resolve it.
const ITEM := {
	"id": "kilnfall",
	"name": "Kilnfall",
	"kind": "weapon",
	"level": 11,
	"price": 115,
	"minimum": 15,
	"damage": 38,
	"reach": 1,
	"energy": 9,
	"art": 1,
	"tier": 3,
	"order": 33,
}

# Grip and tip use source-image pixels. Scale sets the displayed length used by the animation.
const PLAYER := {
	"texture": "res://content/gear/weapons/kilnfall/player.webp",
	"grip": Vector2(500, 749),
	"handle_top": Vector2(914, 438),
	"tip": Vector2(1314, 404),
	"scale": .296,
}

# The renderer aligns these two points to the same hand and strike contact as the player sprite.
const RIVAL := {
	"texture": "res://content/gear/weapons/kilnfall/rival.webp",
	"grip": Vector2(250, 374.5),
	"handle_top": Vector2(457, 219),
	"tip": Vector2(657, 202),
}
