class_name PreviewBanner
extends Control

## 顶部固定预告条：一条只显示「下一波」的预告；大倒计时数字 + 每条路内容 + 车道箭头。
## 空档与清场也画在同一块（预告消失时不跳动布局）。

var snap: BattleSnapshot
var _anim: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if theme == null:
		theme = M0Theme.make_theme()
	set_process(true)


func set_snapshot(s: BattleSnapshot) -> void:
	snap = s
	queue_redraw()


func _process(delta: float) -> void:
	_anim += delta
	if snap != null and not snap.preview.is_empty():
		queue_redraw()


func _draw() -> void:
	if snap == null:
		return
	var font := get_theme_default_font()
	var W := size.x
	var H := size.y
	draw_rect(Rect2(0, 0, W, H), Color(0.065, 0.09, 0.13, 0.92))
	draw_line(Vector2(0, H - 1), Vector2(W, H - 1), Color(1, 1, 1, 0.08), 1.0)
	draw_line(Vector2(0, 0), Vector2(W, 0), Color(1, 1, 1, 0.06), 1.0)

	if not snap.preview.is_empty():
		_draw_preview(font, W, H)
	elif snap.phase == M0Types.Phase.GAP:
		M0Theme.draw_center_text(self, font, "第 %d 波已清场 · 下一波 %.1f 秒后" % [snap.wave_index + 1, snap.gap_remaining_sec], Vector2(W * 0.5, H * 0.5), 32, M0Theme.TEXT)
		M0Theme.draw_center_text(self, font, "换位点不重置，提前摆位", Vector2(W * 0.5, H * 0.5 + 34.0), 20, M0Theme.MUTED)
	elif snap.phase == M0Types.Phase.CLEAR_SETTLE:
		M0Theme.draw_center_text(self, font, "清场", Vector2(W * 0.5, H * 0.5 - 6.0), 60, M0Theme.ACCENT)
		M0Theme.draw_center_text(self, font, "%.1f 秒后结算…" % snap.settle_remaining_sec, Vector2(W * 0.5, H * 0.5 + 44.0), 22, M0Theme.MUTED)
	elif snap.phase == M0Types.Phase.RUNNING and snap.preview.is_empty():
		M0Theme.draw_center_text(self, font, "%s进行中" % snap.wave_label, Vector2(W * 0.5, H * 0.5), 26, Color(M0Theme.MUTED, 0.8))
	else:
		M0Theme.draw_center_text(self, font, snap.wave_label, Vector2(W * 0.5, H * 0.5), 26, M0Theme.MUTED)


func _draw_preview(font: Font, W: float, H: float) -> void:
	var pv: Dictionary = snap.preview
	var num := str(pv.get("countdown_number", 0))
	# 大数字：88 逻辑 px，在 1280 基准 @scale1.5/@420dpi ≈ 50dp 高
	var box := Rect2(24.0, 8.0, 92.0, H - 16.0)
	draw_style_box(M0Theme.flat_rect(Color(0.11, 0.15, 0.21), 16, Color(M0Theme.ACCENT, 0.55), 2), box)
	M0Theme.draw_center_text(self, font, num, box.get_center(), 88, M0Theme.ACCENT)
	M0Theme.draw_left_text(self, font, "秒后接敌", 130.0, H * 0.5, 30, M0Theme.TEXT)

	var lanes: Array = pv.get("lanes", [])
	var lines: Array = []
	for l in lanes:
		var content: Array = l.get("content", [])
		if content.is_empty():
			continue
		var parts: Array = []
		for c in content:
			parts.append("%s ×%d" % [str(c.get("name", c.get("type", ""))), int(c.get("count", 0))])
		lines.append({
			"lane": str(l.get("lane", "")),
			"lane_name": str(l.get("lane_name", "")),
			"text": "%s  %s  %s" % [M0Theme.lane_arrow(str(l.get("lane", ""))), str(l.get("lane_name", "")), "   ".join(parts)],
			"type": str(content[0].get("type", "walker")),
		})
	var n := lines.size()
	if n == 0:
		return
	var lx := maxf(350.0, W * 0.31)
	for i in range(n):
		var cy := H * 0.5 + (float(i) - float(n - 1) * 0.5) * 46.0
		var line: Dictionary = lines[i]
		# 车道色块 / 小图标
		draw_style_box(M0Theme.flat_rect(M0Theme.enemy_color(str(line["type"])), 4), Rect2(lx - 22.0, cy - 11.0, 16.0, 22.0))
		M0Theme.draw_left_text(self, font, str(line["text"]), lx, cy, 30, M0Theme.TEXT)
