class_name BattleHud
extends Control

## 顶部 HUD：撤离车耐久、第 x/2 波（P 为 1 点题）、右上暂停按钮、长按车耐久 3 秒开关调试叠加。

signal pause_pressed
signal debug_toggle_requested

const HUD_H := 104.0
const HOLD_SECONDS := 3.0

var snap: BattleSnapshot
var _n_units: int = 0
var _pause_btn: Button
var _holding := false
var _hold_time := 0.0
var _hold_triggered := false
var _built := false


func _ready() -> void:
	if theme == null:
		theme = M0Theme.make_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ensure_ui()
	set_process(true)


func _ensure_ui() -> void:
	if _built:
		return
	_built = true
	_pause_btn = Button.new()
	_pause_btn.name = "PauseButton"
	_pause_btn.text = "暂停"
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.custom_minimum_size = Vector2(104, 104)
	_pause_btn.add_theme_font_size_override("font_size", 26)
	_pause_btn.anchor_left = 1.0
	_pause_btn.anchor_right = 1.0
	_pause_btn.anchor_top = 0.0
	_pause_btn.anchor_bottom = 0.0
	_pause_btn.offset_left = -112.0
	_pause_btn.offset_right = -8.0
	_pause_btn.offset_top = 0.0
	_pause_btn.offset_bottom = 104.0
	_pause_btn.pressed.connect(func(): pause_pressed.emit())
	add_child(_pause_btn)


func configure(config: M0Config) -> void:
	_n_units = config.unit_ids.size()
	queue_redraw()


func set_snapshot(s: BattleSnapshot) -> void:
	snap = s
	queue_redraw()


func _car_hit_rect() -> Rect2:
	return Rect2(8.0, 0.0, 350.0, HUD_H)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and _car_hit_rect().has_point(mb.position):
				_holding = true
				_hold_time = 0.0
				_hold_triggered = false
				accept_event()
			elif not mb.pressed and _holding:
				_holding = false
				accept_event()


func _process(delta: float) -> void:
	if _holding and not _hold_triggered:
		_hold_time += delta
		if _hold_time >= HOLD_SECONDS:
			_hold_triggered = true
			_holding = false
			debug_toggle_requested.emit()
			queue_redraw()


func _draw() -> void:
	if snap == null:
		return
	var font := get_theme_default_font()
	var W := size.x
	var H := size.y
	draw_rect(Rect2(0, 0, W, H), Color(0.065, 0.09, 0.13, 0.96))
	draw_line(Vector2(0, H - 1), Vector2(W, H - 1), Color(1, 1, 1, 0.09), 1.0)

	# 撤离车耐久
	var car_ratio := clampf(float(snap.car_hp) / float(max(1, snap.car_max_hp)), 0.0, 1.0)
	M0Theme.draw_left_text(self, font, "撤离车", 24.0, 28.0, 24, M0Theme.MUTED)
	var hp_color := M0Theme.TEXT if car_ratio > 0.25 else M0Theme.BAD
	M0Theme.draw_right_text(self, font, "%d / %d" % [snap.car_hp, snap.car_max_hp], 350.0, 28.0, 30, hp_color)
	var bar := Rect2(24.0, 48.0, 326.0, 20.0)
	draw_style_box(M0Theme.flat_rect(Color(0.15, 0.2, 0.27), 7, Color(1, 1, 1, 0.14), 1), bar)
	if car_ratio > 0.0:
		var fill_col := Color("#84d7a4") if car_ratio > 0.35 else M0Theme.BAD
		draw_style_box(M0Theme.flat_rect(fill_col, 6), Rect2(bar.position.x + 1.0, bar.position.y + 1.0, (bar.size.x - 2.0) * car_ratio, bar.size.y - 2.0))

	# 波次
	M0Theme.draw_center_text(self, font, snap.wave_label, Vector2(W * 0.5, 38.0), 34, M0Theme.TEXT)
	if snap.run_type == M0Types.RUN_TYPE_PRESET:
		M0Theme.draw_center_text(self, font, "1 点预设题", Vector2(W * 0.5, 76.0), 20, M0Theme.MUTED)
	else:
		if _n_units > 0:
			M0Theme.draw_center_text(self, font, "换位白盒 · N=%d" % _n_units, Vector2(W * 0.5, 76.0), 19, M0Theme.FAINT)

	# 长按提示（非常淡的小字，仅内测知道即可）
	M0Theme.draw_left_text(self, font, "长按车耐久 3 秒：调试", 24.0, 92.0, 14, Color(0.63, 0.72, 0.86, 0.35))

	if _holding and not _hold_triggered:
		M0Theme.draw_center_text(self, font, "长按中 %.1fs" % _hold_time, Vector2(190.0, 28.0), 20, M0Theme.ACCENT)
