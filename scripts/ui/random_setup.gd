extends Control
## Configuration screen for random puzzles.

const SHUFFLE_LABELS := ["Gentle", "Normal", "Wild", "Extreme"]
const SHUFFLE_STRENGTHS := [1.2, 2.2, 3.4, 5.0]

var colors_stepper: UiStepper
var capacity_stepper: UiStepper
var empties_stepper: UiStepper
var shuffle_stepper: UiStepper
var hidden_stepper: UiStepper
var preview_label: Label


func _ready() -> void:
	theme = UiKit.theme()
	_build()


func _build() -> void:
	UiKit.add_background(self)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 0)
	center.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 34)
	margin.add_theme_constant_override("margin_right", 34)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	margin.add_child(v)
	var title := UiKit.label("Random Puzzle", 42, UiKit.TEXT, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var sub := UiKit.label("Pick your setup. Every puzzle is generated from a solvable\nstate, so it can always be beaten.", 19, UiKit.TEXT_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var prefs: Dictionary = App.random_prefs
	colors_stepper = UiStepper.create("Colors", 3, GamePalette.color_count(), int(prefs.get("colors", 5)))
	colors_stepper.value_changed.connect(_on_any_changed)
	v.add_child(colors_stepper)
	capacity_stepper = UiStepper.create("Bottle size", 2, 6, int(prefs.get("capacity", 4)))
	capacity_stepper.value_changed.connect(_on_any_changed)
	v.add_child(capacity_stepper)
	empties_stepper = UiStepper.create("Empty bottles", 1, 3, int(prefs.get("empties", 2)))
	empties_stepper.value_changed.connect(_on_any_changed)
	v.add_child(empties_stepper)
	shuffle_stepper = UiStepper.create("Shuffle", 0, 3, int(prefs.get("shuffle", 1)), SHUFFLE_LABELS)
	shuffle_stepper.value_changed.connect(_on_any_changed)
	v.add_child(shuffle_stepper)
	hidden_stepper = UiStepper.create("Hidden colors", 0, 1, int(prefs.get("hidden", 0)), ["Visible", "Hidden"])
	hidden_stepper.value_changed.connect(_on_any_changed)
	v.add_child(hidden_stepper)
	preview_label = UiKit.label("", 20, UiKit.TEXT_DIM)
	preview_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(preview_label)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	v.add_child(buttons)
	var back_btn := UiKit.btn("Back", "secondary", 24)
	back_btn.custom_minimum_size = Vector2(170, 0)
	back_btn.pressed.connect(func() -> void: App.goto_scene(App.SCENE_MAIN))
	buttons.add_child(back_btn)
	var gen_btn := UiKit.btn("Generate Puzzle", "gold", 26)
	gen_btn.custom_minimum_size = Vector2(320, 0)
	gen_btn.pressed.connect(_on_generate)
	buttons.add_child(gen_btn)
	gen_btn.grab_focus.call_deferred()
	_update_preview()


func _on_any_changed(_value: int) -> void:
	_update_preview()


func _update_preview() -> void:
	var c: int = colors_stepper.value
	var cap: int = capacity_stepper.value
	var e: int = empties_stepper.value
	preview_label.text = "%d colors  ×  %d layers  =  %d units  ·  %d bottles" % [c, cap, c * cap, c + e]


func _on_generate() -> void:
	Sfx.play("click")
	var prefs: Dictionary = {
		"colors": colors_stepper.value,
		"capacity": capacity_stepper.value,
		"empties": empties_stepper.value,
		"shuffle": shuffle_stepper.value,
		"hidden": hidden_stepper.value,
	}
	App.random_prefs = prefs
	App.request_save()
	var colors: int = colors_stepper.value
	var cap: int = capacity_stepper.value
	var empties: int = empties_stepper.value
	var strength: float = float(SHUFFLE_STRENGTHS[shuffle_stepper.value])
	var target: int = int(round(strength * float(colors * cap)))
	var ld: LevelData = LevelGenerator.generate_random(randi(), cap, colors, empties, target)
	ld.level_name = "Random Puzzle"
	ld.source = "random"
	ld.hidden = hidden_stepper.value == 1
	ld.meta = {"params": prefs}
	App.start_random(ld)
