extends SceneTree
## Headless logic tests for Color Sort.
## Run: godot --headless --path color-sort --script res://tests/test_core.gd

const Rules := preload("res://scripts/core/level_rules.gd")
const LevelDataScript := preload("res://scripts/core/level_data.gd")
const Gen := preload("res://scripts/core/level_generator.gd")
const Solver := preload("res://scripts/core/level_solver.gd")
const Validator := preload("res://scripts/core/level_validator.gd")
const CampaignScript := preload("res://scripts/core/campaign.gd")
const Palette := preload("res://scripts/core/game_palette.gd")
const Layout := preload("res://scripts/game/board_layout.gd")
const BottleArtScript := preload("res://scripts/game/bottle_art.gd")
const Codec := preload("res://scripts/core/level_codec.gd")

var _failures: Array[String] = []
var _checks: int = 0


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(msg)


func _initialize() -> void:
	_test_palette()
	_test_rules()
	_test_win_condition()
	_test_serialization()
	_test_validator()
	_test_solver_small()
	_test_variable_caps()
	_test_hidden_and_codec()
	_test_generator()
	_test_campaign()
	print("checks: %d, failures: %d" % [_checks, _failures.size()])
	for f in _failures:
		print("FAIL: " + f)
	if _failures.is_empty():
		print("ALL_CORE_TESTS_PASSED")
		quit(0)
	else:
		quit(1)


func _replay(bottles: Array, caps: Variant, moves: Array) -> Array:
	var state: Array = Rules.clone_bottles(bottles)
	for mv in moves:
		var m: Dictionary = mv
		check(Rules.can_pour(state, caps, int(m["from"]), int(m["to"])), "solver move must be legal")
		Rules.apply_pour(state, caps, int(m["from"]), int(m["to"]))
	return state


func _test_palette() -> void:
	check(Palette.color_count() == 12, "palette has 12 colors")
	check(Palette.color_for(0) == Color("#ff5d6a"), "palette color 0")
	check(Palette.color_for(99) == Palette.color_for(99 % 12), "palette wraps ids")
	check(Palette.color_name(0) == "Red", "palette name 0")


func _test_rules() -> void:
	var b: Array = [[0, 1], [1, 0], []]
	check(not Rules.can_pour(b, 2, 0, 1), "mismatched tops cannot pour")
	check(not Rules.can_pour(b, 2, 1, 0), "mismatched tops cannot pour (2)")
	check(Rules.can_pour(b, 2, 0, 2), "can pour into empty")
	check(not Rules.can_pour(b, 2, 0, 0), "cannot pour into itself")
	check(not Rules.can_pour(b, 2, 2, 0), "cannot pour from empty")
	check(Rules.pour_amount(b, 2, 0, 2) == 1, "single run unit pours")
	var before: Array = Rules.clone_bottles(b)
	var mv: Dictionary = Rules.apply_pour(b, 2, 0, 2)
	check(int(mv["amount"]) == 1 and int(mv["color"]) == 1, "move records amount/color")
	check(b == [[0], [1, 0], [1]], "apply_pour result")
	Rules.undo_pour(b, mv)
	check(b == before, "undo_pour restores state")
	var c: Array = [[0, 1, 1], [1], []]
	check(Rules.pour_amount(c, 3, 0, 1) == 2, "run of 2 into space of 2")
	Rules.apply_pour(c, 3, 0, 1)
	check(c == [[0], [1, 1, 1], []], "merge to full uniform bottle")
	var d: Array = [[1, 1, 1], [1], []]
	check(Rules.pour_amount(d, 3, 0, 1) == 2, "run capped by space")
	Rules.apply_pour(d, 3, 0, 1)
	check(d == [[1], [1, 1, 1], []], "partial run result")
	check(not Rules.can_pour([[0], [0, 0]], 2, 0, 1), "cannot pour into full bottle")
	check(Rules.top_run([2, 2, 1, 1, 1]) == 3, "top_run counts contiguous units")
	check(Rules.top_color([2, 2, 1]) == 1, "top_color")
	check(Rules.top_color([]) == -1, "top_color empty")
	var k1: String = Rules.state_key([[0, 1], [], [2, 2]])
	var k2: String = Rules.state_key([[2, 2], [0, 1], []])
	check(k1 == k2, "state_key canonicalizes bottle order")
	var k3: String = Rules.state_key([[1, 0], [], [2, 2]])
	check(k1 != k3, "state_key distinguishes unit order")


