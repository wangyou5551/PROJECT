class_name TelemetryLogger
extends RefCounted

## 本地 JSONL：user://m0_log.jsonl 追加写；可导出副本、可读全文（复制到剪贴板由 UI 做）。
## 不采集 PII：只写调用方给的会话信息（匿名测试者编号、设备型号）。

const DEFAULT_LOG_PATH := "user://m0_log.jsonl"
const DEFAULT_EXPORT_DIR := "user://m0_exports"

var log_path: String
var session_id: String = ""
var run_type: String = ""
var variant: String = ""
var last_error: String = ""


func _init(path: String = DEFAULT_LOG_PATH) -> void:
	log_path = path


func start_session(run_type_value: String, variant_value: String, meta: Dictionary = {}) -> String:
	run_type = run_type_value
	variant = variant_value
	session_id = str(meta.get("session_id", ""))
	if session_id == "":
		session_id = _new_session_id()
	var rec: Dictionary = meta.duplicate(true)
	rec.erase("session_id")
	rec["event"] = "session_start"
	rec["t_ms"] = 0
	rec["session_id"] = session_id
	rec["run_type"] = run_type
	rec["variant"] = variant
	for k in ["epoch_ms", "screen_w", "screen_h", "viewport_w", "viewport_h", "device_model", "tester_id", "seed"]:
		if not rec.has(k):
			if k in ["epoch_ms", "screen_w", "screen_h", "viewport_w", "viewport_h", "seed"]:
				rec[k] = 0
			else:
				rec[k] = ""
	if not rec.has("app_version"):
		rec["app_version"] = "m0-0.1"
	_append_record(rec)
	return session_id


func log_event(event_name: String, fields: Dictionary = {}) -> bool:
	if not TelemetrySchema.is_telemetry_event(event_name):
		return false
	var rec: Dictionary = fields.duplicate(true)
	rec.erase("event")
	rec["event"] = event_name
	rec["session_id"] = session_id
	rec["run_type"] = run_type
	rec["variant"] = variant
	if not rec.has("t_ms"):
		rec["t_ms"] = 0
	return _append_record(rec)


func _append_record(rec: Dictionary) -> bool:
	var f := _open_append()
	if f == null:
		return false
	f.store_line(JSON.stringify(rec))
	f.flush()
	f.close()
	return true


func _open_append() -> FileAccess:
	if not FileAccess.file_exists(log_path):
		var parent := log_path.get_base_dir()
		if parent != "" and parent != "user://" and parent != "res://":
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(parent))
		var create := FileAccess.open(log_path, FileAccess.WRITE)
		if create == null:
			last_error = "无法创建日志: %s (%s)" % [log_path, error_string(FileAccess.get_open_error())]
			return null
		create.close()
	var f := FileAccess.open(log_path, FileAccess.READ_WRITE)
	if f == null:
		last_error = "无法打开日志: %s (%s)" % [log_path, error_string(FileAccess.get_open_error())]
		return null
	f.seek_end()
	return f


func get_log_text() -> String:
	if not FileAccess.file_exists(log_path):
		return ""
	return FileAccess.get_file_as_string(log_path)


func get_line_count() -> int:
	var text := get_log_text()
	if text == "":
		return 0
	var n := 0
	for line in text.split("\n"):
		if line.strip_edges() != "":
			n += 1
	return n


func export_copy(export_dir: String = DEFAULT_EXPORT_DIR) -> Dictionary:
	var text := get_log_text()
	if text == "":
		return {"ok": false, "path": "", "lines": 0, "error": "日志为空"}
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "").replace("-", "").replace("T", "_")
	var dir_abs := ProjectSettings.globalize_path(export_dir)
	DirAccess.make_dir_recursive_absolute(dir_abs)
	var dest := export_dir.path_join("m0_log_%s.jsonl" % stamp)
	var f := FileAccess.open(dest, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "path": dest, "lines": get_line_count(), "error": "无法写入导出文件"}
	f.store_string(text)
	f.close()
	return {"ok": true, "path": dest, "lines": get_line_count(), "error": ""}


func _new_session_id() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return "%08x%08x" % [rng.randi(), rng.randi()]
