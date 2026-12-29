extends Control
## Level editor: paint colors into bottles, configure bottle size/count,
## validate, check solvability, save to the custom library and playtest.

const SOLVER_NODE_LIMIT := 60000
const CAPACITY_MIN := 2
const CAPACITY_MAX := 6
const BOTTLES_MIN := 2
const BOTTLES_MAX := 12
const DEFAULT_CAPACITY := 4
const DEFAULT_BOTTLES := 5

var level: LevelData
var editing_id: String = ""
var selected_color: int = 0   # -1 = eraser
var cleared: bool = false

var name_edit: LineEdit
var canvas: Control
var edit_views: Array[EditBottleView] = []
var size_minus_btns: Array[Button] = []
var size_plus_btns: Array[Button] = []
var dup_btns: Array[Button] = []
var lock_btns: Array[Button] = []
var bottle_locked: Array = []     # editor-only lock flags (not saved)
var capacity_stepper: UiStepper
var bottles_stepper: UiStepper
var hidden_stepper: UiStepper
var swatches: Array[UiSwatch] = []
var status_label: Label
var solv_label: Label

var _solv_key: String = ""
var _solv_status: int = -2    # -2 = unchecked, otherwise LevelSolver.Status
var _updating_ui: bool = false


func _ready() -> void:
	theme = UiKit.theme()
	_load_draft()
	_build_ui()
	_rebuild_views()
	_refresh_all()


func _uniform_caps(count: int, cap: int) -> Array:
	var out: Array = []
	for _i in count:
		out.append(cap)
	return out


func _load_draft() -> void:
	var draft: Dictionary = App.editor_draft
	if draft.is_empty():
		level = LevelData.new()
		level.level_name = ""
		level.capacity = DEFAULT_CAPACITY
		level.bottles = []
		for _i in DEFAULT_BOTTLES:
			level.bottles.append([])
		level.bottle_caps = _uniform_caps(DEFAULT_BOTTLES, DEFAULT_CAPACITY)
		editing_id = ""
		cleared = false
		return
	level = LevelData.from_dict({
		"name": draft.get("name", ""),
		"capacity": draft.get("capacity", DEFAULT_CAPACITY),
		"bottles": draft.get("bottles", []),
		"bottle_caps": draft.get("bottle_caps", []),
		"hidden": draft.get("hidden", false),
	})
	level.capacity = clampi(level.capacity, CAPACITY_MIN, CAPACITY_MAX)
	while level.bottles.size() < BOTTLES_MIN:
		level.bottles.append([])
	while level.bottles.size() > BOTTLES_MAX:
		level.bottles.pop_back()
	# Keep explicit per-bottle sizes (clamped to the editor's range).
	var caps: Array = []
	if level.bottle_caps.size() == level.bottles.size():
		for c in level.bottle_caps:
			caps.append(clampi(int(c), CAPACITY_MIN, CAPACITY_MAX))
	else:
		caps = _uniform_caps(level.bottles.size(), level.capacity)
	level.bottle_caps = caps
	level.capacity = level.max_cap()
	for i in level.bottles.size():
		while (level.bottles[i] as Array).size() > int(caps[i]):
			(level.bottles[i] as Array).pop_back()
	editing_id = str(draft.get("id", ""))
	cleared = false
	if editing_id != "":
		var existing: Dictionary = App.get_custom(editing_id)
		cleared = bool(existing.get("cleared", false))


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0.0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _build_ui() -> void:
	UiKit.add_background(self)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 22)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	margin.add_child(v)
	# --- top bar ---
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	var back_btn := UiKit.btn("←", "ghost", 28, true)
	back_btn.custom_minimum_size = Vector2(54, 48)
	back_btn.pressed.connect(_on_back_pressed)
	top.add_child(back_btn)
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "Level name"
	name_edit.text = level.level_name
	name_edit.max_length = 28
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.text_changed.connect(_on_name_changed)
	top.add_child(name_edit)
	var new_btn := UiKit.btn("New", "ghost", 20, true)
	new_btn.pressed.connect(_on_new_pressed)
	top.add_child(new_btn)
	var save_btn := UiKit.btn("Save", "primary", 20, true)
	save_btn.pressed.connect(_on_save_pressed)
	top.add_child(save_btn)
	var play_btn := UiKit.btn("Play", "gold", 20, true)
	play_btn.pressed.connect(_on_playtest_pressed)
	top.add_child(play_btn)
	# --- content: canvas + right panel ---
	var content := HBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 16)
	v.add_child(content)
	canvas = Control.new()
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.resized.connect(_relayout_canvas)
	content.add_child(canvas)
	_build_panel(content)