func _test_win_condition() -> void:
	check(Rules.is_won([[0, 0], [1], [], []]), "uniform bottles win (partial ok)")
	check(Rules.is_won([[0, 0], [1, 1]]), "all uniform wins")
	check(not Rules.is_won([[0, 0], [0, 0], []]), "same color in two bottles is not won")
	check(not Rules.is_won([[0, 1], [], []]), "mixed bottle is not won")
	check(Rules.is_won([[], [], []]), "all empty is trivially won")
	check(not Rules.is_won([[0, 1, 0], [1, 1], []]), "mixed is not won (2)")


func _test_serialization() -> void:
	var ld: LevelData = LevelDataScript.new()
	ld.level_name = "Round Trip"
	ld.capacity = 3
	ld.bottles = [[0, 1], [2], []]
	ld.source = "custom"
	var dict: Dictionary = ld.to_dict()
	var json_text: String = JSON.stringify(dict)
	var parsed: Variant = JSON.parse_string(json_text)
	check(parsed is Dictionary, "json parse gives dictionary")
	var back: LevelData = LevelDataScript.from_dict(parsed)
	check(back.level_name == "Round Trip", "name survives JSON")
	check(back.capacity == 3, "capacity survives JSON")
	check(back.bottles == [[0, 1], [2], []], "bottles survive JSON")
	check(typeof(back.bottles[0][0]) == TYPE_INT, "units are ints after JSON")
	check(ld.used_colors() == [0, 1, 2], "used_colors sorted")
	check(ld.total_units() == 3, "total_units")
	var dup: LevelData = ld.duplicate_data()
	dup.bottles[0].append(9)
	check(ld.bottles[0].size() == 2, "duplicate_data deep copies bottles")


func _test_validator() -> void:
	var empty: LevelData = LevelDataScript.new()
	empty.bottles = [[], [], []]
	var r1: Dictionary = Validator.validate(empty)
	check(not r1["ok"] and (r1["errors"] as Array).size() >= 1, "empty level invalid")
	var over: LevelData = LevelDataScript.new()
	over.capacity = 4
	over.bottles = [[0, 0, 0, 0], [0], []]
	var r2: Dictionary = Validator.validate(over)
	check(not r2["ok"], "color heavier than a bottle is invalid")
	var good: LevelData = LevelDataScript.new()
	good.capacity = 4
	good.bottles = [[0, 1], [1, 0], []]
	var r3: Dictionary = Validator.validate(good)
	check(r3["ok"], "valid level passes: %s" % str(r3["errors"]))
	check(int(r3["color_counts"][0]) == 2 and int(r3["color_counts"][1]) == 2, "color counts")
	check(int(r3["total"]) == 4, "total units")
	var oversized: LevelData = LevelDataScript.new()
	oversized.capacity = 2
	oversized.bottles = [[0, 0, 1], []]
	check(not Validator.validate(oversized)["ok"], "oversized bottle is invalid")


func _test_solver_small() -> void:
	var res: Dictionary = Solver.solve([[0, 1], [1, 0], []], 2)
	check(int(res["status"]) == Solver.Status.SOLVABLE, "small puzzle solvable")
	var moves: Array = res["moves"]
	check(moves.size() > 0 and moves.size() <= 4, "short solution found (%d moves)" % moves.size())
	var end: Array = _replay([[0, 1], [1, 0], []], 2, moves)
	check(Rules.is_won(end), "solver solution wins the puzzle")
	var res2: Dictionary = Solver.solve([[0, 0], [1, 1], []], 2)
	check(int(res2["status"]) == Solver.Status.SOLVABLE and (res2["moves"] as Array).is_empty(), "solved state solves with zero moves")
	var res3: Dictionary = Solver.solve([[0, 1], [0, 1]], 2)
	check(int(res3["status"]) == Solver.Status.UNSOLVABLE, "deadlock is unsolvable")
	var res4: Dictionary = Solver.solve([[0, 1], [], [1, 0], []], 2)
	check(int(res4["status"]) == Solver.Status.SOLVABLE, "4-bottle puzzle solvable")
	check(Rules.is_won(_replay([[0, 1], [], [1, 0], []], 2, res4["moves"])), "4-bottle replay wins")
	var big: LevelData = CampaignScript.get_level(12)
	var res5: Dictionary = Solver.solve(big.bottles, big.capacity, 10)
	check(int(res5["nodes"]) <= 10, "node budget is respected")
	check(int(res5["status"]) != Solver.Status.UNSOLVABLE, "tiny budget must not claim unsolvable")


