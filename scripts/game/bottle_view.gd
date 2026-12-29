class_name BottleView
extends Control
## Animated glass bottle that draws stacked liquid layers. Used on the game
## board and (non-interactive) by the main menu decoration.

signal tapped(view: BottleView)

const SELECT_COLOR := Color("#ffe066")
const HINT_COLOR := Color("#7cf5ff")

var colors: Array = []          # committed layers, bottom unit first
var capacity: int = 4
var drain: float = 0.0          # 0..1 fraction of the top layer being poured out
var grow_color: int = -1        # color of the partial incoming layer (-1 = none)
var grow_fill: float = 0.0      # 0..1 fill of the incoming layer
var selected: bool = false
var hint_glow: float = 0.0      # 0..1 envelope of the hint highlight
var cursor_focus: bool = false  # keyboard / controller cursor on this bottle
var hide_lower: bool = false    # hidden-colors mode: only the top layer is visible
var interactive: bool = true
var hovered: bool = false
var base_pos: Vector2 = Vector2.ZERO  # resting top-left (assigned by the board)
var lift_px: float = 12.0
var configured: bool = false

# metrics (see BottleArt)
var body_w: float = 64.0
var slot_h: float = 36.0
var wall_t: float = 5.0
var rim_h: float = 10.0
var cav_top: float = 12.0
var cav_bot: float = 156.0
var inner_w: float = 54.0
var bottom_r: float = 27.0

# cached drawing resources
var _outline: PackedVector2Array = PackedVector2Array()
var _skin: Dictionary = {}
var _sb_lip: StyleBoxFlat
var _sb_glow: StyleBoxFlat
var _sb_glow_soft: StyleBoxFlat
var _sb_cursor: StyleBoxFlat
var _pill_styles: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


func setup(width: float, cap: int) -> void:
	capacity = cap
	body_w = width
	slot_h = BottleArt.slot_height(width)
	wall_t = BottleArt.wall(width)
	rim_h = BottleArt.rim_height(width)
	cav_top = BottleArt.cavity_top(width)
	cav_bot = cav_top + slot_h * float(cap)
	inner_w = width - 2.0 * wall_t
	bottom_r = BottleArt.bottom_radius(width)
	lift_px = width * 0.20
	size = Vector2(width, BottleArt.total_height(width, cap))
	pivot_offset = Vector2(width * 0.5, rim_h * 0.52)
	_outline = BottleArt.silhouette(width, size.y)
	if interactive:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	configured = true
	_rebuild_styles()
	queue_redraw()


func _rebuild_styles() -> void:
	var w: float = body_w
	var skin: Dictionary = UiKit.bottle_skin(App.skin_id)
	_skin = skin
	var stroke: int = maxi(2, int(round(BottleArt.outline_width(w))))
	var r_lip: int = int(round(rim_h * 0.46))
	_sb_lip = BottleArt.style(skin["rim_bg"], r_lip, r_lip, r_lip, r_lip, skin["rim_border"], stroke)
	var r_glow: int = int(round(w * 0.5)) + 5
	var r_glow_top: int = int(round(rim_h * 0.5)) + 5
	_sb_glow = BottleArt.style(Color.TRANSPARENT, r_glow_top, r_glow_top, r_glow, r_glow, SELECT_COLOR, 3)
	_sb_glow_soft = BottleArt.style(Color.TRANSPARENT, r_glow_top + 3, r_glow_top + 3, r_glow + 3, r_glow + 3, Color(SELECT_COLOR, 0.25), 6)
	_sb_cursor = BottleArt.style(Color.TRANSPARENT, r_glow_top + 2, r_glow_top + 2, r_glow + 2, r_glow + 2, Color(1, 1, 1, 0.70), 2)
	_pill_styles.clear()


func set_colors(new_colors: Array) -> void:
	colors = new_colors
	drain = 0.0
	grow_color = -1
	grow_fill = 0.0
	queue_redraw()


func _process(_delta: float) -> void:
	if drain > 0.0 or grow_color >= 0 or hint_glow > 0.0 or hint_glow < 0.0:
		queue_redraw()


func _draw() -> void:
	if _outline.is_empty():
		return
	var h_total: float = size.y
	var hover_boost: bool = interactive and hovered and not selected
	if cursor_focus:
		draw_style_box(_sb_cursor, Rect2(-7.0, -7.0, body_w + 14.0, h_total + 14.0))
	if selected or hint_glow > 0.001:
		var glow_color: Color = SELECT_COLOR
		var strength: float = 0.92
		if hint_glow > 0.001 and not selected:
			glow_color = HINT_COLOR
			var pulse: float = 0.65 + 0.35 * sin(float(Time.get_ticks_msec()) * 0.009)
			strength = clampf(hint_glow, 0.0, 1.0) * pulse
		_sb_glow_soft.border_color = Color(glow_color, 0.22 * strength)
		draw_style_box(_sb_glow_soft, Rect2(-9.0, -9.0, body_w + 18.0, h_total + 18.0))
		_sb_glow.border_color = Color(glow_color, strength)
		draw_style_box(_sb_glow, Rect2(-5.0, -5.0, body_w + 10.0, h_total + 10.0))
	BottleArt.draw_shell(self, _outline, body_w, _skin, hover_boost, _sb_lip)
	BottleArt.draw_liquid(self, colors, slot_h, cav_bot, wall_t, inner_w, drain, grow_color, grow_fill, hide_lower, App.colorblind, _pill_styles)
	if grow_color >= 0 and grow_fill > 0.001:
		_draw_ripple(colors.size(), grow_fill)


## Small pulsing ripple on the liquid surface while it is being filled.
func _draw_ripple(idx: int, fill: float) -> void:
	var surface_y: float = cav_bot - (float(idx) + fill) * slot_h
	if surface_y < cav_top + 2.0:
		return
	var pulse: float = 0.80 + 0.20 * sin(float(Time.get_ticks_msec()) * 0.015)
	var r: float = inner_w * 0.30 * pulse
	draw_set_transform(Vector2(body_w * 0.5, surface_y + 1.0), 0.0, Vector2(1.0, 0.34))
	draw_circle(Vector2.ZERO, r, Color(1, 1, 1, 0.30))
	draw_circle(Vector2.ZERO, r * 0.55, Color(1, 1, 1, 0.34))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _gui_input(event: InputEvent) -> void:
	if not interactive:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			accept_event()
			tapped.emit(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_ENTER:
		hovered = true
		queue_redraw()
	elif what == NOTIFICATION_MOUSE_EXIT:
		hovered = false
		queue_redraw()
