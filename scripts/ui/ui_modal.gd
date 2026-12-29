class_name UiModal
extends RefCounted
## Lightweight modal dialogs and toasts built from plain Controls (no popup
## windows), so they layer reliably above everything else.

const LAYER_MODAL := 50
const LAYER_TOAST := 60


## Opens a modal dialog. `buttons` is an Array of Dictionaries:
##   { "text": String, "kind": "primary"|"secondary"|"danger"|"ghost"|"gold",
##     "callable": Callable (optional) }
## Returns the CanvasLayer; use close(layer) to dismiss it programmatically.
static func open(parent: Node, title: String, body: String, buttons: Array, opts: Dictionary = {}) -> CanvasLayer:
	var anchor: Node = parent.get_tree().current_scene
	if anchor == null:
		anchor = parent
	var layer := CanvasLayer.new()
	layer.layer = LAYER_MODAL
	if bool(opts.get("always_process", false)):
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
	anchor.add_child(layer)
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.10, 0.58)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.theme = UiKit.theme()
	var width: int = int(opts.get("width", 600))
	panel.custom_minimum_size = Vector2(width, 0)
	panel.add_theme_stylebox_override("panel", UiKit.panel_style(30, Color(0.105, 0.085, 0.30, 0.98), Color(1, 1, 1, 0.18), 2, 34))
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 20)
	panel.add_child(vbox)
	var title_label := UiKit.label(title, int(opts.get("title_size", 36)), UiKit.TEXT, true)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(title_label)
	if not body.is_empty():
		var body_label := UiKit.label(body, int(opts.get("body_size", 22)), UiKit.TEXT_DIM)
		body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(body_label)
	var first_btn: Button = null
	if not buttons.is_empty():
		var flow := HFlowContainer.new()
		flow.alignment = FlowContainer.ALIGNMENT_CENTER
		flow.add_theme_constant_override("h_separation", 14)
		flow.add_theme_constant_override("v_separation", 12)
		vbox.add_child(flow)
		for b in buttons:
			var bd: Dictionary = b
			var btn := UiKit.btn(str(bd.get("text", "OK")), str(bd.get("kind", "primary")), 24)
			btn.custom_minimum_size.x = 150
			flow.add_child(btn)
			if first_btn == null:
				first_btn = btn
			var cb: Variant = bd.get("callable", null)
			btn.pressed.connect(func() -> void:
				if cb is Callable and (cb as Callable).is_valid():
					(cb as Callable).call()
				close(layer)
			)
	if first_btn != null:
		first_btn.grab_focus.call_deferred()
	# pop-in animation
	root.modulate.a = 0.0
	panel.scale = Vector2(0.92, 0.92)
	panel.pivot_offset = Vector2(width * 0.5, 170.0)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(root, "modulate:a", 1.0, 0.14)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return layer


## Modal dialog with a single-line text input. `on_confirm` receives the text.
static func open_input(parent: Node, title: String, body: String, placeholder: String, ok_text: String, on_confirm: Callable, opts: Dictionary = {}) -> CanvasLayer:
	var anchor: Node = parent.get_tree().current_scene
	if anchor == null:
		anchor = parent
	var layer := CanvasLayer.new()
	layer.layer = LAYER_MODAL
	if bool(opts.get("always_process", false)):
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
	anchor.add_child(layer)
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.10, 0.58)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.theme = UiKit.theme()
	var width: int = int(opts.get("width", 660))
	panel.custom_minimum_size = Vector2(width, 0)
	panel.add_theme_stylebox_override("panel", UiKit.panel_style(30, Color(0.105, 0.085, 0.30, 0.98), Color(1, 1, 1, 0.18), 2, 34))
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 20)
	panel.add_child(vbox)
	var title_label := UiKit.label(title, 34, UiKit.TEXT, true)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(title_label)
	if not body.is_empty():
		var body_label := UiKit.label(body, 21, UiKit.TEXT_DIM)
		body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(body_label)
	var line_edit := LineEdit.new()
	line_edit.placeholder_text = placeholder
	line_edit.text = str(opts.get("initial_text", ""))
	line_edit.max_length = 4096
	line_edit.select_all_on_focus = true
	vbox.add_child(line_edit)
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", 14)
	flow.add_theme_constant_override("v_separation", 12)
	vbox.add_child(flow)
	var cancel_btn := UiKit.btn("Cancel", "secondary", 24)
	cancel_btn.custom_minimum_size.x = 150
	cancel_btn.pressed.connect(func() -> void: close(layer))
	flow.add_child(cancel_btn)
	var ok_btn := UiKit.btn(ok_text, "primary", 24)
	ok_btn.custom_minimum_size.x = 170
	ok_btn.pressed.connect(func() -> void:
		var txt: String = line_edit.text
		close(layer)
		if on_confirm.is_valid():
			on_confirm.call(txt)
	)
	flow.add_child(ok_btn)
	line_edit.text_submitted.connect(func(_t: String) -> void: ok_btn.pressed.emit())
	line_edit.grab_focus.call_deferred()
	root.modulate.a = 0.0
	panel.scale = Vector2(0.92, 0.92)
	panel.pivot_offset = Vector2(width * 0.5, 170.0)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_property(root, "modulate:a", 1.0, 0.14)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return layer


static func close(layer: CanvasLayer) -> void:
	if is_instance_valid(layer):
		layer.queue_free()


## Small fading message near the bottom of the screen.
static func toast(parent: Node, text: String, color: Color = Color.WHITE) -> void:
	var anchor: Node = parent.get_tree().current_scene
	if anchor == null:
		anchor = parent
	var layer := CanvasLayer.new()
	layer.layer = LAYER_TOAST
	anchor.add_child(layer)
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.theme = UiKit.theme()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UiKit.flat_style(Color(0.07, 0.055, 0.2, 0.94), 16, Color(color, 0.45), 2, 22, 12))
	var lbl := UiKit.label(text, 22, color, true)
	panel.add_child(lbl)
	root.add_child(panel)
	# Realize the size first, then place near the bottom center.
	await root.get_tree().process_frame
	if not is_instance_valid(root):
		return
	var vp: Vector2 = root.get_viewport_rect().size
	var psize: Vector2 = panel.get_combined_minimum_size()
	panel.size = psize
	panel.position = Vector2((vp.x - psize.x) * 0.5, vp.y - psize.y - 130.0)
	root.modulate.a = 0.0
	var tw := root.create_tween()
	tw.tween_property(root, "modulate:a", 1.0, 0.15)
	tw.tween_interval(1.8)
	tw.tween_property(root, "modulate:a", 0.0, 0.3)
	tw.tween_callback(layer.queue_free)
