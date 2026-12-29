extends Control
## Gameplay board: input, pour animation, queued pours, undo/redo history
## scrubber, pause menu, hints, the +Bottle power-up, keyboard support and
## the win flow.

enum Phase { IDLE, ANIMATING }

const APPROACH_TIME := 0.26      # glide upright above the destination
const TILT_TIME := 0.22          # tilt over + lean in
const UNIT_TIME := 0.19          # base seconds per transferred layer
const CAP_TIME_FACTOR := 0.125   # each capacity step adds time per layer
const TRANSFER_MIN_TIME := 0.45  # shortest possible transfer phase
const STREAM_IN_TIME := 0.12
const STREAM_OUT_TIME := 0.16
const RETURN_TIME := 0.28
const TILT_START_DEGREES := 96.0    # lean when the pour begins
const TILT_EMPTY_DEGREES := 162.0   # almost upside down once the source runs dry
const HINT_NODE_LIMIT := 30000
const HINT_SHOW_TIME := 2.6
const ADD_BOTTLE_USES := 1
const MAX_BOTTLES := 12
const FAST_FACTOR := 0.45        # animation speed multiplier when "Fast" is on

var level: LevelData
var bottles: Array = []
var views: Array[BottleView] = []
var moves: int = 0
var phase: int = Phase.IDLE
var won: bool = false
var selected_idx: int = -1

var origin: String = "campaign"
var return_scene: String = App.SCENE_MAIN
var campaign_number: int = 0
var level_id: String = ""

var board: SortBoard
var stream: PourStream
var scrubber: HSlider
var title_label: Label
var moves_label: Label
var time_label: Label
var undo_btn: Button
var redo_btn: Button
var restart_btn: Button
var hint_btn: Button
var add_btn: Button

var _caps: Array = []              # per-bottle capacities
var _states: Array = []            # undo history snapshots of `bottles`
var _hist_pos: int = 0
var _pos_tweens: Dictionary = {}     # BottleView -> Tween
var _hint_token: int = 0
var _hint_indices: Array[int] = []
var _pending_relayout: bool = false
var _updating_scrub: bool = false
var _extra_bottles_left: int = ADD_BOTTLE_USES
var _queued_moves: Array = []      # pours lined up while one is animating
var _queue_running: bool = false
var _back_requested: bool = false
var _cursor_idx: int = -1          # keyboard / gamepad cursor

# challenge modifiers (random puzzles) and time attack mode state
var _mods: Dictionary = {}
var _ta_ms: float = 0.0
var _ta_running: bool = false
var _ta_done: bool = false
var _ta_label_cache: String = ""

# state of the pour currently being animated
var _pour_src: BottleView
var _pour_dst: BottleView
var _pour_from_idx: int = -1
var _pour_to_idx: int = -1
var _pour_color: int = 0
var _pour_k: int = 0
var _pour_committed: int = 0
var _pour_dst_base: int = 0
var _pour_stream_start: Vector2 = Vector2.ZERO
var _pour_dir: float = 1.0
var _pour_units_total: int = 0


func _ready() -> void:
	theme = UiKit.theme()
	if App.pending_level != null:
		level = App.pending_level
		origin = App.pending_origin
		return_scene = App.pending_return_scene
		campaign_number = App.pending_campaign_number
		level_id = App.pending_level_id
		App.pending_level = null
	else:
		level = Campaign.get_level(App.campaign_level)
		origin = "campaign"
		return_scene = App.SCENE_MAIN
		campaign_number = App.campaign_level
	_read_mods()
	_build_ui()
	_setup_level()


func _spd() -> float:
	return FAST_FACTOR if App.anim_fast else 1.0


func _process(delta: float) -> void:
	if origin != "time_attack" or not _ta_running or _ta_done or won:
		return
	if get_tree().paused:
		return
	_ta_ms += delta * 1000.0
	_refresh_time_label()


func _read_mods() -> void:
	_mods = {}
	if origin != "random":
		return
	var raw: Variant = level.meta.get("mods", {})
	if raw is Dictionary:
		var rd: Dictionary = raw
		_mods = {
			"no_undo": bool(rd.get("no_undo", false)),
			"no_hints": bool(rd.get("no_hints", false)),
			"no_powerups": bool(rd.get("no_powerups", false)),
		}


func _mod_on(key: String) -> bool:
	return bool(_mods.get(key, false))


func _any_mod() -> bool:
	return _mod_on("no_undo") or _mod_on("no_hints") or _mod_on("no_powerups")


## Challenge modifiers remove the helpers they block from the HUD entirely.
func _apply_modifiers_ui() -> void:
	if _mod_on("no_undo"):
		scrubber.visible = false
		undo_btn.visible = false
		redo_btn.visible = false
	if _mod_on("no_hints"):
		hint_btn.visible = false
	if _mod_on("no_powerups"):
		add_btn.visible = false


func _refresh_time_label() -> void:
	if time_label == null:
		return
	var txt: String = App.format_time_ms(int(_ta_ms))
	if txt != _ta_label_cache:
		_ta_label_cache = txt
		time_label.text = txt


