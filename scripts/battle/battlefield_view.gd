class_name BattlefieldView
extends Control

## 战场节点树（无 _draw 自绘）：
##   BattlefieldView
##     NodeRoot (MarginContainer)
##       HBox: CarPanel（撤离车） + LanesBox (VBoxContainer)
##         每条 Lane: PanelContainer > HBox: 车道 Label + 2×SlotView(Button) + CombatLayer(Control)
##             SlotView > Panel 底/高亮 + UnitToken（PanelContainer: Label/ProgressBar）
##             CombatLayer > EnemyToken（Control: ProgressBar + Panel + Label）
## 快照只更新节点属性（text / value / visible / position / stylebox），不会每帧重画整张图。

signal slot_clicked(slot_id: String)
signal blank_clicked

const SLOT_W := 148.0
const SLOT_H := 108.0
const CAR_W := 54.0
const TOKEN_W := 64.0
const TOKEN_H := 74.0

var cfg: M0Config
var snapshot: BattleSnapshot

var _layout_root: MarginContainer
var _lanes_box: VBoxContainer
var _slot_nodes: Dictionary = {}
var _lane_areas: Dictionary = {}
var _enemy_tokens: Dictionary = {}
var _built := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not _built and cfg != null:
		_build()


func configure(config: M0Config) -> void:
	cfg = config
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_slot_nodes.clear()
	_lane_areas.clear()
	_enemy_tokens.clear()
	_built = false
	_build()


func _build() -> void:
	if _built or cfg == null:
		return
	_built = true

	_layout_root = MarginContainer.new()
	_layout_root.name = "NodeRoot"
	_layout_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layout_root)
	_layout_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layout_root.add_theme_constant_override("margin_left", 8)
	_layout_root.add_theme_constant_override("margin_right", 8)
	_layout_root.add_theme_constant_override("margin_top", 2)
	_layout_root.add_theme_constant_override("margin_bottom", 2)

	var body := HBoxContainer.new()
	body.name = "Body"
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 10)
	_layout_root.add_child(body)

	# 撤离车：Panel + 竖排 Label
	var car := Panel.new()
	car.name = "CarPanel"
	car.mouse_filter = Control.MOUSE_FILTER_IGNORE
	car.custom_minimum_size = Vector2(CAR_W, 0.0)
	car.add_theme_stylebox_override("panel", M0Theme.stylebox(Color("#17212e"), 16, Color(1, 1, 1, 0.14), 2, 0))
	body.add_child(car)
	var car_label := Label.new()
	car_label.name = "CarLabel"
	car_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	car_label.text = "撤\n离\n车"
	car_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	car_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	car_label.add_theme_font_size_override("font_size", 23)
	car_label.add_theme_color_override("font_color", M0Theme.CAR)
	car.add_child(car_label)
	car_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_lanes_box = VBoxContainer.new()
	_lanes_box.name = "LanesBox"
	_lanes_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lanes_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lanes_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lanes_box.add_theme_constant_override("separation", 4)
	body.add_child(_lanes_box)

	for lane in cfg.lanes:
		_build_lane(lane)

	# 先统一把纯显示背景变 IGNORE，再把可点的 SlotView(Button) 单独设回 STOP
	_ignore_mouse_recursive(_layout_root)
	for sid in _slot_nodes.keys():
		var s := _slot_nodes[sid] as SlotView
		s.mouse_filter = Control.MOUSE_FILTER_STOP


func _build_lane(lane: Dictionary) -> void:
	var lane_id := str(lane.get("id", ""))
	var row := PanelContainer.new()
	row.name = "Lane_" + lane_id
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_stylebox_override("panel", M0Theme.stylebox(Color("#111c29"), 18, Color(1, 1, 1, 0.07), 1, 3))
	_lanes_box.add_child(row)

	var hb := HBoxContainer.new()
	hb.name = "LaneBody"
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 6)
	row.add_child(hb)

	var lane_label := Label.new()
	lane_label.name = "LaneLabel"
	lane_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lane_label.custom_minimum_size = Vector2(50.0, 0.0)
	lane_label.text = M0Theme.lane_arrow(lane_id) + " " + str(lane.get("name", lane_id))
	lane_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lane_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lane_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lane_label.add_theme_font_size_override("font_size", 21)
	lane_label.add_theme_color_override("font_color", M0Theme.MUTED)
	hb.add_child(lane_label)

	var slots_box := HBoxContainer.new()
	slots_box.name = "Slots"
	slots_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slots_box.add_theme_constant_override("separation", 12)
	slots_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(slots_box)

	for row_id in cfg.rows:
		var sid := "%s_%s" % [lane_id, str(row_id)]
		var slot := SlotView.new()
		slot.name = "Slot_" + sid
		slot.slot_id = sid
		slot.custom_minimum_size = Vector2(SLOT_W, SLOT_H)
		slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slots_box.add_child(slot)
		_slot_nodes[sid] = slot
		slot.pressed.connect(func(): slot_clicked.emit(sid))

	var area := Control.new()
	area.name = "CombatLayer"
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.clip_contents = false
	hb.add_child(area)
	_lane_areas[lane_id] = area


func _ignore_mouse_recursive(n: Node) -> void:
	if n is Control:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children():
		_ignore_mouse_recursive(c)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			blank_clicked.emit()
			accept_event()


