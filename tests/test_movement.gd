extends "res://tests/m0_test_case.gd"

## S3 选择与换位：合法目标、扣点、0.6s、交换、取消/拒绝、移动中挨打。


func _add_enemy(sim: BattleSim, etype: String, lane: String, x_units: int, hp_override: int = 9999, seq: int = 900) -> BattleState.EnemyState:
	var ed: Dictionary = sim.cfg.enemy_defs[etype]
	var e := BattleState.EnemyState.new()
	e.seq = seq
	e.id = "x%d" % seq
	e.type = etype
	e.name = str(ed.get("name", etype))
	e.lane = lane
	e.x_units = x_units
	e.max_hp = hp_override
	e.hp = hp_override
	e.damage = int(ed["damage"])
	e.attack_interval_ticks = int(ed["attack_interval_ticks"])
	e.attack_cd = 0
	e.speed_units_per_tick = int(ed["speed_units_per_tick"])
	e.car_damage = int(ed["car_damage"])
	e.alive = true
	e.spawn_tick = -1000
	sim.state.enemies.append(e)
	return e


func test_select_shield_highlights_five_targets_and_reselect_cancels() -> void:
	# F02
	var sim := make_sim()
	sim.drain_events()
	check(sim.apply_command({"type": "select_unit", "unit": "shield"}), "应选中盾卫")
	var snap := sim.get_snapshot()
	eq(snap.selected_unit, "shield")
	eq(snap.valid_targets.size(), 5)
	check(not snap.valid_targets.has("mid_front"), "自己的格子不是目标")
	for s in ["top_front", "top_back", "bottom_front", "bottom_back", "mid_back"]:
		check(snap.valid_targets.has(s), "合法目标应包含 " + s)
	eq(snap.candidate_target_count, 5)
	var ev := sim.drain_events()
	var sel := find_event(ev, "unit_selected")
	eq(str(sel.get("unit", "")), "shield")
	eq(bool(sel.get("has_legal_targets", false)), true)
	eq(int(sel.get("candidate_target_count", 0)), 5)
	# 再点盾卫 = 取消，不扣点
	check(sim.apply_command({"type": "select_unit", "unit": "shield"}), "再点自己=取消")
	snap = sim.get_snapshot()
	eq(snap.selected_unit, "")
	eq(snap.points, 2)
	ev = sim.drain_events()
	eq(count_event(ev, "selection_cancelled"), 1)
	eq(int(sim.state.total_moves), 0)


func test_move_to_empty_slot_costs_one_and_lands_at_0_6s() -> void:
	# F03：盾卫 → 上路空位（文档/验收规定用上路）。
	var sim := make_sim()
	sim.drain_events()
	sim.apply_command({"type": "select_unit", "unit": "shield"})
	sim.drain_events()
	check(sim.apply_command({"type": "move_to", "slot": "top_front"}), "move_to top_front 应允许")
	var snap := sim.get_snapshot()
	eq(snap.points, 1, "立刻扣 1 点")
	eq(snap.selected_unit, "", "移动开始后清掉选中")
	eq(snap.valid_targets.size(), 0)
	eq(snap.unit_by_id("shield").get("moving", false), true)
	eq(str(snap.unit_by_id("shield").get("move_to", "")), "top_front")
	var ev := sim.drain_events()
	var ms := find_event(ev, "move_start")
	eq(int(ms.get("points_before", -1)), 2)
	eq(int(ms.get("points_after", -1)), 1)
	eq(bool(ms.get("swap", true)), false)
	eq(int(ms.get("cost", -1)), 1)
	eq(str(ms.get("from", "")), "mid_front")
	eq(str(ms.get("to", "")), "top_front")
	check(ms.has("ms_since_preview"), "move_start 应有 ms_since_preview（可为 null）")
	eq(sim.state.tick, 0)
	# 35 tick 后还在出发格，仍 moving
	step_collect(sim, 35)
	snap = sim.get_snapshot()
	eq(sim.state.tick, 35)
	eq(str(snap.unit_by_id("shield").get("slot", "")), "mid_front")
	eq(bool(snap.unit_by_id("shield").get("moving", false)), true)
	# 第 36 tick 落位
	var ev36 := step_collect(sim, 1)
	snap = sim.get_snapshot()
	eq(sim.state.tick, 36)
	eq(str(snap.unit_by_id("shield").get("slot", "")), "top_front")
	eq(bool(snap.unit_by_id("shield").get("moving", true)), false)
	var me := find_event(ev36, "move_end")
	eq(bool(me.get("cancelled", true)), false)
	eq(int(me.get("duration_ms", -1)), 600)
	var units: Array = me.get("units", [])
	eq(units.size(), 1)
	eq(str(units[0].get("unit", "")), "shield")
	eq(bool(units[0].get("down", true)), false)