func _build_ui() -> void:
	UiKit.add_background(self)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 20)
	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	margin.add_child(root_v)
	# --- top bar ---
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	root_v.add_child(top_bar)
	var back_btn := UiKit.btn("←", "ghost", 30, true)
	back_btn.custom_minimum_size = Vector2(58, 52)
	back_btn.tooltip_text = "Back (Esc)"
	back_btn.pressed.connect(_on_back_pressed)
	top_bar.add_child(back_btn)
	title_label = UiKit.label("", 26, UiKit.TEXT, true)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top_bar.add_child(title_label)
	time_label = UiKit.label("0:00.0", 24, UiKit.GOLD, true)
	time_label.visible = origin == "time_attack"
	top_bar.add_child(time_label)
	moves_label = UiKit.label("Moves  0", 22, UiKit.TEXT_DIM)
	top_bar.add_child(moves_label)
	var pause_btn := UiKit.btn("Pause", "ghost", 20, true)
	pause_btn.tooltip_text = "Pause menu"
	pause_btn.pressed.connect(_on_pause_pressed)
	top_bar.add_child(pause_btn)
	# --- board ---
	board = SortBoard.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.add_child(board)
	board.resized.connect(_on_board_resized)
	stream = PourStream.new()
	stream.z_index = 6
	board.add_child(stream)
	# --- undo history scrubber ---
	scrubber = HSlider.new()
	scrubber.min_value = 0.0
	scrubber.max_value = 0.0
	scrubber.step = 1.0
	scrubber.focus_mode = Control.FOCUS_NONE
	scrubber.custom_minimum_size = Vector2(0.0, 24.0)
	scrubber.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scrubber.tooltip_text = "Undo history - drag to any step"
	scrubber.add_theme_stylebox_override("slider", UiKit.flat_style(Color(1, 1, 1, 0.12), 4, Color.TRANSPARENT, 0, 0.0, 3.0))
	scrubber.add_theme_stylebox_override("grabber_area", UiKit.flat_style(Color(UiKit.GOLD, 0.65), 4, Color.TRANSPARENT, 0, 0.0, 3.0))
	scrubber.add_theme_stylebox_override("grabber_area_highlight", UiKit.flat_style(Color(UiKit.GOLD, 0.85), 4, Color.TRANSPARENT, 0, 0.0, 3.0))
	scrubber.value_changed.connect(_on_scrubber_changed)
	root_v.add_child(scrubber)
	# --- bottom bar ---
	var bottom_bar := HBoxContainer.new()
	bottom_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom_bar.add_theme_constant_override("separation", 10)
	root_v.add_child(bottom_bar)
	undo_btn = UiKit.btn("Undo", "secondary", 21, true)
	undo_btn.tooltip_text = "Undo (U or Z)"
	undo_btn.pressed.connect(_on_undo_pressed)
	bottom_bar.add_child(undo_btn)
	redo_btn = UiKit.btn("Redo", "secondary", 21, true)
	redo_btn.tooltip_text = "Redo (Y)"
	redo_btn.pressed.connect(_on_redo_pressed)
	bottom_bar.add_child(redo_btn)
	restart_btn = UiKit.btn("Restart", "secondary", 21, true)
	restart_btn.tooltip_text = "Restart (R)"
	restart_btn.pressed.connect(_on_restart_pressed)
	bottom_bar.add_child(restart_btn)
	hint_btn = UiKit.btn("Hint", "secondary", 21, true)
	hint_btn.tooltip_text = "Hint (H)"
	hint_btn.pressed.connect(_on_hint_pressed)
	bottom_bar.add_child(hint_btn)
	add_btn = UiKit.btn("+ Bottle (1)", "secondary", 21, true)
	add_btn.tooltip_text = "Power-up: add one spare bottle (B)"
	add_btn.pressed.connect(_on_add_bottle_pressed)
	bottom_bar.add_child(add_btn)
	if origin == "random":
		var new_btn := UiKit.btn("New Puzzle", "gold", 21, true)
		new_btn.pressed.connect(_on_new_puzzle_pressed)
		bottom_bar.add_child(new_btn)
	_apply_modifiers_ui()


func _setup_level() -> void:
	bottles = LevelRules.clone_bottles(level.bottles)
	_caps = level.caps()
	moves = 0
	won = false
	selected_idx = -1
	phase = Phase.IDLE
	_pour_from_idx = -1
	_pour_to_idx = -1
	_hint_indices.clear()
	_queued_moves.clear()
	_queue_running = false
	_back_requested = false
	_extra_bottles_left = ADD_BOTTLE_USES
	_cursor_idx = -1
	_ta_ms = 0.0
	_ta_running = false
	_ta_done = false
	_states = [LevelRules.clone_bottles(bottles)]
	_hist_pos = 0
	if stream != null:
		stream.stop()
		stream.modulate.a = 1.0
	for v in views:
		if is_instance_valid(v):
			v.queue_free()
	views.clear()
	_pos_tweens.clear()
	for i in bottles.size():
		var view := BottleView.new()
		view.interactive = true
		view.hide_lower = level.hidden
		view.colors = (bottles[i] as Array).duplicate()
		view.tapped.connect(_on_bottle_tapped)
		board.add_child(view)
		views.append(view)
	title_label.text = _title_text()
	_refresh_hud()
	_refresh_time_label()
	_pending_relayout = false
	_relayout()


