class_name BattleSim
extends RefCounted

## M0 战斗内核 —— 唯一会修改 BattleState 的地方。
## 纯 RefCounted：不读真实时钟、不读 Input、不写文件。
## 对外：step_tick() / apply_command() / get_snapshot() / drain_events()

var cfg: M0Config
var state: BattleState
var run_seed: int = 0
var _events: Array = []


func _init(config: M0Config, seed_value: int = 0) -> void:
	cfg = config
	run_seed = seed_value
	state = BattleState.new()
	_setup()


# ---------------------------------------------------------------------------
# 建立一局
# ---------------------------------------------------------------------------

func _setup() -> void:
	state.tick = 0
	state.phase = M0Types.Phase.RUNNING
	state.car_hp = cfg.car_max_hp
	state.points = cfg.start_points
	state.regen_accum = 0
	state.selected_unit_id = ""
	state.total_moves = 0
	state.leaks = 0
	state.next_enemy_seq = 0
	state.last_preview_tick = -1
	state.pending_move = null
	state.enemies = []
	state.units = []

	for uid in cfg.unit_ids:
		var ud: Dictionary = cfg.unit_defs[uid]
		var u := BattleState.UnitState.new()
		u.id = str(uid)
		u.name = str(ud.get("name", uid))
		u.glyph = str(ud.get("glyph", ""))
		u.max_hp = int(ud["max_hp"])
		u.hp = u.max_hp
		u.damage = int(ud["damage"])
		u.attack_interval_ticks = int(ud["attack_interval_ticks"])
		u.attack_cd = 0
		u.range_units = int(ud["range_units"])
		u.slot_id = str(cfg.initial_units[uid])
		u.lane = str(cfg.slot_lane[u.slot_id])
		u.row = str(cfg.slot_row[u.slot_id])
		u.alive = true
		state.units.append(u)

	_begin_wave(0)
	_spawn_due()
	_maybe_emit_preview()


func _begin_wave(idx: int) -> void:
	state.phase = M0Types.Phase.RUNNING
	state.wave_index = idx
	state.wave_id = str(cfg.wave_ids[idx])
	state.wave_start_tick = state.tick
	state.wave_plan = WaveDirector.build_plan(cfg, state.wave_id)
	state.next_spawn_index = 0
	state.preview_shown = false
	state.preview_tick = state.wave_start_tick + int(state.wave_plan.get("preview_offset_tick", 0))
	state.preview_end_tick = state.wave_start_tick + int(state.wave_plan.get("earliest_arrival_offset_tick", 0))

	var positions: Dictionary = {}
	for u in state.units:
		positions[u.id] = u.slot_id
	_emit("wave_start", {
		"wave_id": state.wave_id,
		"wave_index": state.wave_index,
		"points": state.points,
		"unit_positions": positions,
		"car_hp": state.car_hp,
	})


# ---------------------------------------------------------------------------
# 时间与事件
# ---------------------------------------------------------------------------

func ms_at_tick(t: int) -> int:
	return int(round(float(t) * 1000.0 / float(cfg.tick_hz)))


func time_ms() -> int:
	return ms_at_tick(state.tick)


func _emit(event_name: String, fields: Dictionary = {}) -> void:
	var d: Dictionary = fields.duplicate(true)
	d["event"] = event_name
	d["t_ms"] = time_ms()
	_events.append(d)


func drain_events() -> Array:
	var out: Array = _events.duplicate(true)
	_events.clear()
	return out


func is_over() -> bool:
	return state.is_over()


# ---------------------------------------------------------------------------
# 每个 tick 的账本（与设计文档 §6 一致）
# ---------------------------------------------------------------------------

func step_tick() -> void:
	if state.is_over():
		return
	state.tick += 1

	# 清场 1.5 秒：不再有战斗，只等计时。未完成的移动仍可落位。
	if state.phase == M0Types.Phase.CLEAR_SETTLE:
		_step_landing()
		if state.tick >= state.settle_end_tick:
			_finish(M0Types.RESULT_WIN, M0Types.REASON_CLEAR)
		return

	# W1 → 4 秒空档 → W2
	if state.phase == M0Types.Phase.GAP and state.tick < state.gap_end_tick:
		_tick_cooldowns()
		_step_points_regen()
		_step_landing()
		return

	if state.phase == M0Types.Phase.GAP:
		_begin_wave(state.wave_index + 1)

	if state.phase != M0Types.Phase.RUNNING:
		return

	_tick_cooldowns()
	_step_points_regen()
	_spawn_due()
	_maybe_emit_preview()
	_step_enemy_movement()
	_step_attacks()
	_step_landing()
	_check_outcome()


