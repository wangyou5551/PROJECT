extends "res://tests/m0_test_case.gd"

## 可选 A/B：preview2 / preview3 / regen8 / regen15 / 2lane。
## 变体只作用于标准局；1 点题 P 固定基线 3 路 / 3 秒 / 15 秒。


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


func test_preview2_shifts_preview_only() -> void:
	var cfg := M0Config.load_variant("preview2")
	eq(cfg.preview_ticks, 120)
	eq(cfg.regen_ticks, 900)
	eq(cfg.gap_ticks, 240)
	var sim := BattleSim.new(cfg, 7)
	sim.drain_events()
	for i in range(359):
		sim.step_tick()
		sim.drain_events()
	eq(sim.state.tick, 359)
	check(sim.get_snapshot().preview.is_empty(), "preview2：t=5.983 还没出预告")
	sim.step_tick()
	var ev := sim.drain_events()
	eq(sim.state.tick, 360)
	var pv := find_event(ev, "preview_shown")
	eq(int(pv.get("t_ms", -1)), 6000, "preview2：W1 预告在 t=6.0 出现")
	eq(int(pv.get("arrival_t_ms", -1)), 8000, "接敌时刻仍是 t=8.0")
	check(not sim.get_snapshot().preview.is_empty())
	# 继续到 W1 清场 → W2 预告：T+6（T=12.3s → 18.3s）
	var ev_next := _advance_until(sim, "wave_clear", "W1")
	check(not find_event(ev_next, "wave_clear").is_empty(), "W1 应清场")
	_advance_until(sim, "wave_start", "W2")
	var ev_w2 := _advance_until(sim, "preview_shown", "W2")
	var pv2 := find_event(ev_w2, "preview_shown")
	check(not pv2.is_empty(), "应出现 W2 预告")
	eq(int(pv2.get("t_ms", -1)), 18300, "preview2：W2 预告在 T+6=18.3s")
	eq(int(pv2.get("arrival_t_ms", -1)), 20300, "W2 接敌时刻不变")


func test_regen8_regen_at_8_seconds() -> void:
	var cfg := M0Config.load_variant("regen8")
	eq(cfg.regen_ticks, 480)
	eq(cfg.preview_ticks, 180)
	var sim := BattleSim.new(cfg, 7)
	sim.drain_events()
	for i in range(479):
		sim.step_tick()
		sim.drain_events()
	eq(sim.state.tick, 479)
	eq(sim.state.points, 2, "regen8：t<8s 仍 2 点")
	sim.step_tick()
	sim.drain_events()
	eq(sim.state.tick, 480)
	eq(sim.state.points, 3, "regen8：t=8.0 应 +1 到 3")
	# 满点不再涨；再等一个 8 秒节拍仍 3
	for i in range(480):
		sim.step_tick()
		sim.drain_events()
	eq(sim.state.points, 3, "满 3 不再涨")
	eq(sim.get_snapshot().at_point_cap, true)
	eq(sim.get_snapshot().next_point_in_sec, -1.0)


func test_baseline_regen15_still_15_seconds() -> void:
	var sim := make_sim()
	sim.drain_events()
	for i in range(899):
		sim.step_tick()
		sim.drain_events()
	eq(sim.state.points, 2)
	sim.step_tick()
	sim.drain_events()
	eq(sim.state.points, 3, "基线/15s：t=15.0 才 +1")
	eq(sim.state.tick, 900)