func _title_text() -> String:
	var t: String = ""
	if origin == "campaign":
		t = "Level %d" % campaign_number
	elif origin == "daily":
		t = "Daily Challenge"
	elif origin == "daily_archive":
		t = "Daily  ·  " + App.daily_date_short(str(level.meta.get("daily", "")))
	else:
		var nm: String = level.level_name.strip_edges()
		if nm == "" or nm == "Untitled":
			match origin:
				"random":
					t = "Random Puzzle"
				"editor":
					t = "Playtest"
				_:
					t = "Puzzle"
		elif origin == "editor":
			t = "Playtest · " + nm
		else:
			t = nm
	if level.hidden:
		t += "  ·  Hidden Colors"
	if origin == "random" and _any_mod():
		t += "  ·  Challenge"
	return t


func _refresh_hud() -> void:
	moves_label.text = "Moves  %d" % moves
	var anim: bool = phase != Phase.IDLE
	undo_btn.disabled = anim or _hist_pos <= 0 or _mod_on("no_undo")
	redo_btn.disabled = anim or _hist_pos >= _states.size() - 1 or _mod_on("no_undo")
	restart_btn.disabled = anim or won
	hint_btn.disabled = won or anim or _mod_on("no_hints")
	add_btn.disabled = anim or won or _extra_bottles_left <= 0 or views.size() >= MAX_BOTTLES or _mod_on("no_powerups")
	add_btn.text = "+ Bottle (%d)" % _extra_bottles_left
	_refresh_scrubber()


func _refresh_scrubber() -> void:
	if scrubber == null:
		return
	_updating_scrub = true
	# Keep max >= 1 so the knob rests at the left when there is no history yet.
	scrubber.max_value = float(maxi(1, _states.size() - 1))
	scrubber.value = float(clampi(_hist_pos, 0, maxi(1, _states.size() - 1)))
	scrubber.editable = phase == Phase.IDLE and not won
	_updating_scrub = false


# ------------------------------------------------------------------ layout

func _on_board_resized() -> void:
	if stream != null:
		stream.position = Vector2.ZERO
		stream.size = board.size
	if not views.is_empty():
		_relayout()


func _relayout() -> void:
	if phase != Phase.IDLE:
		_pending_relayout = true
		return
	if _caps.is_empty() or _caps.size() != views.size():
		return
	var layout: Dictionary = BoardLayout.compute(_caps, board.size)
	var positions: Array = layout["positions"]
	var w: float = float(layout["width"])
	if w <= 0.0:
		return
	var shadows: Array[Rect2] = []
	for i in views.size():
		var v: BottleView = views[i]
		var cap_i: int = int(_caps[i])
		if not v.configured or not is_equal_approx(v.body_w, w) or v.capacity != cap_i:
			v.setup(w, cap_i)
		var p: Vector2 = positions[i]
		v.base_pos = p
		v.rotation = 0.0
		v.z_index = 2 if i == selected_idx else 0
		if i == selected_idx:
			v.position = p + Vector2(0.0, -v.lift_px)
		else:
			v.position = p
		var sh: float = maxf(8.0, w * 0.16)
		shadows.append(Rect2(p.x + w * 0.10, p.y + v.size.y - sh * 0.60, w * 0.80, sh))
	board.set_shadows(shadows)
	if stream != null:
		stream.position = Vector2.ZERO
		stream.size = board.size


# --------------------------------------------------------------- selection

func _tween_pos(v: BottleView, target: Vector2, dur: float) -> void:
	var old: Tween = _pos_tweens.get(v)
	if old != null and old.is_valid():
		old.kill()
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(v, "position", target, dur * _spd())
	_pos_tweens[v] = tw


func _select(idx: int) -> void:
	var prev: int = selected_idx
	if prev == idx:
		return
	if prev >= 0 and prev < views.size():
		_lower_view(prev)
	selected_idx = idx
	var v: BottleView = views[idx]
	v.selected = true
	v.z_index = 2
	v.queue_redraw()
	_tween_pos(v, v.base_pos + Vector2(0.0, -v.lift_px), 0.14)
	Sfx.play("select", 0.04)


func _lower_view(idx: int) -> void:
	var v: BottleView = views[idx]
	v.selected = false
	v.z_index = 0
	v.queue_redraw()
	_tween_pos(v, v.base_pos, 0.12)


func _deselect() -> void:
	if selected_idx < 0:
		return
	var idx: int = selected_idx
	selected_idx = -1
	_lower_view(idx)
	Sfx.play("deselect", 0.04)


func _shake(idx: int) -> void:
	var v: BottleView = views[idx]
	var old: Tween = _pos_tweens.get(v)
	if old != null and old.is_valid():
		old.kill()
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_SINE)
	tw.tween_property(v, "rotation", 0.07, 0.05)
	tw.tween_property(v, "rotation", -0.06, 0.07)
	tw.tween_property(v, "rotation", 0.03, 0.05)
	tw.tween_property(v, "rotation", 0.0, 0.04)


