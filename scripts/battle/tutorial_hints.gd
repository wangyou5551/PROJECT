class_name TutorialHints
extends RefCounted

## 3 条一次性教学提示的逻辑：跨重启 seen 持久化；队列串行显示；不拦输入。
## 文案来自 data/m0_config.json 的 tutorial.hints。

const SEEN_PATH := "user://m0_tutorial_seen.json"
const SHOW_SECONDS := 4.0

var enabled: bool = true
var cfg: M0Config
var seen: Dictionary = {}
var seen_path: String = SEEN_PATH
var queue: Array = []
var current_id: String = ""
var time_left: float = 0.0
var _texts: Dictionary = {}


func _init(config: M0Config, is_enabled: bool = true, path: String = SEEN_PATH) -> void:
	cfg = config
	enabled = is_enabled
	seen_path = path
	for h in config.tutorial_hints:
		_texts[str(h.get("id", ""))] = str(h.get("text", ""))
	if enabled:
		load_seen()


func load_seen() -> void:
	seen = {}
	if FileAccess.file_exists(seen_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(seen_path))
		if typeof(parsed) == TYPE_DICTIONARY:
			seen = parsed as Dictionary


func save_seen() -> void:
	var f := FileAccess.open(seen_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(seen))
		f.close()


static func reset_seen(path: String = SEEN_PATH) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string("{}")
		f.close()


func notify_event(event: Dictionary) -> void:
	if not enabled:
		return
	var ev_name := str(event.get("event", ""))
	if ev_name == "preview_shown":
		_enqueue("hint_preview")
	elif ev_name == "unit_selected":
		if bool(event.get("has_legal_targets", false)):
			_enqueue("hint_targets")
		if str(event.get("unit", "")) == "shield":
			_enqueue("hint_shield")


func tick(delta: float) -> void:
	if current_id == "":
		_start_next()
		return
	time_left -= delta
	if time_left <= 0.0:
		_mark_seen(current_id)
		current_id = ""
		_start_next()


func get_text() -> String:
	if current_id == "":
		return ""
	var s := str(_texts.get(current_id, ""))
	s = s.replace("{preview_s}", str(int(round(cfg.preview_seconds))))
	return s


func _enqueue(id: String) -> void:
	if not _texts.has(id) or seen.has(id):
		return
	if current_id == id or queue.has(id):
		return
	queue.append(id)
	if current_id == "":
		_start_next()


func _mark_seen(id: String) -> void:
	if id == "" or seen.has(id):
		return
	seen[id] = true
	save_seen()


func _start_next() -> void:
	while not queue.is_empty():
		var id := str(queue.pop_front())
		if _texts.has(id):
			current_id = id
			time_left = SHOW_SECONDS
			return
	current_id = ""
	time_left = 0.0
