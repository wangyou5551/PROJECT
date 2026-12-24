class_name BattleSnapshot
extends RefCounted

## 给界面与测试的只读快照。UI 只读这里，不直接改 BattleSim 的内部状态。

var tick: int = 0
var time_ms: int = 0
var phase: int = 0
var phase_name: String = ""
var run_type: String = ""
var variant: String = ""

var wave_id: String = ""
var wave_index: int = 0
var wave_total: int = 2
var wave_label: String = ""

var points: int = 0
var points_max: int = 3
var next_point_in_sec: float = -1.0
var at_point_cap: bool = false

var car_hp: int = 0
var car_max_hp: int = 0

var units: Array = []
var enemies: Array = []
var selected_unit: String = ""
var valid_targets: Array = []
var candidate_target_count: int = 0

var preview: Dictionary = {}
var gap_remaining_sec: float = 0.0
var settle_remaining_sec: float = 0.0

var result: Dictionary = {}
var total_moves: int = 0
var leaks: int = 0
var run_seed: int = 0
var action_allowed: bool = false


func unit_by_id(uid: String) -> Dictionary:
	for u in units:
		if str(u.get("id", "")) == uid:
			return u
	return {}


func slot_has_alive_unit(slot: String) -> bool:
	for u in units:
		if bool(u.get("alive", false)) and str(u.get("slot", "")) == slot:
			return true
	return false


func unit_at_slot(slot: String) -> Dictionary:
	for u in units:
		if bool(u.get("alive", false)) and str(u.get("slot", "")) == slot:
			return u
	return {}


func unit_at_slot_any(slot: String) -> Dictionary:
	for u in units:
		if str(u.get("slot", "")) == slot:
			return u
	return {}


func is_over() -> bool:
	return phase == M0Types.Phase.WON or phase == M0Types.Phase.LOST