func _tick_cooldowns() -> void:
	for u in state.units:
		if u.alive and u.attack_cd > 0:
			u.attack_cd -= 1
	for e in state.enemies:
		if e.alive and e.attack_cd > 0:
			e.attack_cd -= 1


func _step_points_regen() -> void:
	if cfg.regen_ticks <= 0:
		return
	state.regen_accum += 1
	while state.regen_accum >= cfg.regen_ticks:
		state.regen_accum -= cfg.regen_ticks
		if state.points < cfg.max_points:
			state.points += 1


func _spawn_due() -> void:
	var spawns: Array = state.wave_plan.get("spawns", [])
	var elapsed: int = state.tick - state.wave_start_tick
	while state.next_spawn_index < spawns.size():
		var sp: Dictionary = spawns[state.next_spawn_index]
		if elapsed < int(sp["at_tick"]):
			break
		_spawn_batch(sp)
		state.next_spawn_index += 1


func _spawn_batch(sp: Dictionary) -> void:
	var etype := str(sp["enemy"])
	var edef: Dictionary = cfg.enemy_defs[etype]
	for i in int(sp["count"]):
		var e := BattleState.EnemyState.new()
		e.seq = state.next_enemy_seq
		e.id = "e%d" % e.seq
		e.type = etype
		e.name = str(edef.get("name", etype))
		e.lane = str(sp["lane"])
		e.x_units = int(sp["start_x_units"])
		e.max_hp = int(edef["max_hp"])
		e.hp = e.max_hp
		e.damage = int(edef["damage"])
		e.attack_interval_ticks = int(edef["attack_interval_ticks"])
		e.attack_cd = 0
		e.speed_units_per_tick = int(edef["speed_units_per_tick"])
		e.car_damage = int(edef["car_damage"])
		e.alive = true
		e.spawn_tick = state.tick
		state.enemies.append(e)
		state.next_enemy_seq += 1
		_emit("enemy_spawn", {
			"id": e.id,
			"type": e.type,
			"lane": e.lane,
			"x_cells": float(e.x_units) / float(cfg.units_per_cell),
		})


func _maybe_emit_preview() -> void:
	if state.phase != M0Types.Phase.RUNNING:
		return
	if state.preview_shown:
		return
	if state.tick < state.preview_tick or state.tick >= state.preview_end_tick:
		return
	state.preview_shown = true
	state.last_preview_tick = state.tick
	_emit("preview_shown", {
		"wave_id": state.wave_id,
		"lanes": (state.wave_plan.get("preview_lanes", []) as Array).duplicate(true),
		"countdown_s": cfg.preview_seconds,
		"arrival_t_ms": ms_at_tick(state.preview_end_tick),
	})


# ---------------------------------------------------------------------------
# 移动 / 敌人
# ---------------------------------------------------------------------------

func _step_enemy_movement() -> void:
	for e in state.enemies:
		if not e.alive:
			continue
		# 刚生成的这一 tick 不走路：保证 t=0 出怪、t=8 接敌、T+4 出怪、T+8 接敌正好对齐。
		if e.spawn_tick == state.tick:
			continue
		if e.x_units > 0:
			e.x_units -= e.speed_units_per_tick
			if e.x_units < 0:
				e.x_units = 0
			continue
		# 已到/越过前排线：同车道有活人 → 停步（攻击在 _step_attacks 里按冷却结算）
		if Targeting.enemy_target(state, e) != null:
			continue
		# 同路没人 → 继续走向车
		e.x_units -= e.speed_units_per_tick
		if e.x_units <= cfg.car_x_units:
			e.x_units = cfg.car_x_units
			_enemy_hit_car(e)


