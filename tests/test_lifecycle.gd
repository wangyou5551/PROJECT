extends "res://tests/m0_test_case.gd"

## S10 暂停与生命周期（F16/F17）。


func test_pause_freezes_all_timers_and_blocks_commands() -> void:
	var logger := new_temp_logger("pause")
	var sess := BattleSession.new(make_cfg("base"), logger, base_meta())
	sess.start()
	sess.advance_ticks(300)  # tick 300 = t=5.0，W1 预告刚出现
	eq(sess.get_snapshot().tick, 300)
	var before := sess.get_snapshot()
	eq(before.points, 2)
	eq(before.car_hp, 40)
	check(not before.preview.is_empty(), "暂停前应处于预告期")
	approx(before.next_point_in_sec, 10.0, 0.001, "tick300 → 下一点还在 10.0s")
	sess.pause()
	check(sess.paused, "paused flag")
	# 大 delta / 显式 tick 都不能推进
	sess.advance(10.0)
	sess.advance_ticks(500)
	var after := sess.get_snapshot()
	eq(after.tick, before.tick, "暂停后 tick 不前进")
	eq(after.time_ms, before.time_ms)
	eq(after.points, before.points)
	eq(after.car_hp, before.car_hp)
	eq(after.enemies.size(), before.enemies.size())
	approx(float(after.preview.get("remaining_sec", -1.0)), float(before.preview.get("remaining_sec", -2.0)), 0.00001, "预告倒计时冻结")
	approx(after.next_point_in_sec, before.next_point_in_sec, 0.00001, "回点倒计时冻结")
	for i in range(after.units.size()):
		eq(after.units[i].get("hp", -1), before.units[i].get("hp", -2), "单位 HP 不变")
		eq(after.units[i].get("attack_cd", -1), before.units[i].get("attack_cd", -2), "攻击冷却不变")
	for i in range(after.enemies.size()):
		eq(after.enemies[i].get("x_units", -1), before.enemies[i].get("x_units", -2), "敌人位置不变")
	# 暂停中不能选人 / 移动 / 取消
	check(not sess.dispatch({"type": "select_unit", "unit": "shield"}), "暂停不能选人")
	check(not sess.dispatch({"type": "move_to", "slot": "top_front"}), "暂停不能移动")
	check(not sess.dispatch({"type": "cancel_selection"}), "暂停不能取消")
	eq(sess.get_snapshot().selected_unit, "", "没有进入选中状态")
	# 继续后从原时刻接着走
	sess.resume()
	sess.advance(1.0 / 60.0)
	eq(sess.get_snapshot().tick, 301, "继续后只前进 1 tick，不补帧")
	eq(sess.get_snapshot().preview.size() > 0, true)
	approx(sess.get_snapshot().next_point_in_sec, (900.0 - 301.0) / 60.0, 0.002, "继续后回点倒计时接着走")
	cleanup_logger(logger)


func test_background_autopause_no_catchup_and_no_auto_resume() -> void:
	var logger := new_temp_logger("bgpause")
	var sess := BattleSession.new(make_cfg("base"), logger, base_meta())
	sess.start()
	sess.advance_ticks(300)
	var lc := Lifecycle.new()
	var got_pause := [false]
	lc.auto_pause_requested.connect(func():
		got_pause[0] = true
		sess.pause()
	)
	# 切后台 / 来电 == 应用暂停 / 桌面失焦
	check(lc.handle_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT), "FOCUS_OUT 应被处理")
	check(got_pause[0], "收到自动暂停请求")
	check(sess.paused, "应自动进入暂停")
	eq(sess.get_snapshot().tick, 300)
	# 离开 10 秒：不推进、不补帧
	sess.advance(10.0)
	eq(sess.get_snapshot().tick, 300, "后台期间不推进")
	check(lc.handle_notification(Node.NOTIFICATION_APPLICATION_PAUSED), "APPLICATION_PAUSED 应被处理")
	eq(sess.get_snapshot().tick, 300)
	# 回前台：任何通知都不自动恢复（要玩家点继续）
	check(not lc.handle_notification(Node.NOTIFICATION_APPLICATION_RESUMED), "RESUMED 不自动恢复")
	check(sess.paused, "回前台仍停在暂停层")
	# 继续后：累加器是干净的，只走一个 tick
	sess.resume()
	sess.advance(1.0 / 60.0)
	eq(sess.get_snapshot().tick, 301, "resume 后不补帧不跳时间")
	# 桌面焦点离开也自动暂停
	sess.advance_ticks(10)
	var tick_before := sess.get_snapshot().tick
	check(lc.handle_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT), "桌面失焦应被处理")
	check(sess.paused, "桌面失焦 → 自动暂停")
	sess.advance(5.0)
	eq(sess.get_snapshot().tick, tick_before)
	lc.free()
	cleanup_logger(logger)


func test_accumulator_is_cleared_on_pause_resume() -> void:
	var logger := new_temp_logger("acc")
	var sess := BattleSession.new(make_cfg("base"), logger, base_meta())
	sess.start()
	sess.advance(0.01)  # 不足 1 tick，先攒着
	eq(sess.get_snapshot().tick, 0)
	sess.pause()
	sess.resume()
	sess.advance(0.01)  # 若旧累加器还在，0.01+0.01≈0.02 会出 1 tick；清掉后不该出
	eq(sess.get_snapshot().tick, 0, "暂停/继续清零累加器，不把零头带过去")
	sess.advance(0.01)  # 0.01 + 0.01 = 0.02 → 跨过 1/60 秒，tick 1
	eq(sess.get_snapshot().tick, 1)
	cleanup_logger(logger)


func test_back_key_signal_and_no_auto_quit() -> void:
	var lc := Lifecycle.new()
	var got := [false]
	lc.back_requested.connect(func(): got[0] = true)
	check(lc.handle_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST), "GO_BACK 应被处理")
	check(got[0], "应发出 back_requested 信号给战场屏（由屏幕在暂停/继续间切换）")
	lc.free()