func _on_bottle_tapped(view: BottleView) -> void:
	if won:
		return
	var idx: int = views.find(view)
	if idx < 0:
		return
	if phase != Phase.IDLE:
		_on_bottle_tapped_busy(idx)
		return
	if selected_idx < 0:
		if (bottles[idx] as Array).is_empty():
			return
		_select(idx)
		return
	if selected_idx == idx:
		_deselect()
		return
	if LevelRules.can_pour(bottles, _caps, selected_idx, idx):
		var from_idx: int = selected_idx
		_clear_hints()
		selected_idx = -1
		await _do_pour(from_idx, idx)
	else:
		_shake(idx)
		Sfx.play("deny", 0.05)
		if not (bottles[idx] as Array).is_empty():
			_select(idx)


## Taps while a pour is animating: line up the next pour instead of dropping
## the input. Anything that will be legal once the in-flight pour (and any
## already queued pours) finish can be queued.
func _on_bottle_tapped_busy(idx: int) -> void:
	if selected_idx < 0:
		# The bottle being poured and the one receiving it can't be picked up
		# mid-animation, but any other bottle can be selected for the next pour.
		if idx == _pour_from_idx or idx == _pour_to_idx:
			return
		if (bottles[idx] as Array).is_empty():
			return
		_select(idx)
		return
	if selected_idx == idx:
		_deselect()
		return
	if _can_queue_move(selected_idx, idx):
		_queued_moves.append({"from": selected_idx, "to": idx})
		_deselect()
		Sfx.play("select", 0.04)
	else:
		Sfx.play("deny", 0.05)
		if idx != _pour_from_idx and idx != _pour_to_idx and not (bottles[idx] as Array).is_empty():
			_select(idx)


## True if pouring `from_idx` -> `to_idx` will be legal once the in-flight
## pour and all already queued pours have finished.
func _can_queue_move(from_idx: int, to_idx: int) -> bool:
	var proj: Array = LevelRules.clone_bottles(bottles)
	if _pour_from_idx >= 0 and _pour_to_idx >= 0:
		LevelRules.apply_pour(proj, _caps, _pour_from_idx, _pour_to_idx)
	for q in _queued_moves:
		var qd: Dictionary = q
		LevelRules.apply_pour(proj, _caps, int(qd["from"]), int(qd["to"]))
	return LevelRules.can_pour(proj, _caps, from_idx, to_idx)


# ------------------------------------------------------------- pour animation

func _do_pour(from_idx: int, to_idx: int) -> void:
	phase = Phase.ANIMATING
	if origin == "time_attack" and not _ta_running and not _ta_done:
		_ta_running = true
	_pour_from_idx = from_idx
	_pour_to_idx = to_idx
	_refresh_hud()
	var sp: float = _spd()
	var src: BottleView = views[from_idx]
	var dst: BottleView = views[to_idx]
	var k: int = LevelRules.pour_amount(bottles, _caps, from_idx, to_idx)
	var color: int = LevelRules.top_color(bottles[from_idx])
	_pour_src = src
	_pour_dst = dst
	_pour_color = color
	_pour_k = k
	_pour_units_total = maxi(1, (bottles[from_idx] as Array).size())
	_pour_committed = 0
	_pour_dst_base = dst.colors.size()
	src.selected = false
	src.queue_redraw()
	var dir: float = 1.0 if dst.base_pos.x >= src.base_pos.x - 0.5 else -1.0
	var mouth_offset: Vector2 = src.pivot_offset
	var dst_mouth: Vector2 = dst.position + Vector2(dst.body_w * 0.5, dst.pivot_offset.y)
	var hover_high: float = maxf(30.0, src.body_w * 0.58)
	var hover_low: float = maxf(22.0, src.body_w * 0.42)
	var point_high: Vector2 = dst_mouth + Vector2(-dir * src.body_w * 0.05, -hover_high)
	var pour_point: Vector2 = dst_mouth + Vector2(-dir * src.body_w * 0.10, -hover_low)
	var pos_high: Vector2 = point_high - mouth_offset
	var target_pos: Vector2 = pour_point - mouth_offset
	var angle: float = dir * deg_to_rad(TILT_START_DEGREES)
	var old: Tween = _pos_tweens.get(src)
	if old != null and old.is_valid():
		old.kill()
	src.z_index = 10
	# 1) glide upright to a hover spot above the destination
	var tw := create_tween()
	tw.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(src, "position", pos_high, APPROACH_TIME * sp)
	await tw.finished
	# 2) tilt over and lean in toward the destination mouth
	var tw_tilt := create_tween()
	tw_tilt.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tw_tilt.tween_property(src, "rotation", angle, TILT_TIME * sp)
	tw_tilt.parallel().tween_property(src, "position", target_pos, TILT_TIME * sp)
	await tw_tilt.finished
	# 3) stream + smooth liquid transfer
	_pour_stream_start = src.position + mouth_offset
	_pour_dir = dir
	var end0: Vector2 = _pour_stream_end(0.0)
	stream.modulate.a = 0.0
	stream.configure(_pour_stream_start, _pour_stream_ctrl(end0), end0, GamePalette.color_for(color).lightened(0.06), maxf(5.0, src.body_w * 0.105))
	var tw_in := create_tween()
	tw_in.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw_in.tween_property(stream, "modulate:a", 1.0, STREAM_IN_TIME * sp)
	await tw_in.finished
	Sfx.play("pour", 0.12)
	dst.grow_color = color
	dst.grow_fill = 0.0
	var dest_cap: int = LevelRules.cap_at(_caps, to_idx)
	var layer_time: float = UNIT_TIME * (0.75 + CAP_TIME_FACTOR * float(dest_cap))
	var transfer_time: float = maxf(TRANSFER_MIN_TIME, float(k) * layer_time) * sp
	var tw_x := create_tween()
	tw_x.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw_x.tween_method(_apply_pour_progress, 0.0, float(k), transfer_time)
	await tw_x.finished
	_finish_pour_progress()
	# 4) fade the stream, tilt back and return the bottle
	var tw_out := create_tween()
	tw_out.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw_out.tween_property(stream, "modulate:a", 0.0, STREAM_OUT_TIME * sp)
	tw_out.parallel().tween_property(src, "position", src.base_pos, RETURN_TIME * sp)
	tw_out.parallel().tween_property(src, "rotation", 0.0, RETURN_TIME * sp)
	await tw_out.finished
	stream.stop()
	stream.modulate.a = 1.0
	src.z_index = 0
	src.rotation = 0.0
	src.drain = 0.0
	# 5) commit the move to the model and the undo history
	LevelRules.apply_pour(bottles, _caps, from_idx, to_idx)
	moves += 1
	_states.resize(_hist_pos + 1)
	_states.append(LevelRules.clone_bottles(bottles))
	_hist_pos = _states.size() - 1
	_sync_views()
	_pour_from_idx = -1
	_pour_to_idx = -1
	phase = Phase.IDLE
	_refresh_hud()
	if _pending_relayout:
		_pending_relayout = false
		_relayout()
	if LevelRules.is_won(bottles):
		_on_win()
		return
	if _back_requested:
		_back_requested = false
		_queued_moves.clear()
		_on_back_pressed()
		return
	if not _queued_moves.is_empty():
		_process_queue()


