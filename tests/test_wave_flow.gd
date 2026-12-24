extends "res://tests/m0_test_case.gd"

## S4 波次与预告 / 会话流程时序：W1 → 4s 空档 → W2 → 清场 1.5s。


func _advance_until(sim: BattleSim, stop_event: String, want_wave: String = "", max_ticks: int = 5000) -> Array:
	var out: Array = []
	for i in range(max_ticks):
		if sim.is_over():
			break
		sim.step_tick()
		var ev := sim.drain_events()
		out.append_array(ev)
		for e in ev:
			if str(e.get("event", "")) == stop_event:
				if want_wave == "" or str(e.get("wave_id", "")) == want_wave:
					return out
	return out


func _lane_entry(lanes: Array, lane_id: String) -> Dictionary:
	for l in lanes:
		if str(l.get("lane", "")) == lane_id:
			return l
	return {}


func test_w1_timeline_preview_arrival_clear_F11() -> void:
	var sim := make_sim()
	var init_ev := sim.drain_events()
	eq(count_event(init_ev, "wave_start"), 1)
	var ws := find_event(init_ev, "wave_start")
	eq(str(ws.get("wave_id", "")), "W1")
	eq(int(ws.get("t_ms", -1)), 0)
	eq(int(ws.get("points", -1)), 2)
	eq(str(ws.get("unit_positions", {}).get("shield", "")), "mid_front")
	eq(str(ws.get("unit_positions", {}).get("gunner", "")), "mid_back")
	eq(count_event(init_ev, "enemy_spawn"), 3)
	for e in all_of(init_ev, "enemy_spawn"):
		eq(str(e.get("type", "")), "walker")
		eq(str(e.get("lane", "")), "mid")
	var snap := sim.get_snapshot()
	eq(snap.enemies.size(), 3)
	for e in snap.enemies:
		eq(int(e.get("x_units", 0)), 480, "t=0 出怪口 = 4 格")
	check(snap.preview.is_empty(), "t=0 还没有预告")
	eq(snap.wave_label, "第 1/2 波")

	var ev: Array = []
	var clear_ev: Dictionary = {}
	var preview_ev: Dictionary = {}
	var saw_arrival := false
	for i in range(1, 600):
		sim.step_tick()
		var ee := sim.drain_events()
		ev.append_array(ee)
		if sim.state.tick == 299:
			check(sim.get_snapshot().preview.is_empty(), "t=4.983 还没到预告（最早接敌前 3 秒）")
		for e in ee:
			if str(e.get("event", "")) == "preview_shown":
				preview_ev = e
			if str(e.get("event", "")) == "wave_clear":
				clear_ev = e
		if sim.state.tick == 300:
			check(not sim.get_snapshot().preview.is_empty(), "tick 300 = t=5.0 出现预告")
		if sim.state.tick == 479:
			for e in sim.get_snapshot().enemies:
				check(int(e.get("x_units", 0)) > 0, "t=7.983 尚未接敌")
		if sim.state.tick == 480:
			for e in sim.get_snapshot().enemies:
				eq(int(e.get("x_units", -1)), 0, "t=8.0 全部到达前排线")
			saw_arrival = true
		if not clear_ev.is_empty():
			break
	check(saw_arrival, "应检查到 t=8.0 接敌")
	eq(int(preview_ev.get("t_ms", -1)), 5000)
	eq(str(preview_ev.get("wave_id", "")), "W1")
	approx(float(preview_ev.get("countdown_s", 0.0)), 3.0)
	var lanes: Array = preview_ev.get("lanes", [])
	eq(lanes.size(), 3)
	eq((_lane_entry(lanes, "top").get("content", []) as Array).size(), 0)
	var mid_content: Array = _lane_entry(lanes, "mid").get("content", [])
	eq(mid_content.size(), 1)
	eq(str(mid_content[0].get("type", "")), "walker")
	eq(int(mid_content[0].get("count", 0)), 3)
	eq((_lane_entry(lanes, "bottom").get("content", []) as Array).size(), 0)
	eq(int(clear_ev.get("t_ms", -1)), 8300)
	eq(str(clear_ev.get("wave_id", "")), "W1")
	eq(int(clear_ev.get("elapsed_ms", -1)), 8300)
	eq(int(clear_ev.get("car_hp", -1)), 40)
	eq(int(clear_ev.get("points", -1)), 2)
	eq(count_event(ev, "enemy_down"), 3)
	eq(count_event(ev, "car_hit"), 0)
	eq(count_event(ev, "unit_down"), 0)
	eq(sim.state.unit_by_id("shield").hp, 152)
	eq(sim.state.unit_by_id("gunner").hp, 85)
	eq(sim.state.phase, M0Types.Phase.GAP)
	approx(sim.get_snapshot().gap_remaining_sec, 4.0)


