extends "res://tests/m0_test_case.gd"

## S9 遥测：JSONL 追加、必需事件/字段、preset_shown、导出、无 PII。


const EXPECTED_EVENTS := [
	"session_start", "wave_start", "preview_shown", "unit_selected", "selection_cancelled",
	"move_start", "move_end", "move_rejected", "enemy_spawn", "enemy_down", "unit_down",
	"car_hit", "wave_clear", "run_end", "preset_shown",
]

const FORBIDDEN_KEYS := ["phone", "email", "ip", "address", "imei", "android_id", "advertising_id", "location", "password"]


func _event_names(rows: Array) -> Array:
	var names_arr: Array = []
	for r in rows:
		names_arr.append(str(r.get("event", "")))
	return names_arr


func _rows_of(logger: TelemetryLogger) -> Array:
	return read_log_lines(logger)


func _find_rows(rows: Array, event_name: String) -> Array:
	var out: Array = []
	for r in rows:
		if str(r.get("event", "")) == event_name:
			out.append(r)
	return out


func _run_std_actions_session() -> Dictionary:
	var logger := new_temp_logger("std_actions")
	var sess := BattleSession.new(make_cfg("base"), logger, base_meta())
	sess.start()
	sess.dispatch({"type": "select_unit", "unit": "gunner"})
	sess.dispatch({"type": "cancel_selection"})
	sess.dispatch({"type": "select_unit", "unit": "shield"})
	sess.dispatch({"type": "move_to", "slot": "top_front"})
	sess.dispatch({"type": "select_unit", "unit": "gunner"})  # 移动中 → 拒绝
	sess.advance_ticks(36)
	var guard := 0
	while not sess.finished and guard < 4000:
		sess.advance_ticks(1)
		guard += 1
	return {"logger": logger, "sess": sess, "rows": _rows_of(logger)}


func _run_preset_no_input_session() -> Dictionary:
	var logger := new_temp_logger("preset_none")
	var sess := BattleSession.new(make_cfg("preset"), logger, base_meta())
	sess.start()
	var guard := 0
	while not sess.finished and guard < 1500:
		sess.advance_ticks(1)
		guard += 1
	return {"logger": logger, "sess": sess, "rows": _rows_of(logger)}


func _run_unit_down_session() -> Dictionary:
	var logger := new_temp_logger("unit_down")
	var sess := BattleSession.new(make_cfg("base"), logger, base_meta())
	sess.start()
	sess.advance_ticks(479)
	sess.sim.state.unit_by_id("shield").hp = 8
	sess.sim.state.unit_by_id("gunner").hp = 6
	sess.sim.state.unit_by_id("shield").attack_cd = 9999
	sess.sim.state.unit_by_id("gunner").attack_cd = 9999
	var guard := 0
	while not sess.finished and guard < 500:
		sess.advance_ticks(1)
		guard += 1
	return {"logger": logger, "sess": sess, "rows": _rows_of(logger)}


func test_schema_event_list_matches_spec() -> void:
	eq(TelemetrySchema.REQUIRED_FIELDS.size(), 15)
	for e in EXPECTED_EVENTS:
		check(TelemetrySchema.REQUIRED_FIELDS.has(e), "schema missing " + e)
		check(TelemetrySchema.is_telemetry_event(e), "is_telemetry_event " + e)
	for c in TelemetrySchema.COMMON_FIELDS:
		check(["t_ms", "session_id", "run_type", "variant", "event"].has(c), "common field " + c)


