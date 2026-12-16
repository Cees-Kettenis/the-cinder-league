extends RefCounted
## A single strike. Choose its location and shape once, then fade the same
## branches over several frames. Each target is a mast or finial above a tower.
const Effects = preload("res://game/screens/backdrop_effects.gd")
const TOWERS := [Vector2(533, 130), Vector2(965, 125), Vector2(1077, 136), Vector2(1175, 71)]
var target: Vector2
var strike_at: float
var thunder_at: float
var _bolt: PackedVector2Array
var _forks: Array[PackedVector2Array] = []

func _init(rng: RandomNumberGenerator, previous: Vector2) -> void:
	var available := TOWERS.duplicate()
	available.erase(previous)
	target = available[rng.randi_range(0, available.size() - 1)]
	strike_at = rng.randf_range(1.35, 3.2)
	thunder_at = strike_at + rng.randf_range(.65, 1.35)
	var side := 1 if rng.randf() < .5 else -1
	var origin := Vector2(target.x + side * rng.randf_range(48, 116), -3)
	_bolt = _branch(origin, target, rng)
	for i in rng.randi_range(3, 6):
		var joint := _bolt[rng.randi_range(_bolt.size() / 5, _bolt.size() * 2 / 3)]
		var extent := Vector2(side * rng.randf_range(19, 57), rng.randf_range(8, 35))
		_forks.append(_branch(joint, joint + extent, rng))
		side *= -1

static func _branch(origin: Vector2, end: Vector2, rng: RandomNumberGenerator) -> PackedVector2Array:
	var points := PackedVector2Array([origin])
	var length := origin.distance_to(end)
	var count := ceili(length / 12)
	var normal := origin.direction_to(end).orthogonal()
	for i in range(1, count + 1):
		var start := points[-1]
		var next := origin.lerp(end, float(i) / count)
		if i < count:
			next += normal * rng.randf_range(-.065, .065) * length
		for j in range(1, 4):
			points.append(start.lerp(next, j * .25) + normal * rng.randf_range(-1.8, 1.8))
		points.append(next)
	return points

func draw(canvas: CanvasItem, elapsed: float, fx: Effects) -> void:
	var t := elapsed - strike_at
	if t < -.22 or t > 1.05:
		return
	var glow := smoothstep(-.22, 0, t) * exp(-maxf(0, t) * 4.7)
	fx.light(canvas, target, Vector2(665, 421), Color(.66, .77, 1, .54 * glow))
	fx.light(canvas, Vector2(target.x, 765), Vector2(524, 154), Color(.69, .81, 1, .32 * glow))
	if t < 0 or t > .35:
		return
	var flash := 1 - smoothstep(.07, .35, t)
	canvas.draw_polyline(_bolt, Color(.54, .72, 1, .32 * flash), 6, true)
	canvas.draw_polyline(_bolt, Color(.94, .97, 1, flash), 1.85, true)
	for branch in _forks:
		canvas.draw_polyline(branch, Color(.84, .9, 1, .68 * flash), .85, true)
	fx.light(canvas, target, Vector2(109, 137), Color(.81, .91, 1, .75 * flash))
