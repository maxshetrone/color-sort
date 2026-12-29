class_name Confetti
extends Control
## Lightweight celebration confetti simulated and drawn in one node.

var _pieces: Array = []
var _age: float = 0.0
var _duration: float = 3.2
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func burst(viewport_size: Vector2, count: int = 110) -> void:
	_rng.randomize()
	var origin: Vector2 = viewport_size * Vector2(0.5, 0.44)
	for i in count:
		var angle: float = _rng.randf_range(-PI, 0.0)
		var speed: float = _rng.randf_range(280.0, 980.0)
		var dir: Vector2 = Vector2.from_angle(angle + _rng.randf_range(-0.2, 0.2))
		_pieces.append({
			"pos": origin + Vector2(_rng.randf_range(-50.0, 50.0), _rng.randf_range(-30.0, 30.0)),
			"vel": dir * speed + Vector2(0.0, -240.0),
			"rot": _rng.randf_range(0.0, TAU),
			"vrot": _rng.randf_range(-9.0, 9.0),
			"size": Vector2(_rng.randf_range(8.0, 15.0), _rng.randf_range(5.0, 9.0)),
			"color": GamePalette.color_for(_rng.randi_range(0, GamePalette.color_count() - 1)).lightened(_rng.randf_range(0.0, 0.25)),
			"sway": _rng.randf_range(0.0, TAU),
			"drag": _rng.randf_range(0.992, 0.999),
		})
	_age = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if _pieces.is_empty():
		return
	_age += delta
	if _age >= _duration:
		_pieces.clear()
		queue_free()
		return
	for p in _pieces:
		var piece: Dictionary = p
		var vel: Vector2 = piece["vel"]
		vel.y += 1150.0 * delta
		vel.x += sin(_age * 5.0 + float(piece["sway"])) * 60.0 * delta
		vel *= float(piece["drag"])
		piece["vel"] = vel
		piece["pos"] = (piece["pos"] as Vector2) + vel * delta
		piece["rot"] = float(piece["rot"]) + float(piece["vrot"]) * delta
	queue_redraw()


func _draw() -> void:
	var fade: float = clampf((_duration - _age) / 0.7, 0.0, 1.0)
	for p in _pieces:
		var piece: Dictionary = p
		var col: Color = piece["color"]
		col.a = fade
		var sz: Vector2 = piece["size"]
		draw_set_transform(piece["pos"], float(piece["rot"]), Vector2.ONE)
		draw_rect(Rect2(-sz * 0.5, sz), col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