func _commit_pour_unit(src: BottleView, dst: BottleView, color: int) -> void:
	if not src.colors.is_empty():
		src.colors.pop_back()
	src.drain = 0.0
	src.queue_redraw()
	dst.colors.append(color)
	dst.grow_fill = 0.0
	dst.queue_redraw()


## Where the stream lands: on the rising liquid surface inside the destination.
## NOTE: returned in board coordinates (the bottle's position must be added to
## its local cavity coordinates).
func _pour_stream_end(progress: float) -> Vector2:
	var dst: BottleView = _pour_dst
	var fill_units: float = float(_pour_dst_base) + clampf(progress, 0.0, float(_pour_k))
	var surface_local: float = dst.cav_bot - fill_units * dst.slot_h
	var end_local: float = clampf(surface_local + dst.slot_h * 0.10, dst.cav_top + 2.0, dst.cav_bot - 2.0)
	return Vector2(dst.position.x + dst.body_w * 0.5, dst.position.y + end_local)


func _pour_stream_ctrl(end_pt: Vector2) -> Vector2:
	var mid: Vector2 = (_pour_stream_start + end_pt) * 0.5
	return mid + Vector2(_pour_dir * _pour_src.body_w * 0.22, -_pour_src.body_w * 0.10)


## Called every frame of the transfer with `progress` in [0, k] units.
## Layers are committed as the float crosses each integer so the source
## drains and the destination fills as one continuous motion.
func _apply_pour_progress(progress: float) -> void:
	var whole: int = mini(int(floor(progress + 0.000001)), _pour_k)
	var frac: float = clampf(progress - float(whole), 0.0, 1.0)
	if progress >= float(_pour_k):
		frac = 0.0
	while _pour_committed < whole:
		_commit_pour_unit(_pour_src, _pour_dst, _pour_color)
		_pour_committed += 1
	if _pour_committed >= _pour_k:
		_pour_src.drain = 0.0
		_pour_dst.grow_fill = 0.0
	else:
		_pour_src.drain = frac
		_pour_dst.grow_fill = frac
	_pour_src.queue_redraw()
	_pour_dst.queue_redraw()
	var end_pt: Vector2 = _pour_stream_end(progress)
	stream.set_points(_pour_stream_start, _pour_stream_ctrl(end_pt), end_pt)
	_set_pour_tilt(progress)


func _finish_pour_progress() -> void:
	while _pour_committed < _pour_k:
		_commit_pour_unit(_pour_src, _pour_dst, _pour_color)
		_pour_committed += 1
	_pour_src.drain = 0.0
	_pour_src.queue_redraw()
	_pour_dst.grow_color = -1
	_pour_dst.grow_fill = 0.0
	_pour_dst.queue_redraw()
	_set_pour_tilt(float(_pour_k))


## Progressively tips the pouring bottle further as it empties: a full-ish
## bottle leans gently, a bottle that runs dry ends almost upside down.
func _set_pour_tilt(progress: float) -> void:
	if _pour_src == null:
		return
	var f: float = clampf(progress / float(maxi(1, _pour_units_total)), 0.0, 1.0)
	var eased: float = f * f * (3.0 - 2.0 * f)
	_pour_src.rotation = _pour_dir * deg_to_rad(lerpf(TILT_START_DEGREES, TILT_EMPTY_DEGREES, eased))