func test_w2_gap_preview_sync_arrival_F12() -> void:
	var sim := make_sim()
	sim.drain_events()
	var ev1 := _advance_until(sim, "wave_clear", "W1")
	var wc1 := find_event(ev1, "wave_clear")
	check(not wc1.is_empty(), "W1 应清场")
	check(sim.get_snapshot().preview.is_empty(), "W1 预告不残留")
	var ev2 := _advance_until(sim, "wave_start", "W2")
	var ws2 := find_event(ev2, "wave_start")
	check(not ws2.is_empty(), "应开始 W2")
	eq(int(ws2.get("t_ms", -1)), int(wc1.get("t_ms", 0)) + 4000, "W1 清场后 4 秒空档")
	eq(int(ws2.get("t_ms", -1)), 12300)
	eq(int(ws2.get("wave_index", -1)), 1)
	eq(int(ws2.get("points", -1)), 2)
	eq(sim.state.tick, 738)
	check(sim.get_snapshot().preview.is_empty(), "W2 开始当刻还没有预告")
	# W2 预告（T+5 = 17.3s）
	var ev3 := _advance_until(sim, "preview_shown", "W2")
	var pv := find_event(ev3, "preview_shown")
	eq(int(pv.get("t_ms", -1)), 17300)
	eq(int(pv.get("arrival_t_ms", -1)), 20300)
	check(not sim.get_snapshot().preview.is_empty(), "预告期间快照应有 preview")
	eq(str(sim.get_snapshot().preview.get("wave_id", "")), "W2")
	var lanes: Array = pv.get("lanes", [])
	var topc: Array = _lane_entry(lanes, "top").get("content", [])
	var midc: Array = _lane_entry(lanes, "mid").get("content", [])
	var botc: Array = _lane_entry(lanes, "bottom").get("content", [])
	eq(topc.size(), 1); eq(str(topc[0].get("type", "")), "runner"); eq(int(topc[0].get("count", 0)), 2)
	eq(midc.size(), 0)
	eq(botc.size(), 1); eq(str(botc[0].get("type", "")), "walker"); eq(int(botc[0].get("count", 0)), 2)
	eq(count_event(ev3, "preview_shown"), 1, "同一时间只显示一条预告")
	# 到 T+8 = 20.3s（tick 1218）：两路同时到前排线，差 ≤1 tick
	eq(sim.state.tick, 1038)
	while sim.state.tick < 1217:
		sim.step_tick()
		sim.drain_events()
	eq(sim.state.tick, 1217)
	var snap1217 := sim.get_snapshot()
	eq(snap1217.enemies.size(), 4)
	for e in snap1217.enemies:
		check(int(e.get("x_units", 0)) > 0, "tick1217 还在走近")
	sim.step_tick()
	sim.drain_events()
	var snap1218 := sim.get_snapshot()
	eq(snap1218.enemies.size(), 4)
	for e in snap1218.enemies:
		eq(int(e.get("x_units", -1)), 0, "tick1218 两路同时到前排线")
	check(snap1218.preview.is_empty(), "接敌后预告条消失")
	# 两路到达差 0 tick（≤1 秒）
	var top_x := -1
	var bot_x := -1
	for e in snap1218.enemies:
		if str(e.get("lane", "")) == "top": top_x = int(e.get("x_units", 0))
		if str(e.get("lane", "")) == "bottom": bot_x = int(e.get("x_units", 0))
	eq(top_x, 0); eq(bot_x, 0)


func test_points_not_reset_between_waves() -> void:
	# 实打实花掉 1 点（盾卫去上路）→ W1 仍清场 → W2 开始时不回满、不重置。
	var sim := make_sim()
	sim.drain_events()
	sim.apply_command({"type": "select_unit", "unit": "shield"})
	sim.apply_command({"type": "move_to", "slot": "top_front"})
	sim.drain_events()
	eq(sim.state.points, 1)
	var ev := _advance_until(sim, "wave_clear", "W1")
	check(not find_event(ev, "wave_clear").is_empty(), "W1 应清场（盾卫在上路）")
	var ev2 := _advance_until(sim, "wave_start", "W2")
	var ws2 := find_event(ev2, "wave_start")
	check(not ws2.is_empty(), "应开始 W2")
	eq(int(ws2.get("points", -1)), 1, "W2 开始换位点仍是 1（不重置）")
	eq(sim.state.points, 1)
	# 15 秒节拍仍连续：到 15s（tick 900）应 +1 到 2。
	while sim.state.tick < 900 and not sim.is_over():
		sim.step_tick()
		sim.drain_events()
	eq(sim.state.tick, 900)
	eq(sim.state.points, 2)


