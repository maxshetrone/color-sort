extends Node
## Dev tool: captures screenshots of every screen into user://shots for review.
## Run (windowed, not headless): godot --path color-sort res://tests/screenshot.tscn

const OUT_DIR := "user://shots"

var _game: Node = null


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	App.navigation_enabled = false
	App.campaign_level = 1
	App.campaign_best_moves = {}
	App.custom_levels = []
	App.editor_draft = {}
	App.pending_level = null
	App.random_prefs = {"colors": 5, "capacity": 4, "empties": 2, "shuffle": 1}
	await _shot_menu()
	await _shot_random_setup()
	await _shot_game_campaign()
	await _shot_pouring_and_hint()
	await _shot_bottom_row_pour()
	await _shot_dense_level()
	await _shot_mixed_game()
	await _shot_hidden_game()
	await _shot_win()
	await _shot_editor()
	await _shot_my_levels()
	await _shot_settings()
	await _shot_stats()
	await _shot_daily_archive()
	await _shot_time_attack()
	await _shot_challenge_and_timed_games()
	print("SCREENSHOTS_DONE")
	App.navigation_enabled = true
	get_tree().quit(0)


func _new_scene(path: String) -> Node:
	var ps: PackedScene = load(path)
	var n: Node = ps.instantiate()
	add_child(n)
	return n


