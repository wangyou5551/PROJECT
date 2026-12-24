class_name M0Types
extends RefCounted

## 稳定字符串/枚举常量。事件名与规格第 5 节同名。

enum Phase { RUNNING, GAP, CLEAR_SETTLE, WON, LOST }

const PHASE_NAMES := {
	Phase.RUNNING: "running",
	Phase.GAP: "gap",
	Phase.CLEAR_SETTLE: "clear_settle",
	Phase.WON: "won",
	Phase.LOST: "lost",
}

const CMD_SELECT := "select_unit"
const CMD_MOVE := "move_to"
const CMD_CANCEL := "cancel_selection"

const REASON_NO_POINTS := "no_points"
const REASON_INVALID_TARGET := "invalid_target"
const REASON_MOVING := "moving"

const RESULT_WIN := "win"
const RESULT_LOSE := "lose"
const REASON_CLEAR := "clear"
const REASON_ALL_DOWN := "all_units_down"
const REASON_CAR_DESTROYED := "car_destroyed"

const RUN_TYPE_STANDARD := "standard"
const RUN_TYPE_PRESET := "preset"


static func phase_name(phase: int) -> String:
	return str(PHASE_NAMES.get(phase, "unknown"))


static func is_actionable(phase: int) -> bool:
	return phase == Phase.RUNNING or phase == Phase.GAP
