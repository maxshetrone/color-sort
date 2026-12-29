class_name UiKit
extends RefCounted
## Shared look & feel: UI palette, global Theme and small widget factories.

const BG_TOP := Color("#2b2266")
const BG_BOTTOM := Color("#120e33")
const ACCENT := Color("#7c5cff")
const ACCENT_HOVER := Color("#9277ff")
const ACCENT_PRESSED := Color("#6547e8")
const GOLD := Color("#ffd93d")
const GOLD_HOVER := Color("#ffe470")
const GOLD_PRESSED := Color("#f0c522")
const DANGER := Color("#e14b5a")
const DANGER_HOVER := Color("#f0606f")
const DANGER_PRESSED := Color("#c93a49")
const SUCCESS := Color("#3ddc97")
const WARNING := Color("#ffc46b")
const TEXT := Color("#ffffff")
const TEXT_DIM := Color(1.0, 1.0, 1.0, 0.72)
const TEXT_FAINT := Color(1.0, 1.0, 1.0, 0.45)
const INK := Color("#1d1745")
const PANEL_BG := Color(0.09, 0.07, 0.26, 0.78)
const PANEL_BORDER := Color(1.0, 1.0, 1.0, 0.14)

const BG_SHADER := preload("res://shaders/background.gdshader")

static var _theme: Theme = null
static var _bold_font: Font = null


static func bold_font() -> Font:
	if _bold_font == null:
		var fv := FontVariation.new()
		fv.base_font = ThemeDB.fallback_font
		fv.variation_embolden = 0.55
		_bold_font = fv
	return _bold_font


