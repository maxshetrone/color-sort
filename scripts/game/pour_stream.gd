class_name PourStream
extends Control
## Draws a curved stream of liquid while pouring (coordinates = board space).

var start_point: Vector2 = Vector2.ZERO
var control_point: Vector2 = Vector2.ZERO
var end_point: Vector2 = Vector2.ZERO
var stream_color: Color = Color.WHITE
var thickness: float = 8.0
var active: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func configure(p_start: Vector2, p_control: Vector2, p_end: Vector2, color: Color, p_thickness: float) -> void:
	start_point = p_start
	control_point = p_control
	end_point = p_end
	stream_color = color
	thickness = p_thickness
	active = true
	visible = true
	queue_redraw()


## Moves the stream while pouring (e.g. to follow the rising liquid surface).
func set_points(p_start: Vector2, p_control: Vector2, p_end: Vector2) -> void:
	start_point = p_start
	control_point = p_control
	end_point = p_end
	queue_redraw()


func stop() -> void:
	active = false
	visible = false
	queue_redraw()


func _draw() -> void:
	if not active:
		return
	var steps: int = 28
	var pts := PackedVector2Array()
	for i in range(steps + 1):
		pts.append(_bezier(start_point, control_point, end_point, float(i) / float(steps)))
	var rad: float = thickness * 0.5
	# Round caps under the stroke so both ends look like a flowing tube.
	draw_circle(pts[0], rad, stream_color)
	draw_circle(pts[steps], rad, stream_color)
	# Solid anti-aliased stroke for the body.
	draw_polyline(pts, stream_color, thickness, true)
	# Soft glossy highlight running along the stream.
	var hi := PackedVector2Array()
	for p in pts:
		hi.append(p + Vector2(-rad * 0.30, -rad * 0.12))
	draw_polyline(hi, Color(1.0, 1.0, 1.0, 0.30), maxf(1.5, thickness * 0.30), true)


static func _bezier(p0: Vector2, p1: Vector2, p2: Vector2, t: float) -> Vector2:
	var q0: Vector2 = p0.lerp(p1, t)
	var q1: Vector2 = p1.lerp(p2, t)
	return q0.lerp(q1, t)
