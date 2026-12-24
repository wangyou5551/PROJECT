class_name BattlefieldView
extends Control

## 战场自定义绘制 + 点击命中：3/2 条路、淡色圆角落脚点、盾/枪 token、行尸/跑尸 token。
## 不画棋盘格线；只画落脚底标与车道底带。规则全部来自 BattleSnapshot，UI 不做规则判断。

signal slot_clicked(slot_id: String)
signal blank_clicked

const SLOT_W := 148.0
const SLOT_H := 108.0
const SLOT_BACK_X := 154.0
const SLOT_FRONT_X := 314.0
const CAR_X := 16.0
const CAR_W := 54.0
const SPAWN_RIGHT_MARGIN := 40.0
const LINE_GAP := 22.0

var cfg: M0Config
var snap: BattleSnapshot
var _anim_time: float = 0.0
var _flash_until: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	if theme == null:
		theme = M0Theme.make_theme()
	set_process(true)


func configure(config: M0Config) -> void:
	cfg = config
	queue_redraw()


func set_snapshot(s: BattleSnapshot) -> void:
	snap = s
	queue_redraw()


func play_events(events: Array) -> void:
	for e in events:
		if str(e.get("event", "")) == "attack_resolved":
			_flash_until[str(e.get("target", ""))] = _anim_time + 0.15
	queue_redraw()


func _process(delta: float) -> void:
	_anim_time += delta
	var any_flash := false
	if not _flash_until.is_empty():
		for k in _flash_until.keys():
			if _anim_time < float(_flash_until[k]):
				any_flash = true
			else:
				_flash_until.erase(k)
	if any_flash:
		queue_redraw()
	if snap != null and (snap.selected_unit != "" or not snap.valid_targets.is_empty()):
		queue_redraw()


# ---------------------------------------------------------------------------
# 几何 / 命中
# ---------------------------------------------------------------------------

func _row_h() -> float:
	if cfg == null or cfg.lanes.is_empty():
		return size.y
	return size.y / float(cfg.lanes.size())


func get_slot_rects() -> Dictionary:
	var out: Dictionary = {}
	if cfg == null:
		return out
	var rh := _row_h()
	for li in range(cfg.lanes.size()):
		var lane_id := str(cfg.lanes[li].get("id", ""))
		for row in cfg.rows:
			var rid := str(row)
			var sid := "%s_%s" % [lane_id, rid]
			var x := SLOT_FRONT_X if rid == "front" else SLOT_BACK_X
			var y := float(li) * rh + (rh - SLOT_H) * 0.5
			out[sid] = Rect2(x, y, SLOT_W, SLOT_H)
	return out


func slot_center(slot_id: String) -> Vector2:
	var rects := get_slot_rects()
	if rects.has(slot_id):
		return (rects[slot_id] as Rect2).get_center()
	return size * 0.5


func _line_x() -> float:
	return SLOT_FRONT_X + SLOT_W + LINE_GAP


func _spawn_screen_x() -> float:
	return size.x - SPAWN_RIGHT_MARGIN


func _cell_px() -> float:
	if cfg == null or cfg.spawn_x <= 0.0:
		return 1.0
	return (_spawn_screen_x() - _line_x()) / cfg.spawn_x


func _enemy_screen_x(x_units: int) -> float:
	if cfg == null:
		return 0.0
	return _line_x() + (float(x_units) / float(cfg.units_per_cell)) * _cell_px()


func lane_center_y(lane_id: String) -> float:
	if cfg == null:
		return size.y * 0.5
	var idx := cfg.lane_ids.find(lane_id)
	if idx < 0:
		idx = 0
	return (float(idx) + 0.5) * _row_h()


func enemy_point(lane_id: String, x_units: int) -> Vector2:
	return Vector2(_enemy_screen_x(x_units), lane_center_y(lane_id))


func anchor_for_event(e: Dictionary) -> Vector2:
	# 返回本控件局部坐标，供 fx_layer 飘字定位。
	if str(e.get("target_kind", "")) == "enemy":
		return enemy_point(str(e.get("target_lane", "")), int(e.get("target_x_units", 0)))
	if str(e.get("target_kind", "")) == "unit":
		return slot_center(str(e.get("target_slot", "")))
	return size * 0.5


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_handle_pointer(mb.position)
			accept_event()


func _handle_pointer(pos: Vector2) -> void:
	var rects := get_slot_rects()
	for sid in rects.keys():
		if (rects[sid] as Rect2).has_point(pos):
			slot_clicked.emit(str(sid))
			return
	blank_clicked.emit()


# ---------------------------------------------------------------------------
# 绘制
# ---------------------------------------------------------------------------

