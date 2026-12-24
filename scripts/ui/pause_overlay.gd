class_name PauseOverlay
extends Control

## 暂停层：覆盖整个战场；继续 / 重来 / 返回主菜单。暂停时不接收换位命令（BattleScreen 层拦截）。

signal resume_requested
signal restart_requested
signal menu_requested

var _built := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if theme == null:
		theme = M0Theme.make_theme()
	_build()
	visible = false


func _build() -> void:
	if _built:
		return
	_built = true
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.color = Color(0.02, 0.03, 0.05, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	panel.add_theme_stylebox_override("panel", M0Theme.stylebox(Color("#17212e"), 20, Color(1, 1, 1, 0.16), 2, 28))
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	var title := Label.new()
	title.text = "暂停"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 54)
	title.add_theme_color_override("font_color", M0Theme.ACCENT)
	v.add_child(title)

	var sub := Label.new()
	sub.text = "所有计时已停止：攻击冷却、回点、预告、空档、清场与移动进度。\n暂停中不能选人 / 换位 / 取消；回前台仍需点「继续」。"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", M0Theme.MUTED)
	v.add_child(sub)

	v.add_child(_make_spacer(6))
	v.add_child(_make_button("继续", "PauseContinueButton", func(): resume_requested.emit(), true))
	v.add_child(_make_button("重来", "PauseRestartButton", func(): restart_requested.emit()))
	v.add_child(_make_button("返回主菜单", "PauseMenuButton", func(): menu_requested.emit()))


func _make_spacer(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(1, h)
	return c


func _make_button(text: String, node_name: String, cb: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(560, 104)
	b.add_theme_font_size_override("font_size", 30)
	if primary:
		b.add_theme_stylebox_override("normal", M0Theme.stylebox(Color("#3b3320"), 12, M0Theme.ACCENT, 3, 16))
	b.pressed.connect(cb)
	return b