func _test_generator() -> void:
	var cap_list: Array = [2, 3, 4, 5, 6]
	var color_list: Array = [3, 5, 8, 12]
	var empty_list: Array = [1, 2, 3]
	var strength_list: Array = [1.2, 2.2, 3.4, 5.0]
	var seed_i: int = 1
	for cap in cap_list:
		for colors in color_list:
			for empties in empty_list:
				for strength in strength_list:
					seed_i += 17
					var target: int = int(round(float(strength) * float(colors * cap)))
					var ld: LevelData = Gen.generate_random(seed_i, cap, colors, empties, target)
					var tag: String = "gen(cap=%d colors=%d empties=%d s=%.1f)" % [cap, colors, empties, strength]
					check(ld.bottles.size() == colors + empties, tag + " bottle count")
					check(ld.capacity == cap, tag + " capacity")
					var counts: Dictionary = {}
					var total: int = 0
					var ok_caps: bool = true
					for b in ld.bottles:
						if (b as Array).size() > cap:
							ok_caps = false
						for u in b:
							counts[int(u)] = int(counts.get(int(u), 0)) + 1
							total += 1
					check(ok_caps, tag + " bottles respect capacity")
					check(total == colors * cap, tag + " total units")
					check(counts.size() == colors, tag + " distinct colors used")
					var all_full: bool = true
					for cc in counts:
						if int(counts[cc]) != cap:
							all_full = false
					check(all_full, tag + " each color has exactly capacity units")
					check(not Rules.is_won(ld.bottles), tag + " start state is scrambled")
	var a: LevelData = Gen.generate_random(424242, 4, 6, 2, 60)
	var b2: LevelData = Gen.generate_random(424242, 4, 6, 2, 60)
	check(a.bottles == b2.bottles, "generator is deterministic for a seed")
	var c2: LevelData = Gen.generate_random(424243, 4, 6, 2, 60)
	check(a.bottles != c2.bottles, "different seeds produce different layouts")
	var solvable_cases: Array = [
		[3, 4, 2, 2.2], [4, 4, 2, 2.2], [5, 4, 2, 3.4], [6, 4, 2, 3.4],
		[5, 3, 1, 2.2], [8, 4, 2, 2.2], [8, 5, 2, 1.2], [12, 4, 2, 2.2],
		[12, 6, 3, 1.2], [6, 2, 1, 5.0],
	]
	var idx: int = 0
	for sc in solvable_cases:
		idx += 1
		var s_colors: int = sc[0]
		var s_cap: int = sc[1]
		var s_emp: int = sc[2]
		var s_str: float = sc[3]
		var ld2: LevelData = Gen.generate_random(1000 + idx * 131, s_cap, s_colors, s_emp, int(round(s_str * float(s_colors * s_cap))))
		var t0: int = Time.get_ticks_msec()
		var res: Dictionary = Solver.solve(ld2.bottles, s_cap, 80000)
		var dt: int = Time.get_ticks_msec() - t0
		print("  verify gen colors=%d cap=%d empties=%d str=%.1f -> status=%d nodes=%d moves=%d (%d ms)" % [s_colors, s_cap, s_emp, s_str, int(res["status"]), int(res["nodes"]), (res["moves"] as Array).size(), dt])
		check(int(res["status"]) == Solver.Status.SOLVABLE, "generated puzzle solvable (colors=%d cap=%d)" % [s_colors, s_cap])
		if int(res["status"]) == Solver.Status.SOLVABLE:
			check(Rules.is_won(_replay(ld2.bottles, s_cap, res["moves"])), "generated puzzle replay wins (colors=%d cap=%d)" % [s_colors, s_cap])


func _test_campaign() -> void:
	for n in range(1, 31):
		var ld: LevelData = CampaignScript.get_level(n)
		var num_colors: int = mini(12, 3 + int(float(n - 1) / 2.0))
		check(ld.bottles.size() == num_colors + (3 if n <= 3 else 2), "campaign lvl %d bottle count" % n)
		check(ld.capacity >= 2 and ld.capacity <= 5, "campaign lvl %d capacity sane" % n)
		check(ld.used_colors().size() == num_colors, "campaign lvl %d color count" % n)
		check(ld.total_units() == num_colors * ld.capacity, "campaign lvl %d units" % n)
		check(not Rules.is_won(ld.bottles), "campaign lvl %d scrambled" % n)
	var again: LevelData = CampaignScript.get_level(7)
	var again2: LevelData = CampaignScript.get_level(7)
	check(again.bottles == again2.bottles, "campaign deterministic")
	var levels_to_solve: Array = [1, 2, 3, 4, 5, 6, 7, 9, 11, 13, 15, 18, 21, 25, 30]
	for n in levels_to_solve:
		var ld: LevelData = CampaignScript.get_level(n)
		var t0: int = Time.get_ticks_msec()
		var res: Dictionary = Solver.solve(ld.bottles, ld.capacity, 80000)
		var dt: int = Time.get_ticks_msec() - t0
		print("  campaign level %2d: cap=%d bottles=%d -> status=%d nodes=%d moves=%d (%d ms)" % [n, ld.capacity, ld.bottles.size(), int(res["status"]), int(res["nodes"]), (res["moves"] as Array).size(), dt])
		check(int(res["status"]) == Solver.Status.SOLVABLE, "campaign lvl %d solvable" % n)
		if int(res["status"]) == Solver.Status.SOLVABLE:
			check(Rules.is_won(_replay(ld.bottles, ld.capacity, res["moves"])), "campaign lvl %d replay wins" % n)