func _build_panel(content: HBoxContainer) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(336, 0)
	content.add_child(panel)
	var pm := MarginContainer.new()
	pm.add_theme_constant_override("margin_left", 16)
	pm.add_theme_constant_override("margin_right", 16)
	pm.add_theme_constant_override("margin_top", 16)
	pm.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(pm)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	pm.add_child(pv)
	pv.add_child(UiKit.label("COLORS", 16, UiKit.TEXT_FAINT, true))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 2)
	pv.add_child(grid)
	var eraser := UiSwatch.new()
	eraser.is_eraser = true
	eraser.tooltip_text = "Eraser - click a layer to remove it"
	eraser.pressed.connect(_on_swatch_pressed.bind(-1))
	grid.add_child(eraser)
	swatches.append(eraser)
	for c in GamePalette.color_count():
		var sw := UiSwatch.new()
		sw.color_id = c
		sw.swatch_color = GamePalette.color_for(c)
		sw.tooltip_text = GamePalette.color_name(c)
		sw.pressed.connect(_on_swatch_pressed.bind(c))
		grid.add_child(sw)
		swatches.append(sw)
	pv.add_child(_spacer(4))
	capacity_stepper = UiStepper.create("All sizes", CAPACITY_MIN, CAPACITY_MAX, level.max_cap(), [], 20)
	capacity_stepper.value_changed.connect(_on_capacity_changed)
	pv.add_child(capacity_stepper)
	bottles_stepper = UiStepper.create("Bottles", BOTTLES_MIN, BOTTLES_MAX, level.bottles.size(), [], 20)
	bottles_stepper.value_changed.connect(_on_bottles_changed)
	pv.add_child(bottles_stepper)
	hidden_stepper = UiStepper.create("Hidden", 0, 1, 1 if level.hidden else 0, ["Visible", "Hidden"], 20)
	hidden_stepper.value_changed.connect(_on_hidden_changed)
	pv.add_child(hidden_stepper)
	pv.add_child(_spacer(2))
	var status_panel := PanelContainer.new()
	status_panel.add_theme_stylebox_override("panel", UiKit.panel_style(14, Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.10), 1, 12))
	pv.add_child(status_panel)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	status_panel.add_child(sv)
	status_label = UiKit.label("", 18, UiKit.TEXT_DIM)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sv.add_child(status_label)
	solv_label = UiKit.label("", 18, UiKit.TEXT_DIM)
	solv_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sv.add_child(solv_label)
	var check_btn := UiKit.btn("Check Solvability", "secondary", 20, true)
	check_btn.pressed.connect(_on_check_pressed)
	pv.add_child(check_btn)
	var clear_btn := UiKit.btn("Clear All", "danger", 20, true)
	clear_btn.pressed.connect(_on_clear_pressed)
	pv.add_child(clear_btn)
	var share_row := HBoxContainer.new()
	share_row.add_theme_constant_override("separation", 8)
	pv.add_child(share_row)
	var copy_btn := UiKit.btn("Copy Code", "secondary", 20, true)
	copy_btn.tooltip_text = "Copy this level as a shareable code"
	copy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy_btn.pressed.connect(_on_copy_code_pressed)
	share_row.add_child(copy_btn)
	var paste_btn := UiKit.btn("Paste Code", "secondary", 20, true)
	paste_btn.tooltip_text = "Load a level from a shared code"
	paste_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paste_btn.pressed.connect(_on_paste_code_pressed)
	share_row.add_child(paste_btn)
	var mirror_btn := UiKit.btn("Mirror Order", "secondary", 20, true)
	mirror_btn.tooltip_text = "Reverse the order of the bottles"
	mirror_btn.pressed.connect(_on_mirror_pressed)
	pv.add_child(mirror_btn)
	pv.add_child(_spacer(4))
	var help := UiKit.label("HOW IT WORKS\nPick a color, then click a bottle to add it on top.\nClick a layer to recolor it. Right-click (or use the eraser) to remove layers.\nDrag inside a bottle to paint several layers at once.\nAbove a bottle: - / + resizes it, D duplicates it, L locks it.\n\"Hidden\" keeps only the top layer visible while playing.", 15, UiKit.TEXT_FAINT)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(help)


