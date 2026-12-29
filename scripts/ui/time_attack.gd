extends Control
## Time Attack: pick a difficulty and solve a fresh puzzle as fast as possible.

var tier_buttons: Array[Button] = []
var back_btn: Button


func _ready() -> void:
	theme = UiKit.theme()
	_build()


func _build() -> void:
	UiKit.add_background(self)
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
	var title := UiKit.label("Time Attack", 28, UiKit.TEXT, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 0)
	center.add_child(panel)
	var pm := MarginContainer.new()
	pm.add_theme_constant_override("margin_left", 34)
	pm.add_theme_constant_override("margin_right", 34)
	pm.add_theme_constant_override("margin_top", 30)
	pm.add_theme_constant_override("margin_bottom", 30)
	panel.add_child(pm)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	pm.add_child(v)
	var heading := UiKit.label("Beat the clock", 40, UiKit.TEXT, true)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(heading)
	var sub := UiKit.label("Solve a fresh random puzzle as fast as you can.\nThe clock starts on your first pour - your best time is saved for each difficulty.", 20, UiKit.TEXT_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(sub)
	for tier_v in App.TIME_ATTACK_TIERS:
		var tier: Dictionary = tier_v
		var id: String = str(tier["id"])
		var best: int = App.time_attack_best_for(id)
		var info: String = "%d colors  ·  %d layers" % [int(tier["colors"]), int(tier["capacity"])]
		var best_txt: String = ("Best  " + App.format_time_ms(best)) if best > 0 else "No record yet"
		var b := UiKit.btn("%s   —   %s   ·   %s" % [str(tier["name"]), info, best_txt], "secondary", 24)
		b.custom_minimum_size = Vector2(0, 62)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_tier_pressed.bind(id))
		v.add_child(b)
		tier_buttons.append(b)
	if not tier_buttons.is_empty():
		tier_buttons[0].grab_focus.call_deferred()


func _on_tier_pressed(tier_id: String) -> void:
	Sfx.play("click")
	App.start_time_attack(tier_id)
