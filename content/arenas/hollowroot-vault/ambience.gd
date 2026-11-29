extends RefCounted

const DESIGN_SIZE := Vector2(1000, 563)
# The small texture bends stay within fronds painted above the pools.
const BANNERS := [Rect2(130, 323, 22, 28), Rect2(814, 329, 26, 27)]
const LIGHTS := [
	[Vector2(47, 326), Vector2(32, 43), Color("#5fdab6")],
	[Vector2(163, 331), Vector2(52, 50), Color("#71ffd1")],
	[Vector2(331, 347), Vector2(33, 45), Color("#7aefd2")],
	[Vector2(632, 350), Vector2(34, 40), Color("#7aefd2")],
	[Vector2(862, 326), Vector2(52, 45), Color("#67f3c7")],
	[Vector2(959, 324), Vector2(33, 42), Color("#76e5c7")],
]
const DRIPS := [
	[Vector2(109, 253), Vector2(109, 367)],
	[Vector2(460, 247), Vector2(460, 360)],
	[Vector2(535, 225), Vector2(535, 353)],
	[Vector2(897, 256), Vector2(897, 370)],
]