# ------------------------------------------------------- palette & status

func _on_swatch_pressed(color_idx: int) -> void:
	selected_color = color_idx
	Sfx.play("click", 0.05)
	_refresh_swatches()
	for ev in edit_views:
		ev.queue_redraw()


func _refresh_swatches() -> void:
	var counts: Dictionary = {}
	for b in level.bottles:
		for u in b:
			counts[int(u)] = int(counts.get(int(u), 0)) + 1
	for i in swatches.size():
		var sw: UiSwatch = swatches[i]
		if i == 0:
			sw.selected_swatch = selected_color < 0
			sw.badge = -1
		else:
			var c: int = i - 1
			sw.selected_swatch = selected_color == c
			sw.badge = int(counts.get(c, 0))


func _refresh_all() -> void:
	_updating_ui = true
	capacity_stepper.set_value_silent(level.max_cap())
	bottles_stepper.set_value_silent(level.bottles.size())
	hidden_stepper.set_value_silent(1 if level.hidden else 0)
	_updating_ui = false
	_refresh_swatches()
	_refresh_status()
	_refresh_bottle_buttons()


## Enables/disables the per-bottle -/+ size buttons and updates lock buttons.
func _refresh_bottle_buttons() -> void:
	var caps: Array = level.caps()
	for i in mini(size_minus_btns.size(), level.bottles.size()):
		var cap_i: int = int(caps[i])
		var len_i: int = (level.bottles[i] as Array).size()
		size_minus_btns[i].disabled = cap_i <= CAPACITY_MIN or len_i >= cap_i
		size_plus_btns[i].disabled = cap_i >= CAPACITY_MAX
		var locked_i: bool = i < bottle_locked.size() and bool(bottle_locked[i])
		if i < edit_views.size():
			edit_views[i].locked = locked_i
			edit_views[i].queue_redraw()
		if i < lock_btns.size():
			UiKit.apply_mini_style(lock_btns[i], "gold" if locked_i else "secondary", 26.0)


func _refresh_status() -> void:
	var res: Dictionary = LevelValidator.validate(level)
	if not bool(res["ok"]):
		var errs: Array = res["errors"]
		var msg: String = str(errs[0])
		if errs.size() > 1:
			msg += "  (+%d more)" % (errs.size() - 1)
		status_label.text = "Needs work: " + msg
		status_label.add_theme_color_override("font_color", UiKit.WARNING)
	else:
		status_label.text = "Looks good - ready to play!"
		status_label.add_theme_color_override("font_color", UiKit.SUCCESS)
	_update_solv_label()


func _state_sig() -> String:
	return LevelRules.state_key(level.bottles, level.caps()) + "#" + str(level.capacity)


