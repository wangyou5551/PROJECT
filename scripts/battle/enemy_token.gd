class_name EnemyToken
extends Control

## 行尸 / 跑尸 token：血条 ProgressBar + 色块 Panel + 名称 Label，全部是节点；无 _draw。

const W := 64.0
const H := 74.0

var enemy_id: String = ""
var enemy_type: String = ""

var _hp_bar: ProgressBar
var _body: Panel
var _name_l: Label
var _speed_l: Label
var _flash: ColorRect
var _flash_tween: Tween
var _last_sig := ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(W, H)
	size = Vector2(W, H)
	_build()


func _build() -> void:
	_hp_bar = ProgressBar.new()
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar.show_percentage = false
	_hp_bar.anchor_left = 0.0
	_hp_bar.anchor_right = 1.0
	_hp_bar.anchor_top = 0.0
	_hp_bar.anchor_bottom = 0.0
	_hp_bar.offset_left = 0.0
	_hp_bar.offset_right = 0.0
	_hp_bar.offset_top = 0.0
	_hp_bar.offset_bottom = 7.0
	_hp_bar.add_theme_stylebox_override("background", M0Theme.flat_rect(Color(0, 0, 0, 0.68), 3))
	_hp_bar.add_theme_stylebox_override("fill", M0Theme.flat_rect(M0Theme.GOOD, 2))
	add_child(_hp_bar)

	_body = Panel.new()
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.anchor_left = 0.0
	_body.anchor_right = 1.0
	_body.anchor_top = 0.0
	_body.anchor_bottom = 1.0
	_body.offset_left = 0.0
	_body.offset_right = 0.0
	_body.offset_top = 11.0
	_body.offset_bottom = 0.0
	add_child(_body)

	_name_l = Label.new()
	_name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_l.add_theme_font_size_override("font_size", 20)
	_body.add_child(_name_l)

	_speed_l = Label.new()
	_speed_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_l.text = "‹‹"
	_speed_l.position = Vector2(-22.0, 22.0)
	_speed_l.size = Vector2(20.0, 28.0)
	_speed_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_speed_l.add_theme_font_size_override("font_size", 22)
	_speed_l.add_theme_color_override("font_color", Color(0.75, 1.0, 0.65, 0.9))
	_speed_l.visible = false
	add_child(_speed_l)

	_flash = ColorRect.new()
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(1, 1, 1, 0.0)
	_flash.visible = false
	_flash.anchor_left = 0.0
	_flash.anchor_right = 1.0
	_flash.anchor_top = 0.0
	_flash.anchor_bottom = 1.0
	_flash.offset_top = 11.0
	_flash.offset_bottom = 0.0
	add_child(_flash)


func apply_data(e: Dictionary) -> void:
	var eid := str(e.get("id", ""))
	var etype := str(e.get("type", ""))
	var nm := str(e.get("name", etype))
	var hp := int(e.get("hp", 0))
	var mhp: int = max(1, int(e.get("max_hp", 1)))
	var sig := "%s|%s|%s|%d|%d" % [eid, etype, nm, hp, mhp]
	if sig == _last_sig:
		return
	_last_sig = sig
	enemy_id = eid
	enemy_type = etype
	_name_l.text = nm
	_hp_bar.max_value = float(mhp)
	_hp_bar.value = float(hp)
	var ratio := float(hp) / float(mhp)
	_hp_bar.add_theme_stylebox_override("fill", M0Theme.flat_rect(M0Theme.GOOD if ratio > 0.35 else M0Theme.BAD, 2))
	var col := M0Theme.enemy_color(etype)
	_body.add_theme_stylebox_override("panel", M0Theme.flat_rect(col.darkened(0.15), 12, Color(0, 0, 0, 0.6), 2))
	_name_l.add_theme_color_override("font_color", Color(0.06, 0.11, 0.08) if etype == "runner" else Color(0.95, 0.98, 0.93))
	_speed_l.visible = etype == "runner"


func flash() -> void:
	if _flash == null:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash.visible = true
	_flash.color = Color(1, 1, 1, 0.6)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "color:a", 0.0, 0.15)
	_flash_tween.tween_callback(func(): _flash.visible = false)
