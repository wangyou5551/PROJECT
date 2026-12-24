class_name TelemetrySchema
extends RefCounted

## 规格第 5 节的必须事件 + 必须字段（测试也用它做白名单）。

const COMMON_FIELDS := ["t_ms", "session_id", "run_type", "variant", "event"]

const REQUIRED_FIELDS := {
	"session_start": ["epoch_ms", "screen_w", "screen_h", "viewport_w", "viewport_h", "device_model", "tester_id", "seed"],
	"wave_start": ["wave_id", "wave_index", "points", "unit_positions"],
	"preview_shown": ["wave_id", "lanes", "countdown_s"],
	"unit_selected": ["unit", "has_legal_targets", "candidate_target_count"],
	"selection_cancelled": ["unit", "has_legal_targets"],
	"move_start": ["unit", "from", "to", "swap", "swap_with", "cost", "points_before", "points_after", "ms_since_preview"],
	"move_end": ["units", "duration_ms", "cancelled"],
	"move_rejected": ["reason"],
	"enemy_spawn": ["id", "type", "lane"],
	"enemy_down": ["id", "type", "lane", "cause"],
	"unit_down": ["unit", "slot", "hp"],
	"car_hit": ["enemy", "enemy_type", "lane", "damage", "car_hp_before", "car_hp_after"],
	"wave_clear": ["wave_id", "car_hp", "points", "elapsed_ms"],
	"run_end": ["result", "reason", "total_ms", "total_moves", "leaks", "car_hp", "units_hp"],
	"preset_shown": ["preview_seconds", "full_preview_played", "no_input", "first_action_t_ms"],
}


static func is_telemetry_event(event_name: String) -> bool:
	return REQUIRED_FIELDS.has(event_name)


static func required_fields(event_name: String) -> Array:
	return REQUIRED_FIELDS.get(event_name, [])


static func missing_fields(event_name: String, record: Dictionary) -> Array:
	var out: Array = []
	for f in required_fields(event_name):
		if not record.has(f):
			out.append(f)
	return out
