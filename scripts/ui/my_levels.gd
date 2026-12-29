extends Control
## List of saved custom levels: play, edit or delete them.

var list_box: VBoxContainer
var scroll: ScrollContainer


func _ready() -> void:
	theme = UiKit.theme()
	_build()
	_refresh()


func _build() -> void:
	UiKit.add_background(self)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 26)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	margin.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	v.add_child(top)
	var back_btn := UiKit.btn("←", "ghost", 30, true)
	back_btn.custom_minimum_size = Vector2(58, 52)
	back_btn.pressed.connect(func() -> void: App.goto_scene(App.SCENE_MAIN))
	top.add_child(back_btn)
	var title := UiKit.label("My Levels", 28, UiKit.TEXT, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var import_btn := UiKit.btn("Import Code", "secondary", 21, true)
	import_btn.tooltip_text = "Add a level from a shared code"
	import_btn.pressed.connect(_on_import_pressed)
	top.add_child(import_btn)
	var new_btn := UiKit.btn("Open Editor", "primary", 21, true)
	new_btn.pressed.connect(_on_open_editor)
	top.add_child(new_btn)
	back_btn.grab_focus.call_deferred()
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 12)
	scroll.add_child(list_box)


func _refresh() -> void:
	for c in list_box.get_children():
		c.queue_free()
	var levels: Array = App.custom_levels
	if levels.is_empty():
		_build_empty_state()
		return
	var sorted_levels: Array = levels.duplicate()
	sorted_levels.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("created", 0)) > int(b.get("created", 0))
	)
	for entry in sorted_levels:
		list_box.add_child(_make_row(entry))
	# small bottom padding
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(0, 12)
	list_box.add_child(pad)


func _build_empty_state() -> void:
	var panel := PanelContainer.new()
	list_box.add_child(panel)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 16)
	panel.add_child(inner)
	var l1 := UiKit.label("No custom levels yet", 28, UiKit.TEXT, true)
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(l1)
	var l2 := UiKit.label("Build your own puzzle in the Level Editor: choose where every color goes, how big the bottles are and how many bottles to use.", 20, UiKit.TEXT_DIM)
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(l2)
	var b := UiKit.btn("Open the Level Editor", "gold", 24)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(_on_open_editor)
	inner.add_child(b)


func _make_row(entry: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel_style(20, Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.14), 2, 16))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var ld: LevelData = App.level_data_from_custom(entry)
	var name_col := VBoxContainer.new()
	name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_col.add_theme_constant_override("separation", 2)
	row.add_child(name_col)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 10)
	name_col.add_child(title_row)
	var nm := UiKit.label(str(entry.get("name", "Untitled")), 24, UiKit.TEXT, true)
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(nm)
	if bool(entry.get("cleared", false)):
		var badge := UiKit.label("Cleared", 17, UiKit.SUCCESS, true)
		title_row.add_child(badge)
	var size_txt: String = "size %d" % ld.capacity
	if not ld.is_uniform_sizes():
		var caps: Array = ld.caps()
		var lo: int = 99
		var hi: int = 0
		for c in caps:
			lo = mini(lo, int(c))
			hi = maxi(hi, int(c))
		size_txt = "sizes %d-%d" % [lo, hi]
	var info_txt: String = "%d bottles  ·  %s  ·  %d colors  ·  %d layers" % [ld.bottles.size(), size_txt, ld.used_colors().size(), ld.total_units()]
	if ld.hidden:
		info_txt += "  ·  hidden colors"
	var info := UiKit.label(info_txt, 18, UiKit.TEXT_DIM)
	name_col.add_child(info)
	var id: String = str(entry.get("id", ""))
	var play_btn := UiKit.btn("Play", "gold", 21, true)
	play_btn.custom_minimum_size.x = 84
	play_btn.pressed.connect(func() -> void: _play_entry(id))
	row.add_child(play_btn)
	var edit_btn := UiKit.btn("Edit", "secondary", 21, true)
	edit_btn.pressed.connect(func() -> void: _edit_entry(id))
	row.add_child(edit_btn)
	var share_btn := UiKit.btn("Share", "secondary", 21, true)
	share_btn.tooltip_text = "Copy a shareable level code"
	share_btn.pressed.connect(func() -> void: _share_entry(id))
	row.add_child(share_btn)
	var del_btn := UiKit.btn("Delete", "danger", 21, true)
	del_btn.pressed.connect(func() -> void: _confirm_delete(id))
	row.add_child(del_btn)
	return panel