func test_2lane_standard_flow_and_initial_placement() -> void:
	var cfg := M0Config.load_variant("2lane")
	check(cfg.is_valid(), str(cfg.errors))
	eq(cfg.wave_ids, ["W1", "W2"])
	check(not cfg.wave_specs.has("P"), "2lane 不含 1 点题 P")
	eq(cfg.slot_ids.size(), 4)
	eq(str(cfg.initial_units.get("shield", "")), "top_front")
	eq(str(cfg.initial_units.get("gunner", "")), "top_back")
	var sim := BattleSim.new(cfg, 7)
	var init_ev := sim.drain_events()
	var ws := find_event(init_ev, "wave_start")
	eq(str(ws.get("unit_positions", {}).get("shield", "")), "top_front")
	eq(str(ws.get("unit_positions", {}).get("gunner", "")), "top_back")
	# W1 走上路：3 只行尸
	var spawns: Array = all_of(init_ev, "enemy_spawn")
	eq(spawns.size(), 3)
	for e in spawns:
		eq(str(e.get("lane", "")), "top")
		eq(str(e.get("type", "")), "walker")
	# W1 预告（上路），W1 清场；W2 预告上跑尸、下行尸（只有 2 条车道）
	var ev1 := _advance_until(sim, "preview_shown", "W1")
	var pv1 := find_event(ev1, "preview_shown")
	var lanes1: Array = pv1.get("lanes", [])
	eq(lanes1.size(), 2)
	eq(str(lanes1[0].get("lane", "")), "top")
	eq(str(lanes1[0].get("content", [])[0].get("type", "")), "walker")
	eq(int(lanes1[0].get("content", [])[0].get("count", 0)), 3)
	var ev2 := _advance_until(sim, "wave_clear", "W1")
	check(not find_event(ev2, "wave_clear").is_empty(), "2lane W1 应清场")
	var ev3 := _advance_until(sim, "preview_shown", "W2")
	var pv2 := find_event(ev3, "preview_shown")
	var lanes2: Array = pv2.get("lanes", [])
	eq(lanes2.size(), 2)
	eq(str(lanes2[0].get("lane", "")), "top")
	eq(str(lanes2[0].get("content", [])[0].get("type", "")), "runner")
	eq(int(lanes2[0].get("content", [])[0].get("count", 0)), 2)
	eq(str(lanes2[1].get("lane", "")), "bottom")
	eq(str(lanes2[1].get("content", [])[0].get("type", "")), "walker")
	eq(int(lanes2[1].get("content", [])[0].get("count", 0)), 2)
	# 不操作打完：上路顶住（盾卫前、枪手后），下路 2 行尸漏过 → 车 20 → 清场胜
	var guard := 0
	while not sim.is_over() and guard < 3000:
		sim.step_tick()
		sim.drain_events()
		guard += 1
	check(sim.is_over(), "2lane 应打完")
	eq(str(sim.state.run_result.get("result", "")), "win")
	eq(str(sim.state.run_result.get("reason", "")), "clear")
	eq(int(sim.state.run_result.get("car_hp", -1)), 20)
	eq(int(sim.state.run_result.get("total_ms", -1)), 25800)
	eq(int(sim.state.run_result.get("leaks", -1)), 2)


func test_preset_ignores_ab_variants() -> void:
	# 1 点题固定 3 路、3 秒预告、15 秒回点、1 点。变体选择不会改变 P。
	var c := M0Config.load_variant("preset")
	eq(c.layout_id, "3lane")
	eq(c.preview_ticks, 180)
	eq(c.regen_ticks, 900)
	eq(c.start_points, 1)
	eq(c.slot_ids.size(), 6)
	var sim := BattleSim.new(c, 7)
	var snap := sim.get_snapshot()
	eq(snap.wave_id, "P")
	eq(snap.points, 1)



func test_point_countdown_values_from_regen_ticks() -> void:
	# F06：下一点倒计时应从 cfg.regen_ticks 预算来，而不是只测满点 -1。
	var sim := make_sim()
	sim.drain_events()
	approx(sim.get_snapshot().next_point_in_sec, 15.0, 0.001, "开局下一点 15 秒")
	sim.step_tick(); sim.drain_events()
	approx(sim.get_snapshot().next_point_in_sec, 14.9833, 0.002)
	for i in range(298):
		sim.step_tick(); sim.drain_events()
	eq(sim.state.tick, 299)
	approx(sim.get_snapshot().next_point_in_sec, (900.0 - 299.0) / 60.0, 0.002)
	for i in range(600):
		sim.step_tick(); sim.drain_events()
	eq(sim.state.tick, 899)
	approx(sim.get_snapshot().next_point_in_sec, 1.0 / 60.0, 0.002)
	sim.step_tick(); sim.drain_events()
	eq(sim.state.tick, 900)
	eq(sim.state.points, 3)
	eq(sim.get_snapshot().at_point_cap, true)
	eq(sim.get_snapshot().next_point_in_sec, -1.0, "满点后不显示倒计时")
