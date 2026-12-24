class_name MainMenu
extends Control

## 主菜单：开始标准局 / 来一道 1 点题 / 测试配置 / 重置教学 / 导出或复制日志。

signal start_standard_requested(variant_id: String, tester_id: String, device_model: String)
signal start_preset_requested(tester_id: String, device_model: String)
signal variant_changed(variant_id: String)

var initial_variant: String = "base"
var initial_tester: String = ""
var initial_device: String = ""

var _variant_opt: OptionButton
var _tester_edit: LineEdit
var _device_edit: LineEdit
var _current_variant: String = "base"
var _variant_label: Label
var _status: Label
var _built := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if theme == null:
		theme = M0Theme.make_theme()
	_build()


func _build() -> void:
	if _built:
		return
	_built = true

	var bg := ColorRect.new()
	bg.name = "MenuBg"
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.color = M0Theme.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var stripe := ColorRect.new()
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stripe.color = Color(0.1, 0.14, 0.2, 0.45)
	stripe.anchor_left = 0.0
	stripe.anchor_right = 0.34
	stripe.anchor_top = 0.0
	stripe.anchor_bottom = 1.0
	add_child(stripe)
	var stripe_line := ColorRect.new()
	stripe_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stripe_line.color = Color(1, 1, 1, 0.05)
	stripe_line.anchor_left = 0.34
	stripe_line.anchor_right = 0.34
	stripe_line.anchor_top = 0.0
	stripe_line.anchor_bottom = 1.0
	stripe_line.offset_right = 1.0
	add_child(stripe_line)

	var base_cfg := M0Config.load_variant("base")
	var preset_cfg := M0Config.load_variant("preset")
	var n_units := base_cfg.unit_ids.size()
	var n_lanes := base_cfg.lanes.size()
	var n_rows := base_cfg.rows.size()

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var root_v := VBoxContainer.new()
	root_v.name = "MenuRoot"
	root_v.custom_minimum_size = Vector2(1160, 0)
	root_v.add_theme_constant_override("separation", 4)
	center.add_child(root_v)

	# 标题区
	var title := Label.new()
	title.text = "穿越尸潮"
	title.add_theme_font_size_override("font_size", 54)
	title.add_theme_color_override("font_color", M0Theme.TEXT)
	root_v.add_child(title)
	var sub := Label.new()
	sub.text = "M0 核心战斗白盒  ·  N=%d  ·  %d 路 × %d 排" % [n_units, n_lanes, n_rows]
	sub.add_theme_font_size_override("font_size", 24)
	sub.add_theme_color_override("font_color", M0Theme.ACCENT)
	root_v.add_child(sub)
	var lead := Label.new()
	lead.text = "换位白盒：用 %d 个色块和 %d 条车道，证明「换位是有意义的取舍」。" % [n_units, n_lanes]
	lead.add_theme_font_size_override("font_size", 18)
	lead.add_theme_color_override("font_color", M0Theme.MUTED)
	root_v.add_child(lead)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 28)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(cols)

	# 左列：玩法入口
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 12)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)

	_variant_label = Label.new()
	_variant_label.add_theme_font_size_override("font_size", 22)
	_variant_label.add_theme_color_override("font_color", M0Theme.MUTED)
	left.add_child(_variant_label)

	var b_std := _make_button("开始标准局", "StartStandardButton", func(): _on_start_standard(), true, 34)
	b_std.custom_minimum_size = Vector2(0, 112)
	left.add_child(b_std)
	var b_pre := _make_button("来一道 1 点题", "StartPresetButton", func(): _on_start_preset(), false, 30)
	b_pre.custom_minimum_size = Vector2(0, 104)
	left.add_child(b_pre)

	var rules := Label.new()
	rules.text = _rules_text(base_cfg, preset_cfg)
	rules.add_theme_font_size_override("font_size", 19)
	rules.add_theme_color_override("font_color", M0Theme.MUTED)
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(rules)

	var tips := Label.new()
	tips.text = "操作：点我方单位 → 点亮落脚点 / 队友位置 → 再点一下完成换位；点空白或「取消」不扣点。"
	tips.add_theme_font_size_override("font_size", 18)
	tips.add_theme_color_override("font_color", M0Theme.FAINT)
	tips.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(tips)

	# 右列：测试配置
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(500, 0)
	panel.add_theme_stylebox_override("panel", M0Theme.stylebox(Color("#141d29"), 16, Color(1, 1, 1, 0.13), 1, 14))
	cols.add_child(panel)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 4)
	panel.add_child(right)

	var rt := Label.new()
	rt.text = "测试配置"
	rt.add_theme_font_size_override("font_size", 28)
	rt.add_theme_color_override("font_color", M0Theme.TEXT)
	right.add_child(rt)

	var vl := Label.new()
	vl.text = "标准局变体（A/B 只改一个变量；1 点题固定基线）"
	vl.add_theme_font_size_override("font_size", 18)
	vl.add_theme_color_override("font_color", M0Theme.MUTED)
	right.add_child(vl)

	_variant_opt = OptionButton.new()
	_variant_opt.name = "VariantOption"
	_variant_opt.focus_mode = Control.FOCUS_NONE
	_variant_opt.custom_minimum_size = Vector2(0, 96)
	_variant_opt.add_theme_font_size_override("font_size", 22)
	right.add_child(_variant_opt)
	for i in range(VariantCatalog.STANDARD_IDS.size()):
		var vid: String = VariantCatalog.STANDARD_IDS[i]
		_variant_opt.add_item(VariantCatalog.label_for(vid))
		_variant_opt.set_item_metadata(i, vid)
	_variant_opt.item_selected.connect(_on_variant_selected)

	var tl := Label.new()
	tl.text = "测试者编号（可留空，如 T01）"
	tl.add_theme_font_size_override("font_size", 18)
	tl.add_theme_color_override("font_color", M0Theme.MUTED)
	right.add_child(tl)
	_tester_edit = LineEdit.new()
	_tester_edit.name = "TesterIdEdit"
	_tester_edit.placeholder_text = "如 T01"
	_tester_edit.custom_minimum_size = Vector2(0, 96)
	_tester_edit.text = initial_tester
	right.add_child(_tester_edit)

	var dl := Label.new()
	dl.text = "设备型号（可手填）"
	dl.add_theme_font_size_override("font_size", 18)
	dl.add_theme_color_override("font_color", M0Theme.MUTED)
	right.add_child(dl)
	_device_edit = LineEdit.new()
	_device_edit.name = "DeviceModelEdit"
	_device_edit.placeholder_text = "如 6.1 寸 1080p 测试机 / PC"
	_device_edit.custom_minimum_size = Vector2(0, 96)
	_device_edit.text = initial_device
	right.add_child(_device_edit)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	right.add_child(row)
	var reset_btn := _make_button("重置教学", "ResetTutorialButton", func(): _on_reset_tutorial(), false, 22)
	reset_btn.custom_minimum_size = Vector2(0, 96)
	reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(reset_btn)
	var export_btn := _make_button("导出 / 复制日志", "ExportLogButton", func(): _on_export_log(), false, 22)
	export_btn.custom_minimum_size = Vector2(0, 96)
	export_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(export_btn)

	_status = Label.new()
	_status.name = "MenuStatus"
	_status.text = "M0 不上传：只写本地 user://m0_log.jsonl；无 PII。"
	_status.add_theme_font_size_override("font_size", 17)
	_status.add_theme_color_override("font_color", M0Theme.FAINT)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_status)

	# 初始化变体
	var start_idx := 0
	for i in range(_variant_opt.item_count):
		if str(_variant_opt.get_item_metadata(i)) == initial_variant:
			start_idx = i
			break
	_variant_opt.select(start_idx)
	_current_variant = str(_variant_opt.get_item_metadata(start_idx))
	_refresh_variant_label()


