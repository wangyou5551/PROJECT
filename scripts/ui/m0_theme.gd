class_name M0Theme
extends RefCounted

## 白盒调色板 + 中文字体（SystemFont，不往仓库塞字体文件）+ 统一按钮样式。

const BG := Color("#0f141b")
const PANEL := Color("#17212e")
const PANEL_2 := Color("#1c2939")
const TEXT := Color("#e9eef7")
const MUTED := Color("#8e9eb4")
const FAINT := Color("#63738a")
const ACCENT := Color("#f4c95d")
const ACCENT_2 := Color("#7cd7ff")
const SHIELD := Color("#315fcc")
const GUNNER := Color("#e0842b")
const WALKER := Color("#80966f")
const RUNNER := Color("#79e05d")
const CAR := Color("#a6b2c4")
const GOOD := Color("#56d694")
const BAD := Color("#ff6364")
const WARN := Color("#f4c95d")


static func make_theme() -> Theme:
	var t := Theme.new()
	var f := SystemFont.new()
	f.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC", "Noto Sans SC",
		"Source Han Sans SC", "WenQuanYi Zen Hei", "PingFang SC", "sans-serif",
	])
	t.default_font = f
	t.default_font_size = 22
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", ACCENT)
	t.set_color("font_focus_color", "Button", TEXT)
	t.set_color("font_disabled_color", "Button", FAINT)
	t.set_font_size("font_size", "Button", 28)
	t.set_font_size("font_size", "Label", 22)
	t.set_font_size("font_size", "OptionButton", 24)
	t.set_font_size("font_size", "LineEdit", 24)
	for type_name in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type_name, stylebox(PANEL_2, 12, Color(1, 1, 1, 0.18), 2, 16))
		t.set_stylebox("hover", type_name, stylebox(Color("#263850"), 12, ACCENT, 3, 16))
		t.set_stylebox("pressed", type_name, stylebox(Color("#263850"), 12, ACCENT, 4, 16))
		t.set_stylebox("disabled", type_name, stylebox(Color(0.11, 0.15, 0.2, 0.7), 12, Color(1, 1, 1, 0.08), 2, 16))
		t.set_stylebox("focus", type_name, stylebox(Color(0, 0, 0, 0), 12, ACCENT_2, 3, 16))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", FAINT)
	t.set_stylebox("normal", "LineEdit", stylebox(Color("#0e1722"), 10, Color(1, 1, 1, 0.18), 2, 14))
	t.set_stylebox("focus", "LineEdit", stylebox(Color("#0e1722"), 10, ACCENT_2, 3, 14))
	return t


static func stylebox(bg: Color, radius: int = 12, border: Color = Color(0, 0, 0, 0), border_width: int = 0, padding: int = 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	s.border_color = border
	s.set_border_width_all(border_width)
	# draw_style_box 的 content margin 不用于定位；这里设小一点，避免影响容器
	s.content_margin_left = padding
	s.content_margin_right = padding
	s.content_margin_top = padding
	s.content_margin_bottom = padding
	return s


static func flat_rect(bg: Color, radius: int = 0, border: Color = Color(0, 0, 0, 0), border_width: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	s.border_color = border
	s.set_border_width_all(border_width)
	s.set_content_margin_all(0)
	return s


static func unit_color(unit_id: String) -> Color:
	return SHIELD if unit_id == "shield" else GUNNER


static func enemy_color(enemy_type: String) -> Color:
	return RUNNER if enemy_type == "runner" else WALKER


static func lane_arrow(lane_id: String) -> String:
	match lane_id:
		"top":
			return "↑"
		"bottom":
			return "↓"
		_:
			return "→"


static func baseline_for(center_y: float, font: Font, font_size: int) -> float:
	return center_y + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5


static func text_width(font: Font, text: String, font_size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


static func draw_center_text(canvas: CanvasItem, font: Font, text: String, center: Vector2, font_size: int, color: Color) -> void:
	var w := text_width(font, text, font_size)
	canvas.draw_string(font, Vector2(center.x - w * 0.5, baseline_for(center.y, font, font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


static func draw_left_text(canvas: CanvasItem, font: Font, text: String, x: float, center_y: float, font_size: int, color: Color) -> float:
	canvas.draw_string(font, Vector2(x, baseline_for(center_y, font, font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
	return text_width(font, text, font_size)


static func draw_right_text(canvas: CanvasItem, font: Font, text: String, right_x: float, center_y: float, font_size: int, color: Color) -> float:
	var w := text_width(font, text, font_size)
	canvas.draw_string(font, Vector2(right_x - w, baseline_for(center_y, font, font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
	return w
