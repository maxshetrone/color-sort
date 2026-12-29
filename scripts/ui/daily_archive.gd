extends Control
## Daily Archive: replay past daily challenges and compare best move counts.

const ARCHIVE_DAYS := 30

var list_box: VBoxContainer
var back_btn: Button
var first_row: Button


func _ready() -> void:
	theme = UiKit.theme()
	_build()
	_refresh()
	if first_row != null:
		first_row.grab_focus.call_deferred()
	else:
		back_btn.grab_focus.call_deferred()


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
	var title := UiKit.label("Daily Archive", 28, UiKit.TEXT, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var note := UiKit.label("Past dailies  ·  replays don't affect your streak", 18, UiKit.TEXT_DIM)
	top.add_child(note)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.custom_minimum_size = Vector2(760, 0)
	list_box.add_theme_constant_override("separation", 10)
	center.add_child(list_box)


func _refresh() -> void:
	first_row = null
	for date_v in App.recent_daily_dates(ARCHIVE_DAYS):
		var date_str: String = str(date_v)
		var best: int = App.daily_archive_best(date_str)
		var txt: String = App.daily_date_label(date_str)
		if App.daily_hidden_for(date_str):
			txt += "  ·  Hidden colors"
		if best > 0:
			txt += "  ·  Best  %d moves" % best
		else:
			txt += "  ·  Play"
		var b := UiKit.btn(txt, "gold" if best > 0 else "secondary", 21, true)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 52)
		b.pressed.connect(_on_date_pressed.bind(date_str))
		list_box.add_child(b)
		if first_row == null:
			first_row = b
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(0, 12)
	list_box.add_child(pad)


func _on_date_pressed(date_str: String) -> void:
	Sfx.play("click")
	App.start_daily_archive(date_str)