## Runs the queued pours one after another once the board is idle again.
func _process_queue() -> void:
	if _queue_running:
		return
	_queue_running = true
	while not _queued_moves.is_empty() and not won and phase == Phase.IDLE:
		var mv: Dictionary = _queued_moves.pop_front()
		var f: int = int(mv["from"])
		var t: int = int(mv["to"])
		if not LevelRules.can_pour(bottles, _caps, f, t):
			continue
		if selected_idx >= 0:
			_drop_selection_instant()
		await _do_pour(f, t)
	_queue_running = false


func _sync_views() -> void:
	for i in views.size():
		var v: BottleView = views[i]
		v.drain = 0.0
		v.grow_color = -1
		v.grow_fill = 0.0
		v.colors = (bottles[i] as Array).duplicate()
		v.selected = i == selected_idx
		v.queue_redraw()


# ------------------------------------------------- undo / redo / history

func _drop_selection_instant() -> void:
	if selected_idx >= 0 and selected_idx < views.size():
		var v: BottleView = views[selected_idx]
		v.selected = false
		v.z_index = 0
		v.queue_redraw()
		var old: Tween = _pos_tweens.get(v)
		if old != null and old.is_valid():
			old.kill()
		v.position = v.base_pos
	selected_idx = -1


func _snap_views_to_rest() -> void:
	selected_idx = -1
	for v in views:
		v.selected = false
		v.z_index = 0
		v.queue_redraw()
		var old: Tween = _pos_tweens.get(v)
		if old != null and old.is_valid():
			old.kill()
		v.position = v.base_pos
		v.rotation = 0.0


## Restores the board to a snapshot from the undo history.
func _apply_state(pos: int) -> void:
	if phase != Phase.IDLE or won:
		return
	pos = clampi(pos, 0, _states.size() - 1)
	_clear_hints()
	bottles = LevelRules.clone_bottles(_states[pos])
	_hist_pos = pos
	moves = pos
	_snap_views_to_rest()
	_sync_views()
	_refresh_hud()


func _on_undo_pressed() -> void:
	if phase != Phase.IDLE or won or _hist_pos <= 0 or _mod_on("no_undo"):
		return
	_queued_moves.clear()
	_apply_state(_hist_pos - 1)
	Sfx.play("undo", 0.05)


func _on_redo_pressed() -> void:
	if phase != Phase.IDLE or won or _hist_pos >= _states.size() - 1 or _mod_on("no_undo"):
		return
	_apply_state(_hist_pos + 1)
	Sfx.play("select", 0.05)


func _on_scrubber_changed(value: float) -> void:
	if _updating_scrub:
		return
	if phase != Phase.IDLE or won or _mod_on("no_undo"):
		_refresh_scrubber()
		return
	_apply_state(int(round(value)))
	Sfx.play("undo", 0.05)


# ---------------------------------------------------------------- actions

func _on_restart_pressed() -> void:
	if phase != Phase.IDLE or won:
		return
	if moves > 0:
		UiModal.open(self, "Restart level?", "Your progress on this puzzle will be reset.", [
			{"text": "Cancel", "kind": "secondary"},
			{"text": "Restart", "kind": "danger", "callable": _reset_board},
		], {"width": 560})
	else:
		_reset_board()


func _reset_board() -> void:
	_clear_hints()
	_setup_level()


func _on_back_pressed() -> void:
	if phase != Phase.IDLE:
		# Let the current pour finish first, then leave.
		if not _back_requested:
			_back_requested = true
			UiModal.toast(self, "Leaving after this pour...")
		return
	_confirm_back()


func _confirm_back() -> void:
	if won:
		_leave()
		return
	if moves > 0:
		UiModal.open(self, "Leave this puzzle?", "Your progress on this puzzle will be lost.", [
			{"text": "Stay", "kind": "secondary"},
			{"text": "Leave", "kind": "danger", "callable": _leave},
		], {"width": 560})
	else:
		_leave()


func _leave() -> void:
	App.goto_scene(return_scene)


# ------------------------------------------------------------------ pause

func _on_pause_pressed() -> void:
	if get_tree().paused:
		return
	get_tree().paused = true
	Sfx.play("click")
	var sub: String = "%s\nMoves:  %d" % [title_label.text, moves]
	if origin == "time_attack":
		sub += "\nTime:  %s" % App.format_time_ms(int(_ta_ms))
	if origin == "random" and _any_mod():
		sub += "\nChallenge:  %s" % App.mods_summary(_mods)
	UiModal.open(self, "Paused", sub, [
		{"text": "Resume", "kind": "primary", "callable": _resume_from_pause},
		{"text": "Restart", "kind": "secondary", "callable": _restart_from_pause},
		{"text": "Leave", "kind": "danger", "callable": _leave_from_pause},
	], {"width": 560, "always_process": true})


func _resume_from_pause() -> void:
	get_tree().paused = false


func _restart_from_pause() -> void:
	get_tree().paused = false
	_reset_board()


func _leave_from_pause() -> void:
	get_tree().paused = false
	_leave()


# ------------------------------------------------------------- power-up

func _on_add_bottle_pressed() -> void:
	if phase != Phase.IDLE or won or _extra_bottles_left <= 0 or views.size() >= MAX_BOTTLES or _mod_on("no_powerups"):
		return
	_clear_hints()
	_extra_bottles_left -= 1
	bottles.append([])
	_caps.append(level.capacity)
	# Keep every stored history snapshot consistent with the extra bottle.
	for snap in _states:
		(snap as Array).append([])
	var view := BottleView.new()
	view.interactive = true
	view.hide_lower = level.hidden
	view.colors = []
	view.tapped.connect(_on_bottle_tapped)
	board.add_child(view)
	views.append(view)
	_relayout()
	_refresh_hud()
	Sfx.play("select", 0.04)
	UiModal.toast(self, "Added a spare bottle!", UiKit.GOLD)