func _enemy_hit_car(e: BattleState.EnemyState) -> void:
	var before: int = state.car_hp
	var dmg: int = e.car_damage
	state.car_hp = max(0, before - dmg)
	state.leaks += 1
	e.alive = false
	_emit("car_hit", {
		"enemy": e.id,
		"enemy_type": e.type,
		"lane": e.lane,
		"damage": dmg,
		"car_hp_before": before,
		"car_hp_after": state.car_hp,
	})
	_emit("enemy_down", {
		"id": e.id,
		"type": e.type,
		"lane": e.lane,
		"cause": "car_hit",
	})


# ---------------------------------------------------------------------------
# 攻击：出手即锁敌（该 tick 当时站位；移动中仍是出发格）
# ---------------------------------------------------------------------------

func _step_attacks() -> void:
	# 我方按固定顺序：盾卫 → 枪手（state.units 的建立顺序）。
	for u in state.units:
		if not u.alive:
			continue
		if _is_unit_moving(u.id):
			continue
		if u.attack_cd > 0:
			continue
		var target: BattleState.EnemyState = Targeting.unit_target(state, u)
		if target == null:
			continue
		_unit_attack(u, target)

	# 敌方按生成顺序。
	for e in state.enemies:
		if not e.alive:
			continue
		if e.x_units > 0:
			continue
		if e.attack_cd > 0:
			continue
		var target_u: BattleState.UnitState = Targeting.enemy_target(state, e)
		if target_u == null:
			continue
		_enemy_attack(e, target_u)


func _unit_attack(u: BattleState.UnitState, target: BattleState.EnemyState) -> void:
	u.attack_cd = u.attack_interval_ticks
	target.hp = max(0, target.hp - u.damage)
	_emit("attack_resolved", {
		"attacker_kind": "unit",
		"attacker": u.id,
		"attacker_name": u.name,
		"target_kind": "enemy",
		"target": target.id,
		"target_name": target.name,
		"target_lane": target.lane,
		"target_x_units": target.x_units,
		"damage": u.damage,
		"target_hp": target.hp,
		"target_max_hp": target.max_hp,
		"lethal": target.hp <= 0,
	})
	if target.hp <= 0 and target.alive:
		target.alive = false
		_emit("enemy_down", {
			"id": target.id,
			"type": target.type,
			"lane": target.lane,
			"cause": "killed",
		})


func _enemy_attack(e: BattleState.EnemyState, target_u: BattleState.UnitState) -> void:
	e.attack_cd = e.attack_interval_ticks
	target_u.hp = max(0, target_u.hp - e.damage)
	_emit("attack_resolved", {
		"attacker_kind": "enemy",
		"attacker": e.id,
		"attacker_name": e.name,
		"target_kind": "unit",
		"target": target_u.id,
		"target_name": target_u.name,
		"target_slot": target_u.slot_id,
		"target_lane": target_u.lane,
		"damage": e.damage,
		"target_hp": target_u.hp,
		"target_max_hp": target_u.max_hp,
		"lethal": target_u.hp <= 0,
	})
	if target_u.hp <= 0 and target_u.alive:
		target_u.alive = false
		_emit("unit_down", {
			"unit": target_u.id,
			"slot": target_u.slot_id,
			"hp": 0,
		})
		if state.selected_unit_id == target_u.id:
			state.selected_unit_id = ""


# ---------------------------------------------------------------------------
# 落地：0.6 秒到期这一 tick 的战斗已结束，之后才换格（下一 tick 起用新格）
# ---------------------------------------------------------------------------

func _is_unit_moving(uid: String) -> bool:
	return state.pending_move != null and state.pending_move.actors.has(uid)


func _move_target_for(uid: String) -> String:
	if state.pending_move == null:
		return ""
	for i in state.pending_move.actors.size():
		if state.pending_move.actors[i] == uid:
			return str(state.pending_move.to_slots[i])
	return ""