func _update_solv_label() -> void:
	var sig: String = _state_sig()
	if sig != _solv_key:
		_solv_key = sig
		_solv_status = -2
	match _solv_status:
		-2:
			solv_label.text = "Solvability: not checked yet"
			solv_label.add_theme_color_override("font_color", UiKit.TEXT_FAINT)
		_:
			if _solv_status == LevelSolver.Status.SOLVABLE:
				solv_label.text = "Solvability: solvable - a solution exists!"
				solv_label.add_theme_color_override("font_color", UiKit.SUCCESS)
			elif _solv_status == LevelSolver.Status.UNSOLVABLE:
				solv_label.text = "Solvability: no solution found - this puzzle cannot be won."
				solv_label.add_theme_color_override("font_color", UiKit.DANGER)
			else:
				solv_label.text = "Solvability: too complex to verify - try a playtest."
				solv_label.add_theme_color_override("font_color", UiKit.WARNING)


func _ensure_solver() -> int:
	var sig: String = _state_sig()
	if sig != _solv_key or _solv_status == -2:
		_solv_key = sig
		var res: Dictionary = LevelSolver.solve(level.bottles, level.caps(), SOLVER_NODE_LIMIT)
		_solv_status = int(res["status"])
		_update_solv_label()
	return _solv_status


# ------------------------------------------------------------ bottle views

func _rebuild_views() -> void:
	for ev in edit_views:
		if is_instance_valid(ev):
			ev.queue_free()
	edit_views.clear()
	for arr in [size_minus_btns, size_plus_btns, dup_btns, lock_btns]:
		for b in arr:
			if is_instance_valid(b):
				b.queue_free()
	size_minus_btns.clear()
	size_plus_btns.clear()
	dup_btns.clear()
	lock_btns.clear()
	while bottle_locked.size() < level.bottles.size():
		bottle_locked.append(false)
	while bottle_locked.size() > level.bottles.size():
		bottle_locked.pop_back()
	for i in level.bottles.size():
		var ev := EditBottleView.new()
		ev.editor = self
		ev.bottle_idx = i
		ev.locked = bool(bottle_locked[i])
		ev.edited.connect(_on_level_edited)
		canvas.add_child(ev)
		edit_views.append(ev)
		# Per-bottle mini buttons shown right above each bottle.
		var minus := UiKit.mini_btn("-", "secondary", 26.0)
		minus.tooltip_text = "Make this bottle shorter"
		minus.pressed.connect(_on_bottle_resize.bind(i, -1))
		canvas.add_child(minus)
		size_minus_btns.append(minus)
		var plus := UiKit.mini_btn("+", "secondary", 26.0)
		plus.tooltip_text = "Make this bottle taller"
		plus.pressed.connect(_on_bottle_resize.bind(i, 1))
		canvas.add_child(plus)
		size_plus_btns.append(plus)
		var dup := UiKit.mini_btn("D", "secondary", 26.0)
		dup.tooltip_text = "Duplicate this bottle"
		dup.pressed.connect(_on_bottle_duplicate.bind(i))
		canvas.add_child(dup)
		dup_btns.append(dup)
		var lock := UiKit.mini_btn("L", "secondary", 26.0)
		lock.tooltip_text = "Lock / unlock this bottle"
		lock.pressed.connect(_on_bottle_lock.bind(i))
		canvas.add_child(lock)
		lock_btns.append(lock)
	_relayout_canvas()


func _relayout_canvas() -> void:
	if canvas == null or edit_views.is_empty():
		return
	var caps: Array = level.caps()
	var layout: Dictionary = BoardLayout.compute(caps, canvas.size, 34.0, 0.52)
	var positions: Array = layout["positions"]
	var w: float = float(layout["width"])
	if w <= 0.0:
		return
	var btn_sz: float = 26.0
	var gap: float = 2.0
	for i in edit_views.size():
		var ev: EditBottleView = edit_views[i]
		var cap_i: int = int(caps[i])
		if not ev.configured or not is_equal_approx(ev.body_w, w) or ev._capacity != cap_i:
			ev.setup(w, cap_i)
		var pos_i: Vector2 = positions[i]
		ev.position = pos_i
		if i < size_minus_btns.size() and dup_btns.size() == edit_views.size() and lock_btns.size() == edit_views.size():
			var cx: float = pos_i.x + w * 0.5
			var by: float = pos_i.y - btn_sz - 5.0
			var x0: float = cx - (btn_sz * 4.0 + gap * 3.0) * 0.5
			var row: Array = [size_minus_btns[i], size_plus_btns[i], dup_btns[i], lock_btns[i]]
			for k in 4:
				var b: Button = row[k]
				b.size = Vector2(btn_sz, btn_sz)
				b.position = Vector2(x0 + float(k) * (btn_sz + gap), by)


