extends Node
## Integration test: drives the real scenes with simulated button presses and
## bottle taps (navigation is recorded instead of switching scenes).
## Run: godot --headless --path color-sort res://tests/ui_test.tscn

var _failures: Array[String] = []
var _checks: int = 0


func _ready() -> void:
	await get_tree().process_frame
	App.navigation_enabled = false
	App.campaign_level = 1
	App.campaign_best_moves = {}
	App.custom_levels = []
	App.editor_draft = {}
	App.pending_level = null
	App.pending_level_id = ""
	App.random_prefs = {"colors": 5, "capacity": 4, "empties": 2, "shuffle": 1}
	App.random_mods = {"no_undo": false, "no_hints": false, "no_powerups": false}
	App.daily_results = {}
	App.time_attack_best = {}
	await _test_main_menu()
	await _test_game_campaign()
	await _test_mixed_caps_game()
	await _test_queued_pours()
	await _test_hidden_game()
	await _test_random_setup()
	await _test_editor()
	await _test_my_levels()
	await _test_sharing()
	await _test_editor_extras()
	await _test_settings()
	await _test_daily()
	await _test_daily_archive()
	await _test_time_attack()
	await _test_challenge_modifiers()
	App.navigation_enabled = true
	print("UI checks: %d, failures: %d" % [_checks, _failures.size()])
	for f in _failures:
		print("FAIL: " + f)
	if _failures.is_empty():
		print("ALL_UI_TESTS_PASSED")
		_finish(0)
	else:
		_finish(1)


func _finish(code: int) -> void:
	# Remove the save file created during the test run.
	if FileAccess.file_exists(App.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(App.SAVE_PATH))
	get_tree().quit(code)


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(msg)


func _instantiate(path: String) -> Node:
	var ps: PackedScene = load(path)
	var n: Node = ps.instantiate()
	add_child(n)
	return n


func _close_modals() -> void:
	for c in get_children():
		if c is CanvasLayer:
			c.queue_free()
	await get_tree().process_frame


func _collect_buttons(node: Node, out: Array) -> void:
	if node is Button:
		out.append(node)
	for c in node.get_children():
		_collect_buttons(c, out)


func _find_button(node: Node, text_part: String, exact: bool = false) -> Button:
	if node is Button:
		var b: Button = node
		var matched: bool = (b.text == text_part) if exact else b.text.contains(text_part)
		if matched:
			return b
	for c in node.get_children():
		var r: Button = _find_button(c, text_part, exact)
		if r != null:
			return r
	return null


func _wait_idle(game, timeout: float = 8.0) -> void:
	var t: float = 0.0
	while t < timeout:
		if not is_instance_valid(game):
			return
		if int(game.phase) == 0:
			return
		await get_tree().process_frame
		t += get_process_delta_time()


func _tap_bottle(game, idx: int) -> void:
	var v: BottleView = game.views[idx]
	v.tapped.emit(v)


