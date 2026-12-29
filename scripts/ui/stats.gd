extends Control
## Statistics screen: progress numbers collected across all game modes.


func _ready() -> void:
	theme = UiKit.theme()
	_build()


func _build() -> void:
	UiKit.add_background(self)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(660, 0)
	center.add_child(panel)
	var pm := MarginContainer.new()
	pm.add_theme_constant_override("margin_left", 34)
	pm.add_theme_constant_override("margin_right", 34)
	pm.add_theme_constant_override("margin_top", 30)
	pm.add_theme_constant_override("margin_bottom", 30)
	panel.add_child(pm)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 13)
	pm.add_child(v)
	var title := UiKit.label("Statistics", 40, UiKit.TEXT, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	v.add_child(_row("Campaign level", str(App.campaign_level)))
	v.add_child(_row("Campaign levels cleared", str(App.campaign_cleared_count())))
	v.add_child(_row("Random puzzles solved", str(int(App.stats.get("random_solved", 0)))))
	v.add_child(_row("Custom levels solved", str(int(App.stats.get("custom_solved", 0)))))
	v.add_child(_row("Daily challenges done", str(int(App.stats.get("daily_solved", 0)))))
	v.add_child(_row("Current daily streak", "%d day(s)" % App.daily_streak))
	v.add_child(_row("Best daily streak", "%d day(s)" % App.daily_best_streak))
	v.add_child(_row("Time Attack solved", str(int(App.stats.get("time_attack_solved", 0)))))
	v.add_child(_row("Challenge puzzles solved", str(int(App.stats.get("challenge_solved", 0)))))
	v.add_child(_row("Total pours", str(int(App.stats.get("total_moves", 0)))))
	v.add_child(_row("Custom levels created", str(App.custom_levels.size())))
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(0, 8)
	v.add_child(pad)
	var back := UiKit.btn("Back", "primary", 24)
	back.custom_minimum_size = Vector2(200, 0)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void:
		Sfx.play("click")
		App.goto_scene(App.SCENE_MAIN)
	)
	v.add_child(back)
	back.grab_focus.call_deferred()


func _row(label_text: String, value_text: String) -> Control:
	var row := HBoxContainer.new()
	var l := UiKit.label(label_text, 22, UiKit.TEXT_DIM)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var val := UiKit.label(value_text, 22, UiKit.TEXT, true)
	row.add_child(val)
	return row
