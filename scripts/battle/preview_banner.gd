class_name PreviewBanner
extends Control

## 顶部预告条：纯节点版（Panel + Label + HBox/VBox），无 _draw。
## 预告（大数字 + 每路内容）/ 空档 / 清场 / 进行中 共用同一块，只切换可见节点。

var snap: BattleSnapshot

var _bg: Panel
var _preview_box: HBoxContainer
var _num_panel: PanelContainer
var _num_label: Label
var _caption: Label
var _lanes_box: VBoxContainer
var _lane_rows: Array = []
var _msg_center: CenterContainer
var _msg_title: Label
var _msg_sub: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if theme == null:
		theme = M0Theme.make_theme()
	_build()
	if snap != null:
		_apply()


func _build() -> void:
	if _bg != null:
		return
	_bg = Panel.new()
	_bg.name = "BannerBg"
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.add_theme_stylebox_override("panel", M0Theme.flat_rect(Color(0.065, 0.09, 0.13, 0.92), 0))
	add_child(_bg)

	var bottom_line := ColorRect.new()
	bottom_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_line.color = Color(1, 1, 1, 0.08)
	bottom_line.anchor_left = 0.0
	bottom_line.anchor_right = 1.0
	bottom_line.anchor_top = 1.0
	bottom_line.anchor_bottom = 1.0
	bottom_line.offset_top = -1.0
	bottom_line.offset_bottom = 0.0
	add_child(bottom_line)

	# ---- 预告态 ----
	var margin := MarginContainer.new()
	margin.name = "PreviewBox"
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 2)
	margin.add_theme_constant_override("margin_bottom", 2)
	_preview_box = HBoxContainer.new()
	_preview_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_box.add_theme_constant_override("separation", 18)
	margin.add_child(_preview_box)

	_num_panel = PanelContainer.new()
	_num_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_num_panel.custom_minimum_size = Vector2(92.0, 0.0)
	_num_panel.add_theme_stylebox_override("panel", M0Theme.stylebox(Color(0.11, 0.15, 0.21), 16, Color(M0Theme.ACCENT, 0.55), 2, 0))
	_preview_box.add_child(_num_panel)
	_num_label = Label.new()
	_num_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_num_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_num_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_num_label.add_theme_font_size_override("font_size", 88)
	_num_label.add_theme_color_override("font_color", M0Theme.ACCENT)
	_num_panel.add_child(_num_label)

	_caption = Label.new()
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.text = "秒后接敌"
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size", 30)
	_preview_box.add_child(_caption)

	_lanes_box = VBoxContainer.new()
	_lanes_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lanes_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lanes_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_lanes_box.add_theme_constant_override("separation", 0)
	_preview_box.add_child(_lanes_box)

	# ---- 空档 / 清场 / 进行中 ----
	_msg_center = CenterContainer.new()
	_msg_center.name = "MessageBox"
	_msg_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_msg_center)
	_msg_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mh := VBoxContainer.new()
	mh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mh.add_theme_constant_override("separation", 2)
	_msg_center.add_child(mh)
	_msg_title = Label.new()
	_msg_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_msg_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg_title.add_theme_font_size_override("font_size", 32)
	mh.add_child(_msg_title)
	_msg_sub = Label.new()
	_msg_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_msg_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg_sub.add_theme_font_size_override("font_size", 20)
	_msg_sub.add_theme_color_override("font_color", M0Theme.MUTED)
	mh.add_child(_msg_sub)

	_preview_box.visible = false
	_msg_center.visible = false


func set_snapshot(s: BattleSnapshot) -> void:
	snap = s
	if _bg != null:
		_apply()


func _apply() -> void:
	if snap == null:
		return
	if not snap.preview.is_empty():
		_show_preview()
		return

	_preview_box.visible = false
	_msg_center.visible = true

	var title := ""
	var sub := ""
	var font_sz := 32
	var color := M0Theme.MUTED
	if snap.phase == M0Types.Phase.GAP:
		title = "第 %d 波已清场 · 下一波 %.1f 秒后" % [snap.wave_index + 1, snap.gap_remaining_sec]
		sub = "换位点不重置，提前摆位"
		color = M0Theme.TEXT
	elif snap.phase == M0Types.Phase.CLEAR_SETTLE:
		title = "清场"
		font_sz = 60
		color = M0Theme.ACCENT
		sub = "%.1f 秒后结算…" % snap.settle_remaining_sec
	elif snap.phase == M0Types.Phase.RUNNING:
		title = "%s进行中" % snap.wave_label
		color = Color(M0Theme.MUTED, 0.8)
	else:
		title = snap.wave_label
	_msg_title.text = title
	_msg_title.add_theme_font_size_override("font_size", font_sz)
	_msg_title.add_theme_color_override("font_color", color)
	_msg_sub.text = sub
	_msg_sub.visible = sub != ""


func _show_preview() -> void:
	_msg_center.visible = false
	_preview_box.visible = true
	var pv: Dictionary = snap.preview
	_num_label.text = str(pv.get("countdown_number", 0))

	var lines: Array = []
	for l in pv.get("lanes", []):
		var content: Array = l.get("content", [])
		if content.is_empty():
			continue
		var parts: Array = []
		for c in content:
			parts.append("%s ×%d" % [str(c.get("name", c.get("type", ""))), int(c.get("count", 0))])
		lines.append({
			"lane": str(l.get("lane", "")),
			"lane_name": str(l.get("lane_name", "")),
			"text": "%s  %s   %s" % [M0Theme.lane_arrow(str(l.get("lane", ""))), str(l.get("lane_name", "")), "   ".join(parts)],
			"type": str(content[0].get("type", "walker")),
		})
	while _lane_rows.size() < lines.size():
		_lane_rows.append(_make_lane_row())
	for i in range(_lane_rows.size()):
		var rd: Dictionary = _lane_rows[i]
		var row := rd["row"] as HBoxContainer
		if i >= lines.size():
			row.visible = false
			continue
		row.visible = true
		var line: Dictionary = lines[i]
		(rd["label"] as Label).text = str(line["text"])
		(rd["swatch"] as ColorRect).color = M0Theme.enemy_color(str(line["type"]))


func _make_lane_row() -> Dictionary:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	_lanes_box.add_child(row)
	var sw := ColorRect.new()
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sw.custom_minimum_size = Vector2(16.0, 22.0)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(sw)
	var lab := Label.new()
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lab.add_theme_font_size_override("font_size", 30)
	lab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(lab)
	return {"row": row, "swatch": sw, "label": lab}
