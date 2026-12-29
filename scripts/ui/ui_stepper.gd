class_name UiStepper
extends HBoxContainer
## Row widget: title + [-] value [+], with optional text labels per value.

signal value_changed(value: int)

var min_value: int = 0
var max_value: int = 10
var value: int = 0
var value_labels: Array = []
var _value_label: Label
var _minus: Button
var _plus: Button
var _built: bool = false


static func create(title: String, min_v: int, max_v: int, val: int, value_labels: Array = [], font_size: int = 22) -> UiStepper:
	var s := UiStepper.new()
	s._build(title, min_v, max_v, val, value_labels, font_size)
	return s


func _build(title: String, min_v: int, max_v: int, val: int, labels: Array, font_size: int) -> void:
	min_value = min_v
	max_value = max_v
	value_labels = labels
	value = clampi(val, min_v, max_v)
	add_theme_constant_override("separation", 10)
	alignment = BoxContainer.ALIGNMENT_CENTER
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title_label := UiKit.label(title, font_size, UiKit.TEXT_DIM)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(title_label)
	_minus = UiKit.btn("-", "secondary", 26, true)
	_minus.custom_minimum_size = Vector2(46, 46)
	_minus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_minus.pressed.connect(_on_minus)
	add_child(_minus)
	_value_label = UiKit.label("", font_size, UiKit.TEXT, true)
	_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_value_label.custom_minimum_size.x = 140.0 if value_labels.size() > 0 else 54.0
	add_child(_value_label)
	_plus = UiKit.btn("+", "secondary", 26, true)
	_plus.custom_minimum_size = Vector2(46, 46)
	_plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_plus.pressed.connect(_on_plus)
	add_child(_plus)
	_built = true
	_apply()


func _on_minus() -> void:
	set_value(value - 1)


func _on_plus() -> void:
	set_value(value + 1)


func set_value(new_value: int, emit: bool = true) -> void:
	var v: int = clampi(new_value, min_value, max_value)
	if v == value:
		return
	value = v
	_apply()
	if emit:
		value_changed.emit(value)


func set_value_silent(new_value: int) -> void:
	set_value(new_value, false)


func _apply() -> void:
	if not _built:
		return
	if value_labels.size() > 0:
		_value_label.text = str(value_labels[clampi(value, 0, value_labels.size() - 1)])
	else:
		_value_label.text = str(value)
	_minus.disabled = value <= min_value
	_plus.disabled = value >= max_value
