class_name BattleHud
extends Control

## 顶部 HUD（节点版）：撤离车耐久条 = ProgressBar，文字 = Label，暂停 = Button。
## 长按车耐久 3 秒仍通过根 Control 的 gui_input 处理（不绘制）。

signal pause_pressed
signal debug_toggle_requested

const HUD_H := 104.0
const HOLD_SECONDS := 3.0

var snap: BattleSnapshot
var _n_units: int = 0
var _pause_btn: Button
var _hp_label: Label
var _car_bar: ProgressBar
var _wave_label: Label
var _wave_sub: Label
var _hold_label: Label
var _holding := false
var _hold_time := 0.0
var _hold_triggered := false
var _built := false
var _car_sig := ""
var _sub_sig := ""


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

	var bg := Panel.new()
	bg.name = "HudBg"
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.add_theme_stylebox_override("panel", M0Theme.flat_rect(Color(0.065, 0.09, 0.13, 0.96), 0))
	add_child(bg)

	var line := ColorRect.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.color = Color(1, 1, 1, 0.09)
	line.anchor_left = 0.0
	line.anchor_right = 1.0
	line.anchor_top = 1.0
	line.anchor_bottom = 1.0
	line.offset_top = -1.0
	add_child(line)

	var car_title := Label.new()
	car_title.name = "CarTitle"
	car_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	car_title.text = "撤离车"
	car_title.position = Vector2(24.0, 10.0)
	car_title.size = Vector2(200.0, 34.0)
	car_title.add_theme_font_size_override("font_size", 24)
	car_title.add_theme_color_override("font_color", M0Theme.MUTED)
	add_child(car_title)

	_hp_label = Label.new()
	_hp_label.name = "CarHpLabel"
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_label.position = Vector2(150.0, 8.0)
	_hp_label.size = Vector2(200.0, 40.0)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 30)
	add_child(_hp_label)

	_car_bar = ProgressBar.new()
	_car_bar.name = "CarBar"
	_car_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_car_bar.show_percentage = false
	_car_bar.position = Vector2(24.0, 48.0)
	_car_bar.size = Vector2(326.0, 20.0)
	_car_bar.add_theme_stylebox_override("background", M0Theme.flat_rect(Color(0.15, 0.2, 0.27), 7, Color(1, 1, 1, 0.14), 1))
	_car_bar.add_theme_stylebox_override("fill", M0Theme.flat_rect(Color("#84d7a4"), 6))
	add_child(_car_bar)

	_wave_label = Label.new()
	_wave_label.name = "WaveLabel"
	_wave_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_label.anchor_left = 0.0
	_wave_label.anchor_right = 1.0
	_wave_label.anchor_top = 0.0
	_wave_label.anchor_bottom = 0.0
	_wave_label.offset_left = 0.0
	_wave_label.offset_right = 0.0
	_wave_label.offset_top = 16.0
	_wave_label.offset_bottom = 58.0
	_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wave_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wave_label.add_theme_font_size_override("font_size", 34)
	add_child(_wave_label)

	_wave_sub = Label.new()
	_wave_sub.name = "WaveSub"
	_wave_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_sub.anchor_left = 0.0
	_wave_sub.anchor_right = 1.0
	_wave_sub.anchor_top = 0.0
	_wave_sub.anchor_bottom = 0.0
	_wave_sub.offset_left = 0.0
	_wave_sub.offset_right = 0.0
	_wave_sub.offset_top = 60.0
	_wave_sub.offset_bottom = 86.0
	_wave_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wave_sub.add_theme_font_size_override("font_size", 19)
	_wave_sub.add_theme_color_override("font_color", M0Theme.FAINT)
	add_child(_wave_sub)

	var hold_hint := Label.new()
	hold_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold_hint.text = "长按车耐久 3 秒：调试"
	hold_hint.position = Vector2(24.0, 82.0)
	hold_hint.size = Vector2(300.0, 20.0)
	hold_hint.add_theme_font_size_override("font_size", 14)
	hold_hint.add_theme_color_override("font_color", Color(0.63, 0.72, 0.86, 0.35))
	add_child(hold_hint)

	_hold_label = Label.new()
	_hold_label.name = "HoldLabel"
	_hold_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hold_label.anchor_left = 0.0
	_hold_label.anchor_right = 0.0
	_hold_label.offset_left = 24.0
	_hold_label.offset_right = 350.0
	_hold_label.offset_top = 22.0
	_hold_label.offset_bottom = 50.0
	_hold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hold_label.add_theme_font_size_override("font_size", 20)
	_hold_label.add_theme_color_override("font_color", M0Theme.ACCENT)
	_hold_label.visible = false
	add_child(_hold_label)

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
	if snap != null:
		_refresh_sub()


func set_snapshot(s: BattleSnapshot) -> void:
	snap = s
	if not _built:
		return
	var ratio := clampf(float(s.car_hp) / float(max(1, s.car_max_hp)), 0.0, 1.0)
	var band := 3
	if ratio > 0.35:
		band = 1
	elif ratio > 0.25:
		band = 2
	var sig := "%d|%d|%d" % [s.car_hp, s.car_max_hp, band]
	if sig != _car_sig:
		_car_sig = sig
		_hp_label.text = "%d / %d" % [s.car_hp, s.car_max_hp]
		_hp_label.add_theme_color_override("font_color", M0Theme.TEXT if ratio > 0.25 else M0Theme.BAD)
		_car_bar.max_value = float(max(1, s.car_max_hp))
		_car_bar.value = float(s.car_hp)
		_car_bar.add_theme_stylebox_override("fill", M0Theme.flat_rect(Color("#84d7a4") if ratio > 0.35 else M0Theme.BAD, 6))
	if _wave_label.text != s.wave_label:
		_wave_label.text = s.wave_label
	_refresh_sub()


func _refresh_sub() -> void:
	if snap == null:
		return
	var sig := ("preset" if snap.run_type == M0Types.RUN_TYPE_PRESET else "standard:%d" % _n_units)
	if sig == _sub_sig:
		return
	_sub_sig = sig
	if snap.run_type == M0Types.RUN_TYPE_PRESET:
		_wave_sub.text = "1 点预设题"
		_wave_sub.add_theme_color_override("font_color", M0Theme.MUTED)
		_wave_sub.add_theme_font_size_override("font_size", 20)
	elif _n_units > 0:
		_wave_sub.text = "换位白盒 · N=%d" % _n_units
		_wave_sub.add_theme_color_override("font_color", M0Theme.FAINT)
		_wave_sub.add_theme_font_size_override("font_size", 19)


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
		_hold_label.text = "长按中 %.1fs" % _hold_time
		_hold_label.visible = true
		if _hold_time >= HOLD_SECONDS:
			_hold_triggered = true
			_holding = false
			_hold_label.visible = false
			debug_toggle_requested.emit()
	elif _hold_label.visible and not _holding:
		_hold_label.visible = false
