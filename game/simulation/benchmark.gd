extends RefCounted
## Aggregate paired campaign attempts. Keep first attempts separate so an
## unusually long sequence of revivals can't dominate a matchup's win rate.

static func _bucket(groups: Dictionary, key: String) -> Dictionary:
	if not groups.has(key):
		groups[key] = {"fights": 0, "beginner": 0, "competent": 0, "expert": 0, "clean": 0,
			"lapses": 0, "tested": 0, "kept": 0, "lost": 0, "gained": 0, "both_lost": 0}
	return groups[key]

static func _count(row: Dictionary, bout: Dictionary) -> void:
	var pair: Dictionary = bout.comparison
	row.fights += 1
	for skill in ["beginner", "competent", "expert", "clean"]:
		row[skill] += int(pair[skill] == 0)
	row.lapses += int(not bout.mistake.is_empty())
	if pair.has("changed"):
		row.tested += 1
		if pair.clean == 0:
			row["kept" if pair.changed == 0 else "lost"] += 1
		else:
			row["gained" if pair.changed == 0 else "both_lost"] += 1

static func new_report() -> Dictionary:
	return {"careers": 0, "completed": 0, "fallen": 0, "limited": 0, "first": {}, "retries": {}}

static func add_career(report: Dictionary, career: Dictionary) -> void:
	report.careers += 1
	report.completed += int(career.complete)
	report.fallen += int(career.fallen)
	report.limited += int(not career.fallen and not career.complete)
	for bout in career.bouts:
		var groups: Dictionary = report.first if bout.retry == 0 else report.retries
		var arena := str(bout.fight_arena)
		var kind := "regular" if not bout.tournament else ("champion" if bout.champion else "round")
		for key in ["all", kind, arena, arena + "/" + kind]:
			_count(_bucket(groups, key), bout)
		if bout.tournament:
			_count(_bucket(groups, arena + "/" + bout.opponent), bout)
		if bout.comparison.has("mistake"):
			_count(_bucket(groups, "mistake/" + bout.comparison.mistake.kind), bout)

static func run(simulator: RefCounted, style: String, seed_value: int, careers: int, limit: int, revivals: int) -> Dictionary:
	var report := new_report()
	report.merge({"style": style, "seed": str(seed_value), "stride": maxi(1000, limit),
		"limit": limit, "revivals": revivals})
	for index in careers:
		var result: Dictionary = simulator.campaign(style, seed_value + index * report.stride, limit,
			{"compare": true, "revivals": revivals})
		if result.has("error"):
			return result
		add_career(report, result)
	return report
