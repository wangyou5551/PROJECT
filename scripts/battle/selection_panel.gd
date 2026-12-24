class_name SelectionPanel
extends Control

## 底部条：当前选中队员名/HP、换位点 ●●○ 2/3、下一点倒计时、取消按钮、教学提示一行。

signal cancel_pressed

const PANEL_H := 136.0
const CANCEL_W := 140.0
const CANCEL_H := 104.0

var cfg: M0Config
var snap: BattleSnapshot
var hint_text: String = ""
var _cancel_btn: Button
var _built := false


func _ready() -> void:
	if theme == null:
		theme = M0Theme.make_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ensure_ui()
	set_process(false)


func _ensure_ui() -> void:
	if _built:
		return
	_built = true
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


func configure(config: M0Config) -> void:
	cfg = config
	queue_redraw()


func set_state(s: BattleSnapshot, hint: String = "") -> void:
	snap = s
	hint_text = hint
	if _cancel_btn != null:
		_cancel_btn.disabled = snap.selected_unit == ""
	queue_redraw()


func _draw() -> void:
	if snap == null:
		return
	var font := get_theme_default_font()
	var W := size.x
	var H := size.y
	draw_rect(Rect2(0, 0, W, H), Color(0.065, 0.09, 0.13, 0.97))
	draw_line(Vector2(0, 0), Vector2(W, 0), Color(1, 1, 1, 0.09), 1.0)

	# 顶部一行教学提示（不拦输入：本控件画字；鼠标事件除了取消按钮都不处理）
	if hint_text != "":
		M0Theme.draw_center_text(self, font, "提示：" + hint_text, Vector2(W * 0.5, 14.0), 20, M0Theme.ACCENT)

	# 选中 / 移动中信息
	var sel_text := "未选中：点我方单位"
	var sel_color := M0Theme.MUTED
	if snap.selected_unit != "":
		var u := snap.unit_by_id(snap.selected_unit)
		if not u.is_empty():
			sel_text = "已选：%s  %d/%d" % [str(u.get("name", "")), int(u.get("hp", 0)), int(u.get("max_hp", 1))]
			sel_color = M0Theme.TEXT
	else:
		var moving_u: Dictionary = {}
		for u in snap.units:
			if bool(u.get("moving", false)):
				moving_u = u
				break
		if not moving_u.is_empty():
			var to_slot := str(moving_u.get("move_to", ""))
			sel_text = "移动中：%s → %s" % [str(moving_u.get("name", "")), cfg.slot_label(to_slot) if cfg != null else to_slot]
			sel_color = M0Theme.TEXT
	M0Theme.draw_left_text(self, font, sel_text, 24.0, 58.0, 26, sel_color)

	# 换位点 pips + 数字 + 下一点倒计时
	M0Theme.draw_left_text(self, font, "换位点", 470.0, 42.0, 22, M0Theme.MUTED)
	var px := 552.0
	for i in range(snap.points_max):
		var c := Vector2(px + float(i) * 28.0, 42.0)
		if i < snap.points:
			draw_circle(c, 9.0, M0Theme.ACCENT)
		else:
			draw_arc(c, 8.0, 0.0, TAU, 24, M0Theme.FAINT, 2.0, true)
	M0Theme.draw_left_text(self, font, "%d/%d" % [snap.points, snap.points_max], px + float(snap.points_max) * 28.0 + 8.0, 42.0, 24, M0Theme.TEXT)
	var next_text := "换位点已满"
	if not snap.at_point_cap:
		if snap.next_point_in_sec >= 0.0:
			next_text = "下一点 %.1f 秒" % snap.next_point_in_sec
		else:
			next_text = "下一点 —"
	M0Theme.draw_left_text(self, font, next_text, 470.0, 82.0, 22, M0Theme.MUTED)

	# 右下：取消按钮由子节点绘制；左下小字提示
	var foot := "每次换位 1 点 · 0.6 秒 · 移动开始后不返还"
	if cfg != null:
		foot = "每次换位 %d 点 · %.1f 秒 · 移动开始后不返还" % [cfg.move_cost, cfg.move_seconds]
	M0Theme.draw_left_text(self, font, foot, 24.0, 112.0, 17, M0Theme.FAINT)
