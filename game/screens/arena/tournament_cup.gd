extends Control
## The podium and the campaign share the same metalwork. The inset marks the league.

const ART = preload("res://game/screens/title/trophies.webp")
const NUMERALS := ["I", "II", "III", "IV", "V", "VI"]
const FINISHES := {
	"amber-ring": [0, Color.WHITE],
	"iron-court": [1, Color("#c8dcff")],
	"glass-crucible": [1, Color("#dfbeff")],
	"suncrest-bastion": [0, Color("#ffefb8")],
	"crimson-reliquary": [0, Color("#ff998d")],
	"hollowroot-vault": [1, Color("#91edb6")],
}
const Content = preload("res://game/catalog/content_catalog.gd")

var _venue: int
var _font: Font

func _init(venue: int, pixels: int, font: Font) -> void:
	_venue = venue
	_font = font
	custom_minimum_size = Vector2.ONE * pixels
	size_flags_horizontal = SIZE_SHRINK_CENTER
	size_flags_vertical = SIZE_SHRINK_CENTER
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _draw() -> void:
	var finish: Array = FINISHES.get(Content.arena(_venue).get("id", ""), [0, Color.WHITE])
	var side := ART.get_height()
	draw_texture_rect_region(ART, Rect2(Vector2.ZERO, size), Rect2(finish[0] * side, 0, side, side), finish[1])
	var mark: String = NUMERALS[_venue] if _venue < NUMERALS.size() else str(_venue + 1)
	var center := size * Vector2(.5, .355)
	var radius := size.x * .125
	draw_circle(center, radius, Color("#211811"), true, -1, true)
	var height := roundi(size.x * (.135 if mark.length() > 1 else .18))
	var origin := center - Vector2(radius, -height * .34)
	draw_string(_font, origin, mark, HORIZONTAL_ALIGNMENT_CENTER, radius * 2, height, Color("#ffdc91"))