static func flat_style(bg: Color, radius: int = 16, border: Color = Color.TRANSPARENT, border_w: int = 0, pad_x: float = 0.0, pad_y: float = 0.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	if border_w > 0 and border.a > 0.0:
		sb.border_color = border
		sb.border_width_left = border_w
		sb.border_width_right = border_w
		sb.border_width_top = border_w
		sb.border_width_bottom = border_w
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func panel_style(radius: int = 26, bg: Color = PANEL_BG, border: Color = PANEL_BORDER, border_w: int = 2, margin: float = 22.0) -> StyleBoxFlat:
	return flat_style(bg, radius, border, border_w, margin, margin)


static func _kind_styles(kind: String) -> Dictionary:
	var px: float = 24.0
	var py: float = 12.0
	var radius: int = 18
	match kind:
		"gold":
			return {
				"normal": flat_style(GOLD, radius, Color.TRANSPARENT, 0, px, py),
				"hover": flat_style(GOLD_HOVER, radius, Color.TRANSPARENT, 0, px, py),
				"pressed": flat_style(GOLD_PRESSED, radius, Color.TRANSPARENT, 0, px, py),
				"disabled": flat_style(Color(1, 1, 1, 0.12), radius, Color.TRANSPARENT, 0, px, py),
				"text": INK,
				"text_disabled": Color(1, 1, 1, 0.35),
			}
		"secondary":
			return {
				"normal": flat_style(Color(1, 1, 1, 0.10), radius, Color(1, 1, 1, 0.26), 2, px, py),
				"hover": flat_style(Color(1, 1, 1, 0.17), radius, Color(1, 1, 1, 0.36), 2, px, py),
				"pressed": flat_style(Color(1, 1, 1, 0.06), radius, Color(1, 1, 1, 0.30), 2, px, py),
				"disabled": flat_style(Color(1, 1, 1, 0.04), radius, Color(1, 1, 1, 0.10), 2, px, py),
				"text": TEXT,
				"text_disabled": Color(1, 1, 1, 0.32),
			}
		"ghost":
			return {
				"normal": flat_style(Color(1, 1, 1, 0.0), radius, Color.TRANSPARENT, 0, px, py),
				"hover": flat_style(Color(1, 1, 1, 0.10), radius, Color.TRANSPARENT, 0, px, py),
				"pressed": flat_style(Color(1, 1, 1, 0.05), radius, Color.TRANSPARENT, 0, px, py),
				"disabled": flat_style(Color(1, 1, 1, 0.0), radius, Color.TRANSPARENT, 0, px, py),
				"text": TEXT_DIM,
				"text_disabled": Color(1, 1, 1, 0.28),
			}
		"danger":
			return {
				"normal": flat_style(DANGER, radius, Color.TRANSPARENT, 0, px, py),
				"hover": flat_style(DANGER_HOVER, radius, Color.TRANSPARENT, 0, px, py),
				"pressed": flat_style(DANGER_PRESSED, radius, Color.TRANSPARENT, 0, px, py),
				"disabled": flat_style(Color(1, 1, 1, 0.12), radius, Color.TRANSPARENT, 0, px, py),
				"text": TEXT,
				"text_disabled": Color(1, 1, 1, 0.35),
			}
		_:
			return {
				"normal": flat_style(ACCENT, radius, Color.TRANSPARENT, 0, px, py),
				"hover": flat_style(ACCENT_HOVER, radius, Color.TRANSPARENT, 0, px, py),
				"pressed": flat_style(ACCENT_PRESSED, radius, Color.TRANSPARENT, 0, px, py),
				"disabled": flat_style(Color(1, 1, 1, 0.12), radius, Color.TRANSPARENT, 0, px, py),
				"text": TEXT,
				"text_disabled": Color(1, 1, 1, 0.35),
			}


## Unlockable background themes ("unlock" = campaign levels cleared needed).
const BACKGROUND_THEMES: Array = [
	{"id": "midnight", "name": "Midnight", "unlock": 0, "top": Color("#2b2266"), "bottom": Color("#0f0c2c"), "glow_a": Color("#7c5cff"), "glow_b": Color("#2ea8ff")},
	{"id": "sunset", "name": "Sunset", "unlock": 3, "top": Color("#5b2a6e"), "bottom": Color("#2a0f2f"), "glow_a": Color("#ff7a59"), "glow_b": Color("#ffb347")},
	{"id": "ocean", "name": "Deep Ocean", "unlock": 6, "top": Color("#123a63"), "bottom": Color("#07182e"), "glow_a": Color("#22c1c3"), "glow_b": Color("#2e6fff")},
	{"id": "forest", "name": "Evergreen", "unlock": 10, "top": Color("#17453a"), "bottom": Color("#081c17"), "glow_a": Color("#31d68a"), "glow_b": Color("#9be564")},
	{"id": "berry", "name": "Berry Pop", "unlock": 15, "top": Color("#57215c"), "bottom": Color("#200b2b"), "glow_a": Color("#ff5cc8"), "glow_b": Color("#7c5cff")},
]

## Unlockable bottle glass styles.
const BOTTLE_SKINS: Array = [
	{"id": "classic", "name": "Classic Glass", "unlock": 0, "glass_bg": Color(1, 1, 1, 0.06), "glass_border": Color(1, 1, 1, 0.30), "border_w": 2, "rim_bg": Color(1, 1, 1, 0.15), "rim_border": Color(1, 1, 1, 0.42), "gloss": 0.13},
	{"id": "gold", "name": "Gold Rim", "unlock": 4, "glass_bg": Color(1.0, 0.95, 0.8, 0.07), "glass_border": Color(1.0, 0.84, 0.4, 0.55), "border_w": 2, "rim_bg": Color(1.0, 0.84, 0.4, 0.22), "rim_border": Color(1.0, 0.88, 0.5, 0.85), "gloss": 0.16},
	{"id": "frosted", "name": "Frosted", "unlock": 8, "glass_bg": Color(1, 1, 1, 0.16), "glass_border": Color(1, 1, 1, 0.55), "border_w": 3, "rim_bg": Color(1, 1, 1, 0.30), "rim_border": Color(1, 1, 1, 0.75), "gloss": 0.20},
	{"id": "neon", "name": "Neon Glow", "unlock": 12, "glass_bg": Color(0.5, 0.95, 1.0, 0.07), "glass_border": Color(0.45, 0.95, 1.0, 0.75), "border_w": 3, "rim_bg": Color(0.45, 0.95, 1.0, 0.20), "rim_border": Color(0.6, 1.0, 1.0, 0.90), "gloss": 0.15},
]


static func background_theme(id: String) -> Dictionary:
	for th in BACKGROUND_THEMES:
		if str((th as Dictionary)["id"]) == id:
			return th
	return BACKGROUND_THEMES[0]


static func bottle_skin(id: String) -> Dictionary:
	for sk in BOTTLE_SKINS:
		if str((sk as Dictionary)["id"]) == id:
			return sk
	return BOTTLE_SKINS[0]


static func style_button(b: Button, kind: String = "primary", compact: bool = false) -> Button:
	var st: Dictionary = _kind_styles(kind)
	if compact:
		var px: float = 15.0
		var py: float = 8.0
		for state in ["normal", "hover", "pressed", "disabled"]:
			var sb: StyleBoxFlat = st[state]
			sb.corner_radius_top_left = 14
			sb.corner_radius_top_right = 14
			sb.corner_radius_bottom_left = 14
			sb.corner_radius_bottom_right = 14
			sb.content_margin_left = px
			sb.content_margin_right = px
			sb.content_margin_top = py
			sb.content_margin_bottom = py
	var font_color: Color = st["text"]
	var disabled_color: Color = st["text_disabled"]
	b.add_theme_stylebox_override("normal", st["normal"])
	b.add_theme_stylebox_override("hover", st["hover"])
	b.add_theme_stylebox_override("pressed", st["pressed"])
	b.add_theme_stylebox_override("disabled", st["disabled"])
	b.add_theme_stylebox_override("focus", flat_style(Color.TRANSPARENT, 14 if compact else 18, Color(1, 1, 1, 0.75), 2))
	b.add_theme_color_override("font_color", font_color)
	b.add_theme_color_override("font_hover_color", font_color)
	b.add_theme_color_override("font_pressed_color", font_color)
	b.add_theme_color_override("font_focus_color", font_color)
	b.add_theme_color_override("font_disabled_color", disabled_color)
	b.add_theme_font_override("font", bold_font())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


static func btn(text: String, kind: String = "primary", font_size: int = 24, compact: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", font_size)
	b.theme = theme()
	style_button(b, kind, compact)
	return b


## Small square (+/-) button with no inner padding, used for per-bottle controls.
static func mini_btn(text: String, kind: String = "secondary", size_px: float = 30.0) -> Button:
	var b := Button.new()
	b.text = text
	b.theme = theme()
	apply_mini_style(b, kind, size_px)
	return b


## (Re)applies the mini-button look to an existing button (e.g. toggling lock).
static func apply_mini_style(b: Button, kind: String = "secondary", size_px: float = 30.0) -> void:
	b.add_theme_font_size_override("font_size", int(round(size_px * 0.56)))
	var st: Dictionary = _kind_styles(kind)
	var radius: int = int(round(size_px * 0.40))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb: StyleBoxFlat = st[state]
		sb.corner_radius_top_left = radius
		sb.corner_radius_top_right = radius
		sb.corner_radius_bottom_left = radius
		sb.corner_radius_bottom_right = radius
		sb.content_margin_left = 0.0
		sb.content_margin_right = 0.0
		sb.content_margin_top = 0.0
		sb.content_margin_bottom = 0.0
	var font_color: Color = st["text"]
	var disabled_color: Color = st["text_disabled"]
	b.add_theme_stylebox_override("normal", st["normal"])
	b.add_theme_stylebox_override("hover", st["hover"])
	b.add_theme_stylebox_override("pressed", st["pressed"])
	b.add_theme_stylebox_override("disabled", st["disabled"])
	b.add_theme_stylebox_override("focus", flat_style(Color.TRANSPARENT, radius, Color(1, 1, 1, 0.75), 2))
	b.add_theme_color_override("font_color", font_color)
	b.add_theme_color_override("font_hover_color", font_color)
	b.add_theme_color_override("font_pressed_color", font_color)
	b.add_theme_color_override("font_focus_color", font_color)
	b.add_theme_color_override("font_disabled_color", disabled_color)
	b.add_theme_font_override("font", bold_font())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(size_px, size_px)


static func label(text: String, size: int = 22, color: Color = TEXT, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", bold_font())
	return l


static func theme() -> Theme:
	if _theme == null:
		_theme = _build_theme()
	return _theme


static func _build_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 22
	# Default button = primary look
	th.set_font_size("font_size", "Button", 24)
	th.set_stylebox("normal", "Button", flat_style(ACCENT, 18, Color.TRANSPARENT, 0, 24, 12))
	th.set_stylebox("hover", "Button", flat_style(ACCENT_HOVER, 18, Color.TRANSPARENT, 0, 24, 12))
	th.set_stylebox("pressed", "Button", flat_style(ACCENT_PRESSED, 18, Color.TRANSPARENT, 0, 24, 12))
	th.set_stylebox("disabled", "Button", flat_style(Color(1, 1, 1, 0.12), 18, Color.TRANSPARENT, 0, 24, 12))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", TEXT)
	th.set_color("font_hover_color", "Button", TEXT)
	th.set_color("font_pressed_color", "Button", TEXT)
	th.set_color("font_focus_color", "Button", TEXT)
	th.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.35))
	# Labels
	th.set_color("font_color", "Label", TEXT)
	# Panel container
	th.set_stylebox("panel", "PanelContainer", panel_style())
	# LineEdit
	var le_normal := flat_style(Color(1, 1, 1, 0.08), 14, Color(1, 1, 1, 0.22), 2, 14, 10)
	var le_focus := flat_style(Color(1, 1, 1, 0.10), 14, ACCENT, 2, 14, 10)
	th.set_stylebox("normal", "LineEdit", le_normal)
	th.set_stylebox("focus", "LineEdit", le_focus)
	th.set_stylebox("read_only", "LineEdit", le_normal)
	th.set_color("font_color", "LineEdit", TEXT)
	th.set_color("font_placeholder_color", "LineEdit", Color(1, 1, 1, 0.38))
	th.set_color("caret_color", "LineEdit", TEXT)
	th.set_color("selection_color", "LineEdit", Color(ACCENT, 0.55))
	th.set_font_size("font_size", "LineEdit", 22)
	# Scrollbars
	var track := flat_style(Color(1, 1, 1, 0.06), 4, Color.TRANSPARENT, 0, 4, 4)
	var grab := flat_style(Color(1, 1, 1, 0.28), 4, Color.TRANSPARENT, 0, 4, 4)
	var grab_hi := flat_style(Color(1, 1, 1, 0.45), 4, Color.TRANSPARENT, 0, 4, 4)
	for bar in ["VScrollBar", "HScrollBar"]:
		th.set_stylebox("scroll", bar, track)
		th.set_stylebox("grabber", bar, grab)
		th.set_stylebox("grabber_highlight", bar, grab_hi)
		th.set_stylebox("grabber_pressed", bar, grab_hi)
	# Tooltip
	th.set_stylebox("panel", "TooltipPanel", flat_style(Color(0.07, 0.055, 0.2, 0.96), 10, Color(1, 1, 1, 0.2), 1, 10, 6))
	th.set_color("font_color", "TooltipLabel", TEXT)
	th.set_font_size("font_size", "TooltipLabel", 18)
	return th


static func add_background(root: Control) -> ColorRect:
	var rect := ColorRect.new()
	rect.name = "Background"
	rect.color = BG_BOTTOM
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = BG_SHADER
	rect.material = mat
	root.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	style_background(rect)
	return rect


## Applies the currently selected background theme to a background rect.
static func style_background(rect: ColorRect) -> void:
	if rect == null or not is_instance_valid(rect):
		return
	var mat: ShaderMaterial = rect.material as ShaderMaterial
	if mat == null:
		return
	var th: Dictionary = background_theme(App.theme_id)
	mat.set_shader_parameter("top_color", th["top"])
	mat.set_shader_parameter("bottom_color", th["bottom"])
	mat.set_shader_parameter("glow_left", th["glow_a"])
	mat.set_shader_parameter("glow_right", th["glow_b"])