func _make_button(text: String, node_name: String, cb: Callable, primary: bool = false, fs: int = 26) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 96)
	b.add_theme_font_size_override("font_size", fs)
	if primary:
		b.add_theme_stylebox_override("normal", M0Theme.stylebox(Color("#3b3320"), 12, M0Theme.ACCENT, 3, 16))
		b.add_theme_stylebox_override("hover", M0Theme.stylebox(Color("#4a4027"), 12, M0Theme.ACCENT, 3, 16))
	b.pressed.connect(cb)
	return b


func _refresh_variant_label() -> void:
	if _variant_label != null:
		_variant_label.text = "标准局当前变体：" + VariantCatalog.label_for(_current_variant)


func _on_variant_selected(index: int) -> void:
	_current_variant = str(_variant_opt.get_item_metadata(index))
	_refresh_variant_label()
	_status.text = "已切换标准局变体：" + VariantCatalog.label_for(_current_variant)
	_status.add_theme_color_override("font_color", M0Theme.MUTED)
	variant_changed.emit(_current_variant)


func _collect_fields() -> Array:
	return [_variant_opt.get_item_metadata(_variant_opt.selected) if _variant_opt != null else _current_variant, _tester_edit.text.strip_edges(), _device_edit.text.strip_edges()]


func _on_start_standard() -> void:
	var f := _collect_fields()
	start_standard_requested.emit(str(f[0]), str(f[1]), str(f[2]))