func test_swap_both_move_and_swap_at_0_6s() -> void:
	# F04
	var sim := make_sim()
	sim.drain_events()
	sim.apply_command({"type": "select_unit", "unit": "shield"})
	sim.drain_events()
	check(sim.apply_command({"type": "move_to", "slot": "mid_back"}), "点枪手格应发起交换")
	var snap := sim.get_snapshot()
	eq(snap.points, 1)
	eq(bool(snap.unit_by_id("shield").get("moving", false)), true)
	eq(bool(snap.unit_by_id("gunner").get("moving", false)), true)
	eq(str(snap.unit_by_id("shield").get("move_to", "")), "mid_back")
	eq(str(snap.unit_by_id("gunner").get("move_to", "")), "mid_front")
	var ev := sim.drain_events()
	var ms := find_event(ev, "move_start")
	eq(bool(ms.get("swap", false)), true)
	eq(str(ms.get("swap_with", "")), "gunner")
	eq(str(ms.get("unit", "")), "shield")
	eq(str(ms.get("to", "")), "mid_back")
	step_collect(sim, 35)
	eq(str(sim.state.unit_by_id("shield").slot_id), "mid_front")
	eq(str(sim.state.unit_by_id("gunner").slot_id), "mid_back")
	var ev36 := step_collect(sim, 1)
	snap = sim.get_snapshot()
	eq(str(snap.unit_by_id("shield").get("slot", "")), "mid_back")
	eq(str(snap.unit_by_id("gunner").get("slot", "")), "mid_front")
	eq(snap.unit_by_id("shield").get("moving", true), false)
	eq(snap.unit_by_id("gunner").get("moving", true), false)
	eq(int(sim.state.total_moves), 1)
	var me := find_event(ev36, "move_end")
	eq(bool(me.get("cancelled", true)), false)
	eq((me.get("units", []) as Array).size(), 2)


func test_zero_points_still_selectable_but_no_legal_targets() -> void:
	# F05
	var sim := make_sim()
	sim.drain_events()
	sim.state.points = 0
	check(sim.apply_command({"type": "select_unit", "unit": "shield"}), "0 点仍可选人查看")
	var snap := sim.get_snapshot()
	eq(snap.selected_unit, "shield")
	eq(snap.valid_targets.size(), 0, "0 点时目标不亮")
	eq(snap.candidate_target_count, 5)
	var ev := sim.drain_events()
	var sel := find_event(ev, "unit_selected")
	eq(bool(sel.get("has_legal_targets", true)), false)
	check(not sim.apply_command({"type": "move_to", "slot": "top_front"}), "0 点不能移动")
	ev = sim.drain_events()
	var rej := find_event(ev, "move_rejected")
	eq(str(rej.get("reason", "")), "no_points")
	eq(sim.state.points, 0)
	eq(sim.state.pending_move, null)
	eq(sim.get_snapshot().selected_unit, "shield", "被拒后仍保持选中")
	eq(str(sim.state.unit_by_id("shield").slot_id), "mid_front")