func _step_landing() -> void:
	if state.pending_move == null:
		return
	var mv: BattleState.MoveOrder = state.pending_move
	var any_dead := false
	for uid in mv.actors:
		var u: BattleState.UnitState = state.unit_by_id(uid)
		if u == null or not u.alive:
			any_dead = true
	if any_dead:
		# 移动/交换途中有人倒地 → 立即记 move_end, 落位取消
		_emit_move_end(mv, true)
		state.pending_move = null
		return
	if state.tick < mv.end_tick:
		return
	for i in mv.actors.size():
		var u: BattleState.UnitState = state.unit_by_id(mv.actors[i])
		u.slot_id = str(mv.to_slots[i])
		u.lane = str(cfg.slot_lane[u.slot_id])
		u.row = str(cfg.slot_row[u.slot_id])
	_emit_move_end(mv, false)
	state.pending_move = null


func _emit_move_end(mv: BattleState.MoveOrder, cancelled: bool) -> void:
	var arr: Array = []
	for i in mv.actors.size():
		var uid := str(mv.actors[i])
		var u: BattleState.UnitState = state.unit_by_id(uid)
		arr.append({
			"unit": uid,
			"hp": (u.hp if u != null else 0),
			"down": (u == null or not u.alive),
			"from": str(mv.from_slots[i]),
			"to": str(mv.to_slots[i]),
		})
	_emit("move_end", {
		"units": arr,
		"duration_ms": ms_at_tick(state.tick) - ms_at_tick(mv.start_tick),
		"cancelled": cancelled,
	})


# ---------------------------------------------------------------------------
# 胜负与波次切换
# ---------------------------------------------------------------------------

func _wave_exhausted() -> bool:
	var spawns: Array = state.wave_plan.get("spawns", [])
	if state.next_spawn_index < spawns.size():
		return false
	for e in state.enemies:
		if e.alive:
			return false
	return true


func _check_outcome() -> void:
	if state.car_hp <= 0:
		_finish(M0Types.RESULT_LOSE, M0Types.REASON_CAR_DESTROYED)
		return
	if state.all_units_down():
		_finish(M0Types.RESULT_LOSE, M0Types.REASON_ALL_DOWN)
		return
	if not _wave_exhausted():
		return

	_emit("wave_clear", {
		"wave_id": state.wave_id,
		"car_hp": state.car_hp,
		"points": state.points,
		"elapsed_ms": time_ms() - ms_at_tick(state.wave_start_tick),
	})
	if state.wave_index >= cfg.wave_ids.size() - 1:
		state.selected_unit_id = ""
		state.phase = M0Types.Phase.CLEAR_SETTLE
		state.settle_end_tick = state.tick + cfg.settle_ticks
	else:
		state.phase = M0Types.Phase.GAP
		state.gap_end_tick = state.tick + cfg.gap_ticks


func _finish(result: String, reason: String) -> void:
	if state.is_over():
		return
	state.phase = M0Types.Phase.WON if result == M0Types.RESULT_WIN else M0Types.Phase.LOST
	state.selected_unit_id = ""
	if state.pending_move != null:
		# 车毁 / 终局时仍在途的移动：补一条 cancelled move_end，遥测不断链。
		_emit_move_end(state.pending_move, true)
		state.pending_move = null
	var units_hp: Dictionary = {}
	for u in state.units:
		units_hp[u.id] = max(0, u.hp)
	state.run_result = {
		"result": result,
		"reason": reason,
		"total_ms": time_ms(),
		"total_moves": state.total_moves,
		"leaks": state.leaks,
		"car_hp": state.car_hp,
		"units_hp": units_hp,
		"wave_id": state.wave_id,
	}
	_emit("run_end", state.run_result.duplicate(true))


# ---------------------------------------------------------------------------
# 玩家命令（在 tick 之后由 BattleSession 调用 —— 先打、后走）
# ---------------------------------------------------------------------------

func apply_command(cmd: Dictionary) -> bool:
	if state.is_over():
		return false
	if not M0Types.is_actionable(state.phase):
		return false
	match str(cmd.get("type", "")):
		M0Types.CMD_SELECT:
			return _cmd_select(str(cmd.get("unit", "")))
		M0Types.CMD_MOVE:
			return _cmd_move_to(str(cmd.get("slot", "")))
		M0Types.CMD_CANCEL:
			return _cmd_cancel()
	return false