func _on_start_preset() -> void:
	start_preset_requested.emit(_tester_edit.text.strip_edges(), _device_edit.text.strip_edges())


func _on_reset_tutorial() -> void:
	TutorialHints.reset_seen()
	_status.text = "已重置教学提示：下个标准局会再次出现 3 条提示。"
	_status.add_theme_color_override("font_color", M0Theme.ACCENT)


func _on_export_log() -> void:
	var logger := TelemetryLogger.new()
	var text := logger.get_log_text()
	if text.strip_edges() == "":
		_status.text = "还没有日志：先玩一局再导出。"
		_status.add_theme_color_override("font_color", M0Theme.MUTED)
		return
	DisplayServer.clipboard_set(text)
	var res := logger.export_copy()
	if bool(res.get("ok", false)):
		var abs_path := ProjectSettings.globalize_path(str(res.get("path", "")))
		_status.text = "已复制 %d 行到剪贴板；导出副本：%s" % [int(res.get("lines", 0)), abs_path]
		_status.add_theme_color_override("font_color", M0Theme.ACCENT)
	else:
		_status.text = "已复制 %d 行到剪贴板；导出文件失败：%s" % [logger.get_line_count(), str(res.get("error", ""))]
		_status.add_theme_color_override("font_color", M0Theme.WARN)


func _fmt_num(v: float) -> String:
	if absf(v - roundf(v)) < 0.0001:
		return str(int(roundf(v)))
	return "%.1f" % v


func _wave_spawn_summary(cfg: M0Config, wave_id: String) -> String:
	var parts: Array = []
	var spawns: Array = cfg.wave_specs.get(wave_id, {}).get("spawns", [])
	for sp in spawns:
		var lid := str(sp.get("lane", ""))
		var edef: Dictionary = cfg.enemy_defs.get(str(sp.get("enemy", "")), {})
		parts.append("%s %s ×%d" % [str(cfg.lane_names.get(lid, lid)), str(edef.get("name", "?")), int(sp.get("count", 0))])
	return " / ".join(parts)


func _rules_text(base_cfg: M0Config, preset_cfg: M0Config) -> String:
	var w1 := _wave_spawn_summary(base_cfg, "W1")
	var p := _wave_spawn_summary(preset_cfg, "P")
	return "标准局：W1 教学（%s）→ %s 秒空档 → W2 两路同来 → 清场 → 结算\n1 点题：%d 点、%s 秒预告；%s。不花点则车毁。" % [
		w1, _fmt_num(base_cfg.gap_seconds), preset_cfg.start_points, _fmt_num(preset_cfg.preview_seconds), p,
	]