func _draft_dict() -> Dictionary:
	return {
		"id": editing_id,
		"name": level.level_name,
		"capacity": level.capacity,
		"bottle_caps": level.caps(),
		"hidden": level.hidden,
		"bottles": LevelRules.clone_bottles(level.bottles),
	}


func _save_draft() -> void:
	App.set_editor_draft(_draft_dict())


func _on_level_edited() -> void:
	_refresh_swatches()
	_refresh_status()
	_refresh_bottle_buttons()
	_save_draft()


func _on_name_changed(new_text: String) -> void:
	level.level_name = new_text
	_save_draft()


# ------------------------------------------------------- settings handlers

func _on_capacity_changed(new_cap: int) -> void:
	if _updating_ui:
		return
	var trimmed: int = 0
	for b in level.bottles:
		if (b as Array).size() > new_cap:
			trimmed += (b as Array).size() - new_cap
	if trimmed > 0:
		capacity_stepper.set_value_silent(level.max_cap())
		UiModal.open(self, "Shrink bottles?",
			"%d layer(s) will be removed from bottles that are taller than the new size." % trimmed,
			[
				{"text": "Cancel", "kind": "secondary"},
				{"text": "Shrink", "kind": "danger", "callable": _apply_capacity.bind(new_cap)},
			], {"width": 580})
		return
	_apply_capacity(new_cap)


## Sets every bottle to the same size (the "All sizes" stepper).
func _apply_capacity(new_cap: int) -> void:
	var cap: int = clampi(new_cap, CAPACITY_MIN, CAPACITY_MAX)
	level.capacity = cap
	level.bottle_caps = _uniform_caps(level.bottles.size(), cap)
	for b in level.bottles:
		while (b as Array).size() > cap:
			(b as Array).pop_back()
	capacity_stepper.set_value_silent(cap)
	for ev in edit_views:
		ev.setup(ev.body_w, cap)
	_relayout_canvas()
	_refresh_all()
	_save_draft()


## Changes the size of one bottle (the -/+ buttons above each bottle).
func _on_bottle_resize(idx: int, delta: int) -> void:
	if idx < 0 or idx >= level.bottles.size():
		return
	var caps: Array = level.caps()
	var cur: int = int(caps[idx])
	var new_cap: int = clampi(cur + delta, CAPACITY_MIN, CAPACITY_MAX)
	if new_cap == cur:
		_refresh_bottle_buttons()
		return
	var units: Array = level.bottles[idx]
	if new_cap < units.size():
		# Cannot shrink below the layers already inside the bottle.
		_refresh_bottle_buttons()
		return
	caps[idx] = new_cap
	level.bottle_caps = caps
	level.capacity = level.max_cap()
	if idx < edit_views.size():
		edit_views[idx].setup(edit_views[idx].body_w, new_cap)
	_relayout_canvas()
	_refresh_all()
	_save_draft()
	Sfx.play("click", 0.05)


func _on_bottles_changed(new_count: int) -> void:
	if _updating_ui:
		return
	var old_count: int = level.bottles.size()
	if new_count > old_count:
		var caps: Array = level.caps()
		while level.bottles.size() < new_count:
			level.bottles.append([])
			caps.append(level.capacity)
		level.bottle_caps = caps
		_after_bottles_changed()
		return
	if new_count < old_count:
		var last_bottle: Array = level.bottles[level.bottles.size() - 1]
		if last_bottle.is_empty():
			_pop_last_bottle()
		else:
			bottles_stepper.set_value_silent(old_count)
			UiModal.open(self, "Remove bottle?",
				"The last bottle still holds %d layer(s). Remove it anyway?" % last_bottle.size(),
				[
					{"text": "Cancel", "kind": "secondary"},
					{"text": "Remove", "kind": "danger", "callable": _remove_last_bottle},
				], {"width": 560})


