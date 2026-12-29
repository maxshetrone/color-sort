class_name BottleView
extends Control
## Animated glass bottle that draws stacked liquid layers. Used on the game
## board and (non-interactive) by the main menu decoration.

signal tapped(view: BottleView)

const SELECT_COLOR := Color("#ffe066")
const HINT_COLOR := Color("#7cf5ff")
const FOG_COLOR := Color("#333a5e") # hidden (unrevealed) layers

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

# cached styleboxes (colors are mutated per layer right before drawing)
var _sb_glass: StyleBoxFlat
var _sb_rim: StyleBoxFlat
var _sb_glow: StyleBoxFlat
var _sb_glow_soft: StyleBoxFlat
var _sb_cursor: StyleBoxFlat
var _sb_gloss: StyleBoxFlat
var _sb_shade: StyleBoxFlat
var _sb_surface_shine: StyleBoxFlat
var _sb_layers: Dictionary = {}
var _border_base: Color = Color(1, 1, 1, 0.30)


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
	bottom_r = inner_w * 0.5
	lift_px = width * 0.20
	size = Vector2(width, BottleArt.total_height(width, cap))
	pivot_offset = Vector2(width * 0.5, rim_h * 0.55)
	if interactive:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	configured = true
	_rebuild_styles()
	queue_redraw()


func _rebuild_styles() -> void:
	var w: float = body_w
	var skin: Dictionary = UiKit.bottle_skin(App.skin_id)
	var border_w: int = int(skin["border_w"])
	var r_body_bottom: int = int(round(w * 0.5))
	var r_body_top: int = int(round(rim_h * 0.5))
	_border_base = skin["glass_border"]
	_sb_glass = BottleArt.style(skin["glass_bg"], r_body_top, r_body_top, r_body_bottom, r_body_bottom, _border_base, border_w)
	var r_rim: int = int(round(rim_h * 0.45))
	_sb_rim = BottleArt.style(skin["rim_bg"], r_rim, r_rim, r_rim, r_rim, skin["rim_border"], border_w)
	var r_glow: int = int(round(w * 0.5)) + 5
	var r_glow_top: int = int(round(rim_h * 0.5)) + 5
	_sb_glow = BottleArt.style(Color.TRANSPARENT, r_glow_top, r_glow_top, r_glow, r_glow, SELECT_COLOR, 3)
	_sb_glow_soft = BottleArt.style(Color.TRANSPARENT, r_glow_top + 3, r_glow_top + 3, r_glow + 3, r_glow + 3, Color(SELECT_COLOR, 0.25), 6)
	_sb_cursor = BottleArt.style(Color.TRANSPARENT, r_glow_top + 2, r_glow_top + 2, r_glow + 2, r_glow + 2, Color(1, 1, 1, 0.70), 2)
	var strip_w: float = maxf(4.0, inner_w * 0.13)
	var strip_r: int = int(round(strip_w * 0.5))
	_sb_gloss = BottleArt.style(Color(1, 1, 1, float(skin["gloss"])), strip_r, strip_r, strip_r, strip_r)
	_sb_shade = BottleArt.style(Color(0, 0, 0, 0.09), strip_r, strip_r, strip_r, strip_r)
	var r_surf: int = int(round(maxf(3.0, w * 0.075)))
	_sb_surface_shine = BottleArt.style(Color(1, 1, 1, 0.22), r_surf, r_surf, 2, 2)
	_sb_layers.clear()


func _layer_style(rounded_bottom: bool, rounded_top: bool) -> StyleBoxFlat:
	var key: String = ("b" if rounded_bottom else "-") + ("t" if rounded_top else "-")
	if _sb_layers.has(key):
		return _sb_layers[key]
	var rb: int = int(round(bottom_r)) if rounded_bottom else 0
	var rt: int = int(round(maxf(3.0, body_w * 0.075))) if rounded_top else 0
	var sb: StyleBoxFlat = BottleArt.style(Color.WHITE, rt, rt, rb, rb)
	_sb_layers[key] = sb
	return sb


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
	if _sb_glass == null:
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
	_sb_glass.border_color = _border_base.lightened(0.35) if hover_boost else _border_base
	draw_style_box(_sb_glass, Rect2(0.0, 0.0, body_w, h_total))
	_draw_layers()
	_draw_gloss()
	draw_style_box(_sb_rim, Rect2(-2.0, 0.0, body_w + 4.0, rim_h))


func _draw_layers() -> void:
	var total: int = colors.size()
	for i in total:
		var frac: float = 1.0
		if i == total - 1 and drain > 0.0:
			frac = clampf(1.0 - drain, 0.0, 1.0)
		var hh: float = slot_h * frac
		if hh <= 0.5:
			continue
		var bottom_y: float = cav_bot - float(i) * slot_h
		var is_surface: bool = (i == total - 1) and grow_color < 0
		# Hidden-colors mode: only the top layer is visible, lower ones are fog.
		var revealed: bool = (not hide_lower) or i == total - 1
		var color_arg: int = int(colors[i]) if revealed else -1
		_draw_layer_unit(Rect2(wall_t, bottom_y - hh, inner_w, hh), color_arg, i == 0, is_surface)
	if grow_color >= 0 and grow_fill > 0.001:
		var idx: int = total
		var grow: float = clampf(grow_fill, 0.0, 1.0)
		var hh2: float = slot_h * grow
		var bottom_y2: float = cav_bot - float(idx) * slot_h
		_draw_layer_unit(Rect2(wall_t, bottom_y2 - hh2, inner_w, hh2), grow_color, idx == 0, true)
		_draw_ripple(idx, grow)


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


func _draw_layer_unit(rect: Rect2, color_id: int, rounded_bottom: bool, surface: bool) -> void:
	var col: Color = FOG_COLOR if color_id < 0 else GamePalette.color_for(color_id)
	var sb: StyleBoxFlat = _layer_style(rounded_bottom, surface)
	sb.bg_color = col
	draw_style_box(sb, rect)
	if color_id < 0:
		return
	if surface:
		var shine_h: float = minf(5.0, rect.size.y * 0.30)
		if shine_h >= 1.0:
			_sb_surface_shine.bg_color = col.lightened(0.28)
			_sb_surface_shine.bg_color.a = 0.75
			draw_style_box(_sb_surface_shine, Rect2(rect.position.x + 2.0, rect.position.y + 0.5, rect.size.x - 4.0, shine_h))
	if App.colorblind:
		var rr: float = minf(rect.size.x * 0.22, rect.size.y * 0.30)
		if rr >= 3.0:
			SymbolArt.draw(self, color_id, rect.position + rect.size * 0.5, rr, Color(1.0, 1.0, 1.0, 0.58))


func _draw_gloss() -> void:
	var strip_w: float = maxf(4.0, inner_w * 0.13)
	var gy: float = cav_top + slot_h * 0.20
	var gh: float = (cav_bot - cav_top) - slot_h * 0.42
	if gh > 10.0:
		draw_style_box(_sb_gloss, Rect2(wall_t + inner_w * 0.14, gy, strip_w, gh))
		draw_style_box(_sb_shade, Rect2(wall_t + inner_w - inner_w * 0.16 - strip_w, gy + 4.0, strip_w, gh - 8.0))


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
