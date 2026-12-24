class_name UnitToken
extends PanelContainer

## 我方单位 token：用 PanelContainer + Label + ProgressBar 组成（不再 _draw 自绘）。
## 由 SlotView 创建；同一格复用，按快照更新文字/血量/选中态。

var unit_id: String = ""
var _name_l: Label
var _hp_l: Label
var _glyph_l: Label
var _bar: ProgressBar
var _flash: ColorRect
var _flash_tween: Tween
var _selected := false
var _last_sig := ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	_build()


func _build() -> void:
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	add_child(v)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 2)
	v.add_child(top)

	_name_l = Label.new()
	_name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_l.add_theme_font_size_override("font_size", 20)
	_name_l.add_theme_color_override("font_color", Color.WHITE)
	top.add_child(_name_l)

	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	_hp_l = Label.new()
	_hp_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_l.add_theme_font_size_override("font_size", 15)
	_hp_l.add_theme_color_override("font_color", Color(0.93, 0.96, 1.0, 0.9))
	top.add_child(_hp_l)

	_glyph_l = Label.new()
	_glyph_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glyph_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_glyph_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_glyph_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_glyph_l.add_theme_font_size_override("font_size", 36)
	_glyph_l.add_theme_color_override("font_color", Color.WHITE)
	v.add_child(_glyph_l)

	_bar = ProgressBar.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 7)
	_bar.add_theme_stylebox_override("background", M0Theme.flat_rect(Color(0, 0, 0, 0.55), 3))
	_bar.add_theme_stylebox_override("fill", M0Theme.flat_rect(M0Theme.GOOD, 3))
	v.add_child(_bar)

	_flash = ColorRect.new()
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(1, 1, 1, 0.0)
	_flash.visible = false
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_flash)
	_apply_style()


func _apply_style() -> void:
	var base := M0Theme.unit_color(unit_id) if unit_id != "" else Color("#334155")
	var border := M0Theme.ACCENT_2 if _selected else Color(0, 0, 0, 0.55)
	var bw := 5 if _selected else 2
	add_theme_stylebox_override("panel", M0Theme.stylebox(base.darkened(0.12), 13, border, bw, 5))


func apply_data(u: Dictionary) -> void:
	var nid := str(u.get("id", ""))
	var nm := str(u.get("name", nid))
	var gl := str(u.get("glyph", ""))
	var hp := int(u.get("hp", 0))
	var mhp: int = max(1, int(u.get("max_hp", 1)))
	var sig := "%s|%s|%s|%d|%d" % [nid, nm, gl, hp, mhp]
	if sig == _last_sig:
		return
	_last_sig = sig
	unit_id = nid
	_name_l.text = nm
	_glyph_l.text = gl
	_hp_l.text = "%d/%d" % [hp, mhp]
	_bar.max_value = float(mhp)
	_bar.value = float(hp)
	var ratio := float(hp) / float(mhp)
	_bar.add_theme_stylebox_override("fill", M0Theme.flat_rect(M0Theme.GOOD if ratio > 0.35 else M0Theme.BAD, 3))
	_apply_style()


func set_selected(flag: bool) -> void:
	if _selected == flag:
		return
	_selected = flag
	_apply_style()


func flash() -> void:
	if _flash == null:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash.visible = true
	_flash.color = Color(1, 1, 1, 0.55)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "color:a", 0.0, 0.15)
	_flash_tween.tween_callback(func(): _flash.visible = false)
