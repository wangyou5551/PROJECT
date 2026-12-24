class_name BattleState
extends RefCounted

## 纯数据仓库（没有规则）。BattleSim 是唯一会修改它的地方。

class UnitState:
	var id: String = ""
	var name: String = ""
	var glyph: String = ""
	var max_hp: int = 0
	var hp: int = 0
	var damage: int = 0
	var attack_interval_ticks: int = 60
	var attack_cd: int = 0
	var range_units: int = 120
	var slot_id: String = ""
	var lane: String = ""
	var row: String = ""
	var alive: bool = true


class EnemyState:
	var id: String = ""
	var seq: int = 0
	var type: String = ""
	var name: String = ""
	var lane: String = ""
	var x_units: int = 0
	var hp: int = 0
	var max_hp: int = 0
	var damage: int = 0
	var attack_interval_ticks: int = 60
	var attack_cd: int = 0
	var speed_units_per_tick: int = 1
	var car_damage: int = 0
	var alive: bool = true
	var spawn_tick: int = 0


class MoveOrder:
	var kind: String = "move"  # move | swap
	var actors: Array = []
	var from_slots: Array = []
	var to_slots: Array = []
	var start_tick: int = 0
	var end_tick: int = 0


var tick: int = 0
var phase: int = M0Types.Phase.RUNNING
var units: Array = []
var enemies: Array = []
var selected_unit_id: String = ""
var points: int = 0
var regen_accum: int = 0
var car_hp: int = 0

var wave_index: int = -1
var wave_id: String = ""
var wave_start_tick: int = 0
var wave_plan: Dictionary = {}
var next_spawn_index: int = 0
var preview_shown: bool = false
var preview_tick: int = 0
var preview_end_tick: int = 0

var gap_end_tick: int = 0
var settle_end_tick: int = 0

var next_enemy_seq: int = 0
var pending_move: MoveOrder = null
var total_moves: int = 0
var leaks: int = 0
var last_preview_tick: int = -1
var run_result: Dictionary = {}


func unit_by_id(uid: String) -> UnitState:
	for u in units:
		if u.id == uid:
			return u
	return null


func enemy_by_id(eid: String) -> EnemyState:
	for e in enemies:
		if e.id == eid:
			return e
	return null


func alive_enemies() -> Array:
	var out: Array = []
	for e in enemies:
		if e.alive:
			out.append(e)
	return out


func alive_unit_at_slot(slot: String) -> UnitState:
	for u in units:
		if u.alive and u.slot_id == slot:
			return u
	return null


func all_units_down() -> bool:
	for u in units:
		if u.alive:
			return false
	return true


func is_over() -> bool:
	return phase == M0Types.Phase.WON or phase == M0Types.Phase.LOST