func test_standard_session_logs_all_key_events_and_fields() -> void:
	var r := _run_std_actions_session()
	var logger: TelemetryLogger = r["logger"]
	var sess: BattleSession = r["sess"]
	var rows: Array = r["rows"]
	check(sess.finished, "standard run 应结束")
	eq(int(rows.size()), logger.get_line_count())
	check(rows.size() > 20, "应有足够多日志行")
	var first: Dictionary = rows[0]
	eq(str(first.get("event", "")), "session_start")
	eq(int(first.get("t_ms", -1)), 0)
	eq(str(first.get("variant", "")), "base")
	eq(str(first.get("run_type", "")), "standard")
	eq(int(first.get("epoch_ms", -1)), 1700000000000)
	eq(int(first.get("screen_w", -1)), 2400)
	eq(int(first.get("screen_h", -1)), 1080)
	eq(int(first.get("viewport_w", -1)), 1280)
	eq(int(first.get("viewport_h", -1)), 720)
	eq(str(first.get("device_model", "")), "Test-PC")
	eq(str(first.get("tester_id", "")), "T01")
	eq(int(first.get("seed", -1)), 7)
	var sid := str(first.get("session_id", ""))
	check(sid.length() >= 8, "session_id 应为非空 hex")
	var prev_t := -1
	for line in rows:
		var ev := str(line.get("event", ""))
		eq(TelemetrySchema.missing_fields(ev, line).size(), 0, "%s 缺字段: %s" % [ev, str(TelemetrySchema.missing_fields(ev, line))])
		eq(str(line.get("session_id", "")), sid, "同一局 session_id 应一致")
		eq(str(line.get("variant", "")), "base")
		eq(str(line.get("run_type", "")), "standard")
		var tms := int(line.get("t_ms", -2))
		check(tms >= prev_t, "t_ms 应单调不减（%s）" % ev)
		prev_t = tms
		for k in line.keys():
			check(not FORBIDDEN_KEYS.has(str(k).to_lower()), "不应出现 PII 字段: " + str(k))
	var ev_names := _event_names(rows)
	for need in ["session_start", "wave_start", "preview_shown", "unit_selected", "selection_cancelled", "move_start", "move_end", "move_rejected", "enemy_spawn", "enemy_down", "wave_clear", "run_end"]:
		check(ev_names.has(need), "标准局日志缺少事件: " + need)
	# move_start / move_end / rejected 的关键值
	var ms: Dictionary = _find_rows(rows, "move_start")[0]
	eq(str(ms.get("unit", "")), "shield")
	eq(str(ms.get("from", "")), "mid_front")
	eq(str(ms.get("to", "")), "top_front")
	eq(bool(ms.get("swap", true)), false)
	eq(int(ms.get("cost", 0)), 1)
	eq(int(ms.get("points_before", 0)), 2)
	eq(int(ms.get("points_after", 0)), 1)
	eq(ms.get("ms_since_preview", "x"), null, "t=0 还没出预告 → ms_since_preview=null")
	var me: Dictionary = _find_rows(rows, "move_end")[0]
	eq(int(me.get("duration_ms", -1)), 600)
	eq(bool(me.get("cancelled", true)), false)
	var mu: Array = me.get("units", [])
	eq(mu.size(), 1)
	eq(str(mu[0].get("unit", "")), "shield")
	eq(int(mu[0].get("hp", -1)), 160)
	eq(bool(mu[0].get("down", true)), false)
	var mr: Dictionary = _find_rows(rows, "move_rejected")[0]
	eq(str(mr.get("reason", "")), "moving")
	# run_end 与 SessionResult 一致
	var re: Dictionary = _find_rows(rows, "run_end")[0]
	check(sess.result != null, "session.result")
	eq(str(re.get("result", "")), sess.result.result)
	eq(str(re.get("reason", "")), sess.result.reason)
	eq(int(re.get("total_ms", -1)), sess.result.total_ms)
	eq(int(re.get("total_moves", -1)), sess.result.total_moves)
	eq(int(re.get("leaks", -1)), sess.result.leaks)
	eq(int(re.get("car_hp", -1)), sess.result.car_hp)
	eq(int(re.get("total_moves", -1)), _find_rows(rows, "move_start").size(), "总换位次数 = 成功 move_start 数")
	var car_leaks := 0
	for ed in _find_rows(rows, "enemy_down"):
		if str(ed.get("cause", "")) == "car_hit":
			car_leaks += 1
	eq(int(re.get("leaks", -1)), car_leaks, "漏怪数 = cause=car_hit 的 enemy_down 数")
	# wave_start 字段
	var ws: Dictionary = _find_rows(rows, "wave_start")[0]
	eq(str(ws.get("wave_id", "")), "W1")
	check(ws.has("unit_positions"), "wave_start 应有 unit_positions")
	eq(str(ws.get("unit_positions", {}).get("shield", "")), "mid_front")
	# preview_shown
	var pv: Dictionary = _find_rows(rows, "preview_shown")[0]
	eq(str(pv.get("wave_id", "")), "W1")
	eq((pv.get("lanes", []) as Array).size(), 3)
	approx(float(pv.get("countdown_s", 0.0)), 3.0)
	cleanup_logger(logger)


func test_preset_no_input_logs_preset_shown() -> void:
	var r := _run_preset_no_input_session()
	var logger: TelemetryLogger = r["logger"]
	var rows: Array = r["rows"]
	var sess: BattleSession = r["sess"]
	check(sess.finished, "P 应结束")
	var ps: Array = _find_rows(rows, "preset_shown")
	eq(ps.size(), 1, "P 应恰好一条 preset_shown")
	var p: Dictionary = ps[0]
	approx(float(p.get("preview_seconds", 0.0)), 3.0)
	eq(bool(p.get("full_preview_played", false)), true)
	eq(bool(p.get("no_input", false)), true)
	eq(p.get("first_action_t_ms", "x"), null)
	eq(int(p.get("t_ms", -1)), 3000)
	# 不花点 → 车毁 + 4 次撞车，且没有 unit_down
	eq(str(_find_rows(rows, "run_end")[0].get("reason", "")), "car_destroyed")
	eq(_find_rows(rows, "car_hit").size(), 4)
	eq(_find_rows(rows, "enemy_down").size(), 4)
	eq(_find_rows(rows, "unit_down").size(), 0)
	eq(str(rows[0].get("variant", "")), "preset")
	eq(str(rows[0].get("run_type", "")), "preset")
	# 全部行通过 schema
	for line in rows:
		eq(TelemetrySchema.missing_fields(str(line.get("event", "")), line).size(), 0)
	cleanup_logger(logger)