func _remove_last_bottle() -> void:
	if level.bottles.size() <= BOTTLES_MIN:
		bottles_stepper.set_value_silent(level.bottles.size())
		return
	_pop_last_bottle()


func _pop_last_bottle() -> void:
	var caps: Array = level.caps()
	if not caps.is_empty():
		caps.pop_back()
	level.bottles.pop_back()
	level.bottle_caps = caps
	level.capacity = level.max_cap()
	_after_bottles_changed()


func _after_bottles_changed() -> void:
	bottles_stepper.set_value_silent(level.bottles.size())
	_rebuild_views()
	_refresh_all()
	_save_draft()


# ------------------------------------------------------------ main actions

func _errors_text(errs: Array) -> String:
	var lines := PackedStringArray()
	for e in errs:
		lines.append("·  " + str(e))
	return "\n".join(lines)


func _on_check_pressed() -> void:
	var val: Dictionary = LevelValidator.validate(level)
	if not bool(val["ok"]):
		UiModal.toast(self, "Fix the listed issues first.", UiKit.WARNING)
		return
	_solv_status = -2
	var st: int = _ensure_solver()
	if st == LevelSolver.Status.SOLVABLE:
		UiModal.toast(self, "Solvable - a solution exists!", UiKit.SUCCESS)
	elif st == LevelSolver.Status.UNSOLVABLE:
		UiModal.toast(self, "No solution found - this puzzle cannot be won.", UiKit.DANGER)
	else:
		UiModal.toast(self, "Too complex to verify - try a playtest.", UiKit.WARNING)


func _on_new_pressed() -> void:
	UiModal.open(self, "Start a new level?", "The current draft will be discarded.", [
		{"text": "Cancel", "kind": "secondary"},
		{"text": "New Level", "kind": "primary", "callable": _do_new_level},
	], {"width": 540})


func _do_new_level() -> void:
	level = LevelData.new()
	level.level_name = ""
	level.capacity = DEFAULT_CAPACITY
	level.bottles = []
	for _i in DEFAULT_BOTTLES:
		level.bottles.append([])
	level.bottle_caps = _uniform_caps(DEFAULT_BOTTLES, DEFAULT_CAPACITY)
	level.hidden = false
	bottle_locked.clear()
	editing_id = ""
	cleared = false
	selected_color = 0
	name_edit.text = ""
	_solv_status = -2
	_solv_key = ""
	_rebuild_views()
	_refresh_all()
	_save_draft()


func _on_clear_pressed() -> void:
	var total: int = level.total_units()
	if total == 0:
		return
	UiModal.open(self, "Clear all layers?", "All %d layer(s) will be removed from every bottle." % total, [
		{"text": "Cancel", "kind": "secondary"},
		{"text": "Clear All", "kind": "danger", "callable": _do_clear},
	], {"width": 540})


func _do_clear() -> void:
	for b in level.bottles:
		(b as Array).clear()
	for ev in edit_views:
		ev.queue_redraw()
	_refresh_all()
	_save_draft()


