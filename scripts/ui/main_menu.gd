extends Control
## Main menu with animated decorative bottles and navigation buttons.

const ART_CAPACITY := 4
const ART_SLOTS: Array = [
	[0, 3],          # red, yellow
	[2, 2, 4, 1],    # yellow, yellow, green, orange
	[],              # empty
	[1, 4, 0, 0],    # orange, green, red, red
	[3, 3, 2, 1],    # lime, lime, yellow, orange
]

var art_bottles: Array[BottleView] = []
var art_holder: Control
var play_btn: Button
var daily_btn: Button
var sound_btn: Button
var _t: float = 0.0


func _ready() -> void:
	theme = UiKit.theme()
	_build()
	_layout_art()


func _build() -> void:
	UiKit.add_background(self)
	# sound toggle, top-right corner
	sound_btn = UiKit.btn(_sound_text(), "ghost", 20, true)
	sound_btn.anchor_left = 1.0
	sound_btn.anchor_right = 1.0
	sound_btn.offset_left = -216.0
	sound_btn.offset_right = -22.0
	sound_btn.offset_top = 20.0
	sound_btn.offset_bottom = 64.0
	sound_btn.pressed.connect(_on_sound_pressed)
	add_child(sound_btn)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 28)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	margin.add_child(v)
	# title block
	var title := UiKit.label("COLOR SORT", 84, UiKit.TEXT, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", Color("#3d2a8f"))
	title.add_theme_constant_override("outline_size", 20)
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.35))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 7)
	v.add_child(title)
	var subtitle := UiKit.label("Pour  ·  Sort  ·  Relax", 26, UiKit.TEXT_DIM, true)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(subtitle)
	# decorative bottles
	art_holder = Control.new()
	art_holder.custom_minimum_size = Vector2(0, 268)
	v.add_child(art_holder)
	art_holder.resized.connect(_layout_art)
	for i in ART_SLOTS.size():
		var bv := BottleView.new()
		bv.interactive = false
		bv.colors = (ART_SLOTS[i] as Array).duplicate()
		art_holder.add_child(bv)
		art_bottles.append(bv)
	# buttons
	var btn_box := VBoxContainer.new()
	btn_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_box.custom_minimum_size = Vector2(470, 0)
	btn_box.add_theme_constant_override("separation", 13)
	v.add_child(btn_box)
	play_btn = UiKit.btn("", "gold", 30)
	play_btn.custom_minimum_size = Vector2(0, 70)
	play_btn.pressed.connect(_on_play_pressed)
	btn_box.add_child(play_btn)
	daily_btn = _add_menu_button(btn_box, "", "secondary", _on_daily_pressed)
	var modes_row := HBoxContainer.new()
	modes_row.add_theme_constant_override("separation", 13)
	btn_box.add_child(modes_row)
	var archive_btn := UiKit.btn("Daily Archive", "secondary", 23)
	archive_btn.custom_minimum_size = Vector2(0, 56)
	archive_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	archive_btn.pressed.connect(_on_archive_pressed)
	modes_row.add_child(archive_btn)
	var ta_btn := UiKit.btn("Time Attack", "secondary", 23)
	ta_btn.custom_minimum_size = Vector2(0, 56)
	ta_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ta_btn.pressed.connect(_on_time_attack_pressed)
	modes_row.add_child(ta_btn)
	_add_menu_button(btn_box, "Random Puzzle", "secondary", _on_random_pressed)
	_add_menu_button(btn_box, "Level Editor", "secondary", _on_editor_pressed)
	_add_menu_button(btn_box, "My Levels", "secondary", _on_my_levels_pressed)
	var small_row := HBoxContainer.new()
	small_row.alignment = BoxContainer.ALIGNMENT_CENTER
	small_row.add_theme_constant_override("separation", 4)
	btn_box.add_child(small_row)
	_add_small_button(small_row, "How to Play", _on_how_to_pressed)
	_add_small_button(small_row, "Settings", _on_settings_pressed)
	_add_small_button(small_row, "Stats", _on_stats_pressed)
	_add_small_button(small_row, "Quit", _on_quit_pressed)
	# footer
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(0, 18)
	v.add_child(pad)
	var footer := UiKit.label("Endless levels  ·  Every random puzzle is guaranteed solvable", 17, UiKit.TEXT_FAINT)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(footer)
	play_btn.text = "Play  ·  Level %d" % App.campaign_level
	daily_btn.text = _daily_text()
	play_btn.grab_focus.call_deferred()


