class_name Toast
extends Label

## 不拦输入的短提示（toast）。由 BattleScreen 放进树里并定位。

var _time_left: float = 0.0
var _duration: float = 1.6


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_theme_font_size_override("font_size", 26)
	add_theme_color_override("font_color", Color.WHITE)
	add_theme_stylebox_override("normal", M0Theme.stylebox(Color(0.07, 0.1, 0.14, 0.94), 12, M0Theme.ACCENT, 2, 12))
	visible = false
	set_process(false)


func show_message(message_text: String, seconds: float = 1.6) -> void:
	text = message_text
	_duration = seconds
	_time_left = seconds
	visible = true
	modulate.a = 1.0
	set_process(true)


func _process(delta: float) -> void:
	if _time_left <= 0.0:
		visible = false
		set_process(false)
		return
	_time_left -= delta
	if _time_left <= 0.0:
		visible = false
		set_process(false)
	elif _time_left < 0.3:
		modulate.a = clampf(_time_left / 0.3, 0.0, 1.0)
	else:
		modulate.a = 1.0
