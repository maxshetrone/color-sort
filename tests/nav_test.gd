extends Node
## Real-navigation test: switches between scenes through the actual buttons
## (change_scene_to_file enabled). The driver node lives on the tree root so it
## survives scene changes.
## Run: godot --headless --path color-sort res://tests/nav_test.tscn


class Driver extends Node:
	var failures: Array[String] = []
	var checks: int = 0

	func check(cond: bool, msg: String) -> void:
		checks += 1
		if not cond:
			failures.append(msg)

	func wait_scene(scene_name: String, timeout_frames: int = 900) -> Node:
		for _i in timeout_frames:
			await get_tree().process_frame
			var cs: Node = get_tree().current_scene
			if cs != null and cs.name == scene_name:
				await get_tree().process_frame
				await get_tree().process_frame
				return cs
		return null

	func find_button(node: Node, text_part: String, exact: bool = false) -> Button:
		if node is Button:
			var b: Button = node
			var matched: bool = (b.text == text_part) if exact else b.text.contains(text_part)
			if matched:
				return b
		for c in node.get_children():
			var r: Button = find_button(c, text_part, exact)
			if r != null:
				return r
		return null

	func run() -> void:
		App.campaign_level = 1
		App.custom_levels = []
		App.editor_draft = {}
		App.navigation_enabled = true
		get_tree().change_scene_to_file(App.SCENE_MAIN)
		var menu: Node = await wait_scene("MainMenu")
		check(menu != null, "nav: main menu loaded")
		if menu == null:
			return _finish()
		var play_btn: Button = find_button(menu, "Play", false)
		check(play_btn != null, "nav: play button")
		if play_btn != null:
			play_btn.pressed.emit()
		var game: Node = await wait_scene("Game")
		check(game != null, "nav: play loads game")
		if game != null:
			check(game.views.size() > 0, "nav: game has bottle views")
			check(str(game.title_label.text) == "Level 1", "nav: title is Level 1 (%s)" % str(game.title_label.text))
			check(str(game.origin) == "campaign", "nav: origin campaign")
			var back_btn: Button = find_button(game, "←", true)
			check(back_btn != null, "nav: back button exists")
			if back_btn != null:
				back_btn.pressed.emit()
		menu = await wait_scene("MainMenu")
		check(menu != null, "nav: back returns to menu")
		if menu == null:
			return _finish()
		var ed_btn: Button = find_button(menu, "Level Editor", true)
		if ed_btn != null:
			ed_btn.pressed.emit()
		var ed: Node = await wait_scene("Editor")
		check(ed != null, "nav: editor loads")
		if ed != null:
			check(ed.edit_views.size() == 5, "nav: editor has default bottles")
			var ed_back: Button = find_button(ed, "←", true)
			if ed_back != null:
				ed_back.pressed.emit()
		menu = await wait_scene("MainMenu")
		check(menu != null, "nav: editor back returns to menu")
		if menu == null:
			return _finish()
		var rnd_btn: Button = find_button(menu, "Random Puzzle", true)
		if rnd_btn != null:
			rnd_btn.pressed.emit()
		var rs: Node = await wait_scene("RandomSetup")
		check(rs != null, "nav: random setup loads")
		if rs != null:
			var gen_btn: Button = find_button(rs, "Generate Puzzle", true)
			if gen_btn != null:
				gen_btn.pressed.emit()
		game = await wait_scene("Game")
		check(game != null, "nav: generate loads game")
		if game != null:
			check(str(game.origin) == "random", "nav: origin is random")
			check(str(game.title_label.text) == "Random Puzzle", "nav: random title")
			check(game.views.size() >= 6, "nav: random bottles (%d)" % game.views.size())
			var back2: Button = find_button(game, "←", true)
			if back2 != null:
				back2.pressed.emit()
		rs = await wait_scene("RandomSetup")
		check(rs != null, "nav: random back returns to setup")
		if rs != null:
			var rs_back: Button = find_button(rs, "Back", true)
			if rs_back != null:
				rs_back.pressed.emit()
		menu = await wait_scene("MainMenu")
		check(menu != null, "nav: random setup back returns to menu")
		if menu == null:
			return _finish()
		var ml_btn: Button = find_button(menu, "My Levels", true)
		if ml_btn != null:
			ml_btn.pressed.emit()
		var ml: Node = await wait_scene("MyLevels")
		check(ml != null, "nav: my levels loads")
		if ml != null:
			var ml_back: Button = find_button(ml, "←", true)
			if ml_back != null:
				ml_back.pressed.emit()
		menu = await wait_scene("MainMenu")
		check(menu != null, "nav: my levels back returns to menu")
		if menu == null:
			return _finish()
		var ta_btn: Button = find_button(menu, "Time Attack", true)
		check(ta_btn != null, "nav: time attack button")
		if ta_btn != null:
			ta_btn.pressed.emit()
		var ta: Node = await wait_scene("TimeAttack")
		check(ta != null, "nav: time attack screen loads")
		if ta != null:
			var ta_back: Button = find_button(ta, "←", true)
			if ta_back != null:
				ta_back.pressed.emit()
		menu = await wait_scene("MainMenu")
		check(menu != null, "nav: time attack back returns to menu")
		if menu == null:
			return _finish()
		var arch_btn: Button = find_button(menu, "Daily Archive", true)
		check(arch_btn != null, "nav: daily archive button")
		if arch_btn != null:
			arch_btn.pressed.emit()
		var arch: Node = await wait_scene("DailyArchive")
		check(arch != null, "nav: daily archive screen loads")
		if arch != null:
			var arch_back: Button = find_button(arch, "←", true)
			if arch_back != null:
				arch_back.pressed.emit()
		menu = await wait_scene("MainMenu")
		check(menu != null, "nav: daily archive back returns to menu")
		_finish()

	func _finish() -> void:
		if FileAccess.file_exists(App.SAVE_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(App.SAVE_PATH))
		print("NAV checks: %d, failures: %d" % [checks, failures.size()])
		for f in failures:
			print("FAIL: " + f)
		print("NAV_TEST_DONE " + ("OK" if failures.is_empty() else "FAILED"))
		get_tree().quit(0 if failures.is_empty() else 1)


func _ready() -> void:
	var driver := Driver.new()
	driver.name = "NavDriver"
	get_tree().root.add_child.call_deferred(driver)
	driver.run.call_deferred()