## Sends a keyboard press+release through the viewport input pipeline.
func _push_key(keycode: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	get_viewport().push_input(ev)
	await get_tree().process_frame
	var ev_up := InputEventKey.new()
	ev_up.keycode = keycode
	ev_up.physical_keycode = keycode
	ev_up.pressed = false
	get_viewport().push_input(ev_up)
	await get_tree().process_frame


# ------------------------------------------------------------------ main menu

func _test_main_menu() -> void:
	App.last_requested_scene = ""
	var menu := _instantiate("res://scenes/main_menu.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	var play_btn := _find_button(menu, "Play", false)
	check(play_btn != null, "menu: play button exists")
	if play_btn != null:
		check(play_btn.text.contains("Level 1"), "menu: play button shows current level (%s)" % play_btn.text)
		play_btn.pressed.emit()
		check(App.last_requested_scene == App.SCENE_GAME, "menu: Play requests game scene")
		check(App.pending_origin == "campaign" and int(App.pending_campaign_number) == 1, "menu: Play starts campaign level 1")
		check(App.pending_level != null and (App.pending_level as LevelData).bottles.size() > 0, "menu: Play prepares level data")
	App.pending_level = null
	var rb := _find_button(menu, "Random Puzzle", true)
	if rb != null:
		rb.pressed.emit()
	check(App.last_requested_scene == App.SCENE_RANDOM, "menu: Random Puzzle requests setup scene")
	var eb := _find_button(menu, "Level Editor", true)
	if eb != null:
		eb.pressed.emit()
	check(App.last_requested_scene == App.SCENE_EDITOR, "menu: Level Editor requests editor scene")
	var mb := _find_button(menu, "My Levels", true)
	if mb != null:
		mb.pressed.emit()
	check(App.last_requested_scene == App.SCENE_MY_LEVELS, "menu: My Levels requests list scene")
	var daily_btn := _find_button(menu, "Daily Challenge", false)
	check(daily_btn != null, "menu: daily challenge button exists")
	if daily_btn != null:
		App.last_requested_scene = ""
		daily_btn.pressed.emit()
		check(App.last_requested_scene == App.SCENE_GAME, "menu: Daily requests game scene")
		check(App.pending_origin == "daily", "menu: Daily sets daily origin")
		check(App.pending_level != null and str((App.pending_level as LevelData).meta.get("daily", "")) == App.today_string(), "menu: daily level carries today's date")
	App.pending_level = null
	var archive_btn := _find_button(menu, "Daily Archive", true)
	check(archive_btn != null, "menu: Daily Archive button exists")
	if archive_btn != null:
		App.last_requested_scene = ""
		archive_btn.pressed.emit()
		check(App.last_requested_scene == App.SCENE_ARCHIVE, "menu: Daily Archive requests archive scene")
	var ta_btn := _find_button(menu, "Time Attack", true)
	check(ta_btn != null, "menu: Time Attack button exists")
	if ta_btn != null:
		App.last_requested_scene = ""
		ta_btn.pressed.emit()
		check(App.last_requested_scene == App.SCENE_TIME_ATTACK, "menu: Time Attack requests time attack scene")
	var set_btn := _find_button(menu, "Settings", true)
	check(set_btn != null, "menu: settings button exists")
	if set_btn != null:
		set_btn.pressed.emit()
	check(App.last_requested_scene == App.SCENE_SETTINGS, "menu: Settings requests settings scene")
	var stats_btn := _find_button(menu, "Stats", true)
	check(stats_btn != null, "menu: stats button exists")
	if stats_btn != null:
		stats_btn.pressed.emit()
	check(App.last_requested_scene == App.SCENE_STATS, "menu: Stats requests stats scene")
	var how := _find_button(menu, "How to Play", true)
	check(how != null, "menu: How to Play button exists")
	if how != null:
		how.pressed.emit()
	await get_tree().process_frame
	var modal_found: bool = false
	for c in get_children():
		if c is CanvasLayer and (c as CanvasLayer).layer == UiModal.LAYER_MODAL:
			modal_found = true
	check(modal_found, "menu: How to Play opens a modal")
	await _close_modals()
	menu.queue_free()
	await get_tree().process_frame


# --------------------------------------------------------------- gameplay

func _test_game_campaign() -> void:
	# Solvable in 3 pours: [0,1] [1,0] []  with capacity 2.
	var ld: LevelData = LevelData.new()
	ld.level_name = "Test"
	ld.capacity = 2
	ld.bottles = [[0, 1], [1, 0], []]
	App.pending_level = ld
	App.pending_origin = "campaign"
	App.pending_return_scene = App.SCENE_MAIN
	App.pending_campaign_number = 1
	App.pending_level_id = ""
	var game := _instantiate("res://scenes/game.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	check(game.views.size() == 3, "game: three bottle views")
	check(game.board.size.x > 100.0 and game.board.size.y > 100.0, "game: board has a size (%s)" % str(game.board.size))
	check(game.views[0].base_pos != Vector2.ZERO or game.views[1].base_pos != Vector2.ZERO, "game: bottles laid out")
	# Pause menu pauses the tree; Resume un-pauses it.
	game._on_pause_pressed()
	check(get_tree().paused, "game: pause pauses the tree")
	await get_tree().process_frame
	var pause_btns: Array = []
	for c in get_children():
		if c is CanvasLayer:
			_collect_buttons(c, pause_btns)
	var resume_btn: Button = null
	for b in pause_btns:
		if (b as Button).text == "Resume":
			resume_btn = b
	check(resume_btn != null, "game: pause menu has Resume")
	if resume_btn != null:
		resume_btn.pressed.emit()
	await get_tree().process_frame
	check(not get_tree().paused, "game: resume un-pauses the tree")
	await _close_modals()
	# Tapping an empty bottle with nothing selected does nothing.
	_tap_bottle(game, 2)
	await get_tree().create_timer(0.05).timeout
	check(int(game.selected_idx) == -1, "game: tapping empty bottle does nothing")
	# Select bottle 0, pour 0 -> 2.
	_tap_bottle(game, 0)
	await get_tree().create_timer(0.25).timeout
	check(int(game.selected_idx) == 0, "game: first tap selects bottle")
	check(game.views[0].selected, "game: selected view flagged")
	_tap_bottle(game, 2)
	await _wait_idle(game)
	check(game.bottles == [[0], [1, 0], [1]], "game: pour 0->2 applied (%s)" % str(game.bottles))
	check(int(game.moves) == 1, "game: moves incremented")
	check(not game.won, "game: not won yet")
	check(game.views[2].colors == [1], "game: view synced with model")
	# Undo.
	game._on_undo_pressed()
	check(game.bottles == [[0, 1], [1, 0], []], "game: undo restores state")
	check(int(game.moves) == 0, "game: undo resets move count")
	# Redo and the undo-history scrubber.
	game._on_redo_pressed()
	check(game.bottles == [[0], [1, 0], [1]] and int(game.moves) == 1, "game: redo reapplies the pour")
	check(int(game.scrubber.max_value) == 1, "game: scrubber range matches history (%d)" % int(game.scrubber.max_value))
	game._on_scrubber_changed(0.0)
	check(game.bottles == [[0, 1], [1, 0], []] and int(game.moves) == 0, "game: scrubber rewinds to the start")
	game._on_scrubber_changed(1.0)
	check(game.bottles == [[0], [1, 0], [1]] and int(game.moves) == 1, "game: scrubber jumps forward again")
	game._on_undo_pressed()
	check(game.bottles == [[0, 1], [1, 0], []] and int(game.moves) == 0, "game: undo still works after scrubbing")
	# Illegal pour attempt: select 0 (top 1), tap 1 (top 0) -> switches selection.
	_tap_bottle(game, 0)
	await get_tree().create_timer(0.2).timeout
	_tap_bottle(game, 1)
	await get_tree().create_timer(0.1).timeout
	check(int(game.selected_idx) == 1, "game: illegal target switches selection")
	check(game.bottles == [[0, 1], [1, 0], []], "game: illegal pour leaves state")
	check(int(game.moves) == 0, "game: illegal pour does not count")
	# Tapping the selected bottle again deselects.
	_tap_bottle(game, 1)
	await get_tree().create_timer(0.1).timeout
	check(int(game.selected_idx) == -1, "game: tapping selected bottle deselects")
	# Hint suggests a legal move.
	game._on_hint_pressed()
	check(game._hint_indices.size() == 2, "game: hint highlights two bottles")
	if game._hint_indices.size() == 2:
		var hf: int = int(game._hint_indices[0])
		var ht: int = int(game._hint_indices[1])
		check(LevelRules.can_pour(game.bottles, 2, hf, ht), "game: hint move is legal")
	game._clear_hints()
	# Reset restores the puzzle.
	game._reset_board()
	check(game.bottles == [[0, 1], [1, 0], []] and int(game.moves) == 0 and not game.won, "game: reset restores puzzle")
	# Power-up: +Bottle adds one spare bottle, usable once per puzzle.
	check(int(game._extra_bottles_left) == 1, "game: one bottle power-up available")
	game._on_add_bottle_pressed()
	check(game.views.size() == 4 and game.bottles.size() == 4, "game: +Bottle adds a bottle (%d)" % game.views.size())
	check(int(game._extra_bottles_left) == 0 and game.add_btn.disabled, "game: power-up used up")
	_tap_bottle(game, 0)
	await get_tree().create_timer(0.2).timeout
	_tap_bottle(game, 3)
	await _wait_idle(game)
	check(game.bottles == [[0], [1, 0], [], [1]], "game: pour into the extra bottle works (%s)" % str(game.bottles))
	game._reset_board()
	check(game.views.size() == 3 and game.bottles == [[0, 1], [1, 0], []], "game: restart removes the extra bottle")
	check(int(game._extra_bottles_left) == 1 and not game.add_btn.disabled, "game: restart restores the power-up")
	# Keyboard navigation: arrows move the cursor, Enter taps.
	await _push_key(KEY_RIGHT)
	check(int(game._cursor_idx) == 0, "keys: first arrow focuses bottle 0")
	await _push_key(KEY_ENTER)
	await get_tree().create_timer(0.2).timeout
	check(int(game.selected_idx) == 0, "keys: Enter selects the cursor bottle")
	await _push_key(KEY_RIGHT)
	check(int(game._cursor_idx) == 1, "keys: right arrow moves the cursor")
	await _push_key(KEY_ENTER)
	await get_tree().create_timer(0.15).timeout
	check(int(game.selected_idx) == 1, "keys: Enter on a mismatch switches selection")
	await _push_key(KEY_ENTER)
	await get_tree().create_timer(0.1).timeout
	check(int(game.selected_idx) == -1, "keys: Enter again deselects")
	check(game.bottles == [[0, 1], [1, 0], []], "keys: no pour happened from the mismatch")
	game._reset_board()
	# Solve it: 0->2, 1->0, 2->1.
	_tap_bottle(game, 0)
	await get_tree().create_timer(0.2).timeout
	_tap_bottle(game, 2)
	await _wait_idle(game)
	_tap_bottle(game, 1)
	await get_tree().create_timer(0.2).timeout
	_tap_bottle(game, 0)
	await _wait_idle(game)
	_tap_bottle(game, 2)
	await get_tree().create_timer(0.2).timeout
	_tap_bottle(game, 1)
	await _wait_idle(game)
	check(game.won, "game: solved state triggers win")
	check(LevelRules.is_won(game.bottles), "game: model is won")
	check(int(game.moves) == 3, "game: win in 3 moves (%d)" % int(game.moves))
	check(int(App.campaign_level) == 2, "game: campaign progress advanced")
	check(int(App.campaign_best_moves.get("1", -1)) == 3, "game: best moves recorded")
	await get_tree().process_frame
	var modal_btns: Array = []
	for c in get_children():
		if c is CanvasLayer:
			_collect_buttons(c, modal_btns)
	var next_btn: Button = null
	for b in modal_btns:
		if (b as Button).text == "Next Level":
			next_btn = b
	check(next_btn != null, "game: win modal has Next Level button")
	if next_btn != null:
		App.last_requested_scene = ""
		next_btn.pressed.emit()
		check(App.last_requested_scene == App.SCENE_GAME, "game: Next Level requests game scene")
		check(int(App.pending_campaign_number) == 2, "game: Next Level prepares level 2")
		check(App.pending_level != null and int((App.pending_level as LevelData).meta.get("level", 0)) == 2, "game: next level data is level 2")
	App.pending_level = null
	await _close_modals()
	game.queue_free()
	await get_tree().process_frame


# ------------------------------------------------- mixed bottle sizes (game)

func _test_mixed_caps_game() -> void:
	# Per-bottle sizes: pours are capped by the destination bottle's own size.
	# caps [4, 2, 2]: the 4 layers of color 0 must end up in the big bottle.
	var ld: LevelData = LevelData.new()
	ld.level_name = "Mixed Sizes"
	ld.capacity = 4
	ld.bottles = [[0, 0, 0], [0], []]
	ld.bottle_caps = [4, 2, 2]
	App.pending_level = ld
	App.pending_origin = "custom"
	App.pending_return_scene = App.SCENE_MY_LEVELS
	App.pending_campaign_number = 0
	App.pending_level_id = ""
	var game := _instantiate("res://scenes/game.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	check(game.views.size() == 3, "mixed: three bottle views")
	check(int(game.views[0].capacity) == 4 and int(game.views[1].capacity) == 2, "mixed: views use per-bottle sizes")
	check(game.views[0].size.y > game.views[1].size.y, "mixed: bigger bottle is drawn taller")
	var bottom0: float = game.views[0].base_pos.y + game.views[0].size.y
	var bottom1: float = game.views[1].base_pos.y + game.views[1].size.y
	check(absf(bottom0 - bottom1) < 0.5, "mixed: bottles bottom-aligned (%.1f vs %.1f)" % [bottom0, bottom1])
	# Hint works with mixed sizes.
	game._on_hint_pressed()
	check(game._hint_indices.size() == 2, "mixed: hint highlights two bottles")
	if game._hint_indices.size() == 2:
		check(LevelRules.can_pour(game.bottles, [4, 2, 2], int(game._hint_indices[0]), int(game._hint_indices[1])), "mixed: hint move is legal")
	game._clear_hints()
	# Pour from the big bottle into the small one: only 1 layer fits.
	_tap_bottle(game, 0)
	await get_tree().create_timer(0.25).timeout
	_tap_bottle(game, 1)
	# Regression: while the stream runs it must end inside the destination
	# bottle (below its rim) and flow downward from the pouring mouth.
	var guard: int = 0
	while not (game.stream.active and int(game.phase) == 1) and guard < 1200:
		await get_tree().process_frame
		guard += 1
	await get_tree().create_timer(0.20).timeout
	if int(game.phase) == 1 and game.stream.active:
		var dst_view: BottleView = game.views[1]
		var dst_rect: Rect2 = Rect2(dst_view.position, dst_view.size).grow(3.0)
		check(dst_rect.has_point(game.stream.end_point), "mixed: stream lands inside the destination bottle (%s in %s)" % [str(game.stream.end_point), str(dst_rect)])
		check(game.stream.start_point.y < game.stream.end_point.y, "mixed: stream flows downward (%s -> %s)" % [str(game.stream.start_point), str(game.stream.end_point)])
	else:
		check(false, "mixed: stream was active during the pour")
	await _wait_idle(game)
	check(game.bottles == [[0, 0], [0, 0], []], "mixed: pour capped by small bottle (%s)" % str(game.bottles))
	check(game.views[1].colors == [0, 0], "mixed: small view synced")
	check(int(game.moves) == 1, "mixed: move counted")
	# The small bottle is now full: tapping it switches selection instead.
	_tap_bottle(game, 0)
	await get_tree().create_timer(0.25).timeout
	_tap_bottle(game, 1)
	await get_tree().create_timer(0.12).timeout
	check(int(game.selected_idx) == 1, "mixed: full small bottle cannot receive (selection switches)")
	check(game.bottles == [[0, 0], [0, 0], []], "mixed: state unchanged after illegal pour")
	_tap_bottle(game, 1)
	await get_tree().create_timer(0.12).timeout
	# Pour the small bottle back into the big one: both layers fit -> win.
	_tap_bottle(game, 1)
	await get_tree().create_timer(0.25).timeout
	_tap_bottle(game, 0)
	await _wait_idle(game)
	check(game.bottles == [[0, 0, 0, 0], [], []], "mixed: large bottle accepts the full run (%s)" % str(game.bottles))
	check(game.won, "mixed: solved mixed-size puzzle triggers win")
	check(int(game.moves) == 2, "mixed: win in 2 moves (%d)" % int(game.moves))
	App.pending_level = null
	await _close_modals()
	game.queue_free()
	await get_tree().process_frame


# ------------------------------------------------------------- random setup

func _test_random_setup() -> void:
	var rs := _instantiate("res://scenes/random_setup.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	rs.colors_stepper.set_value(4)
	rs.capacity_stepper.set_value(3)
	rs.empties_stepper.set_value(2)
	rs.shuffle_stepper.set_value(0)
	check(rs.preview_label.text.contains("12 units"), "random: preview updates (%s)" % rs.preview_label.text)
	App.last_requested_scene = ""
	var gen_btn := _find_button(rs, "Generate Puzzle", true)
	check(gen_btn != null, "random: generate button exists")
	if gen_btn != null:
		gen_btn.pressed.emit()
	check(App.last_requested_scene == App.SCENE_GAME, "random: generate requests game scene")
	check(App.pending_origin == "random", "random: origin is random")
	var ld: LevelData = App.pending_level
	check(ld != null, "random: level generated")
	if ld != null:
		check(ld.bottles.size() == 6, "random: 4 colors + 2 empties = 6 bottles")
		check(ld.capacity == 3, "random: capacity 3")
		check(ld.total_units() == 12, "random: 12 units")
		check(not LevelRules.is_won(ld.bottles), "random: scrambled")
		var res: Dictionary = LevelSolver.solve(ld.bottles, ld.capacity, 40000)
		check(int(res["status"]) == LevelSolver.Status.SOLVABLE, "random: generated level is solvable")
		check(int((ld.meta.get("params", {}) as Dictionary).get("colors", 0)) == 4, "random: params stored in meta")
	check(int(App.random_prefs.get("colors", 0)) == 4, "random: prefs remembered")
	App.pending_level = null
	rs.queue_free()
	await get_tree().process_frame


# ------------------------------------------------------------------- editor

func _slot_point(ed, bottle_idx: int, slot: int) -> Vector2:
	var v: EditBottleView = ed.edit_views[bottle_idx]
	return Vector2(v.body_w * 0.5, v.cav_bot - (float(slot) + 0.5) * v.slot_h)


func _paint(ed, bottle_idx: int, slot: int, color_idx: int) -> void:
	ed._on_swatch_pressed(color_idx)
	var v: EditBottleView = ed.edit_views[bottle_idx]
	v._last_slot = -1
	v._paint_at(_slot_point(ed, bottle_idx, slot))


func _erase_slot(ed, bottle_idx: int, slot: int) -> void:
	var v: EditBottleView = ed.edit_views[bottle_idx]
	v._erase_at(_slot_point(ed, bottle_idx, slot))


func _test_editor() -> void:
	App.editor_draft = {}
	App.custom_levels = []
	var ed := _instantiate("res://scenes/editor.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	check(ed.edit_views.size() == 5, "editor: default 5 bottles")
	check(int(ed.level.capacity) == 4, "editor: default capacity 4")
	check(ed.edit_views[0].body_w > 20.0, "editor: bottles sized (%f)" % ed.edit_views[0].body_w)
	check(ed.status_label.text.contains("Needs work"), "editor: empty level shows issue")
	# Paint bottle 0: color 0 in slots 0-1, color 1 in slots 2-3 -> [0,0,1,1]
	_paint(ed, 0, 1, 0)
	_paint(ed, 0, 3, 1)
	check(ed.level.bottles[0] == [0, 0, 1, 1], "editor: click fills slots (%s)" % str(ed.level.bottles[0]))
	# Paint bottle 1: color 1 in slots 0-1, color 0 in slots 2-3 -> [1,1,0,0]
	_paint(ed, 1, 1, 1)
	_paint(ed, 1, 3, 0)
	check(ed.level.bottles[1] == [1, 1, 0, 0], "editor: second bottle painted (%s)" % str(ed.level.bottles[1]))
	# Recolor a single layer, then recolor back.
	_paint(ed, 0, 3, 2)
	check(ed.level.bottles[0] == [0, 0, 1, 2], "editor: recolor one layer")
	_paint(ed, 0, 3, 1)
	check(ed.level.bottles[0] == [0, 0, 1, 1], "editor: recolor back")
	# Erase with right click, then rebuild bottle 1.
	_erase_slot(ed, 1, 0)
	check(ed.level.bottles[1] == [1, 0, 0], "editor: erase shifts layers (%s)" % str(ed.level.bottles[1]))
	while ed.level.bottles[1].size() > 0:
		_erase_slot(ed, 1, 0)
	check(ed.level.bottles[1].is_empty(), "editor: bottle emptied via eraser")
	_paint(ed, 1, 1, 1)
	_paint(ed, 1, 3, 0)
	check(ed.level.bottles[1] == [1, 1, 0, 0], "editor: bottle rebuilt (%s)" % str(ed.level.bottles[1]))
	# Status / validation / draft.
	check(ed.status_label.text.contains("Looks good"), "editor: valid state reported (%s)" % ed.status_label.text)
	check(bool(LevelValidator.validate(ed.level)["ok"]), "editor: validator ok")
	check(not App.editor_draft.is_empty() and (App.editor_draft["bottles"] as Array)[0] == [0, 0, 1, 1], "editor: draft autosaved")
	# Solvability check.
	ed._on_check_pressed()
	check(int(ed._solv_status) == LevelSolver.Status.SOLVABLE, "editor: solver says solvable")
	check(ed.solv_label.text.contains("solvable"), "editor: solvability label updated (%s)" % ed.solv_label.text)
	await _test_editor_save_and_reopen(ed)


func _test_editor_save_and_reopen(ed) -> void:
	# Bottle size stepper logic: shrink trims layers, grow restores capacity.
	ed._apply_capacity(3)
	check(int(ed.level.capacity) == 3, "editor: capacity applied")
	check(ed.level.bottles[0] == [0, 0, 1], "editor: shrink trims layers (%s)" % str(ed.level.bottles[0]))
	check(ed.level.bottles[1] == [1, 1, 0], "editor: shrink trims bottle 1 (%s)" % str(ed.level.bottles[1]))
	ed._apply_capacity(4)
	check(int(ed.level.capacity) == 4, "editor: capacity grown back")
	# Per-bottle sizes: bottle 0 taller, bottle 1 shorter (it holds 3 layers).
	ed._on_bottle_resize(0, 1)
	ed._on_bottle_resize(0, 1)
	ed._on_bottle_resize(1, -1)
	check(ed.level.caps() == [6, 3, 4, 4, 4], "editor: per-bottle caps (%s)" % str(ed.level.caps()))
	check(int(ed.level.capacity) == 6, "editor: capacity tracks the biggest bottle")
	check(int(ed.edit_views[0]._capacity) == 6 and int(ed.edit_views[1]._capacity) == 3, "editor: views resized individually")
	check(ed.edit_views[0].size.y > ed.edit_views[1].size.y, "editor: taller bottle drawn taller")
	check(ed.size_minus_btns[1].disabled, "editor: shrink disabled while bottle is full")
	ed._on_bottle_resize(1, -1)
	check(int(ed.level.caps()[1]) == 3, "editor: cannot shrink below current layers (%s)" % str(ed.level.caps()))
	check(ed.size_plus_btns[0].disabled, "editor: grow disabled at max size")
	check(not ed.size_plus_btns[2].disabled, "editor: grow still available on other bottles")
	ed._apply_capacity(4)
	check(ed.level.caps() == [4, 4, 4, 4, 4], "editor: all-sizes stepper normalises (%s)" % str(ed.level.caps()))
	# Bottle count: last bottle is empty -> no confirmation needed.
	ed._on_bottles_changed(6)
	check(ed.level.bottles.size() == 6 and ed.edit_views.size() == 6, "editor: add bottle")
	ed._on_bottles_changed(5)
	check(ed.level.bottles.size() == 5 and ed.edit_views.size() == 5, "editor: remove empty bottle")
	# Rebuild the canonical 4-layer layout for saving.
	for bi in 2:
		while ed.level.bottles[bi].size() > 0:
			_erase_slot(ed, bi, 0)
	_paint(ed, 0, 1, 0)
	_paint(ed, 0, 3, 1)
	_paint(ed, 1, 1, 1)
	_paint(ed, 1, 3, 0)
	check(ed.level.bottles[0] == [0, 0, 1, 1] and ed.level.bottles[1] == [1, 1, 0, 0], "editor: rebuilt final layout")
	# Save to library.
	ed.name_edit.text = "Test Level"
	ed._on_name_changed("Test Level")
	ed._on_save_pressed()
	await get_tree().process_frame
	check(App.custom_levels.size() == 1, "editor: level saved to library")
	if App.custom_levels.size() == 1:
		var saved: Dictionary = App.custom_levels[0]
		check(str(saved.get("name", "")) == "Test Level", "editor: saved name")
		check(int(saved.get("capacity", 0)) == 4, "editor: saved capacity")
		check((saved.get("bottles", []) as Array)[0] == [0, 0, 1, 1], "editor: saved bottles")
	check(str(ed.editing_id) != "", "editor: editing id assigned")
	var saved_id: String = str(ed.editing_id)
	# Mixed bottle sizes persist through the library.
	ed._on_bottle_resize(0, 1)
	check(ed.level.caps() == [5, 4, 4, 4, 4], "editor: mixed sizes before save (%s)" % str(ed.level.caps()))
	ed._on_save_pressed()
	await get_tree().process_frame
	check(App.custom_levels.size() == 1, "editor: mixed save updates the same entry")
	if App.custom_levels.size() == 1:
		var saved2: Dictionary = App.custom_levels[0]
		check(saved2.get("bottle_caps", []) == [5, 4, 4, 4, 4], "editor: mixed bottle_caps stored (%s)" % str(saved2.get("bottle_caps", [])))
		var from_lib: LevelData = App.level_data_from_custom(App.custom_levels[0])
		check(from_lib.caps() == [5, 4, 4, 4, 4], "levels: custom level exposes per-bottle caps (%s)" % str(from_lib.caps()))
	await _close_modals()
	# Playtest hands the level to the game scene.
	App.last_requested_scene = ""
	ed._on_playtest_pressed()
	check(App.last_requested_scene == App.SCENE_GAME, "editor: playtest requests game scene")
	check(App.pending_origin == "editor", "editor: playtest origin")
	check(App.pending_return_scene == App.SCENE_EDITOR, "editor: playtest returns to editor")
	check(App.pending_level != null and (App.pending_level as LevelData).bottles[0] == [0, 0, 1, 1], "editor: playtest level data")
	check(App.pending_level != null and (App.pending_level as LevelData).caps() == [5, 4, 4, 4, 4], "editor: playtest keeps bottle sizes")
	App.pending_level = null
	await _close_modals()
	# Reopening the editor restores the draft.
	ed.queue_free()
	await get_tree().process_frame
	var ed2 := _instantiate("res://scenes/editor.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	check(ed2.level.bottles[0] == [0, 0, 1, 1], "editor: draft restored on reopen")
	check(str(ed2.editing_id) == saved_id, "editor: draft keeps editing id")
	check(ed2.level.caps() == [5, 4, 4, 4, 4], "editor: draft restores bottle sizes (%s)" % str(ed2.level.caps()))
	check(int(ed2.edit_views[0]._capacity) == 5, "editor: reopened view sized per bottle")
	ed2.queue_free()
	await get_tree().process_frame


# --------------------------------------------------------------- my levels

func _test_my_levels() -> void:
	var ml := _instantiate("res://scenes/my_levels.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	var play_btn := _find_button(ml, "Play", true)
	check(play_btn != null, "levels: saved level row has Play button")
	var id: String = str(App.custom_levels[0].get("id", "")) if not App.custom_levels.is_empty() else ""
	App.last_requested_scene = ""
	if play_btn != null:
		play_btn.pressed.emit()
	check(App.last_requested_scene == App.SCENE_GAME, "levels: Play requests game scene")
	check(App.pending_origin == "custom" and App.pending_level_id == id, "levels: Play sets custom origin/id")
	check(App.pending_return_scene == App.SCENE_MY_LEVELS, "levels: Play returns to list")
	check(App.pending_level != null and (App.pending_level as LevelData).bottles[0] == [0, 0, 1, 1], "levels: Play loads stored bottles")
	check(App.pending_level != null and (App.pending_level as LevelData).caps() == [5, 4, 4, 4, 4], "levels: Play keeps bottle sizes (%s)" % (str((App.pending_level as LevelData).caps()) if App.pending_level != null else "null"))
	App.pending_level = null
	# Delete flow (modal confirm).
	var del_btn := _find_button(ml, "Delete", true)
	check(del_btn != null, "levels: Delete button exists")
	if del_btn != null:
		del_btn.pressed.emit()
	await get_tree().process_frame
	var confirm_btn: Button = null
	for c in get_children():
		if c is CanvasLayer:
			var btns: Array = []
			_collect_buttons(c, btns)
			for b in btns:
				if (b as Button).text == "Delete":
					confirm_btn = b
	check(confirm_btn != null, "levels: delete confirmation modal shown")
	if confirm_btn != null:
		confirm_btn.pressed.emit()
	await get_tree().process_frame
	check(App.custom_levels.is_empty(), "levels: level deleted")
	ml.queue_free()
	await get_tree().process_frame


# ----------------------------------------------------- queued multi-pours

func _test_queued_pours() -> void:
	# Pours queued while another is animating run back-to-back and solve.
	var ld: LevelData = LevelData.new()
	ld.level_name = "Queue Test"
	ld.capacity = 2
	ld.bottles = [[0, 1], [1, 0], []]
	App.pending_level = ld
	App.pending_origin = "custom"
	App.pending_return_scene = App.SCENE_MY_LEVELS
	App.pending_campaign_number = 0
	App.pending_level_id = ""
	var game := _instantiate("res://scenes/game.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_tap_bottle(game, 0)
	await get_tree().create_timer(0.2).timeout
	_tap_bottle(game, 2)
	await get_tree().process_frame
	await get_tree().process_frame
	check(int(game.phase) == 1, "queue: first pour animating")
	# While it runs: select bottle 1 and queue 1 -> 0.
	_tap_bottle(game, 1)
	await get_tree().process_frame
	check(int(game.selected_idx) == 1, "queue: can select another bottle mid-pour")
	_tap_bottle(game, 0)
	await get_tree().process_frame
	check(game._queued_moves.size() == 1, "queue: second pour queued (%d)" % game._queued_moves.size())
	# The pouring bottle itself can't be picked up mid-flight.
	_tap_bottle(game, 0)
	await get_tree().process_frame
	check(int(game.selected_idx) == -1, "queue: pouring bottle can't be picked up")
	# Wait for the queued second pour to start, then queue the third: 2 -> 1.
	var guard: int = 0
	while int(game._pour_from_idx) != 1 and guard < 1500:
		await get_tree().process_frame
		guard += 1
	check(int(game._pour_from_idx) == 1, "queue: second pour started automatically")
	_tap_bottle(game, 2)
	await get_tree().process_frame
	_tap_bottle(game, 1)
	await get_tree().process_frame
	check(game._queued_moves.size() == 1, "queue: third pour queued (%d)" % game._queued_moves.size())
	# Wait for everything to finish: the puzzle ends solved.
	var t: float = 0.0
	while t < 15.0 and not game.won:
		await get_tree().process_frame
		t += get_process_delta_time()
	check(game.won, "queue: queued pours finish the puzzle")
	check(int(game.moves) == 3, "queue: three pours counted (%d)" % int(game.moves))
	check(LevelRules.is_won(game.bottles), "queue: model is solved")
	App.pending_level = null
	await _close_modals()
	game.queue_free()
	await get_tree().process_frame


# ----------------------------------------------------------- hidden colors

func _test_hidden_game() -> void:
	var ld: LevelData = LevelData.new()
	ld.level_name = "Hidden Demo"
	ld.capacity = 2
	ld.bottles = [[0, 1], [1, 0], []]
	ld.hidden = true
	App.pending_level = ld
	App.pending_origin = "custom"
	App.pending_return_scene = App.SCENE_MY_LEVELS
	App.pending_campaign_number = 0
	App.pending_level_id = ""
	var game := _instantiate("res://scenes/game.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	check(game.views[0].hide_lower and game.views[1].hide_lower, "hidden: bottles start with hidden lower layers")
	check(game.title_label.text.contains("Hidden Colors"), "hidden: title shows the modifier (%s)" % game.title_label.text)
	# Solve: 0->2, 1->0, 2->1 (same tiny puzzle as the campaign test).
	_tap_bottle(game, 0)
	await get_tree().create_timer(0.2).timeout
	_tap_bottle(game, 2)
	await _wait_idle(game)
	_tap_bottle(game, 1)
	await get_tree().create_timer(0.2).timeout
	_tap_bottle(game, 0)
	await _wait_idle(game)
	_tap_bottle(game, 2)
	await get_tree().create_timer(0.2).timeout
	_tap_bottle(game, 1)
	await _wait_idle(game)
	check(game.won, "hidden: puzzle can still be solved to a win")
	var still_hidden: bool = false
	for v in game.views:
		if v.hide_lower:
			still_hidden = true
	check(not still_hidden, "hidden: all colors are revealed on win")
	App.pending_level = null
	await _close_modals()
	game.queue_free()
	await get_tree().process_frame


# ------------------------------------------------------------ level sharing

func _test_sharing() -> void:
	var src: LevelData = LevelData.new()
	src.level_name = "Shared Puzzle"
	src.capacity = 4
	src.bottles = [[0, 0], [1, 1, 1], [2], []]
	src.bottle_caps = [2, 3, 4, 4]
	src.hidden = true
	var code: String = LevelCodec.encode(src)
	var ml := _instantiate("res://scenes/my_levels.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	App.custom_levels = []
	ml._refresh()
	ml._apply_import_code(code)
	check(App.custom_levels.size() == 1, "share: import adds a level")
	if App.custom_levels.size() == 1:
		var e: Dictionary = App.custom_levels[0]
		check(str(e.get("name", "")) == "Shared Puzzle", "share: imported name (%s)" % str(e.get("name", "")))
		check(e.get("bottle_caps", []) == [2, 3, 4, 4], "share: imported caps (%s)" % str(e.get("bottle_caps", [])))
		check(bool(e.get("hidden", false)), "share: imported hidden flag")
		check((e.get("bottles", []) as Array)[0] == [0, 0], "share: imported bottles")
	# Importing the same code again deduplicates the name.
	ml._apply_import_code(code)
	check(App.custom_levels.size() == 2, "share: second import adds another entry")
	if App.custom_levels.size() == 2:
		var names: Array = []
		for e in App.custom_levels:
			names.append(str((e as Dictionary).get("name", "")))
		check(names.has("Shared Puzzle") and names.has("Shared Puzzle (2)"), "share: duplicate names get a suffix (%s)" % str(names))
	# Junk codes are rejected.
	ml._apply_import_code("not a code")
	check(App.custom_levels.size() == 2, "share: junk code is rejected")
	await _close_modals()
	ml.queue_free()
	await get_tree().process_frame
	# The editor can load the code into its draft.
	App.editor_draft = {}
	var ed := _instantiate("res://scenes/editor.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	ed._apply_code(code)
	check(ed.level.bottles[0] == [0, 0] and ed.level.caps() == [2, 3, 4, 4], "share: editor loads code into the draft")
	check(ed.level.hidden, "share: editor loads the hidden flag")
	check(str(ed.name_edit.text) == "Shared Puzzle", "share: editor loads the name")
	# Copy code from the editor produces a decodable code (clipboard permitting).
	ed._on_copy_code_pressed()
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		var clip: String = DisplayServer.clipboard_get()
		if clip.begins_with("CS1:"):
			check(LevelCodec.decode(clip) != null, "share: clipboard code decodes")
	await _close_modals()
	App.custom_levels = []
	ed.queue_free()
	await get_tree().process_frame
	App.editor_draft = {}


# ------------------------------------------------------------- editor extras

func _test_editor_extras() -> void:
	App.editor_draft = {}
	App.custom_levels = []
	var ed := _instantiate("res://scenes/editor.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	check(ed.size_minus_btns.size() == 5 and ed.dup_btns.size() == 5 and ed.lock_btns.size() == 5, "extras: four buttons per bottle")
	# Paint bottle 0 [0,0], grow it to 5, then duplicate it.
	_paint(ed, 0, 1, 0)
	ed._on_bottle_resize(0, 1)
	ed._on_bottle_duplicate(0)
	check(ed.level.bottles.size() == 6, "extras: duplicate adds a bottle")
	check(ed.level.bottles[5] == [0, 0], "extras: duplicate copies the layers (%s)" % str(ed.level.bottles[5]))
	check(ed.level.caps() == [5, 4, 4, 4, 4, 5], "extras: duplicate copies the size (%s)" % str(ed.level.caps()))
	check(ed.edit_views.size() == 6 and ed.dup_btns.size() == 6, "extras: views and buttons rebuilt")
	# Lock bottle 0: painting and erasing are blocked.
	ed._on_bottle_lock(0)
	check(bool(ed.bottle_locked[0]) and ed.edit_views[0].locked, "extras: lock toggles")
	_paint(ed, 0, 3, 2)
	_erase_slot(ed, 0, 0)
	check(ed.level.bottles[0] == [0, 0], "extras: locked bottle ignores edits (%s)" % str(ed.level.bottles[0]))
	ed._on_bottle_lock(0)
	_paint(ed, 0, 3, 2)
	check(ed.level.bottles[0] == [0, 0, 2, 2], "extras: unlocked bottle accepts edits (%s)" % str(ed.level.bottles[0]))
	# Mirror reverses bottles, sizes and lock flags.
	var caps_rev: Array = ed.level.caps()
	caps_rev.reverse()
	ed._on_bottle_lock(1)
	ed._on_mirror_pressed()
	check(ed.level.bottles[5] == [0, 0, 2, 2], "extras: mirror moves the painted bottle to the end")
	check(ed.level.bottles[0] == [0, 0], "extras: mirror moves the duplicated bottle to the front (%s)" % str(ed.level.bottles[0]))
	check((ed.level.bottles[2] as Array).is_empty(), "extras: empty bottles stay empty after mirror")
	check(ed.level.caps() == caps_rev, "extras: mirror reverses sizes (%s)" % str(ed.level.caps()))
	check(bool(ed.bottle_locked[4]), "extras: mirror moves the lock flag (%s)" % str(ed.bottle_locked))
	# Hidden toggle persists in the draft.
	ed._on_hidden_changed(1)
	check(ed.level.hidden and bool(App.editor_draft.get("hidden", false)), "extras: hidden toggle saved to the draft")
	ed._on_hidden_changed(0)
	check(not ed.level.hidden and not bool(App.editor_draft.get("hidden", false)), "extras: hidden toggle off")
	ed.queue_free()
	await get_tree().process_frame
	App.editor_draft = {}


# --------------------------------------------------- settings & accessibility

func _test_settings() -> void:
	App.campaign_level = 1
	App.campaign_best_moves = {}
	App.theme_id = "midnight"
	App.skin_id = "classic"
	App.anim_fast = false
	App.colorblind = false
	App.sfx_volume = 0.8
	App.music_volume = 0.6
	var st := _instantiate("res://scenes/settings.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	check(st.themes_box.get_child_count() == UiKit.BACKGROUND_THEMES.size(), "settings: theme buttons built")
	check(st.skins_box.get_child_count() == UiKit.BOTTLE_SKINS.size(), "settings: skin buttons built")
	# Steppers drive the settings.
	st.anim_stepper.set_value(1)
	check(App.anim_fast, "settings: animation speed toggles fast")
	st.cb_stepper.set_value(1)
	check(App.colorblind, "settings: color symbols toggle")
	st.sfx_stepper.set_value(5)
	check(is_equal_approx(App.sfx_volume, 0.5), "settings: sfx volume applied (%f)" % App.sfx_volume)
	st.music_stepper.set_value(3)
	check(is_equal_approx(App.music_volume, 0.3), "settings: music volume applied (%f)" % App.music_volume)
	# Locked themes / skins are refused until enough campaign levels are cleared.
	check(not App.is_theme_unlocked("ocean"), "settings: ocean locked at 0 levels")
	st._select_theme("ocean")
	check(App.theme_id == "midnight", "settings: locked theme is refused")
	st._select_skin("gold")
	check(App.skin_id == "classic", "settings: locked skin is refused")
	for i in 6:
		App.campaign_best_moves[str(i + 1)] = 10
	check(App.campaign_cleared_count() == 6, "settings: cleared count derives from best moves")
	check(App.is_theme_unlocked("ocean") and not App.is_theme_unlocked("forest"), "settings: unlock thresholds work")
	st._select_theme("ocean")
	check(App.theme_id == "ocean", "settings: unlocked theme can be selected")
	st._select_skin("gold")
	check(App.skin_id == "gold", "settings: unlocked skin can be selected")
	# Stats screen renders with the current statistics.
	var stats_screen := _instantiate("res://scenes/stats.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	check(stats_screen.get_child_count() > 0, "stats: screen builds")
	stats_screen.queue_free()
	st.queue_free()
	await get_tree().process_frame
	await _close_modals()
	# Restore defaults for the remaining tests.
	App.theme_id = "midnight"
	App.skin_id = "classic"
	App.anim_fast = false
	App.colorblind = false
	App.sfx_volume = 0.8
	App.music_volume = 0.6
	App.campaign_best_moves = {}


# ------------------------------------------------------------ daily challenge

func _test_daily() -> void:
	# Streak logic.
	App.daily_done_date = ""
	App.daily_streak = 0
	App.daily_best_streak = 0
	App.stats["daily_solved"] = 0
	App.stats["total_moves"] = 0
	var today: String = App.today_string()
	var info: Dictionary = App.complete_daily(today, 12)
	check(bool(info["new"]) and int(info["streak"]) == 1, "daily: first completion starts the streak")
	check(App.daily_done_today(), "daily: marked done today")
	check(int(App.stats["daily_solved"]) == 1 and int(App.stats["total_moves"]) == 12, "daily: stats updated")
	var info2: Dictionary = App.complete_daily(today, 9)
	check(not bool(info2["new"]) and int(info2["streak"]) == 1, "daily: replaying today keeps the streak")
	check(int(App.stats["daily_solved"]) == 1, "daily: replay doesn't count twice")
	# Simulate that yesterday was completed -> streak grows.
	App.daily_done_date = App.yesterday_string()
	App.daily_streak = 4
	var info3: Dictionary = App.complete_daily(today, 15)
	check(bool(info3["new"]) and int(info3["streak"]) == 5, "daily: consecutive days grow the streak (%d)" % int(info3["streak"]))
	check(App.daily_best_streak >= 5, "daily: best streak tracked")
	# Skipping a day resets the streak.
	App.daily_done_date = "2000-01-01"
	App.daily_streak = 7
	var info4: Dictionary = App.complete_daily(today, 10)
	check(int(info4["streak"]) == 1, "daily: gap resets the streak")
	# Today's level is deterministic and tagged.
	var l1: LevelData = App.daily_level()
	var l2: LevelData = App.daily_level()
	check(l1.bottles == l2.bottles and l1.capacity == l2.capacity, "daily: level is deterministic for the day")
	check(str(l1.meta.get("daily", "")) == today, "daily: level carries today's date")
	check(l1.source == "daily", "daily: level source")
	var res: Dictionary = LevelSolver.solve(l1.bottles, l1.caps(), 60000)
	check(int(res["status"]) == LevelSolver.Status.SOLVABLE, "daily: today's puzzle is solvable")
	# A daily game scene loads with the right origin and title.
	App.start_daily()
	var game := _instantiate("res://scenes/game.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	check(str(game.origin) == "daily", "daily: game origin")
	check(str(game.title_label.text).contains("Daily Challenge"), "daily: game title (%s)" % str(game.title_label.text))
	check(game.views.size() == l1.bottles.size(), "daily: bottles built")
	App.pending_level = null
	game.queue_free()
	await get_tree().process_frame


# ------------------------------------------------------------ daily archive

func _test_daily_archive() -> void:
	App.daily_results = {}
	App.stats["total_moves"] = 0
	var yesterday: String = App.yesterday_string()
	var dates: Array = App.recent_daily_dates(5)
	check(dates.size() == 5, "archive: five dates listed")
	check(str(dates[0]) == yesterday, "archive: newest entry is yesterday (%s)" % str(dates[0]))
	var unique: Dictionary = {}
	for d in dates:
		unique[str(d)] = true
	check(unique.size() == 5, "archive: dates are distinct")
	# The archived daily is deterministic, tagged and solvable.
	var y1: LevelData = App.daily_level_for(yesterday)
	var y2: LevelData = App.daily_level_for(yesterday)
	check(y1.bottles == y2.bottles and y1.capacity == y2.capacity, "archive: level deterministic for the date")
	check(str(y1.meta.get("daily", "")) == yesterday, "archive: level carries the date")
	check(y1.source == "daily", "archive: level source is daily")
	var res: Dictionary = LevelSolver.solve(y1.bottles, y1.caps(), 60000)
	check(int(res["status"]) == LevelSolver.Status.SOLVABLE, "archive: archived daily is solvable")
	# Today's daily is unchanged by the dated lookup.
	var today_lvl: LevelData = App.daily_level()
	var via_date: LevelData = App.daily_level_for(App.today_string())
	check(today_lvl.bottles == via_date.bottles and today_lvl.capacity == via_date.capacity, "archive: today's daily matches dated lookup")
	check(today_lvl.hidden == via_date.hidden and bool(today_lvl.hidden) == App.daily_hidden_for(App.today_string()), "archive: hidden rule consistent")
	# Archive results track best moves without touching the streak.
	App.daily_done_date = App.today_string()
	App.daily_streak = 3
	var before_done: String = App.daily_done_date
	var info: Dictionary = App.complete_daily_archive(yesterday, 12)
	check(bool(info["new_best"]) and int(info["best"]) == 12, "archive: first clear sets best")
	check(App.daily_archive_best(yesterday) == 12, "archive: best lookup")
	check(App.daily_done_date == before_done and int(App.daily_streak) == 3, "archive: replay does not touch today's streak state")
	check(int(App.stats["total_moves"]) == 12, "archive: moves counted in stats")
	var info2: Dictionary = App.complete_daily_archive(yesterday, 15)
	check(not bool(info2["new_best"]) and int(info2["best"]) == 12, "archive: slower replay keeps best")
	var info3: Dictionary = App.complete_daily_archive(yesterday, 9)
	check(bool(info3["new_best"]) and int(info3["best"]) == 9, "archive: faster replay updates best")
	check(int(App.stats["total_moves"]) == 36, "archive: moves accumulate")
	# Archive screen lists 30 days and launches the selected one.
	var scr := _instantiate("res://scenes/daily_archive.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	check(scr.list_box.get_child_count() == 31, "archive: 30 day buttons + padding (%d)" % scr.list_box.get_child_count())
	check(scr.first_row != null and scr.first_row.text.contains("Best  9 moves"), "archive: solved day shows best (%s)" % (str(scr.first_row.text) if scr.first_row != null else "?"))
	App.last_requested_scene = ""
	scr.first_row.pressed.emit()
	check(App.last_requested_scene == App.SCENE_GAME, "archive: picking a day requests game scene")
	check(App.pending_origin == "daily_archive", "archive: pending origin")
	check(App.pending_return_scene == App.SCENE_ARCHIVE, "archive: returns to archive screen")
	check(App.pending_level != null and str((App.pending_level as LevelData).meta.get("daily", "")) == yesterday, "archive: pending level is that date's daily")
	var game := _instantiate("res://scenes/game.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	check(str(game.origin) == "daily_archive", "archive: game origin")
	check(str(game.title_label.text).contains("Daily"), "archive: game title (%s)" % str(game.title_label.text))
	App.pending_level = null
	game.queue_free()
	scr.queue_free()
	await get_tree().process_frame
	App.daily_results = {}


# --------------------------------------------------------------- time attack

func _test_time_attack() -> void:
	App.time_attack_best = {}
	App.stats["time_attack_solved"] = 0
	App.stats["total_moves"] = 0
	# Time formatting.
	check(App.format_time_ms(0) == "0:00.0", "ta: zero format (%s)" % App.format_time_ms(0))
	check(App.format_time_ms(73400) == "1:13.4", "ta: 1:13.4 format (%s)" % App.format_time_ms(73400))
	check(App.format_time_ms(59999) == "1:00.0", "ta: rounding to next second (%s)" % App.format_time_ms(59999))
	check(App.format_time_ms(61234) == "1:01.2", "ta: tenths format (%s)" % App.format_time_ms(61234))
	# Tiers & start flow.
	check(int(App.time_attack_tier("medium").get("colors", 0)) == 7, "ta: medium tier definition")
	check(str(App.time_attack_tier("nope").get("id", "")) == "easy", "ta: unknown tier falls back to easy")
	App.last_requested_scene = ""
	App.start_time_attack("easy")
	check(App.last_requested_scene == App.SCENE_GAME, "ta: start requests game scene")
	check(App.pending_origin == "time_attack", "ta: pending origin")
	check(App.pending_return_scene == App.SCENE_TIME_ATTACK, "ta: returns to the time attack screen")
	var ld: LevelData = App.pending_level
	check(ld != null and str(ld.meta.get("tier", "")) == "easy", "ta: level carries the tier")
	if ld != null:
		check(ld.bottles.size() == 7, "ta: easy has 5 colors + 2 empties (%d)" % ld.bottles.size())
		check(ld.total_units() == 20, "ta: easy has 20 units (%d)" % ld.total_units())
		var res: Dictionary = LevelSolver.solve(ld.bottles, ld.caps(), 60000)
		check(int(res["status"]) == LevelSolver.Status.SOLVABLE, "ta: generated puzzle is solvable")
	App.pending_level = null
	# Record bookkeeping.
	check(App.time_attack_best_for("easy") == 0, "ta: no record initially")
	var r1: Dictionary = App.complete_time_attack("easy", 30000, 10)
	check(bool(r1["new_best"]) and int(r1["best"]) == 30000, "ta: first solve sets record")
	var r2: Dictionary = App.complete_time_attack("easy", 41000, 12)
	check(not bool(r2["new_best"]) and int(r2["best"]) == 30000, "ta: slower run keeps record")
	var r3: Dictionary = App.complete_time_attack("easy", 25500, 9)
	check(bool(r3["new_best"]) and int(r3["best"]) == 25500, "ta: faster run updates record")
	var r4: Dictionary = App.complete_time_attack("medium", 90000, 20)
	check(bool(r4["new_best"]) and App.time_attack_best_for("medium") == 90000, "ta: records are per tier")
	check(int(App.stats["time_attack_solved"]) == 4, "ta: solved counter (%d)" % int(App.stats["time_attack_solved"]))
	check(int(App.stats["total_moves"]) == 51, "ta: moves counted (%d)" % int(App.stats["total_moves"]))
	# Time Attack screen lists tiers with their records and starts them.
	var scr := _instantiate("res://scenes/time_attack.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	check(scr.tier_buttons.size() == 3, "ta: three tier buttons")
	if scr.tier_buttons.size() == 3:
		check(scr.tier_buttons[0].text.contains("Easy") and scr.tier_buttons[0].text.contains("0:25.5"), "ta: easy button shows record (%s)" % scr.tier_buttons[0].text)
		check(scr.tier_buttons[1].text.contains("Best  1:30.0"), "ta: medium record shown (%s)" % scr.tier_buttons[1].text)
		check(scr.tier_buttons[2].text.contains("No record yet"), "ta: hard has no record yet (%s)" % scr.tier_buttons[2].text)
		App.last_requested_scene = ""
		scr.tier_buttons[2].pressed.emit()
		check(App.last_requested_scene == App.SCENE_GAME and App.pending_origin == "time_attack", "ta: tier button starts a run")
		check(App.pending_level != null and str((App.pending_level as LevelData).meta.get("tier", "")) == "hard", "ta: hard tier selected")
		App.pending_level = null
	scr.queue_free()
	await get_tree().process_frame
	await _test_time_attack_in_game()


func _test_time_attack_in_game() -> void:
	# Timer HUD: waits for the first pour, holds while paused, records the win.
	var tiny: LevelData = LevelData.new()
	tiny.level_name = "Time Attack"
	tiny.capacity = 2
	tiny.bottles = [[0, 1], [1, 0], []]
	tiny.source = "time_attack"
	tiny.meta = {"tier": "hard"}
	App.pending_level = tiny
	App.pending_origin = "time_attack"
	App.pending_return_scene = App.SCENE_TIME_ATTACK
	App.pending_campaign_number = 0
	App.pending_level_id = ""
	App.time_attack_best = {}
	var game := _instantiate("res://scenes/game.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	check(game.time_label.visible, "ta: timer visible in the HUD")
	check(not game._ta_running and int(game._ta_ms) == 0, "ta: clock waits for the first pour")
	await get_tree().create_timer(0.15).timeout
	check(int(game._ta_ms) == 0, "ta: clock does not run before the first pour")
	_tap_bottle(game, 0)
	await get_tree().create_timer(0.2).timeout
	_tap_bottle(game, 2)
	await _wait_idle(game)
	check(game._ta_running and game._ta_ms > 100.0, "ta: clock runs after the first pour (%.0f ms)" % game._ta_ms)
	# Pause holds the clock.
	game._on_pause_pressed()
	var paused_ms: float = game._ta_ms
	await get_tree().create_timer(0.25).timeout
	check(absf(game._ta_ms - paused_ms) < 1.0, "ta: pause holds the clock")
	game._resume_from_pause()
	await _close_modals()
	# Finish the puzzle: 1->0, 2->1.
	_tap_bottle(game, 1)
	await get_tree().create_timer(0.2).timeout
	_tap_bottle(game, 0)
	await _wait_idle(game)
	_tap_bottle(game, 2)
	await get_tree().create_timer(0.2).timeout
	_tap_bottle(game, 1)
	await _wait_idle(game)
	check(game.won, "ta: puzzle solved")
	check(not game._ta_running and game._ta_done, "ta: clock stops at the win")
	var recorded: int = App.time_attack_best_for("hard")
	check(recorded > 0 and recorded >= 100, "ta: win records the tier best (%d ms)" % recorded)
	check(int(App.stats["time_attack_solved"]) == 5, "ta: in-game win counts a solve (%d)" % int(App.stats["time_attack_solved"]))
	await get_tree().process_frame
	var modal_btns: Array = []
	for c in get_children():
		if c is CanvasLayer:
			_collect_buttons(c, modal_btns)
	var new_btn: Button = null
	for b in modal_btns:
		if (b as Button).text == "New Puzzle":
			new_btn = b
	check(new_btn != null, "ta: win modal offers New Puzzle")
	if new_btn != null:
		App.last_requested_scene = ""
		new_btn.pressed.emit()
		check(App.last_requested_scene == App.SCENE_GAME and App.pending_origin == "time_attack", "ta: New Puzzle starts another run")
		check(App.pending_level != null and str((App.pending_level as LevelData).meta.get("tier", "")) == "hard", "ta: New Puzzle keeps the tier")
		App.pending_level = null
	await _close_modals()
	# Replay resets the clock for the same puzzle.
	game._reset_board()
	check(int(game._ta_ms) == 0 and not game._ta_running and not game._ta_done, "ta: restart resets the clock")
	check(game.time_label.visible and game.time_label.text == "0:00.0", "ta: timer label reset (%s)" % game.time_label.text)
	App.pending_level = null
	await _close_modals()
	game.queue_free()
	await get_tree().process_frame


# ------------------------------------------------------- challenge modifiers

func _test_challenge_modifiers() -> void:
	App.random_mods = {"no_undo": false, "no_hints": false, "no_powerups": false}
	App.stats["challenge_solved"] = 0
	App.stats["random_solved"] = 0
	# Random setup exposes the toggles and stores them.
	var rs := _instantiate("res://scenes/random_setup.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	rs.colors_stepper.set_value(4)
	rs.capacity_stepper.set_value(3)
	rs.empties_stepper.set_value(2)
	rs.shuffle_stepper.set_value(0)
	check(not rs.preview_label.text.contains("Challenge"), "mods: preview has no challenge text by default (%s)" % rs.preview_label.text)
	rs.undo_mod_stepper.set_value(1)
	rs.hints_mod_stepper.set_value(1)
	rs.power_mod_stepper.set_value(1)
	check(bool(App.random_mods.get("no_undo", false)) and bool(App.random_mods.get("no_hints", false)) and bool(App.random_mods.get("no_powerups", false)), "mods: toggles persist to App")
	check(rs.preview_label.text.contains("Challenge:  No undo  ·  No hints  ·  No power-up"), "mods: preview summarises challenge (%s)" % rs.preview_label.text)
	App.last_requested_scene = ""
	var gen_btn := _find_button(rs, "Generate Puzzle", true)
	if gen_btn != null:
		gen_btn.pressed.emit()
	check(App.pending_origin == "random" and App.last_requested_scene == App.SCENE_GAME, "mods: generate starts random game")
	var gen_level: LevelData = App.pending_level
	check(gen_level != null, "mods: level generated")
	if gen_level != null:
		var m: Dictionary = gen_level.meta.get("mods", {})
		check(bool(m.get("no_undo", false)) and bool(m.get("no_hints", false)) and bool(m.get("no_powerups", false)), "mods: stored in level meta (%s)" % str(m))
		check(gen_level.bottles.size() == 6 and gen_level.total_units() == 12, "mods: normal generation still applies")
	App.pending_level = null
	rs.queue_free()
	await get_tree().process_frame
	App.random_mods = {"no_undo": false, "no_hints": false, "no_powerups": false}
	# In-game enforcement with all three modifiers on.
	var ld: LevelData = LevelData.new()
	ld.level_name = "Random Puzzle"
	ld.capacity = 2
	ld.bottles = [[0, 1], [1, 0], []]
	ld.source = "random"
	ld.meta = {"params": {"colors": 2, "capacity": 2, "empties": 1, "shuffle": 0, "hidden": 0}, "mods": {"no_undo": true, "no_hints": true, "no_powerups": true}}
	App.pending_level = ld
	App.pending_origin = "random"
	App.pending_return_scene = App.SCENE_RANDOM
	App.pending_campaign_number = 0
	App.pending_level_id = ""
	var game := _instantiate("res://scenes/game.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	check(game.title_label.text.contains("Challenge"), "mods: title flags the challenge (%s)" % game.title_label.text)
	check(not game.undo_btn.visible and not game.redo_btn.visible and not game.scrubber.visible, "mods: undo controls hidden")
	check(not game.hint_btn.visible, "mods: hint hidden")
	check(not game.add_btn.visible, "mods: power-up hidden")
	# One pour works, then every blocked helper does nothing.
	_tap_bottle(game, 0)
	await get_tree().create_timer(0.2).timeout
	_tap_bottle(game, 2)
	await _wait_idle(game)
	check(int(game.moves) == 1, "mods: pour works normally")
	game._on_undo_pressed()
	game._on_redo_pressed()
	game._on_scrubber_changed(0.0)
	check(int(game.moves) == 1 and game.bottles == [[0], [1, 0], [1]], "mods: undo handlers blocked")
	game._on_hint_pressed()
	check(game._hint_indices.is_empty(), "mods: hint handler blocked")
	game._on_add_bottle_pressed()
	check(game.views.size() == 3, "mods: +Bottle handler blocked")
	# Keyboard shortcuts for blocked helpers do nothing too.
	await _push_key(KEY_U)
	check(int(game.moves) == 1, "mods: U key blocked")
	await _push_key(KEY_H)
	check(game._hint_indices.is_empty(), "mods: H key blocked")
	await _push_key(KEY_B)
	check(game.views.size() == 3, "mods: B key blocked")
	# Finish: 1->0, 2->1.
	_tap_bottle(game, 1)
	await get_tree().create_timer(0.2).timeout
	_tap_bottle(game, 0)
	await _wait_idle(game)
	_tap_bottle(game, 2)
	await get_tree().create_timer(0.2).timeout
	_tap_bottle(game, 1)
	await _wait_idle(game)
	check(game.won, "mods: challenge puzzle solved")
	check(int(App.stats["challenge_solved"]) == 1, "mods: challenge solve counted (%d)" % int(App.stats["challenge_solved"]))
	check(int(App.stats["random_solved"]) == 1, "mods: random solve still counted")
	App.pending_level = null
	await _close_modals()
	game.queue_free()
	await get_tree().process_frame
	# A plain random puzzle still shows every helper.
	var ld2: LevelData = LevelData.new()
	ld2.level_name = "Random Puzzle"
	ld2.capacity = 2
	ld2.bottles = [[0, 1], [1, 0], []]
	ld2.source = "random"
	ld2.meta = {"params": {}, "mods": {"no_undo": false, "no_hints": false, "no_powerups": false}}
	App.pending_level = ld2
	App.pending_origin = "random"
	App.pending_return_scene = App.SCENE_RANDOM
	var game2 := _instantiate("res://scenes/game.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	check(game2.undo_btn.visible and game2.hint_btn.visible and game2.add_btn.visible and game2.scrubber.visible, "mods: helpers visible without modifiers")
	check(not game2.title_label.text.contains("Challenge"), "mods: plain title has no challenge flag (%s)" % game2.title_label.text)
	App.pending_level = null
	await _close_modals()
	game2.queue_free()
	await get_tree().process_frame
	App.stats["challenge_solved"] = 0
	App.stats["random_solved"] = 0