func _on_save_pressed() -> void:
	var val: Dictionary = LevelValidator.validate(level)
	if not bool(val["ok"]):
		UiModal.open(self, "Can't save yet", _errors_text(val["errors"]), [{"text": "OK", "kind": "primary"}], {"width": 620})
		return
	var nm: String = level.level_name.strip_edges()
	if nm == "":
		nm = "My Puzzle %d" % (App.custom_levels.size() + 1)
		level.level_name = nm
		name_edit.text = nm
	var clash: Dictionary = App.find_custom_by_name(nm, editing_id)
	if not clash.is_empty():
		var clash_id: String = str(clash.get("id", ""))
		var clash_cleared: bool = bool(clash.get("cleared", false))
		UiModal.open(self, "Overwrite existing level?",
			"A level named \"%s\" already exists. Overwrite it with this one?" % nm,
			[
				{"text": "Cancel", "kind": "secondary"},
				{"text": "Overwrite", "kind": "danger", "callable": func() -> void: _do_save(clash_id, clash_cleared)},
			], {"width": 580})
		return
	var existing: Dictionary = App.get_custom(editing_id) if editing_id != "" else {}
	var was_cleared: bool = bool(existing.get("cleared", cleared)) if not existing.is_empty() else cleared
	_do_save(editing_id, was_cleared)


func _do_save(id: String, was_cleared: bool) -> void:
	if id == "":
		id = "lvl_%d_%d" % [int(Time.get_unix_time_from_system()), randi() % 1000]
	var existing: Dictionary = App.get_custom(id)
	var created: int = int(Time.get_unix_time_from_system())
	if not existing.is_empty():
		created = int(existing.get("created", created))
	var entry: Dictionary = {
		"id": id,
		"name": level.level_name,
		"capacity": level.capacity,
		"bottles": LevelRules.clone_bottles(level.bottles),
		"created": created,
		"cleared": was_cleared,
	}
	if not level.is_uniform_sizes():
		entry["bottle_caps"] = level.caps()
	if level.hidden:
		entry["hidden"] = true
	editing_id = id
	cleared = was_cleared
	App.add_or_update_custom(entry)
	_save_draft()
	Sfx.play("save")
	UiModal.toast(self, "Saved \"%s\"!" % level.level_name, UiKit.SUCCESS)


func _on_playtest_pressed() -> void:
	var val: Dictionary = LevelValidator.validate(level)
	if not bool(val["ok"]):
		UiModal.open(self, "Can't play yet", _errors_text(val["errors"]), [{"text": "OK", "kind": "primary"}], {"width": 620})
		return
	_save_draft()
	var st: int = _ensure_solver()
	if st == LevelSolver.Status.UNSOLVABLE:
		UiModal.open(self, "No solution found",
			"This layout cannot be won as it is. Playtest it anyway?",
			[
				{"text": "Cancel", "kind": "secondary"},
				{"text": "Playtest", "kind": "primary", "callable": _do_playtest},
			], {"width": 580})
		return
	_do_playtest()


func _do_playtest() -> void:
	var nm: String = level.level_name.strip_edges()
	if nm == "":
		nm = "Untitled"
	var ld: LevelData = LevelData.new()
	ld.level_name = nm
	ld.capacity = level.capacity
	ld.bottles = LevelRules.clone_bottles(level.bottles)
	ld.bottle_caps = level.caps()
	ld.hidden = level.hidden
	ld.source = "editor"
	App.start_level(ld, "editor", App.SCENE_EDITOR)


func _on_back_pressed() -> void:
	App.goto_scene(App.SCENE_MAIN)


# ------------------------------------------------------------- editor extras

## Duplicates a bottle (same layers, same size) and appends it.
func _on_bottle_duplicate(idx: int) -> void:
	if idx < 0 or idx >= level.bottles.size():
		return
	if level.bottles.size() >= BOTTLES_MAX:
		UiModal.toast(self, "A level can hold at most %d bottles." % BOTTLES_MAX, UiKit.WARNING)
		return
	var caps: Array = level.caps()
	level.bottles.append((level.bottles[idx] as Array).duplicate())
	caps.append(int(caps[idx]))
	level.bottle_caps = caps
	level.capacity = level.max_cap()
	bottle_locked.append(false)
	_after_bottles_changed()
	Sfx.play("click", 0.05)