# ------------------------------------------------------------------- hints

func _on_hint_pressed() -> void:
	if phase != Phase.IDLE or won or _mod_on("no_hints"):
		return
	hint_btn.disabled = true
	_clear_hints()
	var res: Dictionary = LevelSolver.solve(bottles, _caps, HINT_NODE_LIMIT)
	var status: int = int(res["status"])
	if status == LevelSolver.Status.SOLVABLE:
		var found: Array = res["moves"]
		if found.is_empty():
			UiModal.toast(self, "Already solved!")
		else:
			var mv: Dictionary = found[0]
			_show_hint(int(mv["from"]), int(mv["to"]))
	else:
		UiModal.toast(self, "No solution from here - try Undo or Restart.", UiKit.WARNING)
	if not won:
		hint_btn.disabled = false


func _show_hint(from_idx: int, to_idx: int) -> void:
	_clear_hints()
	_hint_token += 1
	var token: int = _hint_token
	_hint_indices = [from_idx, to_idx]
	for i in _hint_indices:
		var v: BottleView = views[i]
		var tw := create_tween()
		tw.tween_property(v, "hint_glow", 1.0, 0.18 * _spd())
	Sfx.play("hint", 0.03)
	var wait_tw := create_tween()
	wait_tw.tween_interval(HINT_SHOW_TIME)
	wait_tw.tween_callback(_end_hint.bind(token))


func _end_hint(token: int) -> void:
	if token != _hint_token:
		return
	for i in _hint_indices:
		if i >= 0 and i < views.size():
			var v: BottleView = views[i]
			var tw := create_tween()
			tw.tween_property(v, "hint_glow", 0.0, 0.15)
	_hint_indices.clear()


func _clear_hints() -> void:
	_hint_token += 1
	if _hint_indices.is_empty():
		return
	for i in _hint_indices:
		if i >= 0 and i < views.size():
			var v: BottleView = views[i]
			var tw := create_tween()
			tw.tween_property(v, "hint_glow", 0.0, 0.15)
	_hint_indices.clear()


func _on_new_puzzle_pressed() -> void:
	if phase != Phase.IDLE or won:
		return
	_generate_new_random()


func _generate_new_random() -> void:
	var params: Dictionary = level.meta.get("params", {})
	var colors: int = clampi(int(params.get("colors", 5)), 3, GamePalette.color_count())
	var cap: int = clampi(int(params.get("capacity", 4)), 2, 6)
	var empties: int = clampi(int(params.get("empties", 2)), 1, 3)
	var shuffle_idx: int = clampi(int(params.get("shuffle", 1)), 0, 3)
	var hidden_i: int = clampi(int(params.get("hidden", 0)), 0, 1)
	var strengths: Array = [1.2, 2.2, 3.4, 5.0]
	var target: int = int(round(float(strengths[shuffle_idx]) * float(colors * cap)))
	var ld: LevelData = LevelGenerator.generate_random(randi(), cap, colors, empties, target)
	ld.level_name = "Random Puzzle"
	ld.source = "random"
	ld.hidden = hidden_i == 1
	ld.meta = {"params": {"colors": colors, "capacity": cap, "empties": empties, "shuffle": shuffle_idx, "hidden": hidden_i}, "mods": _mods.duplicate()}
	App.start_random(ld)


# ---------------------------------------------------------------------- win

