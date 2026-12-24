class_name ResultOverlay
extends Control

## 结算层：标准局 / 1 点题结算。显示清场/失败原因与用时、换位次数、漏怪数、剩余车耐久。

signal restart_requested
signal preset_requested
signal standard_requested
signal menu_requested

var result_data: SessionResult
var run_type: String = "standard"
var variant: String = "base"
var car_max_hp: int = 0
var _built := false


func configure(res: SessionResult, rt: String, var_id: String = "base", max_car_hp: int = 0) -> void:
	result_data = res
	run_type = rt
	variant = var_id
	car_max_hp = max_car_hp


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if theme == null:
		theme = M0Theme.make_theme()
	_build()


func _title_text() -> String:
	if result_data == null:
		return "结算"
	if result_data.is_win():
		return "清场！" if run_type == "standard" else "1 点题 · 清场"
	if result_data.reason == "all_units_down":
		return "全员倒地"
	if result_data.reason == "car_destroyed":
		return "撤离车被毁"
	return "失败"


func _build() -> void:
	if _built:
		return
	_built = true
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.color = Color(0.02, 0.03, 0.05, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(780, 0)
	panel.add_theme_stylebox_override("panel", M0Theme.stylebox(Color("#17212e"), 20, Color(1, 1, 1, 0.16), 2, 30))
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)

	var kicker := Label.new()
	kicker.text = "标准局 · 结算" if run_type == "standard" else "1 点题 · 本题结果"
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kicker.add_theme_font_size_override("font_size", 20)
	kicker.add_theme_color_override("font_color", M0Theme.MUTED)
	v.add_child(kicker)

	var title := Label.new()
	title.name = "ResultTitle"
	title.text = _title_text()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", M0Theme.ACCENT if result_data != null and result_data.is_win() else M0Theme.BAD)
	v.add_child(title)

	if result_data != null and not result_data.is_win():
		var why := Label.new()
		why.text = "失败原因：" + ("全员倒地" if result_data.reason == "all_units_down" else "撤离车被毁")
		why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		why.add_theme_font_size_override("font_size", 22)
		why.add_theme_color_override("font_color", M0Theme.MUTED)
		v.add_child(why)

	var stats := Label.new()
	stats.name = "ResultStats"
	var sec := float(result_data.total_ms) / 1000.0 if result_data != null else 0.0
	stats.text = "用时  %.1f 秒    换位次数  %d    漏怪数  %d    剩余车耐久  %d / %d" % [
		sec, result_data.total_moves if result_data != null else 0,
		result_data.leaks if result_data != null else 0, result_data.car_hp if result_data != null else 0,
		car_max_hp,
	]
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.add_theme_font_size_override("font_size", 25)
	stats.add_theme_color_override("font_color", M0Theme.TEXT)
	v.add_child(stats)

	var hint := Label.new()
	hint.text = "清场 = 该波敌人全部被击杀或撞车消失；撤离车归零先判负。"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_color_override("font_color", M0Theme.FAINT)
	v.add_child(hint)

	v.add_child(_make_spacer(4))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	if run_type == "standard":
		row.add_child(_make_button("重来", "ResultRestartButton", func(): restart_requested.emit(), true))
		row.add_child(_make_button("来一道 1 点题", "ResultPresetButton", func(): preset_requested.emit()))
	else:
		row.add_child(_make_button("再刷一次", "ResultRestartButton", func(): restart_requested.emit(), true))
		row.add_child(_make_button("回标准局", "ResultStandardButton", func(): standard_requested.emit()))
	var menu_btn := _make_button("返回主菜单", "ResultMenuButton", func(): menu_requested.emit())
	row.add_child(menu_btn)


func _make_spacer(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(1, h)
	return c


func _make_button(text: String, node_name: String, cb: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(240, 104)
	b.add_theme_font_size_override("font_size", 26)
	if primary:
		b.add_theme_stylebox_override("normal", M0Theme.stylebox(Color("#3b3320"), 12, M0Theme.ACCENT, 3, 16))
	b.pressed.connect(cb)
	return b

