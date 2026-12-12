extends RefCounted
## Each room has its own lighting anchors, in a 512 by 768 painting.

const Effects = preload("res://game/screens/backdrop_effects.gd")
const DESIGN := Vector2(512, 768)
const ROOMS := {
	"armor": preload("res://game/screens/shops/armor.webp"),
	"weapon": preload("res://game/screens/shops/weapon.webp"),
	"spell": preload("res://game/screens/shops/spell.webp"),
}
var kind: String
var _effects := Effects.new()

func _init(shop: String) -> void:
	kind = shop

func draw(canvas: Control, time: float, level: int) -> void:
	var size := canvas.size
	if size.x <= 0 or size.y <= 0:
		return
	# Keep the floor under the fighter at all aspect ratios. Crop the
	# rafters first on wide displays, and keep the forge on narrow ones.
	var scale := size / DESIGN
	scale.y = maxf(scale.y, scale.x * .82)
	scale.x = maxf(scale.x, scale.y * .88)
	var offset := (size - DESIGN * scale) * Vector2(.2 if kind == "weapon" else .5, .79)
	canvas.draw_set_transform(offset, 0, scale)
	canvas.draw_texture_rect(ROOMS[kind], Rect2(Vector2.ZERO, DESIGN), false, Color("#d6cad0"))
	_effects.light(canvas, Vector2(239, 374), Vector2(550, 793), Color("#17121d", .58))
	if level > 0:
		match kind:
			"weapon": _forge(canvas, time, level)
			"armor": _fitting_room(canvas, time, level)
			"spell": _apothecary(canvas, time, level)
	canvas.draw_set_transform(Vector2.ZERO)

func _forge(canvas: Control, time: float, level: int) -> void:
	var heat := .33 + .06 * cos(time * 6) + .04 * sin(time * 13)
	_effects.light(canvas, Vector2(47, 367), Vector2(294, 310), Color("#ff8628", heat))
	_effects.light(canvas, Vector2(50, 552), Vector2(350, 86), Color("#ff8b2e", heat * .62))
	if level == 2:
		_effects.draw_drape(canvas, ROOMS.weapon, DESIGN, PackedVector3Array([
			Vector3(0, 278, 360), Vector3(32, 271, 368), Vector3(72, 278, 355)]), time * 3.5, .76)
		_effects.draw_fire(canvas, Rect2(2, 294, 73, 107), time, true, .85)
		_effects.motes(canvas, Rect2(4, 206, 94, 183), time * 4, Color("#ffbc48", .95), 13, Vector2(.15,-1), 1.1)
		_glint(canvas, Vector2(448, 285), time)

func _fitting_room(canvas: Control, time: float, level: int) -> void:
	_effects.shaft(canvas, Vector2(44, 83), Vector2(402, 553), 157, Color("#ffda94", .18 + .05 * sin(time * .72)))
	if level == 2:
		_effects.motes(canvas, Rect2(74, 125, 229, 355), time, Color("#ffe3a4", .67), 29, Vector2(.28,.66), .99)
		_glint(canvas, Vector2(65, 339), time)
		_glint(canvas, Vector2(456, 209), time + 4)
		_effects.draw_banner(canvas, ROOMS.armor, DESIGN, Rect2(214, 118, 54, 51), time, -10, .26)
		# A hanging chain in front of the left window.
		var previous := Vector2(118, -4)
		for i in 14:
			var at := Vector2(118 + .52 * i * sin(time * 1.24 - i * .026), 5 + 8 * i)
			canvas.draw_line(previous, at, Color("#48352b"), 2.3, true)
			canvas.draw_arc(at, 2.6, 0, TAU, 8, Color("#926638"), 1.65, true)
			previous = at

func _glint(canvas: Control, at: Vector2, time: float) -> void:
	var glow := maxf(0, 1 - absf(fposmod(time, 9.7) - 3.4) * 2.5)
	if glow > 0:
		_effects.light(canvas, at, Vector2(54, 9) * glow, Color("#fff4c1", glow))
		_effects.light(canvas, at, Vector2(10, 39) * glow, Color("#fffce8", glow))