func _test_variable_caps() -> void:
	# Rules honour per-bottle capacities.
	var b: Array = [[0, 0, 0], [0], []]
	var caps: Array = [3, 2, 3]
	check(Rules.can_pour(b, caps, 0, 1), "var caps: pour into smaller bottle")
	check(Rules.pour_amount(b, caps, 0, 1) == 1, "var caps: amount capped by destination size")
	var mv: Dictionary = Rules.apply_pour(b, caps, 0, 1)
	check(b == [[0, 0], [0, 0], []], "var caps: pour result (%s)" % str(b))
	check(not Rules.can_pour(b, caps, 0, 1), "var caps: small bottle now full")
	Rules.undo_pour(b, mv)
	check(b == [[0, 0, 0], [0], []], "var caps: undo restores")
	check(Rules.pour_amount(b, caps, 0, 2) == 3, "var caps: bigger empty bottle takes the whole run")
	check(Rules.cap_at(caps, 1) == 2 and Rules.cap_at(4, 3) == 4, "var caps: cap_at accepts int or array")
	# Validator: each bottle bounded by its own size, colors by the biggest bottle.
	var ld: LevelData = LevelDataScript.new()
	ld.capacity = 4
	ld.bottles = [[0, 0], [1, 1], []]
	ld.bottle_caps = [2, 2, 2]
	var val1: Dictionary = Validator.validate(ld)
	check(val1["ok"], "var caps: valid small bottles (%s)" % str(val1["errors"]))
	ld.bottles = [[0, 0, 0], [1, 1], []]
	ld.bottle_caps = [2, 2, 2]
	var val2: Dictionary = Validator.validate(ld)
	check(not val2["ok"], "var caps: bottle longer than its own size is invalid")
	ld.bottles = [[0, 0, 0], [0], []]
	ld.bottle_caps = [3, 2, 2]
	var val3: Dictionary = Validator.validate(ld)
	check(not val3["ok"], "var caps: color heavier than every bottle is invalid")
	# Serialization round trip with mixed sizes.
	var mixed: LevelData = LevelDataScript.new()
	mixed.level_name = "Mixed"
	mixed.capacity = 3
	mixed.bottles = [[0, 0], [1, 1, 1], []]
	mixed.bottle_caps = [2, 3, 4]
	check(not mixed.is_uniform_sizes(), "var caps: mixed sizes detected")
	var dict: Dictionary = mixed.to_dict()
	check(dict.has("bottle_caps"), "var caps: dict stores bottle_caps when mixed")
	var parsed_v: Variant = JSON.parse_string(JSON.stringify(dict))
	var parsed: LevelData = LevelDataScript.from_dict(parsed_v)
	check(parsed.caps() == [2, 3, 4], "var caps: caps survive JSON round trip (%s)" % str(parsed.caps()))
	check(parsed.capacity == 4, "var caps: capacity normalised to max (%d)" % parsed.capacity)
	check(parsed.caps() == mixed.caps() and not parsed.is_uniform_sizes(), "var caps: parsed level stays mixed")
	var uni: LevelData = LevelDataScript.new()
	uni.capacity = 4
	uni.bottles = [[0, 1], [1, 0], []]
	check(uni.is_uniform_sizes(), "var caps: uniform by default")
	check(not uni.to_dict().has("bottle_caps"), "var caps: uniform levels omit bottle_caps")
	check(uni.caps() == [4, 4, 4], "var caps: caps fall back to capacity")
	# Solver with per-bottle sizes.
	var sol_bottles: Array = [[0, 0], [0], [1], [1], []]
	var sol_caps: Array = [2, 2, 2, 2, 3]
	var sol: Dictionary = Solver.solve(sol_bottles, sol_caps, 40000)
	check(int(sol["status"]) == Solver.Status.SOLVABLE, "var caps: mixed-size puzzle solvable")
	if int(sol["status"]) == Solver.Status.SOLVABLE:
		check(Rules.is_won(_replay(sol_bottles, sol_caps, sol["moves"])), "var caps: mixed-size replay wins")
	var dead: Dictionary = Solver.solve([[0, 0], [0], []], [2, 2, 2], 40000)
	check(int(dead["status"]) == Solver.Status.UNSOLVABLE, "var caps: color that fits nowhere is unsolvable")
	# Layout: mixed heights, one row, bottom-aligned on a shared baseline.
	var layout: Dictionary = Layout.compute([6, 2, 4], Vector2(1200, 500))
	var pos: Array = layout["positions"]
	var w_l: float = float(layout["width"])
	check(pos.size() == 3 and w_l > 20.0, "var caps: layout produced positions")
	check(int(layout["cols"]) == 3 and int(layout["rows"]) == 1, "var caps: layout picks one row (%s x %s)" % [str(layout["cols"]), str(layout["rows"])])
	if pos.size() == 3:
		var y0: float = (pos[0] as Vector2).y
		var y1: float = (pos[1] as Vector2).y
		var y2: float = (pos[2] as Vector2).y
		var b0: float = y0 + BottleArtScript.total_height(w_l, 6)
		var b1: float = y1 + BottleArtScript.total_height(w_l, 2)
		var b2: float = y2 + BottleArtScript.total_height(w_l, 4)
		check(absf(b0 - b1) < 0.01 and absf(b0 - b2) < 0.01, "var caps: bottles bottom-aligned (%.2f %.2f %.2f)" % [b0, b1, b2])
		check(y0 < y1 and y1 > y2, "var caps: taller bottles start higher")