func test_cancel_and_no_cancel_after_move_start() -> void:
	# F07
	var sim := make_sim()
	sim.drain_events()
	sim.apply_command({"type": "select_unit", "unit": "shield"})
	sim.drain_events()
	check(sim.apply_command({"type": "cancel_selection"}), "取消选中")
	eq(sim.get_snapshot().selected_unit, "")
	eq(sim.state.points, 2)
	var ev := sim.drain_events()
	var sc := find_event(ev, "selection_cancelled")
	eq(str(sc.get("unit", "")), "shield")
	eq(bool(sc.get("has_legal_targets", false)), true)
	# 点自己的格子 = 取消（不扣点）
	sim.apply_command({"type": "select_unit", "unit": "shield"})
	sim.drain_events()
	check(sim.apply_command({"type": "move_to", "slot": "mid_front"}), "点自己格子=取消")
	eq(sim.get_snapshot().selected_unit, "")
	eq(sim.state.points, 2)
	eq(sim.state.pending_move, null)
	# 开始移动后不能取消、不返还
	sim.apply_command({"type": "select_unit", "unit": "shield"})
	sim.apply_command({"type": "move_to", "slot": "top_front"})
	sim.drain_events()
	check(not sim.apply_command({"type": "cancel_selection"}), "移动开始后没有选中可取消")
	eq(sim.state.points, 1)
	check(sim.state.pending_move != null, "移动仍在途")
	eq(int(sim.state.pending_move.end_tick), 36)
	# 再走 36 tick，move_end 不会因为取消而提前
	var ev_after := step_collect(sim, 36)
	eq(count_event(ev_after, "move_end"), 1)
	eq(str(sim.state.unit_by_id("shield").slot_id), "top_front")


func test_moving_rejects_new_commands() -> void:
	var sim := make_sim()
	sim.drain_events()
	sim.apply_command({"type": "select_unit", "unit": "shield"})
	sim.apply_command({"type": "move_to", "slot": "top_front"})
	sim.drain_events()
	check(not sim.apply_command({"type": "select_unit", "unit": "gunner"}), "移动中不能再选人")
	var ev := sim.drain_events()
	eq(str(find_event(ev, "move_rejected").get("reason", "")), "moving")
	check(not sim.apply_command({"type": "move_to", "slot": "top_back"}), "移动中不能再下令")
	ev = sim.drain_events()
	eq(str(find_event(ev, "move_rejected").get("reason", "")), "moving")
	check(not sim.apply_command({"type": "select_unit", "unit": "sheild"}), "移动中不存在的单位也拒绝")
	ev = sim.drain_events()
	eq(str(find_event(ev, "move_rejected").get("reason", "")), "moving")
	eq(sim.state.points, 1, "被拒不扣点")


func test_no_selection_move_rejected_and_bad_slot() -> void:
	var sim := make_sim()
	sim.drain_events()
	check(not sim.apply_command({"type": "move_to", "slot": "top_front"}), "没选人不能移动")
	eq(str(find_event(sim.drain_events(), "move_rejected").get("reason", "")), "invalid_target")
	check(not sim.apply_command({"type": "select_unit", "unit": "sheild"}), "不存在的单位不能选")
	eq(str(find_event(sim.drain_events(), "move_rejected").get("reason", "")), "invalid_target")
	sim.apply_command({"type": "select_unit", "unit": "shield"})
	sim.drain_events()
	check(not sim.apply_command({"type": "move_to", "slot": "not_a_slot"}), "不存在的格非法")
	eq(str(find_event(sim.drain_events(), "move_rejected").get("reason", "")), "invalid_target")
	eq(sim.get_snapshot().selected_unit, "shield", "非法目标后仍保持选中")
	eq(sim.state.points, 2)


func test_moving_cannot_attack_but_lands_then_attacks_next_tick() -> void:
	# 把枪手从 mid_back 换到 top_front（上路有射程内敌人）：0.6s 内不能攻击，落地下一 tick 才开始。
	var sim := make_sim()
	sim.drain_events()
	sim.state.enemies.clear()
	var e := _add_enemy(sim, "walker", "top", 100, 9999, 1)
	e.attack_cd = 9999
	sim.apply_command({"type": "select_unit", "unit": "gunner"})
	sim.apply_command({"type": "move_to", "slot": "top_front"})
	sim.drain_events()
	var ev: Array = []
	for i in range(36):
		sim.step_tick()
		ev.append_array(sim.drain_events())
	eq(count_event(ev, "attack_resolved"), 0, "移动中的 36 tick 不能出手")
	eq(str(sim.state.unit_by_id("gunner").slot_id), "top_front")
	# 第 37 tick（落位后第一 tick）：枪手已有目标且冷却为 0 → 出手
	var ev37 := step_collect(sim, 1)
	var hit := find_event(ev37, "attack_resolved")
	eq(str(hit.get("attacker", "")), "gunner")
	eq(str(hit.get("target", "")), "x1")
	eq(int(hit.get("damage", -1)), 18)