func _legal_targets_for(uid: String) -> Array:
	if not M0Types.is_actionable(state.phase):
		return []
	if state.points < cfg.move_cost:
		return []
	var u: BattleState.UnitState = state.unit_by_id(uid)
	if u == null or not u.alive:
		return []
	var out: Array = []
	for sid in cfg.slot_ids:
		if sid != u.slot_id:
			out.append(sid)
	return out


func _candidate_target_count(uid: String) -> int:
	var u: BattleState.UnitState = state.unit_by_id(uid)
	if u == null or not u.alive:
		return 0
	return max(0, cfg.slot_ids.size() - 1)


func _cmd_select(unit_id: String) -> bool:
	if state.pending_move != null:
		_emit("move_rejected", {"reason": M0Types.REASON_MOVING, "unit": unit_id})
		return false
	var u: BattleState.UnitState = state.unit_by_id(unit_id)
	if u == null or not u.alive:
		_emit("move_rejected", {"reason": M0Types.REASON_INVALID_TARGET, "unit": unit_id})
		return false
	if state.selected_unit_id == unit_id:
		return _cmd_cancel()
	if state.selected_unit_id != "":
		# 有选中时点另一个单位 = 点队友交换（走 move_to），select_unit 不接受。
		_emit("move_rejected", {"reason": M0Types.REASON_INVALID_TARGET, "unit": unit_id})
		return false
	state.selected_unit_id = unit_id
	var legal: Array = _legal_targets_for(unit_id)
	_emit("unit_selected", {
		"unit": unit_id,
		"has_legal_targets": not legal.is_empty(),
		"candidate_target_count": _candidate_target_count(unit_id),
		"points": state.points,
	})
	return true


func _cmd_cancel() -> bool:
	if state.selected_unit_id == "":
		return false
	var uid: String = state.selected_unit_id
	var legal: Array = _legal_targets_for(uid)
	state.selected_unit_id = ""
	_emit("selection_cancelled", {
		"unit": uid,
		"has_legal_targets": not legal.is_empty(),
	})
	return true


func _cmd_move_to(slot_id: String) -> bool:
	if state.pending_move != null:
		_emit("move_rejected", {"reason": M0Types.REASON_MOVING, "target": slot_id})
		return false
	if state.selected_unit_id == "":
		_emit("move_rejected", {"reason": M0Types.REASON_INVALID_TARGET, "target": slot_id})
		return false
	var u: BattleState.UnitState = state.unit_by_id(state.selected_unit_id)
	if u == null or not u.alive:
		state.selected_unit_id = ""
		_emit("move_rejected", {"reason": M0Types.REASON_INVALID_TARGET, "target": slot_id})
		return false
	if not cfg.slot_ids.has(slot_id):
		_emit("move_rejected", {"reason": M0Types.REASON_INVALID_TARGET, "unit": u.id, "target": slot_id})
		return false
	if slot_id == u.slot_id:
		# 点被选中的自己 = 取消选中（不扣点）
		return _cmd_cancel()
	if state.points < cfg.move_cost:
		_emit("move_rejected", {"reason": M0Types.REASON_NO_POINTS, "unit": u.id, "target": slot_id})
		return false

	var partner: BattleState.UnitState = state.alive_unit_at_slot(slot_id)
	var is_swap: bool = partner != null and partner.id != u.id
	var points_before: int = state.points
	state.points -= cfg.move_cost
	state.total_moves += 1

	var order := BattleState.MoveOrder.new()
	order.start_tick = state.tick
	order.end_tick = state.tick + cfg.move_ticks
	if is_swap:
		order.kind = "swap"
		order.actors = [u.id, partner.id]
		order.from_slots = [u.slot_id, partner.slot_id]
		order.to_slots = [partner.slot_id, u.slot_id]
	else:
		order.kind = "move"
		order.actors = [u.id]
		order.from_slots = [u.slot_id]
		order.to_slots = [slot_id]
	state.pending_move = order
	state.selected_unit_id = ""

	var ms_since: Variant = null
	if state.last_preview_tick >= 0:
		ms_since = time_ms() - ms_at_tick(state.last_preview_tick)
	var swap_with: Variant = null
	if is_swap:
		swap_with = partner.id
	_emit("move_start", {
		"unit": u.id,
		"from": u.slot_id,
		"to": slot_id,
		"swap": is_swap,
		"swap_with": swap_with,
		"cost": cfg.move_cost,
		"points_before": points_before,
		"points_after": state.points,
		"ms_since_preview": ms_since,
	})
	return true


