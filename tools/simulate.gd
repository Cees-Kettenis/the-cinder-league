extends SceneTree
## Command-line entry point for seeded simulation. Godot passes arguments after -- to this script.

const Data = preload("res://game/catalog/data.gd")
const Simulator = preload("res://game/simulation/simulator.gd")
const Benchmark = preload("res://game/simulation/benchmark.gd")

func _initialize() -> void:
	var args := {}
	for argument in OS.get_cmdline_user_args():
		var pair := argument.trim_prefix("--").split("=", false, 1)
		if pair.size() == 2:
			args[pair[0]] = pair[1]
		elif pair.size() == 1:
			args[pair[0]] = true
	if args.has("help"):
		print("Use --campaign or --left=weapon --right=mage. Extra options: --death-match --level=4 --seed=42 --bouts=10 --balance=/path/balance.json --scenario=/path/fighters.json")
		print("Player: --skill=classic|beginner|competent|expert. Campaign: --revivals=0 --compare. Benchmark: --benchmark [--left=mage] --careers=10 --bouts=350 --revivals=20")
		quit()
		return
	var data := Data.new()
	var balance_path := str(args.get("balance", Data.DEFAULT_FILE))
	var error := data.load_profile(balance_path)
	if not error.is_empty():
		printerr(error)
		quit(1)
		return
	var simulator := Simulator.new(data)
	var left := str(args.get("left", "weapon"))
	var right := str(args.get("right", "mage"))
	if left not in Simulator.STYLES or right not in Simulator.STYLES:
		printerr("Unknown style. Choose from " + ", ".join(Simulator.STYLES))
		quit(1)
		return
	if args.has("benchmark") and (args.has("scenario") or args.has("skill") or args.has("right") or args.has("death-match")):
		printerr("Benchmark compares all skills against campaign opponents. Use --left to choose a build.")
		quit(1)
		return
	if args.has("compare") and not (args.has("campaign") or args.has("benchmark")):
		printerr("Use --compare with --campaign, or run --benchmark for multiple careers.")
		quit(1)
		return
	var options: Dictionary = {}
	if args.has("scenario"):
		var read = JSON.parse_string(FileAccess.get_file_as_string(str(args.scenario)))
		if not read is Dictionary:
			printerr("Scenario must be a readable JSON object.")
			quit(1)
			return
		options = read
	# An explicit command-line flag takes precedence over the scenario file.
	if args.has("death-match"):
		options.death_match = true
	var seed_value := int(args.get("seed", 42))
	var result: Dictionary
	if args.has("benchmark"):
		var builds: Array = [left] if args.has("left") else Simulator.BENCHMARK_BUILDS
		result = {"mode": "benchmark", "builds": {}}
		for style in builds:
			var report := Benchmark.run(simulator, style, seed_value, clampi(int(args.get("careers", 10)), 1, 10000),
				clampi(int(args.get("bouts", 350)), 1, 10000), clampi(int(args.get("revivals", 20)), 0, 10000))
			if report.has("error"):
				result = report
				break
			result.builds[style] = report
	elif args.has("campaign"):
		options.compare = args.has("compare")
		options.skill = str(args.get("skill", "competent" if options.compare else "classic"))
		options.revivals = int(args.get("revivals", 0))
		result = simulator.campaign(left, seed_value, clampi(int(args.get("bouts", 40)), 1, 10000), options)
	else:
		options.skill = str(args.get("skill", "classic"))
		result = simulator.batch(left, right, clampi(int(args.get("level", data.rules.arena_caps.front())), 1, data.max_level()),
			seed_value, clampi(int(args.get("bouts", 10)), 1, 10000), options)
	print(JSON.stringify(result, "  "))
	quit(1 if result.has("error") else 0)