func _apothecary(canvas: Control, time: float, level: int) -> void:
	var pulse := sin(time * 1.7)
	_effects.light(canvas, Vector2(486, 388), Vector2(209, 284), Color("#ce58ff", .42 + pulse * .13))
	for candle: Vector2 in [Vector2(108, 291), Vector2(129, 319), Vector2(407, 324), Vector2(422, 342), Vector2(467, 158)]:
		var t := time + candle.x
		_effects.light(canvas, candle, Vector2(78, 98), Color("#ffac42", .34 + .12 * sin(t * 6.3)))
		if level == 2:
			_effects.draw_fire(canvas, Rect2(candle - Vector2(4, 9), Vector2(8, 16)), t)
	if level < 2:
		return
	for bottle: Vector2 in [Vector2(47, 311), Vector2(11, 383), Vector2(484, 246)]:
		_effects.motes(canvas, Rect2(bottle - Vector2(9, 23), Vector2(18, 22)), time * 6, Color("#e3e4ff", .86), 6, Vector2(.15,-1), 1.2)
		for i in 6:
			var age := fposmod(i * .17 + time * .36, 1)
			_effects.light(canvas, bottle + Vector2(6 * sin(age * 7 + bottle.x), -37 - age * 51),
				Vector2(28, 43) * (.35 + age), Color("#cab2fc", .2 * (1 - age)))
	_book(canvas, Vector2(380 + 4 * sin(time), 184 + 8 * sin(time * 1.4)), time)

func circle(canvas: Control, at: Vector2, radius: float, time: float) -> void:
	canvas.draw_set_transform(at, 0, Vector2(1, .24))
	var ink := Color("#eed3ff", .53 + .1 * sin(time * 2))
	_effects.light(canvas, Vector2.ZERO, Vector2.ONE * radius * 2.6, Color("#b870ff", .49))
	for scale in [.88, 1.0]:
		canvas.draw_arc(Vector2.ZERO, radius * scale, 0, TAU, 64, ink, 2, true)
	for i in 16:
		var ray := Vector2.from_angle(i * TAU / 16 + time * .17)
		canvas.draw_line(ray * radius * .88, ray * radius, ink, 1.5, true)
	canvas.draw_set_transform(Vector2.ZERO)

func _book(canvas: Control, at: Vector2, time: float) -> void:
	var turn := smoothstep(.0, 1.17, fposmod(time, 4.2))
	_effects.light(canvas, at, Vector2(110, 91), Color("#d08cff", .28))
	for side in [-1, 1]:
		var end := at + Vector2(side * 31, -8)
		canvas.draw_line(at, end, Color("#33192b"), 8, true)
		canvas.draw_line(at, end, Color("#b07948"), 3, true)
		_page(canvas, at, end, Color("#d7a578") if side < 0 else Color("#f3cd92"))
	if turn > .0 and turn < 1:
		_page(canvas, at, at + Vector2(28 * cos(turn * PI), -9 - 22 * sin(turn * PI)), Color("#ffe2a9"))

func _page(canvas: Control, at: Vector2, end: Vector2, tint: Color) -> void:
	var up := Vector2(1.8, -17)
	var previous := at
	for i in range(1, 7):
		var u := i / 6.0
		var edge := at.lerp(end, u) - Vector2(0, sin(PI * u) * 4.5)
		var ink := tint.darkened(.22 * (1 - u))
		canvas.draw_primitive(PackedVector2Array([previous, edge, edge + up, previous + up]),
			PackedColorArray([ink, ink, tint, tint]), PackedVector2Array())
		if i in [2, 3, 4, 5]:
			for line in [ .26, .47, .68 ]:
				canvas.draw_line(previous + up * line, edge + up * line, Color("#67384e", .6), .96, true)
		previous = edge