# ---------------------------------------------------------------------------
# 快照
# ---------------------------------------------------------------------------

func get_snapshot() -> BattleSnapshot:
	var s := BattleSnapshot.new()
	s.tick = state.tick
	s.time_ms = time_ms()
	s.phase = state.phase
	s.phase_name = M0Types.phase_name(state.phase)
	s.run_type = cfg.run_type
	s.variant = cfg.variant

	s.wave_id = state.wave_id
	s.wave_index = state.wave_index
	s.wave_total = cfg.wave_ids.size()
	if cfg.run_type == M0Types.RUN_TYPE_PRESET:
		s.wave_label = "1 点题"
	else:
		s.wave_label = "第 %d/%d 波" % [state.wave_index + 1, cfg.wave_ids.size()]

	s.points = state.points
	s.points_max = cfg.max_points
	s.at_point_cap = state.points >= cfg.max_points
	if not s.at_point_cap:
		s.next_point_in_sec = float(cfg.regen_ticks - state.regen_accum) / float(cfg.tick_hz)
	else:
		s.next_point_in_sec = -1.0

	s.car_hp = state.car_hp
	s.car_max_hp = cfg.car_max_hp

	for u in state.units:
		var moving: bool = _is_unit_moving(u.id)
		s.units.append({
			"id": u.id,
			"name": u.name,
			"glyph": u.glyph,
			"hp": u.hp,
			"max_hp": u.max_hp,
			"alive": u.alive,
			"slot": u.slot_id,
			"lane": u.lane,
			"row": u.row,
			"moving": moving,
			"move_to": _move_target_for(u.id) if moving else "",
			"attack_cd": u.attack_cd,
			"attack_ready_in_sec": float(u.attack_cd) / float(cfg.tick_hz),
		})
	for e in state.enemies:
		if not e.alive:
			continue
		s.enemies.append({
			"id": e.id,
			"seq": e.seq,
			"type": e.type,
			"name": e.name,
			"lane": e.lane,
			"x_units": e.x_units,
			"x_cells": float(e.x_units) / float(cfg.units_per_cell),
			"hp": e.hp,
			"max_hp": e.max_hp,
			"attack_cd": e.attack_cd,
			"attack_ready_in_sec": float(e.attack_cd) / float(cfg.tick_hz),
		})

	s.selected_unit = state.selected_unit_id
	s.candidate_target_count = _candidate_target_count(state.selected_unit_id) if state.selected_unit_id != "" else 0
	s.valid_targets = _legal_targets_for(state.selected_unit_id) if state.selected_unit_id != "" else []
	s.action_allowed = M0Types.is_actionable(state.phase)

	if state.phase == M0Types.Phase.RUNNING and state.preview_shown and state.tick < state.preview_end_tick:
		var remaining_ticks: int = max(0, state.preview_end_tick - state.tick)
		var rem_sec: float = float(remaining_ticks) / float(cfg.tick_hz)
		s.preview = {
			"wave_id": state.wave_id,
			"remaining_sec": rem_sec,
			"countdown_number": max(1, int(ceil(rem_sec))),
			"preview_seconds": cfg.preview_seconds,
			"arrival_t_ms": ms_at_tick(state.preview_end_tick),
			"lanes": (state.wave_plan.get("preview_lanes", []) as Array).duplicate(true),
		}

	if state.phase == M0Types.Phase.GAP:
		s.gap_remaining_sec = float(max(0, state.gap_end_tick - state.tick)) / float(cfg.tick_hz)
	if state.phase == M0Types.Phase.CLEAR_SETTLE:
		s.settle_remaining_sec = float(max(0, state.settle_end_tick - state.tick)) / float(cfg.tick_hz)

	if not state.run_result.is_empty():
		s.result = state.run_result.duplicate(true)
	s.total_moves = state.total_moves
	s.leaks = state.leaks
	s.run_seed = run_seed
	return s
