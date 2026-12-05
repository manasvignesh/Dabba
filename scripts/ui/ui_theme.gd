extends Node
class_name UITheme
## Shared UI theme and StyleBox builders for DABBA — Deliver the Chaos.

const FONT_DISPLAY_PATH := "res://assets/fonts/font_display.tres"
const FONT_BODY_PATH := "res://assets/fonts/font_body.tres"

static var _cached_theme: Theme

static func get_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	var t := Theme.new()
	var f_disp: Font = load(FONT_DISPLAY_PATH)
	var f_body: Font = load(FONT_BODY_PATH)
	t.default_font = f_body
	t.default_font_size = 18

	# PanelContainer style
	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = Color(0.14, 0.10, 0.08, 0.90)
	panel_sb.border_color = Color(0.98, 0.72, 0.24, 0.95)
	panel_sb.set_border_width_all(3)
	panel_sb.set_corner_radius_all(16)
	panel_sb.set_content_margin_all(16)
	panel_sb.shadow_color = Color(0, 0, 0, 0.35)
	panel_sb.shadow_size = 6
	panel_sb.shadow_offset = Vector2(0, 4)
	t.set_stylebox("panel", "PanelContainer", panel_sb)

	# Button styles (warm saffron arcade buttons)
	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = Color(0.92, 0.44, 0.12, 1.0)
	btn_normal.border_color = Color(1.0, 0.86, 0.45, 1.0)
	btn_normal.set_border_width_all(2)
	btn_normal.set_corner_radius_all(12)
	btn_normal.content_margin_left = 18
	btn_normal.content_margin_right = 18
	btn_normal.content_margin_top = 10
	btn_normal.content_margin_bottom = 10
	btn_normal.shadow_color = Color(0.35, 0.12, 0.02, 0.65)
	btn_normal.shadow_size = 4
	btn_normal.shadow_offset = Vector2(0, 3)

	var btn_hover := btn_normal.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color(0.98, 0.55, 0.18, 1.0)
	btn_hover.border_color = Color(1.0, 0.96, 0.70, 1.0)

	var btn_pressed := btn_normal.duplicate() as StyleBoxFlat
	btn_pressed.bg_color = Color(0.76, 0.34, 0.08, 1.0)
	btn_pressed.shadow_offset = Vector2(0, 1)

	var btn_disabled := btn_normal.duplicate() as StyleBoxFlat
	btn_disabled.bg_color = Color(0.35, 0.30, 0.28, 0.85)
	btn_disabled.border_color = Color(0.55, 0.50, 0.48, 0.8)

	t.set_stylebox("normal", "Button", btn_normal)
	t.set_stylebox("hover", "Button", btn_hover)
	t.set_stylebox("pressed", "Button", btn_pressed)
	t.set_stylebox("focus", "Button", btn_hover)
	t.set_stylebox("disabled", "Button", btn_disabled)
	t.set_font("font", "Button", f_disp)
	t.set_font_size("font_size", "Button", 20)
	t.set_color("font_color", "Button", Color.WHITE)
	t.set_color("font_hover_color", "Button", Color(1, 0.98, 0.86))
	t.set_color("font_pressed_color", "Button", Color(1, 0.9, 0.7))

	# ProgressBar
	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.10, 0.08, 0.08, 0.85)
	pb_bg.border_color = Color(1, 1, 1, 0.35)
	pb_bg.set_border_width_all(2)
	pb_bg.set_corner_radius_all(8)

	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = Color(0.24, 0.86, 0.42, 1.0)
	pb_fill.set_corner_radius_all(6)

	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", pb_fill)

	_cached_theme = t
	return t

static func make_card_style(bg: Color, border: Color, radius: int = 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(12)
	return sb