func test_preset_input_before_preview_sets_no_input_false() -> void:
	var logger := new_temp_logger("preset_input")
	var sess := BattleSession.new(make_cfg("preset"), logger, base_meta())
	sess.start()
	sess.dispatch({"type": "select_unit", "unit": "shield"})
	sess.advance_ticks(180)
	var rows := _rows_of(logger)
	var ps := _find_rows(rows, "preset_shown")
	eq(ps.size(), 1)
	eq(bool(ps[0].get("full_preview_played", false)), true, "预告倒计时仍走满 → true")
	eq(bool(ps[0].get("no_input", true)), false, "预览期间选了人 → no_input=false")
	eq(int(ps[0].get("first_action_t_ms", -1)), 0)
	eq(ps[0].get("first_action_t_ms", "x"), 0)
	cleanup_logger(logger)


func test_preset_early_exit_logs_partial() -> void:
	var logger := new_temp_logger("preset_early")
	var sess := BattleSession.new(make_cfg("preset"), logger, base_meta())
	sess.start()
	sess.advance_ticks(100)  # t=1.667s，预告未走完
	sess.close()
	var rows := _rows_of(logger)
	var ps := _find_rows(rows, "preset_shown")
	eq(ps.size(), 1)
	eq(bool(ps[0].get("full_preview_played", true)), false)
	eq(bool(ps[0].get("no_input", false)), true)
	cleanup_logger(logger)


func test_unit_down_and_all_down_run_end_logged() -> void:
	var r := _run_unit_down_session()
	var logger: TelemetryLogger = r["logger"]
	var rows: Array = r["rows"]
	var sess: BattleSession = r["sess"]
	check(sess.finished, "应已结束")
	eq(sess.result.reason, "all_units_down")
	var ud := _find_rows(rows, "unit_down")
	eq(ud.size(), 2, "两人都应记 unit_down")
	for u in ud:
		check(u.has("unit") and u.has("slot") and u.has("hp"), "unit_down 必要字段")
		eq(int(u.get("hp", -1)), 0)
	var re: Dictionary = _find_rows(rows, "run_end")[0]
	eq(str(re.get("result", "")), "lose")
	eq(str(re.get("reason", "")), "all_units_down")
	eq(str(_find_rows(rows, "run_end")[0].get("result", "")), "lose")
	cleanup_logger(logger)


func test_required_event_coverage_across_scenarios() -> void:
	var all_names: Array = []
	for runner in [_run_std_actions_session, _run_preset_no_input_session, _run_unit_down_session]:
		var r: Dictionary = runner.call()
		all_names.append_array(_event_names(r["rows"]))
		cleanup_logger(r["logger"])
	for need in EXPECTED_EVENTS:
		check(all_names.has(need), "没有任何场景记到必需事件: " + need)


func test_append_two_sessions_and_export_copy() -> void:
	var logger := new_temp_logger("append_export")
	var s1 := BattleSession.new(make_cfg("base"), logger, base_meta())
	s1.start()
	s1.advance_ticks(5)
	s1.close()
	var s2 := BattleSession.new(make_cfg("preset"), logger, base_meta({"seed": 8, "tester_id": "T02"}))
	s2.start()
	s2.advance_ticks(5)
	s2.close()
	var rows := _rows_of(logger)
	var starts := _find_rows(rows, "session_start")
	eq(starts.size(), 2, "同文件应追加两次 session_start")
	ne(starts[0].get("session_id", ""), starts[1].get("session_id", ""), "session_id 不同")
	eq(str(starts[1].get("tester_id", "")), "T02")
	eq(int(starts[1].get("seed", -1)), 8)
	eq(int(starts[0].get("seed", -1)), 7)
	eq(logger.get_line_count(), rows.size())
	# 导出副本
	var export_dir := "user://m0_test_exports_%d" % Time.get_ticks_usec()
	var res := logger.export_copy(export_dir)
	check(bool(res.get("ok", false)), "export_copy 应成功: " + str(res))
	var dest := str(res.get("path", ""))
	check(FileAccess.file_exists(dest), "导出文件应存在: " + dest)
	eq(FileAccess.get_file_as_string(dest), logger.get_log_text(), "导出内容应与日志相同")
	eq(int(res.get("lines", -1)), rows.size())
	# 测试清理
	if FileAccess.file_exists(dest):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dest))
	cleanup_logger(logger)
