extends RefCounted

## 极简断言基类（不引入第三方测试库）。

var failures: Array = []


func check(cond: bool, msg: String = "") -> void:
	if not cond:
		failures.append(msg if msg != "" else "check failed")


func eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	if actual != expected:
		failures.append("%s | expected=%s actual=%s" % [msg, str(expected), str(actual)])


func ne(actual: Variant, unexpected: Variant, msg: String = "") -> void:
	if actual == unexpected:
		failures.append("%s | value should differ from %s" % [msg, str(unexpected)])


func approx(actual: float, expected: float, tol: float = 0.001, msg: String = "") -> void:
	if absf(actual - expected) > tol:
		failures.append("%s | expected≈%s actual=%s" % [msg, str(expected), str(actual)])


func fail(msg: String) -> void:
	failures.append(msg)


func make_cfg(variant: String = "base") -> M0Config:
	var c := M0Config.load_variant(variant)
	check(c.is_valid(), "config %s invalid: %s" % [variant, str(c.errors)])
	return c


func make_sim(variant: String = "base", seed_value: int = 7) -> BattleSim:
	return BattleSim.new(make_cfg(variant), seed_value)


func names(events: Array) -> Array:
	var out: Array = []
	for e in events:
		out.append(str(e.get("event", "")))
	return out


func count_event(events: Array, event_name: String) -> int:
	var n := 0
	for e in events:
		if str(e.get("event", "")) == event_name:
			n += 1
	return n


func find_event(events: Array, event_name: String) -> Dictionary:
	for e in events:
		if str(e.get("event", "")) == event_name:
			return e
	return {}


func all_of(events: Array, event_name: String) -> Array:
	var out: Array = []
	for e in events:
		if str(e.get("event", "")) == event_name:
			out.append(e)
	return out


func step_collect(sim: BattleSim, ticks: int) -> Array:
	var out: Array = []
	for i in range(ticks):
		if sim.is_over():
			break
		sim.step_tick()
		out.append_array(sim.drain_events())
	return out


func base_meta(extra: Dictionary = {}) -> Dictionary:
	var m := {
		"epoch_ms": 1700000000000,
		"screen_w": 2400,
		"screen_h": 1080,
		"viewport_w": 1280,
		"viewport_h": 720,
		"device_model": "Test-PC",
		"tester_id": "T01",
		"seed": 7,
	}
	m.merge(extra, true)
	return m


func new_temp_logger(tag: String) -> TelemetryLogger:
	var path := "user://m0_test_%s_%d.jsonl" % [tag, Time.get_ticks_usec()]
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return TelemetryLogger.new(path)


func read_log_lines(logger: TelemetryLogger) -> Array:
	var out: Array = []
	for line in logger.get_log_text().split("\n"):
		if line.strip_edges() != "":
			var parsed: Variant = JSON.parse_string(line)
			if typeof(parsed) == TYPE_DICTIONARY:
				parsed["__raw"] = line
				out.append(parsed)
	return out


func cleanup_logger(logger: TelemetryLogger) -> void:
	if logger != null and FileAccess.file_exists(logger.log_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(logger.log_path))