# ---------------------------------------------------------------------------
# 快照 → 节点属性
# ---------------------------------------------------------------------------

func set_snapshot(s: BattleSnapshot) -> void:
	snapshot = s
	if not _built or s == null:
		return

	var selected_id := str(s.selected_unit)
	var sel_slot := ""
	if selected_id != "":
		sel_slot = str(s.unit_by_id(selected_id).get("slot", ""))
	var valid := {}
	for t in s.valid_targets:
		valid[str(t)] = true

	var reserved := {}
	for u in s.units:
		if bool(u.get("moving", false)):
			reserved[str(u.get("move_to", ""))] = M0Theme.unit_color(str(u.get("id", "")))

	for sid in _slot_nodes.keys():
		var slot := _slot_nodes[sid] as SlotView
		var alive := s.unit_at_slot(sid)
		var any := s.unit_at_slot_any(sid)
		var dead := {}
		if alive.is_empty() and not any.is_empty() and not bool(any.get("alive", false)):
			dead = any
		var state := {
			"selected": sid == sel_slot,
			"valid": valid.has(sid),
			"alive": alive,
			"dead": dead,
			"reserved_color": reserved.get(sid, null),
		}
		slot.set_state(state)

	# 敌人：按 id 复用 EnemyToken；新生、更新、移除都走节点树
	var seen := {}
	var by_lane := {}
	for e in s.enemies:
		var lane := str(e.get("lane", ""))
		if not by_lane.has(lane):
			by_lane[lane] = []
		(by_lane[lane] as Array).append(e)

	for lane_id in _lane_areas.keys():
		var area := _lane_areas[lane_id] as Control
		var arr: Array = by_lane.get(lane_id, [])
		var n := arr.size()
		for i in range(n):
			var e: Dictionary = arr[i]
			var eid := str(e.get("id", ""))
			var tok: EnemyToken = _enemy_tokens.get(eid, null)
			if tok == null:
				tok = EnemyToken.new()
				tok.name = "Enemy_" + eid
				area.add_child(tok)
				_enemy_tokens[eid] = tok
			tok.apply_data(e)
			var center := _enemy_local_center(area, int(e.get("x_units", 0)))
			var yoff := 0.0
			if n > 1:
				var step := 26.0 if n > 3 else (34.0 if n == 3 else 46.0)
				yoff = (i - (n - 1) * 0.5) * step
			tok.position = center - Vector2(TOKEN_W * 0.5, TOKEN_H * 0.5) + Vector2(0.0, yoff)
			seen[eid] = true

	for eid in _enemy_tokens.keys():
		if not seen.has(eid):
			var t := _enemy_tokens[eid] as EnemyToken
			_enemy_tokens.erase(eid)
			t.queue_free()


func _enemy_local_center(area: Control, x_units: int) -> Vector2:
	var w := maxf(area.size.x, TOKEN_W + 8.0)
	var margin := TOKEN_W * 0.5
	var span := maxf(1.0, w - TOKEN_W)
	var cells := float(x_units) / float(cfg.units_per_cell)
	var frac := cells / float(cfg.spawn_x)
	return Vector2(margin + frac * span, area.size.y * 0.5)


func play_events(events: Array) -> void:
	for e in events:
		if str(e.get("event", "")) != "attack_resolved":
			continue
		var kind := str(e.get("target_kind", ""))
		if kind == "enemy":
			var tok: EnemyToken = _enemy_tokens.get(str(e.get("target", "")), null)
			if tok != null:
				tok.flash()
		else:
			var sid := str(e.get("target_slot", ""))
			var slot: SlotView = _slot_nodes.get(sid, null)
			if slot != null:
				slot.flash_unit()


# ---------------------------------------------------------------------------
# 给 BattleScreen / 测试的几何查询
# ---------------------------------------------------------------------------

func get_slot_rects() -> Dictionary:
	var out := {}
	var origin := get_global_rect().position
	for sid in _slot_nodes.keys():
		var c := _slot_nodes[sid] as Control
		var gr := c.get_global_rect()
		out[sid] = Rect2(gr.position - origin, gr.size)
	return out


func get_slot_button(slot_id: String) -> SlotView:
	return _slot_nodes.get(slot_id, null) as SlotView


func slot_center(slot_id: String) -> Vector2:
	var r: Rect2 = get_slot_rects().get(slot_id, Rect2())
	if r.size == Vector2.ZERO:
		return size * 0.5
	return r.get_center()


func anchor_for_event(e: Dictionary) -> Vector2:
	var origin := get_global_rect().position
	if str(e.get("target_kind", "")) == "enemy":
		var lane := str(e.get("target_lane", ""))
		var area: Control = _lane_areas.get(lane, null)
		if area == null:
			return size * 0.5
		var ar := area.get_global_rect()
		var c := _enemy_local_center(area, int(e.get("target_x_units", 0)))
		return Vector2(ar.position.x + c.x, ar.position.y + ar.size.y * 0.5) - origin
	var sid := str(e.get("target_slot", ""))
	var slot: SlotView = _slot_nodes.get(sid, null)
	if slot != null:
		return slot.get_global_rect().get_center() - origin
	return size * 0.5
