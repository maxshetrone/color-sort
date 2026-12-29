extends Control
## Settings: sound & music volume, animation speed, color-blind symbols,
## background themes and bottle styles (unlockables).

var bg_rect: ColorRect
var sfx_stepper: UiStepper
var music_stepper: UiStepper
var anim_stepper: UiStepper
var cb_stepper: UiStepper
var themes_box: GridContainer
var skins_box: GridContainer
var cleared_label: Label
var preview_holder: Control
var preview_bottles: Array[BottleView] = []
var back_btn: Button
var _updating: bool = false


func _ready() -> void:
	theme = UiKit.theme()
	_build()


func _pct_labels() -> Array:
	var out: Array = []
	for i in 11:
		out.append("%d%%" % (i * 10))
	return out


func _section(text: String) -> Label:
	return UiKit.label(text, 16, UiKit.TEXT_FAINT, true)


func _build() -> void:
	bg_rect = UiKit.add_background(self)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 12)
	margin.add_child(root_v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	root_v.add_child(top)
	back_btn = UiKit.btn("←", "ghost", 30, true)
	back_btn.custom_minimum_size = Vector2(58, 52)
	back_btn.pressed.connect(func() -> void:
		Sfx.play("click")
		App.goto_scene(App.SCENE_MAIN)
	)
	top.add_child(back_btn)
	var title := UiKit.label("Settings", 28, UiKit.TEXT, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	cleared_label = UiKit.label("", 20, UiKit.TEXT_DIM)
	top.add_child(cleared_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(780, 0)
	center.add_child(panel)
	var pm := MarginContainer.new()
	pm.add_theme_constant_override("margin_left", 30)
	pm.add_theme_constant_override("margin_right", 30)
	pm.add_theme_constant_override("margin_top", 26)
	pm.add_theme_constant_override("margin_bottom", 26)
	panel.add_child(pm)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 12)
	pm.add_child(pv)
	# --- sound & music ---
	pv.add_child(_section("SOUND & MUSIC"))
	sfx_stepper = UiStepper.create("Sound effects", 0, 10, int(round(App.sfx_volume * 10.0)), _pct_labels(), 21)
	sfx_stepper.value_changed.connect(_on_sfx_changed)
	pv.add_child(sfx_stepper)
	music_stepper = UiStepper.create("Music volume", 0, 10, int(round(App.music_volume * 10.0)), _pct_labels(), 21)
	music_stepper.value_changed.connect(_on_music_changed)
	pv.add_child(music_stepper)
	# --- gameplay & accessibility ---
	pv.add_child(_section("GAMEPLAY & ACCESSIBILITY"))
	anim_stepper = UiStepper.create("Animation speed", 0, 1, 1 if App.anim_fast else 0, ["Normal", "Fast"], 21)
	anim_stepper.value_changed.connect(_on_anim_changed)
	pv.add_child(anim_stepper)
	cb_stepper = UiStepper.create("Color symbols", 0, 1, 1 if App.colorblind else 0, ["Off", "On"], 21)
	cb_stepper.value_changed.connect(_on_cb_changed)
	pv.add_child(cb_stepper)
	var cb_note := UiKit.label("Color symbols adds a distinct shape to every color, so colors can be told apart without relying on hue.", 16, UiKit.TEXT_FAINT)
	cb_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(cb_note)
	preview_holder = Control.new()
	preview_holder.custom_minimum_size = Vector2(0, 150)
	pv.add_child(preview_holder)
	preview_holder.resized.connect(_layout_preview)
	var preview_colors: Array = [[0, 1, 2], [3, 4], [5, 6, 7, 8], [9, 10, 11]]
	for i in preview_colors.size():
		var bv := BottleView.new()
		bv.interactive = false
		bv.colors = preview_colors[i]
		preview_holder.add_child(bv)
		preview_bottles.append(bv)
	# --- themes & skins ---
	pv.add_child(_section("BACKGROUND THEME  (unlocked by clearing campaign levels)"))
	themes_box = GridContainer.new()
	themes_box.columns = 2
	themes_box.add_theme_constant_override("h_separation", 10)
	themes_box.add_theme_constant_override("v_separation", 10)
	pv.add_child(themes_box)
	pv.add_child(_section("BOTTLE STYLE"))
	skins_box = GridContainer.new()
	skins_box.columns = 2
	skins_box.add_theme_constant_override("h_separation", 10)
	skins_box.add_theme_constant_override("v_separation", 10)
	pv.add_child(skins_box)
	_refresh_all()
	back_btn.grab_focus.call_deferred()


func _refresh_all() -> void:
	_updating = true
	sfx_stepper.set_value_silent(int(round(App.sfx_volume * 10.0)))
	music_stepper.set_value_silent(int(round(App.music_volume * 10.0)))
	anim_stepper.set_value_silent(1 if App.anim_fast else 0)
	cb_stepper.set_value_silent(1 if App.colorblind else 0)
	_updating = false
	cleared_label.text = "Levels cleared:  %d" % App.campaign_cleared_count()
	_rebuild_theme_buttons()
	_rebuild_skin_buttons()
	_refresh_preview()


func _rebuild_theme_buttons() -> void:
	for c in themes_box.get_children():
		c.queue_free()
	for th_v in UiKit.BACKGROUND_THEMES:
		var th: Dictionary = th_v
		var id: String = str(th["id"])
		var unlocked: bool = App.is_theme_unlocked(id)
		var selected: bool = App.theme_id == id
		var txt: String = str(th["name"])
		if selected:
			txt += "  ·  Selected"
		elif not unlocked:
			txt += "  ·  %d levels" % int(th["unlock"])
		var b := UiKit.btn(txt, "gold" if selected else "secondary", 20, true)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = not unlocked
		if not unlocked:
			b.tooltip_text = "Unlocks after clearing %d campaign levels" % int(th["unlock"])
		else:
			b.tooltip_text = "Click to use this background"
		b.pressed.connect(_select_theme.bind(id))
		themes_box.add_child(b)


func _rebuild_skin_buttons() -> void:
	for c in skins_box.get_children():
		c.queue_free()
	for sk_v in UiKit.BOTTLE_SKINS:
		var sk: Dictionary = sk_v
		var id: String = str(sk["id"])
		var unlocked: bool = App.is_skin_unlocked(id)
		var selected: bool = App.skin_id == id
		var txt: String = str(sk["name"])
		if selected:
			txt += "  ·  Selected"
		elif not unlocked:
			txt += "  ·  %d levels" % int(sk["unlock"])
		var b := UiKit.btn(txt, "gold" if selected else "secondary", 20, true)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = not unlocked
		if not unlocked:
			b.tooltip_text = "Unlocks after clearing %d campaign levels" % int(sk["unlock"])
		else:
			b.tooltip_text = "Click to use this bottle style"
		b.pressed.connect(_select_skin.bind(id))
		skins_box.add_child(b)


func _layout_preview() -> void:
	if preview_holder == null or preview_bottles.is_empty():
		return
	var area: Vector2 = preview_holder.size
	if area.x < 60.0 or area.y < 60.0:
		return
	var n: int = preview_bottles.size()
	var w: float = 56.0
	var h: float = BottleArt.total_height(w, 4)
	var gap: float = w * 0.55
	var total_w: float = float(n) * w + float(n - 1) * gap
	var x0: float = (area.x - total_w) * 0.5
	var y0: float = (area.y - h) * 0.5
	for i in n:
		var b: BottleView = preview_bottles[i]
		if not b.configured or not is_equal_approx(b.body_w, w) or b.capacity != 4:
			b.setup(w, 4)
		b.position = Vector2(x0 + float(i) * (w + gap), y0)


func _refresh_preview() -> void:
	for b in preview_bottles:
		b.setup(56.0, 4)
	_layout_preview()


func _select_theme(id: String) -> void:
	if App.set_theme(id):
		Sfx.play("save")
		UiKit.style_background(bg_rect)
		_rebuild_theme_buttons()
	else:
		Sfx.play("deny", 0.05)
		UiModal.toast(self, "Clear more campaign levels to unlock this theme.", UiKit.WARNING)


func _select_skin(id: String) -> void:
	if App.set_skin(id):
		Sfx.play("save")
		_rebuild_skin_buttons()
		_refresh_preview()
	else:
		Sfx.play("deny", 0.05)
		UiModal.toast(self, "Clear more campaign levels to unlock this bottle style.", UiKit.WARNING)


func _on_sfx_changed(v: int) -> void:
	if _updating:
		return
	App.sfx_volume = float(v) / 10.0
	App.request_save()
	Sfx.play("click")


func _on_music_changed(v: int) -> void:
	if _updating:
		return
	App.music_volume = float(v) / 10.0
	Sfx.set_music_volume()
	App.request_save()


func _on_anim_changed(v: int) -> void:
	if _updating:
		return
	App.anim_fast = v == 1
	App.request_save()
	Sfx.play("click")


func _on_cb_changed(v: int) -> void:
	if _updating:
		return
	App.colorblind = v == 1
	App.request_save()
	Sfx.play("click")
	for b in preview_bottles:
		b.queue_redraw()