func _draw() -> void:
	if cfg == null or snap == null:
		return
	var font := get_theme_default_font()
	var W := size.x
	var H := size.y
	var rh := _row_h()
	var rects := get_slot_rects()

	# 车道底带（不画格线）
	for i in range(cfg.lanes.size()):
		var band := Rect2(8.0, float(i) * rh + 3.0, W - 16.0, rh - 6.0)
		var band_alpha := 0.036 if i % 2 == 0 else 0.055
		draw_style_box(M0Theme.flat_rect(Color(0.69, 0.79, 0.95, band_alpha), 16), band)
		M0Theme.draw_center_text(self, font, str(cfg.lanes[i].get("name", "")), Vector2(108.0, float(i) * rh + rh * 0.5), 22, M0Theme.MUTED)

	# 左侧共用撤离车（灰色竖条）
	var car_rect := Rect2(CAR_X, 6.0, CAR_W, H - 12.0)
	draw_style_box(M0Theme.flat_rect(Color("#465465"), 14, Color(0.79, 0.85, 0.96, 0.45), 2), car_rect)
	for ci in range(3):
		M0Theme.draw_center_text(self, font, "撤离车".substr(ci, 1), Vector2(car_rect.position.x + car_rect.size.x * 0.5, H * 0.5 + float(ci - 1) * 30.0), 22, Color(0.92, 0.95, 1.0, 0.92))

	# 落脚底标
	for sid in rects.keys():
		draw_style_box(M0Theme.flat_rect(Color(0.65, 0.78, 0.95, 0.065), 16, Color(0.65, 0.78, 0.95, 0.24), 2), rects[sid])

	# 选中与合法目标：粗描边 + 呼吸
	var pulse := 0.55 + 0.45 * (0.5 + 0.5 * sin(_anim_time * 5.0))
	if snap.selected_unit != "":
		var sel_unit := snap.unit_by_id(snap.selected_unit)
		var sel_slot := str(sel_unit.get("slot", ""))
		if rects.has(sel_slot):
			draw_style_box(M0Theme.flat_rect(Color(0, 0, 0, 0), 18, M0Theme.ACCENT_2, 5), (rects[sel_slot] as Rect2).grow(2.0))
		for sid in snap.valid_targets:
			if not rects.has(sid):
				continue
			var hc: Color = M0Theme.ACCENT
			hc.a = pulse
			draw_style_box(M0Theme.flat_rect(Color(0, 0, 0, 0), 18, hc, 6), (rects[sid] as Rect2).grow(2.0))
			if not snap.slot_has_alive_unit(sid):
				var pc: Color = M0Theme.ACCENT
				pc.a = pulse
				M0Theme.draw_center_text(self, font, "+", (rects[sid] as Rect2).get_center(), 44, pc)

	# 目标格预约（移动中）
	for u in snap.units:
		if bool(u.get("moving", false)):
			var tgt := str(u.get("move_to", ""))
			if rects.has(tgt):
				var rc: Color = M0Theme.unit_color(str(u.get("id", "")))
				rc.a = 0.85
				draw_style_box(M0Theme.flat_rect(Color(0, 0, 0, 0), 18, rc, 4), (rects[tgt] as Rect2).grow(2.0))

	# 我方单位 / 倒地
	for u in snap.units:
		var sid := str(u.get("slot", ""))
		if not rects.has(sid):
			continue
		var rr: Rect2 = rects[sid]
		if bool(u.get("alive", false)):
			_draw_unit_token(font, u, rr)
		elif not snap.slot_has_alive_unit(sid):
			# 若倒地的旧单位与后来落位的活人同格，别把“倒地”字盖在活人 token 上
			_draw_down_unit(font, u, rr)

	# 敌人：同车道若同时同 x，做小幅纵向错开（只影响显示，不动逻辑坐标）
	var by_lane: Dictionary = {}
	for e in snap.enemies:
		var ln := str(e.get("lane", ""))
		if not by_lane.has(ln):
			by_lane[ln] = []
		(by_lane[ln] as Array).append(e)
	for ln in by_lane.keys():
		var arr: Array = by_lane[ln]
		var n := arr.size()
		var step := 0.0
		if n == 2:
			step = 46.0
		elif n == 3:
			step = 34.0
		elif n > 3:
			step = 26.0
		for i in range(n):
			var e: Dictionary = arr[i]
			var x := _enemy_screen_x(int(e.get("x_units", 0)))
			var y := lane_center_y(str(ln)) + (float(i) - float(n - 1) * 0.5) * step
			_draw_enemy_token(font, e, Vector2(x, y))


