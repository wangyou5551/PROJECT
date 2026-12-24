class_name SelectionPanel
extends Control

## 底部条（节点版）：Label 文字 + 换位点圆点 Label + Button 取消，无 _draw。

signal cancel_pressed

const PANEL_H := 136.0
const CANCEL_W := 140.0
const CANCEL_H := 104.0

var cfg: M0Config
var snap: BattleSnapshot
var hint_text: String = ""
var _cancel_btn: Button
var _hint_label: Label
var _sel_label: Label
var _pips_box: HBoxContainer
var _pip_labels: Array = []
var _points_count: Label
var _next_point: Label
var _foot: Label
var _built := false


func _ready() -> void:
	if theme == null:
		theme = M0Theme.make_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ensure_ui()


func _ensure_ui() -> void:
	if _built:
		return
	_built = true

	var bg := Panel.new()
	bg.name = "BottomBg"
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.add_theme_stylebox_override("panel", M0Theme.flat_rect(Color(0.065, 0.09, 0.13, 0.97), 0))
	add_child(bg)

	var line := ColorRect.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.color = Color(1, 1, 1, 0.09)
	line.anchor_right = 1.0
	line.offset_bottom = 1.0
	add_child(line)

	_hint_label = Label.new()
	_hint_label.name = "HintLabel"
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.anchor_left = 0.0
	_hint_label.anchor_right = 1.0
	_hint_label.offset_top = -2.0
	_hint_label.offset_bottom = 28.0
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 20)
	_hint_label.add_theme_color_override("font_color", M0Theme.ACCENT)
	add_child(_hint_label)

	_sel_label = Label.new()
	_sel_label.name = "SelectionLabel"
	_sel_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sel_label.position = Vector2(24.0, 44.0)
	_sel_label.size = Vector2(430.0, 40.0)
	_sel_label.add_theme_font_size_override("font_size", 26)
	long_text_override(_sel_label)
	add_child(_sel_label)

	var points_title := Label.new()
	points_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	points_title.text = "换位点"
	points_title.position = Vector2(470.0, 32.0)
	points_title.size = Vector2(80.0, 32.0)
	points_title.add_theme_font_size_override("font_size", 22)
	points_title.add_theme_color_override("font_color", M0Theme.MUTED)
	add_child(points_title)

	_pips_box = HBoxContainer.new()
	_pips_box.name = "Pips"
	_pips_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pips_box.position = Vector2(550.0, 29.0)
	_pips_box.size = Vector2(110.0, 36.0)
	_pips_box.add_theme_constant_override("separation", 3)
	add_child(_pips_box)

	_points_count = Label.new()
	_points_count.name = "PointsCount"
	_points_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_points_count.position = Vector2(650.0, 30.0)
	_points_count.size = Vector2(90.0, 36.0)
	_points_count.add_theme_font_size_override("font_size", 24)
	add_child(_points_count)

	_next_point = Label.new()
	_next_point.name = "NextPoint"
	_next_point.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_next_point.position = Vector2(470.0, 70.0)
	_next_point.size = Vector2(360.0, 32.0)
	_next_point.add_theme_font_size_override("font_size", 22)
	_next_point.add_theme_color_override("font_color", M0Theme.MUTED)
	add_child(_next_point)

	_foot = Label.new()
	_foot.name = "Foot"
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foot.position = Vector2(24.0, 110.0)
	_foot.size = Vector2(600.0, 24.0)
	_foot.add_theme_font_size_override("font_size", 17)
	_foot.add_theme_color_override("font_color", M0Theme.FAINT)
	add_child(_foot)

	_cancel_btn = Button.new()
	_cancel_btn.name = "CancelButton"
	_cancel_btn.text = "取消"
	_cancel_btn.focus_mode = Control.FOCUS_NONE
	_cancel_btn.custom_minimum_size = Vector2(CANCEL_W, CANCEL_H)
	_cancel_btn.anchor_left = 1.0
	_cancel_btn.anchor_right = 1.0
	_cancel_btn.anchor_top = 0.0
	_cancel_btn.anchor_bottom = 0.0
	_cancel_btn.offset_left = -24.0 - CANCEL_W
	_cancel_btn.offset_right = -24.0
	_cancel_btn.offset_top = 20.0
	_cancel_btn.offset_bottom = 20.0 + CANCEL_H
	_cancel_btn.pressed.connect(func(): cancel_pressed.emit())
	add_child(_cancel_btn)

	_hint_label.visible = false


func long_text_override(l: Label) -> void:
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func configure(config: M0Config) -> void:
	cfg = config
	_ensure_ui()
	for c in _pips_box.get_children():
		_pips_box.remove_child(c)
		c.queue_free()
	_pip_labels.clear()
	for i in range(config.max_points):
		var p := Label.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_font_size_override("font_size", 24)
		_pips_box.add_child(p)
		_pip_labels.append(p)
	_foot.text = "每次换位 %d 点 · %.1f 秒 · 移动开始后不返还" % [config.move_cost, config.move_seconds]
	_points_count.position.x = 550.0 + float(config.max_points) * 25.0 + 8.0


func set_state(s: BattleSnapshot, hint: String = "") -> void:
	snap = s
	hint_text = hint
	if not _built:
		return
	_cancel_btn.disabled = snap.selected_unit == ""
	_hint_label.visible = hint_text != ""
	_hint_label.text = ("提示：" + hint_text) if hint_text != "" else ""

	var sel_text := "未选中：点我方单位"
	if snap.selected_unit != "":
		var u := snap.unit_by_id(snap.selected_unit)
		if not u.is_empty():
			sel_text = "已选：%s  %d/%d" % [str(u.get("name", "")), int(u.get("hp", 0)), int(u.get("max_hp", 1))]
	else:
		var moving_u: Dictionary = {}
		for u in snap.units:
			if bool(u.get("moving", false)):
				moving_u = u
				break
		if not moving_u.is_empty():
			var to_slot := str(moving_u.get("move_to", ""))
			sel_text = "移动中：%s → %s" % [str(moving_u.get("name", "")), cfg.slot_label(to_slot) if cfg != null else to_slot]
	_sel_label.text = sel_text

	for i in range(_pip_labels.size()):
		var p := _pip_labels[i] as Label
		var filled := i < snap.points
		p.text = "●" if filled else "○"
		p.add_theme_color_override("font_color", M0Theme.ACCENT if filled else M0Theme.FAINT)
	_points_count.text = "%d/%d" % [snap.points, snap.points_max]

	var next_text := "换位点已满"
	if not snap.at_point_cap:
		if snap.next_point_in_sec >= 0.0:
			next_text = "下一点 %.1f 秒" % snap.next_point_in_sec
		else:
			next_text = "下一点 —"
	_next_point.text = next_text