func test_w2_clear_settle_1_5s_and_restart_F13() -> void:
	# 在 W2 预告出现后：盾卫→上/前，枪手→上/后，放掉下路行尸（车 20）→ 清场 → 停 1.5s → 结算。
	var sim := make_sim()
	sim.drain_events()
	var ev: Array = _advance_until(sim, "preview_shown", "W2")
	check(not find_event(ev, "preview_shown").is_empty(), "应到 W2 预告")
	eq(sim.state.tick, 1038)
	eq(sim.state.points, 3, "15 秒回点应在 W2 前发生（2→3）")
	check(sim.apply_command({"type": "select_unit", "unit": "shield"}), "select shield")
	check(sim.apply_command({"type": "move_to", "slot": "top_front"}), "shield -> top_front")
	ev.append_array(sim.drain_events())
	while sim.state.pending_move != null and not sim.is_over():
		sim.step_tick()
		ev.append_array(sim.drain_events())
	check(sim.apply_command({"type": "select_unit", "unit": "gunner"}), "select gunner")
	check(sim.apply_command({"type": "move_to", "slot": "top_back"}), "gunner -> top_back")
	ev.append_array(sim.drain_events())
	while sim.state.pending_move != null and not sim.is_over():
		sim.step_tick()
		ev.append_array(sim.drain_events())
	eq(sim.state.points, 1, "两次换位后 3→1")
	eq(sim.state.total_moves, 2)
	# 打到赢
	var wc2: Dictionary = {}
	for i in range(2000):
		if sim.is_over():
			break
		sim.step_tick()
		var ee := sim.drain_events()
		ev.append_array(ee)
		for e in ee:
			if str(e.get("event", "")) == "wave_clear" and str(e.get("wave_id", "")) == "W2":
				wc2 = e
		if not wc2.is_empty() and sim.state.phase == M0Types.Phase.CLEAR_SETTLE:
			break
	check(not wc2.is_empty(), "W2 应清场")
	eq(int(wc2.get("t_ms", -1)), 24300)
	eq(int(wc2.get("car_hp", -1)), 20)
	eq(sim.state.phase, M0Types.Phase.CLEAR_SETTLE)
	var wc_tick := sim.state.tick
	eq(sim.state.settle_end_tick, wc_tick + 90)
	var snap_settle := sim.get_snapshot()
	eq(snap_settle.action_allowed, false, "清场 1.5 秒内不可操作")
	check(not sim.apply_command({"type": "select_unit", "unit": "shield"}), "清场期选人应被拒")
	# 停 89 tick 仍 CLEAR_SETTLE；第 90 tick 才结算
	for i in range(89):
		sim.step_tick()
		ev.append_array(sim.drain_events())
	eq(sim.state.tick, wc_tick + 89)
	eq(sim.state.phase, M0Types.Phase.CLEAR_SETTLE)
	check(not sim.is_over(), "89 tick 时还没结算")
	sim.step_tick()
	ev.append_array(sim.drain_events())
	eq(sim.state.phase, M0Types.Phase.WON)
	check(sim.is_over(), "应已结算")
	var re := find_event(ev, "run_end")
	check(not re.is_empty(), "应有 run_end")
	eq(str(re.get("result", "")), "win")
	eq(str(re.get("reason", "")), "clear")
	eq(int(re.get("total_ms", -1)), 25800)
	eq(int(re.get("total_moves", -1)), 2)
	eq(int(re.get("leaks", -1)), 2)
	eq(int(re.get("car_hp", -1)), 20)
	eq(int(re.get("units_hp", {}).get("shield", -1)), 140)
	eq(int(re.get("units_hp", {}).get("gunner", -1)), 85)
	eq(int(re.get("total_ms", 0)) - int(wc2.get("t_ms", 0)), 1500)
	approx(sim.get_snapshot().settle_remaining_sec, 0.0)
	eq(str(sim.get_snapshot().wave_label), "第 2/2 波")
	# 重来 = 新建 sim：一切回初始
	var sim2 := BattleSim.new(sim.cfg, 7)
	var s2 := sim2.get_snapshot()
	eq(s2.tick, 0)
	eq(s2.phase, M0Types.Phase.RUNNING)
	eq(s2.points, 2)
	eq(s2.car_hp, 40)
	eq(s2.wave_id, "W1")
	eq(str(s2.unit_by_id("shield").get("slot", "")), "mid_front")
	eq(str(s2.unit_by_id("gunner").get("slot", "")), "mid_back")
	eq(int(s2.unit_by_id("shield").get("hp", 0)), 160)
	eq(int(s2.unit_by_id("gunner").get("hp", 0)), 85)
	eq(s2.total_moves, 0)
	eq(s2.leaks, 0)


func test_w2_without_action_ends_car_destroyed() -> void:
	var sim := make_sim()
	sim.drain_events()
	var ev: Array = []
	for i in range(2000):
		if sim.is_over():
			break
		sim.step_tick()
		ev.append_array(sim.drain_events())
	check(sim.is_over(), "不操作应会输")
	eq(str(sim.state.run_result.get("reason", "")), "car_destroyed")
	eq(int(sim.state.run_result.get("total_ms", -1)), 24300)
	eq(int(sim.state.run_result.get("leaks", -1)), 4)
	eq(sim.state.phase, M0Types.Phase.LOST)
	eq(count_event(ev, "wave_clear"), 1, "只应清掉 W1")
