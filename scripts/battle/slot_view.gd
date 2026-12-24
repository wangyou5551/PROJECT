class_name SlotView
extends Button

## 一个落脚点：Button 负责点击与热区；Panel 负责底标/高亮；UnitToken 负责队员；
## 加号 Label / 倒地 Label / 预约 Label 都是节点。无 _draw。

const BASE_W := 148.0
const BASE_H := 108.0

var slot_id: String = ""

var _bg: Panel
var _glow: Panel
var _plus: Label
var _dead: Label
var _reserve: Label
var _token: UnitToken
var _valid := false
var _glow_mode := ""
var _pulse_time := 0.0


func _init() -> void:
	flat = true
	text = ""
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(BASE_W, BASE_H)
	size = Vector2(BASE_W, BASE_H)
	clip_contents = false
	_build()


func _build() -> void:
	_bg = Panel.new()
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.add_theme_stylebox_override("panel", M0Theme.flat_rect(Color(0.65, 0.78, 0.95, 0.065), 16, Color(0.65, 0.78, 0.95, 0.24), 2))
	add_child(_bg)

	_glow = Panel.new()
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.anchor_left = 0.0
	_glow.anchor_top = 0.0
	_glow.anchor_right = 1.0
	_glow.anchor_bottom = 1.0
	_glow.offset_left = -2.0
	_glow.offset_top = -2.0
	_glow.offset_right = 2.0
	_glow.offset_bottom = 2.0
	_glow.visible = false
	add_child(_glow)

	_token = UnitToken.new()
	_token.anchor_left = 0.0
	_token.anchor_top = 0.0
	_token.anchor_right = 1.0
	_token.anchor_bottom = 1.0
	_token.offset_left = 8.0
	_token.offset_top = 4.0
	_token.offset_right = -8.0
	_token.offset_bottom = -4.0
	add_child(_token)

	_plus = Label.new()
	_plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plus.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_plus.text = "+"
	_plus.add_theme_font_size_override("font_size", 44)
	_plus.add_theme_color_override("font_color", M0Theme.ACCENT)
	_plus.visible = false
	add_child(_plus)

	_dead = Label.new()
	_dead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dead.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dead.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dead.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_dead.add_theme_font_size_override("font_size", 22)
	_dead.add_theme_color_override("font_color", M0Theme.FAINT)
	_dead.visible = false
	add_child(_dead)

	_reserve = Label.new()
	_reserve.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reserve.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reserve.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_reserve.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_reserve.offset_right = -8.0
	_reserve.offset_top = 6.0
	_reserve.add_theme_font_size_override("font_size", 18)
	_reserve.add_theme_color_override("font_color", M0Theme.ACCENT_2)
	_reserve.visible = false
	add_child(_reserve)

	set_process(false)


func _process(delta: float) -> void:
	if not _valid:
		return
	_pulse_time += delta
	_glow.modulate.a = 0.55 + 0.45 * (0.5 + 0.5 * sin(_pulse_time * 5.0))


func set_state(state: Dictionary) -> void:
	var selected := bool(state.get("selected", false))
	var valid := bool(state.get("valid", false))
	var alive: Dictionary = state.get("alive", {})
	var dead: Dictionary = state.get("dead", {})
	var reserved_color: Variant = state.get("reserved_color", null)
	var was_valid := _valid

	var has_alive := not alive.is_empty()
	_token.visible = has_alive
	if has_alive:
		_token.apply_data(alive)
		_token.set_selected(selected)
	_dead.visible = (not has_alive) and not dead.is_empty()
	if _dead.visible:
		_dead.text = "%s 倒地" % str(dead.get("name", ""))
	_plus.visible = valid and not has_alive
	_reserve.visible = reserved_color != null
	if _reserve.visible:
		_reserve.text = "→"

	_valid = valid
	var mode := ""
	if valid:
		mode = "valid"
	elif selected:
		mode = "selected"
	elif reserved_color != null:
		mode = "reserved"

	# 只有高亮状态切换时才换 stylebox；呼吸高亮每帧只改 modulate，不重置时钟。
	if mode != _glow_mode or mode == "reserved":
		_glow_mode = mode
		if mode == "valid":
			var c: Color = M0Theme.ACCENT
			c.a = 0.9
			_glow.add_theme_stylebox_override("panel", M0Theme.flat_rect(Color(0, 0, 0, 0), 18, c, 6))
		elif mode == "selected":
			_glow.add_theme_stylebox_override("panel", M0Theme.flat_rect(Color(0, 0, 0, 0), 18, M0Theme.ACCENT_2, 5))
		elif mode == "reserved":
			var rc: Color = reserved_color
			rc.a = 0.85
			_glow.add_theme_stylebox_override("panel", M0Theme.flat_rect(Color(0, 0, 0, 0), 18, rc, 4))

	if mode == "":
		_glow.visible = false
		set_process(false)
		return
	_glow.visible = true
	if mode == "valid":
		if not was_valid:
			_pulse_time = 0.0
			_glow.modulate.a = 1.0
		set_process(true)
	else:
		_glow.modulate.a = 1.0
		set_process(false)


func flash_unit() -> void:
	_token.flash()
