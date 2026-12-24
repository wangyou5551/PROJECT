class_name SessionResult
extends RefCounted

## 一局结束时的摘要（用于结算页、验收记录与测试断言）。

var result: String = ""
var reason: String = ""
var total_ms: int = 0
var total_moves: int = 0
var leaks: int = 0
var car_hp: int = 0
var units_hp: Dictionary = {}
var wave_id: String = ""


func is_win() -> bool:
	return result == M0Types.RESULT_WIN


static func from_dict(d: Dictionary) -> SessionResult:
	var r := SessionResult.new()
	r.result = str(d.get("result", ""))
	r.reason = str(d.get("reason", ""))
	r.total_ms = int(d.get("total_ms", 0))
	r.total_moves = int(d.get("total_moves", 0))
	r.leaks = int(d.get("leaks", 0))
	r.car_hp = int(d.get("car_hp", 0))
	var uh: Variant = d.get("units_hp", {})
	if typeof(uh) == TYPE_DICTIONARY:
		r.units_hp = (uh as Dictionary).duplicate(true)
	r.wave_id = str(d.get("wave_id", ""))
	return r


func to_dict() -> Dictionary:
	return {
		"result": result,
		"reason": reason,
		"total_ms": total_ms,
		"total_moves": total_moves,
		"leaks": leaks,
		"car_hp": car_hp,
		"units_hp": units_hp.duplicate(true),
		"wave_id": wave_id,
	}