func _add_small_button(parent: Control, text: String, callback: Callable) -> Button:
	var b := UiKit.btn(text, "ghost", 21, true)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b


func _daily_text() -> String:
	if App.daily_done_today():
		return "Daily Challenge  ·  Done today"
	if App.daily_streak > 0:
		return "Daily Challenge  ·  %d-day streak" % App.daily_streak
	return "Daily Challenge"


func _add_menu_button(parent: Control, text: String, kind: String, callback: Callable) -> Button:
	var b := UiKit.btn(text, kind, 26)
	b.custom_minimum_size = Vector2(0, 60)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b


func _layout_art() -> void:
	if art_holder == null or art_bottles.is_empty():
		return
	var area: Vector2 = art_holder.size
	if area.x < 60.0 or area.y < 60.0:
		return
	var n: int = art_bottles.size()
	var w: float = clampf((area.x - 40.0 - float(n - 1) * 28.0) / float(n), 36.0, 62.0)
	while w > 26.0 and BottleArt.total_height(w, ART_CAPACITY) > area.y - 28.0:
		w -= 2.0
	var h: float = BottleArt.total_height(w, ART_CAPACITY)
	var gap: float = w * 0.46
	var total_w: float = float(n) * w + float(n - 1) * gap
	var x0: float = (area.x - total_w) * 0.5
	var y0: float = (area.y - h) * 0.5 + 6.0
	for i in n:
		var b: BottleView = art_bottles[i]
		if not is_equal_approx(b.body_w, w):
			b.setup(w, ART_CAPACITY)
		b.base_pos = Vector2(x0 + float(i) * (w + gap), y0)
		b.position = b.base_pos


func _process(delta: float) -> void:
	_t += delta
	for i in art_bottles.size():
		var b: BottleView = art_bottles[i]
		var ph: float = float(i) * 0.9
		b.position.y = b.base_pos.y + sin(_t * 1.4 + ph) * 6.0
		b.rotation = sin(_t * 0.8 + ph) * 0.035


func _sound_text() -> String:
	return "Sound: On" if App.sound_on else "Sound: Off"


func _on_sound_pressed() -> void:
	App.set_sound_on(not App.sound_on)
	sound_btn.text = _sound_text()
	Sfx.play("click")


func _on_play_pressed() -> void:
	Sfx.play("click")
	App.start_campaign(App.campaign_level)


func _on_daily_pressed() -> void:
	Sfx.play("click")
	App.start_daily()


func _on_archive_pressed() -> void:
	Sfx.play("click")
	App.goto_scene(App.SCENE_ARCHIVE)


func _on_time_attack_pressed() -> void:
	Sfx.play("click")
	App.goto_scene(App.SCENE_TIME_ATTACK)


func _on_settings_pressed() -> void:
	Sfx.play("click")
	App.goto_scene(App.SCENE_SETTINGS)


func _on_stats_pressed() -> void:
	Sfx.play("click")
	App.goto_scene(App.SCENE_STATS)


func _on_random_pressed() -> void:
	Sfx.play("click")
	App.goto_scene(App.SCENE_RANDOM)


func _on_editor_pressed() -> void:
	Sfx.play("click")
	App.goto_scene(App.SCENE_EDITOR)


func _on_my_levels_pressed() -> void:
	Sfx.play("click")
	App.goto_scene(App.SCENE_MY_LEVELS)


func _on_how_to_pressed() -> void:
	Sfx.play("click")
	UiModal.open(self, "How to Play",
		"Tap a bottle to pick up its top color, then tap another bottle to pour it.\n\n" +
		"You can only pour onto an empty bottle or onto the same color. A full run of one color pours at once, as far as there is space.\n\n" +
		"Sort every color into its own bottle to win. On Hidden Colors levels only the top layer of each bottle is visible until you pour!\n\n" +
		"Line up your next pour while one is animating. Stuck? Use Undo/Redo, the history slider, Restart, Hint, or the once-per-puzzle + Bottle power-up.\n\n" +
		"Want more? Time Attack races the clock (starting on your first pour), the Daily Archive replays past dailies for a best-move record, and Random Puzzle can switch on Challenge modifiers that block Undo, Hints or the + Bottle power-up.\n\n" +
		"Keyboard: arrows/WASD move the cursor, Enter pours, Esc goes back, U undo, Y redo, R restart, H hint, B add bottle.",
		[{"text": "Got it", "kind": "primary"}],
		{"width": 720, "body_size": 21})


func _on_quit_pressed() -> void:
	get_tree().quit()
