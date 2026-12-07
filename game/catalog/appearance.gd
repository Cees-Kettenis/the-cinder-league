extends RefCounted
## Shared palette for character creation and generated fighters. Saved indices are append-only.

const SKIN := [
	{"name": "Warm", "tint": Color.WHITE},
	{"name": "Light", "tint": Color(1.12, 1.09, 1.08)},
	{"name": "Brown", "tint": Color("#d2ad94")},
	{"name": "Deep", "tint": Color("#a57862")},
	{"name": "Golden", "tint": Color(1.05, .97, .76)},
	{"name": "Olive", "tint": Color(.86, .94, .79)},
	{"name": "Umber", "tint": Color(.55, .48, .48)},
	{"name": "Obsidian", "tint": Color(.22, .28, .36)},
]

const HAIR := [
	{"name": "Dark", "tint": Color.WHITE},
	{"name": "Copper", "tint": Color(1.23, .86, .65)},
	{"name": "Ash", "tint": Color(.95, 1.05, 1.25)},
	{"name": "Chestnut", "tint": Color(1.37, 1.09, .88)},
	{"name": "Honey", "tint": Color(1.58, 1.62, 1.09)},
	{"name": "Silver", "tint": Color(1.24, 1.86, 2.54)},
	{"name": "Plum", "tint": Color(1.22, .82, 1.85)},
	{"name": "Teal", "tint": Color(.72, 1.34, 1.83)},
]