func test_moving_unit_can_be_hit_and_dies_landing_cancelled() -> void:
	# F08：移动中仍按出发格被打；途中 HP 归零 → 倒地、落位取消。
	var sim := make_sim()
	sim.drain_events()
	sim.state.enemies.clear()
	var e := _add_enemy(sim, "walker", "mid", 0, 9999, 2)
	sim.state.unit_by_id("shield").hp = 8
	sim.state.unit_by_id("shield").attack_cd = 9999
	sim.state.unit_by_id("gunner").attack_cd = 9999
	sim.apply_command({"type": "select_unit", "unit": "shield"})
	sim.apply_command({"type": "move_to", "slot": "top_front"})
	sim.drain_events()
	e.attack_cd = 10
	var ev: Array = []
	for i in range(10):
		sim.step_tick()
		ev.append_array(sim.drain_events())
	eq(sim.state.tick, 10)
	eq(sim.state.unit_by_id("shield").alive, false)
	eq(sim.state.pending_move, null, "倒地 → 换位取消")
	eq(str(sim.state.unit_by_id("shield").slot_id), "mid_front", "未落位，仍在出发格")
	check(count_event(ev, "unit_down") == 1, "应记 unit_down")
	var me := find_event(ev, "move_end")
	eq(bool(me.get("cancelled", false)), true)
	eq(int(me.get("duration_ms", -1)), 167)
	var u0: Dictionary = (me.get("units", []) as Array)[0]
	eq(bool(u0.get("down", false)), true)
	eq(int(u0.get("hp", -1)), 0)
	# 之后走到 36 tick 也不会偷偷落位
	step_collect(sim, 26)
	eq(str(sim.state.unit_by_id("shield").slot_id), "mid_front")


func test_swap_death_cancels_both() -> void:
	var sim := make_sim()
	sim.drain_events()
	sim.state.enemies.clear()
	var e := _add_enemy(sim, "walker", "mid", 0, 9999, 3)
	sim.state.unit_by_id("shield").hp = 8
	sim.state.unit_by_id("shield").attack_cd = 9999
	sim.state.unit_by_id("gunner").attack_cd = 9999
	sim.apply_command({"type": "select_unit", "unit": "shield"})
	sim.apply_command({"type": "move_to", "slot": "mid_back"})
	sim.drain_events()
	e.attack_cd = 5
	var ev: Array = []
	for i in range(5):
		sim.step_tick()
		ev.append_array(sim.drain_events())
	eq(sim.state.unit_by_id("shield").alive, false)
	eq(sim.state.pending_move, null)
	eq(str(sim.state.unit_by_id("shield").slot_id), "mid_front")
	eq(str(sim.state.unit_by_id("gunner").slot_id), "mid_back", "交换取消，枪手留原格")
	var me := find_event(ev, "move_end")
	eq(bool(me.get("cancelled", false)), true)
	eq((me.get("units", []) as Array).size(), 2)


func test_one_unit_down_leaves_five_empty_targets() -> void:
	var sim := make_sim()
	sim.drain_events()
	sim.state.unit_by_id("gunner").alive = false
	sim.apply_command({"type": "select_unit", "unit": "shield"})
	var snap := sim.get_snapshot()
	eq(snap.candidate_target_count, 5)
	eq(snap.valid_targets.size(), 5)
	check(snap.valid_targets.has("mid_back"), "倒下队友的格子变成空位")
	for s in snap.valid_targets:
		check(snap.unit_at_slot(s).is_empty(), "1 人倒下时 5 个目标全是空位")
	# 走到原 gunner 格子是普通移动、不是交换
	sim.apply_command({"type": "move_to", "slot": "mid_back"})
	var ms := find_event(sim.drain_events(), "move_start")
	eq(bool(ms.get("swap", true)), false)
	eq(ms.get("swap_with", "x"), null)
	step_collect(sim, 36)
	eq(str(sim.state.unit_by_id("shield").slot_id), "mid_back")
