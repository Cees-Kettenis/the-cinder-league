extends RefCounted
## Simulation-only decisions for the player. Opponents always use the live duel AI.

const Duel = preload("res://game/combat/duel.gd")
const SKILLS := ["classic", "beginner", "competent", "expert"]

# The comparison replays the same decision with and without one lapse. A regular
# competent run attempts the lapse in one fight in five, independent of combat rolls.
enum Lapse { OCCASIONAL, NEVER, ONCE }

var mistake := {}
var _earliest_turn := -1
var _choices := RandomNumberGenerator.new()

func _init(fight_seed: int, lapse: Lapse = Lapse.OCCASIONAL) -> void:
	_choices.seed = fight_seed ^ 0x45cf36ab
	var occasional := _choices.randi_range(1, 5) == 1
	if lapse == Lapse.ONCE or (lapse == Lapse.OCCASIONAL and occasional):
		_earliest_turn = 2 * _choices.randi_range(0, 2)

func choose(bout: Duel, style: String, skill: String) -> String:
	if skill == "classic" or bout.fighters[0].provoked:
		return bout.choose(style)
	if skill == "beginner":
		return _beginner(bout, style)
	var action := _competent(bout, style)
	if skill == "expert":
		return _expert(bout, action)
	if _earliest_turn >= 0 and bout.turn >= _earliest_turn and mistake.is_empty():
		var alternatives := _alternatives(bout, action)
		if not alternatives.is_empty():
			var kind: String = alternatives.keys()[_choices.randi_range(0, alternatives.size() - 1)]
			mistake = {"turn": bout.turn + 1, "kind": kind, "planned": action, "actual": alternatives[kind],
				"planned_label": _label(bout, action), "actual_label": _label(bout, alternatives[kind])}
			return mistake.actual
	return action

static func _label(bout: Duel, action: String) -> String:
	if Duel.is_spell_action(action):
		return Duel.spell_for_action(bout.fighters[0], action).name
	return Duel.LABELS[action]

# Basic priorities, without forecasting the reply or budgeting for the next turn.
static func _beginner(bout: Duel, style: String) -> String:
	if style == "charisma" and bout.reason("taunt").is_empty():
		return "taunt"
	if bout.reason("attack").is_empty():
		return "attack"
	for action in Duel.spell_actions(bout.fighters[0]):
		if bout.reason(action).is_empty() and Duel.spell_for_action(bout.fighters[0], action).get("damage", 0) > 0:
			return action
	for action in ["potion", "jump", "advance", "sleep"]:
		if bout.reason(action).is_empty():
			return action
	return bout.choose(style)

static func _competent(bout: Duel, style: String) -> String:
	var player: Dictionary = bout.fighters[0]
	var rival: Dictionary = bout.fighters[1]
	# Use a strong ranged hit while there is room, before spending a turn
	# on a buff or pushing the opponent beyond the next spell's reach.
	if style != "charisma" and not bout.in_weapon_reach() and bout.distance() > rival.weapon.reach:
		var cast := bout._preferred_cast(player, rival)
		if not cast.is_empty() and Duel.spell_for_action(player, cast).get("effect", "damage") == "damage":
			return cast
	return bout.choose(style)

static func _expert(bout: Duel, plan: String) -> String:
	var player: Dictionary = bout.fighters[0]
	var rival: Dictionary = bout.fighters[1]
	# A ward or a small potion is a poor trade against repeated taunts.
	if player.stats.Charisma > 0 and rival.stats.Charisma > 0 and bout.reason("taunt").is_empty():
		plan = "taunt"
	var best := plan
	var best_score := -1.0
	# Prefer reliable finishes. Otherwise weigh expected damage, knockback
	# and enough stamina for another attack. No future rolls are inspected.
	var actions := Duel.spell_actions(player).duplicate()
	actions.append_array(["quick", "attack", "power", "lunge"])
	for action in actions:
		if not bout.reason(action).is_empty():
			continue
		var spell := Duel.is_spell_action(action)
		if spell and Duel.spell_for_action(player, action).get("damage", 0) <= 0:
			continue
		var damage := bout.action_damage(action, player, rival)
		var chance := bout.chance(action)
		var loss := bout.health_damage(action, roundi(damage), rival)
		var finish := bout.health_hit_wins(rival, loss)
		var score := damage * chance
		if not spell:
			score *= 1.0 + Duel.crit_chance(bout.rules, player.stats.Attack) * (Duel.crit_multiplier(bout.rules, player.stats.Attack) - 1.0)
		var ring_out: bool = action == "power" and bout.power_push() > bout._edge_distance()
		if plan == "taunt" and not ring_out and not (finish and chance > .80):
			continue
		if finish or ring_out:
			score += 1000 * chance
		elif plan == "potion" and not bout.threatens_cast(rival):
			continue
		elif player.energy - bout.cost(action) < bout.cost("quick"):
			score *= .72
		if score > best_score:
			best = action
			best_score = score
	return best

# Plausible alternatives only. Score both directions because a weaker-looking
# decision can still turn a loss into a win.
static func _alternatives(bout: Duel, action: String) -> Dictionary:
	var options := {}
	var player: Dictionary = bout.fighters[0]
	if action != "potion" and bout.reason("potion").is_empty() and Duel.potion_missing(player) < Duel.potion_amount(bout.rules, player):
		options.early_potion = "potion"
	if action in ["jump", "advance", "lunge", "jump_back", "retreat"]:
		var move := "jump" if action == "advance" else "advance"
		if bout.reason(move).is_empty() and (action not in ["advance", "jump"] or bout.travel(move) != bout.travel(action)):
			options.movement = move
	if action in ["quick", "attack"] and bout.reason("power").is_empty():
		# Overspend only when the extra cost sacrifices another swing.
		var budget: int = player.energy - bout.cost("attack")
		if bout.cost(action) <= budget and budget < bout.cost("power"):
			options.stamina = "power"
	if action == "guard" and bout.reason("attack").is_empty():
		options.defence = "attack"
	elif action in ["attack", "power", "taunt"] and bout.reason("guard").is_empty():
		options.defence = "guard"
	if Duel.is_spell_action(action):
		for other in Duel.spell_actions(player):
			if other != action and bout.reason(other).is_empty():
				options.spell = other
				break
	return options