func _draw_unit_token(font: Font, u: Dictionary, slot: Rect2) -> void:
	var uid := str(u.get("id", ""))
	var token := Rect2(slot.position.x + 8.0, slot.position.y + 4.0, slot.size.x - 16.0, slot.size.y - 8.0)
	var base := M0Theme.unit_color(uid)
	draw_style_box(M0Theme.flat_rect(base.darkened(0.12), 13, Color(0, 0, 0, 0.55), 2), token)
	# 名字 / HP 数字
	M0Theme.draw_left_text(self, font, str(u.get("name", uid)), token.position.x + 10.0, token.position.y + 20.0, 21, Color.WHITE)
	M0Theme.draw_right_text(self, font, "%d/%d" % [int(u.get("hp", 0)), int(u.get("max_hp", 1))], token.end.x - 10.0, token.position.y + 20.0, 16, Color(0.93, 0.96, 1.0, 0.9))
	# 大字
	M0Theme.draw_center_text(self, font, str(u.get("glyph", "")), Vector2(token.position.x + token.size.x * 0.5, token.position.y + 54.0), 38, Color.WHITE)
	# HP 条
	var ratio := clampf(float(u.get("hp", 0)) / float(max(1, int(u.get("max_hp", 1)))), 0.0, 1.0)
	var bar := Rect2(token.position.x + 12.0, token.end.y - 16.0, token.size.x - 24.0, 7.0)
	draw_style_box(M0Theme.flat_rect(Color(0, 0, 0, 0.55), 3), bar)
	if ratio > 0.0:
		var fill_color := M0Theme.GOOD if ratio > 0.35 else M0Theme.BAD
		draw_style_box(M0Theme.flat_rect(fill_color, 2), Rect2(bar.position.x + 1.0, bar.position.y + 1.0, (bar.size.x - 2.0) * ratio, bar.size.y - 2.0))
	# 选中：粗描边（不只靠颜色）
	if snap.selected_unit == uid:
		draw_style_box(M0Theme.flat_rect(Color(0, 0, 0, 0), 14, M0Theme.ACCENT_2, 5), token.grow(2.0))
	# 被击闪白
	if _flash_until.has(uid) and _anim_time < float(_flash_until[uid]):
		draw_style_box(M0Theme.flat_rect(Color(1, 1, 1, 0.55), 12), token)
	# 移动中：小标记
	if bool(u.get("moving", false)):
		M0Theme.draw_center_text(self, font, "…", Vector2(token.end.x - 16.0, token.position.y + 46.0), 30, Color(1, 1, 1, 0.9))


func _draw_down_unit(font: Font, u: Dictionary, slot: Rect2) -> void:
	var block := Rect2(slot.position.x + 20.0, slot.position.y + 22.0, slot.size.x - 40.0, slot.size.y - 44.0)
	draw_style_box(M0Theme.flat_rect(Color(0.2, 0.23, 0.28, 0.5), 10, Color(1, 1, 1, 0.08), 1), block)
	M0Theme.draw_center_text(self, font, "%s 倒地" % str(u.get("name", "")), block.get_center(), 22, M0Theme.FAINT)


func _draw_enemy_token(font: Font, e: Dictionary, center: Vector2) -> void:
	var etype := str(e.get("type", ""))
	var w := 64.0
	var h := 56.0
	var rect := Rect2(center.x - w * 0.5, center.y - h * 0.5, w, h)
	var col := M0Theme.enemy_color(etype)
	# 血条在头顶
	var ratio := clampf(float(e.get("hp", 0)) / float(max(1, int(e.get("max_hp", 1)))), 0.0, 1.0)
	var bar := Rect2(rect.position.x, rect.position.y - 12.0, w, 7.0)
	draw_style_box(M0Theme.flat_rect(Color(0, 0, 0, 0.68), 3), bar)
	if ratio > 0.0:
		draw_style_box(M0Theme.flat_rect(M0Theme.GOOD if ratio > 0.35 else M0Theme.BAD, 2), Rect2(bar.position.x + 1.0, bar.position.y + 1.0, (bar.size.x - 2.0) * ratio, bar.size.y - 2.0))
	draw_style_box(M0Theme.flat_rect(col.darkened(0.15), 12, Color(0, 0, 0, 0.6), 2), rect)
	M0Theme.draw_center_text(self, font, str(e.get("name", etype)), rect.get_center(), 20, Color(0.06, 0.11, 0.08) if etype == "runner" else Color(0.95, 0.98, 0.93))
	if etype == "runner":
		# 速度感：左侧双箭头
		M0Theme.draw_right_text(self, font, "‹‹", rect.position.x - 4.0, center.y, 24, Color(0.75, 1.0, 0.65, 0.9))
	if _flash_until.has(str(e.get("id", ""))) and _anim_time < float(_flash_until[str(e.get("id", ""))]):
		draw_style_box(M0Theme.flat_rect(Color(1, 1, 1, 0.6), 12), rect)
