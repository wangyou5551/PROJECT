class_name DebugOverlay
extends Control

## 调试叠加（节点版）：Panel + Label 文本，不再 _draw。
## 长按车耐久 3 秒开关由 BattleScreen 接 BattleHud.debug_toggle_requested。

var snap: BattleSnapshot
var _panel: Panel
var _label: Label
var _built := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_ensure_ui()
	set_process(true)


func _ensure_ui() -> void:
	if _built:
		return
	_built = true
	_panel = Panel.new()
	_panel.name = "DebugPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.position = Vector2(20.0, 112.0)
	_panel.size = Vector2(620.0, 200.0)
	_panel.add_theme_stylebox_override("panel", M0Theme.flat_rect(Color(0.02, 0.03, 0.05, 0.9), 10, Color(0.4, 0.8, 1.0, 0.5), 1))
	add_child(_panel)
	_label = Label.new()
	_label.name = "DebugText"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.position = Vector2(14.0, 12.0)
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_color", Color(0.86, 0.94, 1.0))
	_panel.add_child(_label)


func set_snapshot(s: BattleSnapshot) -> void:
	snap = s


func _process(_delta: float) -> void:
	if not visible or snap == null:
		return
	var lines := _lines()
	_label.text = "\n".join(lines)
	var h := 24.0 + 25.0 * float(lines.size())
	_panel.size = Vector2(620.0, minf(h, 560.0))


func _lines() -> Array:
	var lines: Array = []
	lines.append("DEBUG 叠加层（长按车耐久 3 秒开关）")
	lines.append("FPS %d   tick %d   t %.2fs   phase %s" % [Engine.get_frames_per_second(), snap.tick, float(snap.time_ms) / 1000.0, snap.phase_name])
	lines.append("wave %s  %s   seed %d" % [snap.wave_id, snap.wave_label, snap.run_seed])
	lines.append("车 %d/%d   换位点 %d/%d   下一点 %s" % [snap.car_hp, snap.car_max_hp, snap.points, snap.points_max, ("已满" if snap.at_point_cap else "%.2fs" % snap.next_point_in_sec)])
	lines.append("选中 %s   valid=[%s]   result=%s" % [snap.selected_unit, ", ".join(snap.valid_targets), str(snap.result.get("reason", ""))])
	for u in snap.units:
		lines.append("U %s  hp %d/%d  slot %s  cd %.2fs  moving %s" % [str(u.get("name", "")), int(u.get("hp", 0)), int(u.get("max_hp", 0)), str(u.get("slot", "")), float(u.get("attack_ready_in_sec", 0.0)), str(u.get("moving", false))])
	for e in snap.enemies:
		lines.append("E %s %s hp %d/%d lane %s x=%.2f cd %.2fs" % [str(e.get("id", "")), str(e.get("type", "")), int(e.get("hp", 0)), int(e.get("max_hp", 0)), str(e.get("lane", "")), float(e.get("x_cells", 0.0)), float(e.get("attack_ready_in_sec", 0.0))])
	if not snap.preview.is_empty():
		lines.append("预告倒计时 %.2fs（数字 %s） arrival %.2fs" % [float(snap.preview.get("remaining_sec", 0.0)), str(snap.preview.get("countdown_number", "")), float(snap.preview.get("arrival_t_ms", 0)) / 1000.0])
	else:
		lines.append("预告 —   gap %.2fs  settle %.2fs" % [snap.gap_remaining_sec, snap.settle_remaining_sec])
	return lines