func _play_entry(id: String) -> void:
	var entry: Dictionary = App.get_custom(id)
	if entry.is_empty():
		return
	Sfx.play("click")
	var ld: LevelData = App.level_data_from_custom(entry)
	App.start_level(ld, "custom", App.SCENE_MY_LEVELS, 0, id)


func _edit_entry(id: String) -> void:
	var entry: Dictionary = App.get_custom(id)
	if entry.is_empty():
		return
	Sfx.play("click")
	var draft: Dictionary = {
		"id": id,
		"name": str(entry.get("name", "")),
		"capacity": int(entry.get("capacity", 4)),
		"bottles": LevelRules.clone_bottles(entry.get("bottles", [])),
	}
	var caps_raw: Variant = entry.get("bottle_caps", [])
	if caps_raw is Array and not (caps_raw as Array).is_empty():
		draft["bottle_caps"] = (caps_raw as Array).duplicate()
	App.set_editor_draft(draft)
	App.goto_scene(App.SCENE_EDITOR)


func _confirm_delete(id: String) -> void:
	var entry: Dictionary = App.get_custom(id)
	if entry.is_empty():
		return
	UiModal.open(self, "Delete level?", "\"%s\" will be permanently removed." % str(entry.get("name", "Untitled")), [
		{"text": "Cancel", "kind": "secondary"},
		{"text": "Delete", "kind": "danger", "callable": func() -> void: _do_delete(id)},
	], {"width": 520})


func _do_delete(id: String) -> void:
	App.delete_custom(id)
	_refresh()


func _on_open_editor() -> void:
	Sfx.play("click")
	App.goto_scene(App.SCENE_EDITOR)


# --------------------------------------------------------- level sharing

func _share_entry(id: String) -> void:
	var entry: Dictionary = App.get_custom(id)
	if entry.is_empty():
		return
	var ld: LevelData = App.level_data_from_custom(entry)
	var code: String = LevelCodec.encode(ld)
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(code)
	Sfx.play("save")
	UiModal.toast(self, "Code copied for \"%s\"!" % str(entry.get("name", "Untitled")), UiKit.SUCCESS)


func _on_import_pressed() -> void:
	Sfx.play("click")
	UiModal.open_input(self, "Import Level Code", "Paste a level code below to add it to your library.", "CS1:...", "Import", _apply_import_code)


## Adds a level from a shared code to the custom library.
func _apply_import_code(text: String) -> void:
	var ld: LevelData = LevelCodec.decode(text)
	if ld == null:
		UiModal.toast(self, "That doesn't look like a level code.", UiKit.WARNING)
		return
	var val: Dictionary = LevelValidator.validate(ld)
	if not bool(val["ok"]):
		UiModal.toast(self, "That level code isn't a valid level.", UiKit.WARNING)
		return
	# Pick a unique display name.
	var base_name: String = ld.level_name.strip_edges()
	if base_name == "" or base_name == "Untitled":
		base_name = "Imported Level"
	var nm: String = base_name
	var n: int = 2
	while not App.find_custom_by_name(nm, "").is_empty():
		nm = "%s (%d)" % [base_name, n]
		n += 1
	var entry: Dictionary = {
		"id": "lvl_%d_%d" % [int(Time.get_unix_time_from_system()), randi() % 1000],
		"name": nm,
		"capacity": clampi(ld.capacity, 2, 6),
		"bottles": LevelRules.clone_bottles(ld.bottles),
		"created": int(Time.get_unix_time_from_system()),
		"cleared": false,
	}
	if not ld.is_uniform_sizes():
		entry["bottle_caps"] = ld.caps()
	if ld.hidden:
		entry["hidden"] = true
	App.add_or_update_custom(entry)
	Sfx.play("save")
	UiModal.toast(self, "Imported \"%s\"!" % nm, UiKit.SUCCESS)
	_refresh()