func _on_win() -> void:
	won = true
	selected_idx = -1
	_queued_moves.clear()
	_back_requested = false
	# Reveal all hidden colors now that the puzzle is solved.
	for v in views:
		if v.hide_lower:
			v.hide_lower = false
			v.queue_redraw()
	_refresh_hud()
	Sfx.play("win")
	_spawn_confetti()
	var body: String = "Moves:  %d" % moves
	var win_title: String = "Level Complete!"
	var buttons: Array = []
	match origin:
		"campaign":
			var info: Dictionary = App.complete_campaign_level(campaign_number, moves)
			body += "\nBest:  %d" % int(info["best"])
			if bool(info["new_best"]):
				body += "   ·   New best!"
			var next_num: int = campaign_number + 1
			buttons.append({"text": "Next Level", "kind": "gold", "callable": func() -> void: App.start_campaign(next_num)})
			buttons.append({"text": "Replay", "kind": "secondary", "callable": _reset_board})
			buttons.append({"text": "Menu", "kind": "ghost", "callable": _leave})
		"daily":
			var date_str: String = str(level.meta.get("daily", App.today_string()))
			var dinfo: Dictionary = App.complete_daily(date_str, moves)
			body += "\nStreak:  %d day(s)" % int(dinfo["streak"])
			body += "\nBest:  %d" % int(dinfo["best"])
			if bool(dinfo["new_best"]):
				body += "   ·   New best!"
			if bool(dinfo["new"]):
				body += "   ·   Come back tomorrow for a new puzzle!"
			buttons.append({"text": "Replay", "kind": "secondary", "callable": _reset_board})
			buttons.append({"text": "Menu", "kind": "primary", "callable": _leave})
		"daily_archive":
			var arch_date: String = str(level.meta.get("daily", ""))
			var ainfo: Dictionary = App.complete_daily_archive(arch_date, moves)
			body += "\nBest:  %d" % int(ainfo["best"])
			if bool(ainfo["new_best"]):
				body += "   ·   New best!"
			buttons.append({"text": "Archive", "kind": "primary", "callable": _leave})
			buttons.append({"text": "Replay", "kind": "secondary", "callable": _reset_board})
			buttons.append({"text": "Menu", "kind": "ghost", "callable": func() -> void: App.goto_scene(App.SCENE_MAIN)})
		"time_attack":
			_ta_running = false
			_ta_done = true
			var ms: int = int(round(_ta_ms))
			var tier: String = str(level.meta.get("tier", "easy"))
			var tinfo: Dictionary = App.complete_time_attack(tier, ms, moves)
			win_title = "Time Attack Complete!"
			body = "Time:  %s\nMoves:  %d\nBest:  %s" % [App.format_time_ms(ms), moves, App.format_time_ms(int(tinfo["best"]))]
			if bool(tinfo["new_best"]):
				body += "   ·   New record!"
			buttons.append({"text": "New Puzzle", "kind": "gold", "callable": func() -> void: App.start_time_attack(tier)})
			buttons.append({"text": "Replay", "kind": "secondary", "callable": _reset_board})
			buttons.append({"text": "Time Attack", "kind": "ghost", "callable": _leave})
		"editor":
			buttons.append({"text": "Back to Editor", "kind": "primary", "callable": _leave})
			buttons.append({"text": "Replay", "kind": "secondary", "callable": _reset_board})
		"random":
			App.record_random_solved(moves, _any_mod())
			if _any_mod():
				body += "\nChallenge cleared:  %s" % App.mods_summary(_mods)
			buttons.append({"text": "New Puzzle", "kind": "primary", "callable": _generate_new_random})
			buttons.append({"text": "Replay", "kind": "secondary", "callable": _reset_board})
			buttons.append({"text": "Setup", "kind": "ghost", "callable": _leave})
		_:
			if level_id != "":
				App.mark_custom_cleared(level_id, moves)
			buttons.append({"text": "Play Again", "kind": "primary", "callable": _reset_board})
			buttons.append({"text": "My Levels", "kind": "secondary", "callable": _leave})
			buttons.append({"text": "Menu", "kind": "ghost", "callable": func() -> void: App.goto_scene(App.SCENE_MAIN)})
	UiModal.open(self, win_title, body, buttons, {"width": 640})


func _spawn_confetti() -> void:
	var anchor: Node = get_tree().current_scene
	if anchor == null:
		anchor = self
	var layer := CanvasLayer.new()
	layer.layer = 56
	anchor.add_child(layer)
	var conf := Confetti.new()
	layer.add_child(conf)
	conf.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	conf.burst(get_viewport_rect().size)


# ------------------------------------------------------- keyboard / gamepad

func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") or event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		_move_cursor(event)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_accept"):
		if _cursor_idx >= 0 and _cursor_idx < views.size() and not won:
			_on_bottle_tapped(views[_cursor_idx])
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		if not won:
			_on_back_pressed()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var ke: InputEventKey = event
		if not ke.pressed or ke.echo:
			return
		match ke.keycode:
			KEY_U, KEY_Z:
				_on_undo_pressed()
			KEY_Y:
				_on_redo_pressed()
			KEY_R:
				_on_restart_pressed()
			KEY_H:
				_on_hint_pressed()
			KEY_B:
				_on_add_bottle_pressed()


func _move_cursor(event: InputEvent) -> void:
	if views.is_empty():
		return
	if _cursor_idx < 0 or _cursor_idx >= views.size():
		_set_cursor(0)
		return
	var dir := Vector2.ZERO
	if event.is_action_pressed("ui_left"):
		dir = Vector2(-1.0, 0.0)
	elif event.is_action_pressed("ui_right"):
		dir = Vector2(1.0, 0.0)
	elif event.is_action_pressed("ui_up"):
		dir = Vector2(0.0, -1.0)
	else:
		dir = Vector2(0.0, 1.0)
	var cur: Vector2 = views[_cursor_idx].base_pos + views[_cursor_idx].size * 0.5
	var best: int = -1
	var best_score: float = 1e9
	for i in views.size():
		if i == _cursor_idx:
			continue
		var d: Vector2 = views[i].base_pos + views[i].size * 0.5 - cur
		var along: float = d.dot(dir)
		if along <= 8.0:
			continue
		var perp: float = absf(d.x * dir.y - d.y * dir.x)
		var score: float = along + perp * 2.2
		if score < best_score:
			best_score = score
			best = i
	if best >= 0:
		_set_cursor(best)


func _set_cursor(idx: int) -> void:
	if _cursor_idx >= 0 and _cursor_idx < views.size():
		views[_cursor_idx].cursor_focus = false
		views[_cursor_idx].queue_redraw()
	_cursor_idx = idx
	if idx >= 0 and idx < views.size():
		views[idx].cursor_focus = true
		views[idx].queue_redraw()