func _capture(file_name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(OUT_DIR.path_join(file_name))
	print("saved ", file_name)


func _drop(n: Node) -> void:
	for c in get_children():
		if c is CanvasLayer:
			c.queue_free()
	if n != null:
		n.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _timer(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _wait_idle(game: Node, timeout: float = 8.0) -> void:
	var t: float = 0.0
	while t < timeout and is_instance_valid(game) and int(game.phase) != 0:
		await get_tree().process_frame
		t += get_process_delta_time()


func _shot_menu() -> void:
	var menu := _new_scene("res://scenes/main_menu.tscn")
	await _timer(0.9)
	await _capture("01_menu.png")
	await _drop(menu)


func _shot_random_setup() -> void:
	var rs := _new_scene("res://scenes/random_setup.tscn")
	await _timer(0.4)
	await _capture("02_random_setup.png")
	await _drop(rs)


func _shot_game_campaign() -> void:
	App.start_campaign(6)
	var game := _new_scene("res://scenes/game.tscn")
	await _timer(0.5)
	await _capture("03_game_level6.png")
	game._select(0)
	await _timer(0.35)
	await _capture("04_game_selected.png")
	_game = game


func _shot_pouring_and_hint() -> void:
	var game: Node = _game
	game._deselect()
	await _timer(0.3)
	game._on_hint_pressed()
	await _timer(0.45)
	await _capture("05_game_hint.png")
	game._clear_hints()
	await _timer(0.25)
	var res: Dictionary = LevelSolver.solve(game.bottles, game.level.capacity, 30000)
	if int(res["status"]) == LevelSolver.Status.SOLVABLE and (res["moves"] as Array).size() > 0:
		var mv: Dictionary = (res["moves"] as Array)[0]
		var vf: BottleView = game.views[int(mv["from"])]
		vf.tapped.emit(vf)
		await _timer(0.3)
		var vt: BottleView = game.views[int(mv["to"])]
		vt.tapped.emit(vt)
		await _timer(0.34)
		await _capture("06a_pour_tilt.png")
		await _timer(0.32)
		await _capture("06_game_pouring.png")
		await _wait_idle(game)
		await _timer(0.1)
		await _capture("07_game_after_pour.png")
	await _drop(game)
	_game = null


func _shot_bottom_row_pour() -> void:
	# A pour whose destination sits in the bottom row: the stream must travel
	# DOWN into that bottle (regression for the stream coordinate bug).
	var ld: LevelData = LevelData.new()
	ld.level_name = "Bottom Row Pour"
	ld.capacity = 3
	ld.bottles = [[0, 1, 1], [1, 0, 0], [], [], []]
	App.pending_level = ld
	App.pending_origin = "custom"
	App.pending_return_scene = App.SCENE_MY_LEVELS
	App.pending_campaign_number = 0
	App.pending_level_id = ""
	var game := _new_scene("res://scenes/game.tscn")
	await _timer(0.4)
	# 5 bottles: 3 in the top row, 2 in the bottom row -> index 3 is bottom-left.
	game._select(0)
	await _timer(0.25)
	var vt: BottleView = game.views[3]
	vt.tapped.emit(vt)
	await _timer(0.70)
	await _capture("13_pour_bottom_row.png")
	await _wait_idle(game)
	await _timer(0.1)
	await _capture("14_pour_bottom_row_done.png")
	await _drop(game)
	App.pending_level = null


func _shot_mixed_game() -> void:
	var ld: LevelData = LevelData.new()
	ld.level_name = "Odd Sizes"
	ld.capacity = 5
	ld.bottles = [[0, 1], [1, 0], [2, 2], [3, 3], []]
	ld.bottle_caps = [2, 2, 4, 5, 3]
	App.pending_level = ld
	App.pending_origin = "custom"
	App.pending_return_scene = App.SCENE_MY_LEVELS
	App.pending_campaign_number = 0
	App.pending_level_id = ""
	var game := _new_scene("res://scenes/game.tscn")
	await _timer(0.5)
	await _capture("12_game_mixed.png")
	await _drop(game)
	App.pending_level = null


func _shot_hidden_game() -> void:
	var ld: LevelData = LevelData.new()
	ld.level_name = "Mystery Mix"
	ld.capacity = 4
	ld.bottles = [[0, 1, 2, 2], [1, 0, 2], [3, 3, 1, 0], [0], []]
	ld.hidden = true
	App.pending_level = ld
	App.pending_origin = "custom"
	App.pending_return_scene = App.SCENE_MY_LEVELS
	App.pending_campaign_number = 0
	App.pending_level_id = ""
	var game := _new_scene("res://scenes/game.tscn")
	await _timer(0.5)
	await _capture("17_game_hidden.png")
	await _drop(game)
	App.pending_level = null


func _shot_dense_level() -> void:
	App.start_campaign(21)
	var game := _new_scene("res://scenes/game.tscn")
	await _timer(0.5)
	await _capture("11_game_level21.png")
	await _drop(game)


func _shot_win() -> void:
	var ld: LevelData = LevelData.new()
	ld.level_name = "Demo"
	ld.capacity = 2
	ld.bottles = [[0, 1], [1, 0], []]
	App.pending_level = ld
	App.pending_origin = "campaign"
	App.pending_return_scene = App.SCENE_MAIN
	App.pending_campaign_number = 1
	var game := _new_scene("res://scenes/game.tscn")
	await _timer(0.3)
	var seq: Array = [[0, 2], [1, 0], [2, 1]]
	for pair in seq:
		var va: BottleView = game.views[int(pair[0])]
		va.tapped.emit(va)
		await _timer(0.25)
		var vb: BottleView = game.views[int(pair[1])]
		vb.tapped.emit(vb)
		await _wait_idle(game)
		await _timer(0.05)
	await _timer(0.45)
	await _capture("08_game_win.png")
	await _drop(game)


func _shot_editor() -> void:
	App.editor_draft = {
		"id": "",
		"name": "Sunset Mix",
		"capacity": 5,
		"bottle_caps": [4, 3, 5, 4, 3],
		"hidden": true,
		"bottles": [[0, 0, 2, 2], [1, 2], [3, 3, 3, 4, 4], [1, 1, 4, 4], []],
	}
	var ed := _new_scene("res://scenes/editor.tscn")
	await _timer(0.5)
	ed._on_swatch_pressed(2)
	var ev: EditBottleView = ed.edit_views[4]
	ev._hover_slot = 1
	ev.queue_redraw()
	await _timer(0.25)
	await _capture("09_editor.png")
	await _drop(ed)


func _shot_my_levels() -> void:
	App.custom_levels = [
		{"id": "a", "name": "Sunset Mix", "capacity": 4, "bottles": [[0, 0, 2, 2], [1, 2], [3, 3, 3], [1, 1, 4, 4], []], "created": 300, "cleared": true},
		{"id": "c", "name": "Odd Sizes", "capacity": 5, "bottle_caps": [2, 2, 4, 5, 3], "bottles": [[0, 1], [1, 0], [2, 2], [3, 3], []], "created": 200, "cleared": false},
		{"id": "d", "name": "Mystery Mix", "capacity": 3, "hidden": true, "bottles": [[0, 1], [1, 0], []], "created": 150, "cleared": false},
		{"id": "b", "name": "Tiny Warm-Up", "capacity": 2, "bottles": [[0, 1], [1, 0], []], "created": 100, "cleared": false},
	]
	var ml := _new_scene("res://scenes/my_levels.tscn")
	await _timer(0.4)
	await _capture("10_my_levels.png")
	await _drop(ml)
	App.custom_levels = []


func _shot_settings() -> void:
	App.campaign_best_moves = {"1": 5, "2": 6, "3": 7, "4": 8, "5": 9, "6": 10}
	App.colorblind = true
	App.theme_id = "ocean"
	var st := _new_scene("res://scenes/settings.tscn")
	await _timer(0.5)
	await _capture("15_settings.png")
	await _drop(st)
	App.campaign_best_moves = {}
	App.colorblind = false
	App.theme_id = "midnight"


func _shot_stats() -> void:
	App.campaign_level = 8
	App.campaign_best_moves = {"1": 5, "2": 6, "3": 7, "4": 8, "5": 9, "6": 10, "7": 12}
	App.stats = {"random_solved": 14, "custom_solved": 6, "daily_solved": 9, "total_moves": 187, "time_attack_solved": 5, "challenge_solved": 3}
	App.daily_streak = 4
	App.daily_best_streak = 6
	App.custom_levels = [{"id": "x", "name": "Demo", "capacity": 4, "bottles": [[0], []], "created": 1, "cleared": false}]
	var sc := _new_scene("res://scenes/stats.tscn")
	await _timer(0.4)
	await _capture("16_stats.png")
	await _drop(sc)
	App.stats = {"random_solved": 0, "custom_solved": 0, "daily_solved": 0, "total_moves": 0, "time_attack_solved": 0, "challenge_solved": 0}
	App.daily_streak = 0
	App.daily_best_streak = 0
	App.campaign_level = 1
	App.campaign_best_moves = {}
	App.custom_levels = []


func _shot_daily_archive() -> void:
	App.daily_results = {App.yesterday_string(): 14}
	var da := _new_scene("res://scenes/daily_archive.tscn")
	await _timer(0.4)
	await _capture("18_daily_archive.png")
	await _drop(da)
	App.daily_results = {}


func _shot_time_attack() -> void:
	App.time_attack_best = {"easy": 25300, "medium": 61200}
	var ta := _new_scene("res://scenes/time_attack.tscn")
	await _timer(0.4)
	await _capture("19_time_attack.png")
	await _drop(ta)
	App.time_attack_best = {}


func _shot_challenge_and_timed_games() -> void:
	# Challenge-mode HUD: undo/scrubber/hint/power-up removed.
	var ld: LevelData = LevelData.new()
	ld.level_name = "Random Puzzle"
	ld.capacity = 4
	ld.bottles = [[0, 1, 2, 3], [1, 0, 3, 2], [2, 3, 0, 1], [3, 2, 1, 0], [], []]
	ld.source = "random"
	ld.meta = {"params": {"colors": 4, "capacity": 4, "empties": 2, "shuffle": 1, "hidden": 0}, "mods": {"no_undo": true, "no_hints": true, "no_powerups": true}}
	App.pending_level = ld
	App.pending_origin = "random"
	App.pending_return_scene = App.SCENE_RANDOM
	App.pending_campaign_number = 0
	App.pending_level_id = ""
	var game := _new_scene("res://scenes/game.tscn")
	await _timer(0.5)
	await _capture("20_game_challenge.png")
	await _drop(game)
	App.pending_level = null
	# Time attack HUD: gold timer in the top bar.
	var tl: LevelData = LevelData.new()
	tl.level_name = "Time Attack"
	tl.capacity = 4
	tl.bottles = [[0, 1, 2, 3], [1, 0, 3, 2], [2, 3, 0, 1], [3, 2, 1, 0], [], []]
	tl.source = "time_attack"
	tl.meta = {"tier": "easy"}
	App.pending_level = tl
	App.pending_origin = "time_attack"
	App.pending_return_scene = App.SCENE_TIME_ATTACK
	var tgame := _new_scene("res://scenes/game.tscn")
	await _timer(0.4)
	tgame._ta_running = true
	tgame._ta_ms = 12340.0
	tgame._refresh_time_label()
	await _timer(0.25)
	await _capture("21_game_time_attack.png")
	await _drop(tgame)
	App.pending_level = null
