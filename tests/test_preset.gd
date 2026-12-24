extends "res://tests/m0_test_case.gd"

## P — 1 点预设题：开局、3 秒预告、三种结局（救上 20 / 救下 10 / 不花点车毁）。


func _lane_entry(lanes: Array, lane_id: String) -> Dictionary:
	for l in lanes:
		if str(l.get("lane", "")) == lane_id:
			return l
	return {}


func test_preset_initial_state_and_preview_at_0() -> void:
	var cfg := M0Config.load_variant("preset")
	check(cfg.is_valid(), str(cfg.errors))
	eq(cfg.run_type, "preset")
	eq(cfg.wave_ids, ["P"])
	var sim := BattleSim.new(cfg, 7)
	var init_ev := sim.drain_events()
	eq(count_event(init_ev, "wave_start"), 1)
	eq(str(find_event(init_ev, "wave_start").get("wave_id", "")), "P")
	eq(int(find_event(init_ev, "wave_start").get("points", -1)), 1)
	eq(count_event(init_ev, "enemy_spawn"), 4)
	var pv := find_event(init_ev, "preview_shown")
	check(not pv.is_empty(), "P 应在 t=0 立刻出 3 秒预告")
	eq(int(pv.get("t_ms", -1)), 0)
	eq(int(pv.get("arrival_t_ms", -1)), 3000)
	var snap := sim.get_snapshot()
	eq(snap.points, 1, "P 开局 1 点")
	eq(snap.points_max, 3)
	eq(snap.car_hp, 40)
	eq(snap.car_max_hp, 40)
	eq(snap.wave_id, "P")
	eq(snap.wave_label, "1 点题")
	eq(snap.wave_total, 1)
	eq(snap.run_type, "preset")
	eq(snap.phase, M0Types.Phase.RUNNING)
	eq(snap.run_type, "preset")
	eq(str(snap.unit_by_id("shield").get("slot", "")), "mid_front")
	eq(str(snap.unit_by_id("gunner").get("slot", "")), "mid_back")
	eq(int(snap.unit_by_id("shield").get("hp", 0)), 160)
	eq(int(snap.unit_by_id("gunner").get("hp", 0)), 85)
	eq(snap.enemies.size(), 4)
	var top_n := 0
	var bot_n := 0
	for e in snap.enemies:
		if str(e.get("lane", "")) == "top":
			top_n += 1
			eq(str(e.get("type", "")), "runner")
			eq(int(e.get("x_units", 0)), 360, "跑尸预置在 3 格")
		elif str(e.get("lane", "")) == "bottom":
			bot_n += 1
			eq(str(e.get("type", "")), "walker")
			eq(int(e.get("x_units", 0)), 180, "行尸预置在 1.5 格")
	eq(top_n, 2); eq(bot_n, 2)
	check(not snap.preview.is_empty(), "t=0 快照应显示预告")
	eq(str(snap.preview.get("wave_id", "")), "P")
	approx(float(snap.preview.get("remaining_sec", 0.0)), 3.0)
	eq(int(snap.preview.get("countdown_number", 0)), 3)
	var lanes: Array = pv.get("lanes", [])
	eq((_lane_entry(lanes, "mid").get("content", []) as Array).size(), 0)
	eq(str(_lane_entry(lanes, "top").get("content", [])[0].get("type", "")), "runner")
	eq(int(_lane_entry(lanes, "top").get("content", [])[0].get("count", 0)), 2)
	eq(str(_lane_entry(lanes, "bottom").get("content", [])[0].get("type", "")), "walker")
	eq(int(_lane_entry(lanes, "bottom").get("content", [])[0].get("count", 0)), 2)


func test_preset_arrival_at_3s_and_no_move_car_destroyed() -> void:
	var sim := make_sim("preset")
	sim.drain_events()
	# tick 179 还没到线；tick 180 同时到
	for i in range(179):
		sim.step_tick()
		sim.drain_events()
	eq(sim.state.tick, 179)
	for e in sim.get_snapshot().enemies:
		check(int(e.get("x_units", 0)) > 0, "t=2.983 还没到前排线")
	sim.step_tick()
	sim.drain_events()
	eq(sim.state.tick, 180)
	var snap180 := sim.get_snapshot()
	eq(snap180.enemies.size(), 4)
	for e in snap180.enemies:
		eq(int(e.get("x_units", -1)), 0, "t=3.0 两路同时接敌")
	check(snap180.preview.is_empty(), "接敌后预告消失")
	# 不操作：跑尸 2s 后撞车（t=5.0、两下 15 → car 10），行尸 4s 后（t=7.0 → 0）
	for i in range(120):
		sim.step_tick()
		sim.drain_events()
	eq(sim.state.tick, 300)
	eq(sim.state.car_hp, 10, "t=5.0：跑尸撞完，车 10")
	eq(sim.state.leaks, 2)
	check(not sim.is_over(), "此时还没输")
	var ev: Array = []
	for i in range(200):
		if sim.is_over():
			break
		sim.step_tick()
		ev.append_array(sim.drain_events())
	check(sim.is_over(), "不花点应车毁")
	eq(sim.state.phase, M0Types.Phase.LOST)
	eq(str(sim.state.run_result.get("result", "")), "lose")
	eq(str(sim.state.run_result.get("reason", "")), "car_destroyed")
	eq(int(sim.state.run_result.get("total_ms", -1)), 7000)
	eq(int(sim.state.run_result.get("leaks", -1)), 4)
	eq(int(sim.state.run_result.get("total_moves", -1)), 0)
	eq(count_event(ev, "wave_clear"), 0)
	eq(count_event(ev, "car_hit"), 2, "tick301 之后的两次撞车来自 2 只行尸；加上跑尸共 4 次，见 leaks")
	eq(sim.state.leaks, 4)