func _test_hidden_and_codec() -> void:
	# Hidden flag round trip.
	var ld: LevelData = LevelDataScript.new()
	ld.level_name = "Hidden One"
	ld.capacity = 3
	ld.bottles = [[0, 1], [1, 0], []]
	ld.hidden = true
	check(bool(ld.to_dict().get("hidden", false)), "hidden: stored in dict")
	var json_v: Variant = JSON.parse_string(JSON.stringify(ld.to_dict()))
	var back: LevelData = LevelDataScript.from_dict(json_v)
	check(back.hidden, "hidden: restored from JSON")
	check(back.duplicate_data().hidden, "hidden: duplicated")
	# Campaign hidden levels.
	check(CampaignScript.get_level(8).hidden, "hidden: campaign level 8 is hidden")
	check(CampaignScript.get_level(12).hidden, "hidden: campaign level 12 is hidden")
	check(not CampaignScript.get_level(7).hidden, "hidden: campaign level 7 is visible")
	check(not CampaignScript.get_level(10).hidden, "hidden: campaign level 10 is visible")
	# Level codec round trip with every feature: name, mixed caps, hidden.
	var src: LevelData = LevelDataScript.new()
	src.level_name = "Share Me"
	src.capacity = 5
	src.bottles = [[0, 0], [1, 2, 2], [3, 3, 3, 3], []]
	src.bottle_caps = [2, 3, 4, 5]
	src.hidden = true
	var code: String = Codec.encode(src)
	check(code.begins_with("CS1:"), "codec: code has prefix")
	var dec: LevelData = Codec.decode(code)
	check(dec != null, "codec: decodes its own code")
	if dec != null:
		check(dec.level_name == "Share Me", "codec: name survives")
		check(dec.bottles == src.bottles, "codec: bottles survive")
		check(dec.caps() == [2, 3, 4, 5], "codec: caps survive (%s)" % str(dec.caps()))
		check(dec.hidden, "codec: hidden survives")
		check(dec.capacity == 5, "codec: capacity normalised to max")
	# Tolerates whitespace / newlines in pasted codes.
	var spaced: String = "  " + code.substr(0, 20) + "\n" + code.substr(20) + "  "
	check(Codec.decode(spaced) != null, "codec: whitespace tolerated")
	# Rejects junk.
	check(Codec.decode("") == null, "codec: empty rejected")
	check(Codec.decode("hello world") == null, "codec: plain text rejected")
	check(Codec.decode("CS1:") == null, "codec: empty payload rejected")
	check(Codec.decode("CS1:AAAA") == null, "codec: garbage payload rejected")
	# Decoded invalid levels still fail validation.
	var bad: LevelData = LevelDataScript.new()
	bad.capacity = 2
	bad.bottles = [[0, 0, 0], [0], []]
	var bad_dec: LevelData = Codec.decode(Codec.encode(bad))
	check(bad_dec != null and not bool(Validator.validate(bad_dec)["ok"]), "codec: invalid level decodes but fails validation")