## Locks / unlocks a bottle against painting and erasing (editor-only aid).
func _on_bottle_lock(idx: int) -> void:
	if idx < 0 or idx >= level.bottles.size():
		return
	while bottle_locked.size() <= idx:
		bottle_locked.append(false)
	bottle_locked[idx] = not bool(bottle_locked[idx])
	_refresh_bottle_buttons()
	Sfx.play("click", 0.05)


## Reverses the order of the bottles (mirrors the layout).
func _on_mirror_pressed() -> void:
	if level.bottles.size() < 2:
		return
	var caps: Array = level.caps()
	level.bottles.reverse()
	caps.reverse()
	level.bottle_caps = caps
	bottle_locked.reverse()
	_rebuild_views()
	_refresh_all()
	_save_draft()
	Sfx.play("click", 0.05)


func _on_hidden_changed(value: int) -> void:
	if _updating_ui:
		return
	level.hidden = value == 1
	Sfx.play("click", 0.05)
	_save_draft()


## Builds a clean LevelData snapshot of the current editor state.
func _snapshot_level() -> LevelData:
	var ld := LevelData.new()
	ld.level_name = level.level_name.strip_edges()
	if ld.level_name == "":
		ld.level_name = "Untitled"
	ld.capacity = level.capacity
	ld.bottles = LevelRules.clone_bottles(level.bottles)
	ld.bottle_caps = level.caps()
	ld.hidden = level.hidden
	return ld


func _on_copy_code_pressed() -> void:
	var val: Dictionary = LevelValidator.validate(level)
	if not bool(val["ok"]):
		UiModal.open(self, "Can't share yet", _errors_text(val["errors"]), [{"text": "OK", "kind": "primary"}], {"width": 620})
		return
	var code: String = LevelCodec.encode(_snapshot_level())
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(code)
	Sfx.play("save")
	UiModal.toast(self, "Level code copied to the clipboard!", UiKit.SUCCESS)


func _on_paste_code_pressed() -> void:
	UiModal.open_input(self, "Paste Level Code", "Paste a shared level code below to load it into the editor.", "CS1:...", "Load Code", _apply_code)


## Loads a shared level code into the editor (replacing the current draft).
func _apply_code(text: String) -> void:
	var ld: LevelData = LevelCodec.decode(text)
	if ld == null:
		UiModal.toast(self, "That doesn't look like a level code.", UiKit.WARNING)
		return
	var val: Dictionary = LevelValidator.validate(ld)
	if not bool(val["ok"]):
		UiModal.toast(self, "That level code isn't a valid level.", UiKit.WARNING)
		return
	_adopt_level(ld)


## Replaces the editor's working level with `ld` (clamped to editor limits).
func _adopt_level(ld: LevelData) -> void:
	level = ld
	if level.level_name.strip_edges() == "" or level.level_name == "Untitled":
		level.level_name = "Imported Level"
	level.capacity = clampi(level.capacity, CAPACITY_MIN, CAPACITY_MAX)
	while level.bottles.size() > BOTTLES_MAX:
		level.bottles.pop_back()
	while level.bottles.size() < BOTTLES_MIN:
		level.bottles.append([])
	var caps: Array = level.caps()
	if caps.size() != level.bottles.size():
		caps = _uniform_caps(level.bottles.size(), level.capacity)
	for i in caps.size():
		caps[i] = clampi(int(caps[i]), CAPACITY_MIN, CAPACITY_MAX)
	level.bottle_caps = caps
	level.capacity = level.max_cap()
	for i in level.bottles.size():
		while (level.bottles[i] as Array).size() > int(caps[i]):
			(level.bottles[i] as Array).pop_back()
	editing_id = ""
	cleared = false
	bottle_locked.clear()
	selected_color = 0
	name_edit.text = level.level_name
	_solv_status = -2
	_solv_key = ""
	_rebuild_views()
	_refresh_all()
	_save_draft()
	Sfx.play("save")
	UiModal.toast(self, "Loaded \"%s\" from code!" % level.level_name, UiKit.SUCCESS)