func _play_preset_one_move(slot: String) -> Dictionary:
	var sim := make_sim("preset")
	sim.drain_events()
	check(sim.apply_command({"type": "select_unit", "unit": "shield"}), "select shield")
	check(sim.apply_command({"type": "move_to", "slot": slot}), "move shield -> " + slot)
	sim.drain_events()
	eq(sim.state.points, 0, "1 点题开局仅 1 点，花完为 0")
	var ev: Array = []
	for i in range(1500):
		if sim.is_over():
			break
		sim.step_tick()
		ev.append_array(sim.drain_events())
	check(sim.is_over(), "P 应结束")
	eq(sim.state.phase, M0Types.Phase.WON)
	var rr: Dictionary = sim.state.run_result
	eq(str(rr.get("result", "")), "win")
	eq(str(rr.get("reason", "")), "clear")
	eq(int(rr.get("total_moves", -1)), 1)
	eq(int(rr.get("leaks", -1)), 2)
	return rr


func test_preset_save_top_leaves_car_20() -> void:
	var rr := _play_preset_one_move("top_front")
	eq(int(rr.get("car_hp", -1)), 20, "救上路 → 车 20")
	eq(int(rr.get("total_ms", -1)), 10500)
	eq(int(rr.get("units_hp", {}).get("shield", -1)), 94)
	eq(int(rr.get("units_hp", {}).get("gunner", -1)), 85)


func test_preset_save_bottom_leaves_car_10() -> void:
	var rr := _play_preset_one_move("bottom_front")
	eq(int(rr.get("car_hp", -1)), 10, "救下路 → 车 10")
	eq(int(rr.get("total_ms", -1)), 13500)
	eq(int(rr.get("units_hp", {}).get("shield", -1)), 72)
	eq(int(rr.get("units_hp", {}).get("gunner", -1)), 85)


func test_preset_one_point_is_exactly_one_action() -> void:
	# P 开局 1 点：做一次换位后 0 点，不能再来一次；且「选人 + 点目标」只有一步。
	var sim := make_sim("preset")
	sim.drain_events()
	sim.apply_command({"type": "select_unit", "unit": "shield"})
	sim.apply_command({"type": "move_to", "slot": "top_front"})
	sim.drain_events()
	eq(sim.state.points, 0)
	while sim.state.pending_move != null:
		sim.step_tick(); sim.drain_events()
	sim.apply_command({"type": "select_unit", "unit": "gunner"})
	sim.drain_events()
	eq(sim.get_snapshot().valid_targets.size(), 0, "0 点时目标不亮")
	check(not sim.apply_command({"type": "move_to", "slot": "bottom_front"}), "0 点不能再换")
	var ev := sim.drain_events()
	eq(str(find_event(ev, "move_rejected").get("reason", "")), "no_points")



func test_preset_car_destroyed_mid_move_emits_cancelled_move_end() -> void:
	# 回归：车毁判负时若还有在途移动，必须补一条 cancelled move_end，遥测不断链。
	var sim := make_sim("preset")
	sim.drain_events()
	for i in range(400):
		sim.step_tick()
		sim.drain_events()
	eq(sim.state.tick, 400)
	eq(sim.state.car_hp, 10, "t=6.667 时车还剩 10（行尸 7.0 才撞）")
	check(sim.apply_command({"type": "select_unit", "unit": "shield"}), "select shield")
	check(sim.apply_command({"type": "move_to", "slot": "top_front"}), "move -> top_front")
	var ev := sim.drain_events()
	check(not find_event(ev, "move_start").is_empty(), "move_start 应已记")
	check(sim.state.pending_move != null, "移动在途：400+36=436 > 车毁 420")
	for i in range(60):
		if sim.is_over():
			break
		sim.step_tick()
		ev.append_array(sim.drain_events())
	check(sim.is_over(), "车毁判负")
	eq(str(sim.state.run_result.get("reason", "")), "car_destroyed")
	eq(sim.state.tick, 420, "t=7.0 车归零立即判负")
	var me := find_event(ev, "move_end")
	check(not me.is_empty(), "车毁终局也应补 move_end")
	if not me.is_empty():
		eq(bool(me.get("cancelled", false)), true)
		eq(int(me.get("duration_ms", -1)), 333, "tick400→420 = 333ms")
		var us: Array = me.get("units", [])
		eq(us.size(), 1)
		eq(bool(us[0].get("down", true)), false, "没有人倒地，是终局取消")
	eq(count_event(ev, "move_end"), 1, "只补一条 cancelled move_end")
	var i_me := -1
	var i_re := -1
	for i in range(ev.size()):
		if str(ev[i].get("event", "")) == "move_end":
			i_me = i
		if str(ev[i].get("event", "")) == "run_end":
			i_re = i
	check(i_me >= 0 and i_re > i_me, "move_end 应在 run_end 之前")
	eq(int(sim.state.run_result.get("total_moves", -1)), 1)
	eq(int(sim.state.run_result.get("leaks", -1)), 4)
