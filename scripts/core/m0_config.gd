class_name M0Config
extends RefCounted

## M0 唯一数值表的加载器：读 JSON → 校验 → 合入变体覆盖。
## 所有规则数值只来自 data/m0_config.json；这个类不做战斗逻辑。

const CONFIG_PATH := "res://data/m0_config.json"

var errors: Array = []
var source_data: Dictionary = {}

var variant: String = "base"
var run_type: String = "standard"
var layout_id: String = "3lane"
var wave_set: String = "3lane"

var tick_hz: int = 60
var units_per_cell: int = 120
var front_x: float = 0.0
var back_x: float = -1.0
var car_x: float = -2.0
var spawn_x: float = 4.0

var preview_seconds: float = 3.0
var gap_seconds: float = 4.0
var settle_seconds: float = 1.5
var regen_seconds: float = 15.0
var move_seconds: float = 0.6
var move_cost: int = 1
var start_points: int = 2
var max_points: int = 3
var car_max_hp: int = 40

var preview_ticks: int = 180
var gap_ticks: int = 240
var settle_ticks: int = 90
var regen_ticks: int = 900
var move_ticks: int = 36
var spawn_x_units: int = 480
var car_x_units: int = -240
var front_x_units: int = 0

var unit_defs: Dictionary = {}
var enemy_defs: Dictionary = {}
var unit_ids: Array = []

var lanes: Array = []
var lane_ids: Array = []
var lane_names: Dictionary = {}
var rows: Array = []
var row_names: Dictionary = {}
var slot_ids: Array = []
var slot_lane: Dictionary = {}
var slot_row: Dictionary = {}
var initial_units: Dictionary = {}

var wave_ids: Array = []
var wave_specs: Dictionary = {}
var variants: Dictionary = {}
var tutorial_hints: Array = []


static func load_variant(variant_id: String = "base", path: String = CONFIG_PATH) -> M0Config:
	var cfg := M0Config.new()
	if not FileAccess.file_exists(path):
		cfg.errors.append("找不到配置文件: " + path)
		return cfg
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		cfg.errors.append("配置文件不是合法 JSON 对象: " + path)
		return cfg
	return M0Config.from_dict(parsed as Dictionary, variant_id)


static func from_dict(data: Dictionary, variant_id: String = "base") -> M0Config:
	var cfg := M0Config.new()
	cfg._build(data, variant_id)
	return cfg


func is_valid() -> bool:
	return errors.is_empty()


func seconds_to_ticks(seconds_value: float) -> int:
	return int(round(seconds_value * float(tick_hz)))


func lane_name(lane_id_value: String) -> String:
	return str(lane_names.get(lane_id_value, lane_id_value))


func slot_label(slot_id_value: String) -> String:
	var lane_part := str(slot_lane.get(slot_id_value, ""))
	var row_part := str(slot_row.get(slot_id_value, ""))
	return "%s%s" % [lane_name(lane_part), str(row_names.get(row_part, row_part))]


func _fail(msg: String) -> void:
	errors.append(msg)


func _build(data: Dictionary, variant_id: String) -> void:
	source_data = data
	var required_top := ["tick_hz", "cells", "timing", "points", "car", "units", "enemies", "layouts", "wave_sets", "variants", "run_types"]
	for k in required_top:
		if not data.has(k):
			_fail("配置缺少顶层字段: " + k)
	if not errors.is_empty():
		return

	tick_hz = int(data["tick_hz"])
	if tick_hz <= 0:
		_fail("tick_hz 必须为正整数")
		tick_hz = 60

	var cells: Dictionary = data["cells"]
	units_per_cell = int(cells.get("units_per_cell", 120))
	front_x = float(cells.get("front_x", 0.0))
	back_x = float(cells.get("back_x", -1.0))
	car_x = float(cells.get("car_x", -2.0))
	spawn_x = float(cells.get("spawn_x", 4.0))

	var timing: Dictionary = data["timing"]
	gap_seconds = float(timing.get("interwave_gap_seconds", 4.0))
	settle_seconds = float(timing.get("settle_seconds", 1.5))

	var points_cfg: Dictionary = data["points"]
	start_points = int(points_cfg.get("start", 2))
	max_points = int(points_cfg.get("max", 3))
	# 变体可在读取完 points 后覆盖（如 preset 开局 1 点）
	regen_seconds = float(points_cfg.get("regen_seconds", 15.0))
	move_seconds = float(points_cfg.get("move_seconds", 0.6))
	move_cost = int(points_cfg.get("move_cost", 1))

	var car_cfg: Dictionary = data["car"]
	car_max_hp = int(car_cfg.get("max_hp", 40))

	variants = data["variants"]
	if not variants.has(variant_id):
		_fail("未知变体: " + variant_id)
		return
	variant = variant_id
	var ov: Dictionary = variants[variant_id]

	run_type = str(ov.get("run_type", "standard"))
	layout_id = str(ov.get("layout", "3lane"))
	wave_set = str(ov.get("wave_set", layout_id))
	preview_seconds = float(ov.get("preview_seconds", timing.get("preview_seconds", 3.0)))
	regen_seconds = float(ov.get("regen_seconds", regen_seconds))
	start_points = int(ov.get("start_points", start_points))

	if preview_seconds <= 0.0:
		_fail("preview_seconds 必须 > 0")
	if regen_seconds <= 0.0:
		_fail("regen_seconds 必须 > 0")
	if move_seconds <= 0.0:
		_fail("move_seconds 必须 > 0")
	if move_cost <= 0:
		_fail("points.move_cost 必须为正整数")
	if start_points < 0 or max_points < start_points:
		_fail("points.start / points.max 不合法")

	# --- 单位定义 ---
	var units_raw: Dictionary = data["units"]
	for uid in units_raw.keys():
		var u: Dictionary = units_raw[uid]
		var interval_s: float = float(u.get("attack_interval_seconds", 1.0))
		var range_cells: float = float(u.get("range_cells", 1.0))
		if int(u.get("max_hp", 0)) <= 0:
			_fail("单位 %s 的 max_hp 必须 > 0" % uid)
		if int(u.get("damage", 0)) <= 0:
			_fail("单位 %s 的 damage 必须 > 0" % uid)
		if interval_s <= 0.0:
			_fail("单位 %s 的 attack_interval_seconds 必须 > 0" % uid)
		if range_cells <= 0.0:
			_fail("单位 %s 的 range_cells 必须 > 0" % uid)
		unit_defs[uid] = {
			"id": str(uid),
			"name": str(u.get("name", uid)),
			"glyph": str(u.get("glyph", str(uid).substr(0, 1))),
			"max_hp": int(u.get("max_hp", 1)),
			"damage": int(u.get("damage", 1)),
			"attack_interval_seconds": interval_s,
			"attack_interval_ticks": seconds_to_ticks(interval_s),
			"range_cells": range_cells,
			"range_units": int(round(range_cells * float(units_per_cell))),
		}

	# --- 敌人定义 ---
	var enemies_raw: Dictionary = data["enemies"]
	for eid in enemies_raw.keys():
		var e: Dictionary = enemies_raw[eid]
		var e_interval_s: float = float(e.get("attack_interval_seconds", 1.0))
		var e_speed: float = float(e.get("speed_cells_per_second", 0.5))
		if int(e.get("max_hp", 0)) <= 0:
			_fail("敌人 %s 的 max_hp 必须 > 0" % eid)
		if int(e.get("damage", 0)) <= 0:
			_fail("敌人 %s 的 damage 必须 > 0" % eid)
		if e_interval_s <= 0.0:
			_fail("敌人 %s 的 attack_interval_seconds 必须 > 0" % eid)
		if e_speed <= 0.0:
			_fail("敌人 %s 的 speed_cells_per_second 必须 > 0" % eid)
		var speed_units := int(round(e_speed * float(units_per_cell) / float(tick_hz)))
		if speed_units <= 0:
			_fail("敌人 %s 的每 tick 位移不足 1 个内部单位，请调大速度/格单位" % eid)
			speed_units = 1
		enemy_defs[eid] = {
			"id": str(eid),
			"name": str(e.get("name", eid)),
			"max_hp": int(e.get("max_hp", 1)),
			"damage": int(e.get("damage", 1)),
			"attack_interval_seconds": e_interval_s,
			"attack_interval_ticks": seconds_to_ticks(e_interval_s),
			"speed_cells_per_second": e_speed,
			"speed_units_per_tick": speed_units,
			"car_damage": int(e.get("car_damage", 0)),
		}

	# --- 布局 ---
	if not data["layouts"].has(layout_id):
		_fail("未知布局: " + layout_id)
		return
	var lo: Dictionary = data["layouts"][layout_id]
	lanes = (lo.get("lanes", []) as Array).duplicate(true)
	rows = (lo.get("rows", ["back", "front"]) as Array).duplicate()
	row_names = (lo.get("row_names", {}) as Dictionary).duplicate(true)
	initial_units = (lo.get("initial_units", {}) as Dictionary).duplicate(true)

	slot_ids.clear()
	slot_lane.clear()
	slot_row.clear()
	lane_ids.clear()
	lane_names.clear()
	for lane in lanes:
		var lid := str(lane.get("id", ""))
		if lid == "":
			_fail("布局里有空 lane id")
			continue
		lane_ids.append(lid)
		lane_names[lid] = str(lane.get("name", lid))
		for row in rows:
			var sid := "%s_%s" % [lid, str(row)]
			slot_ids.append(sid)
			slot_lane[sid] = lid
			slot_row[sid] = str(row)
	if slot_ids.is_empty():
		_fail("布局没有任何落脚点")
	for uid in initial_units.keys():
		if not unit_defs.has(uid):
			_fail("initial_units 引用了未知单位: " + str(uid))
		elif not slot_ids.has(initial_units[uid]):
			_fail("initial_units[%s] 的落脚点不存在: %s" % [str(uid), str(initial_units[uid])])
	for uid in unit_defs.keys():
		if not initial_units.has(uid):
			_fail("单位 %s 没有初始站位" % str(uid))
	unit_ids = initial_units.keys()

	# --- 波次 ---
	if not data["run_types"].has(run_type):
		_fail("未知 run_type: " + run_type)
		return
	wave_ids = (data["run_types"][run_type] as Array).duplicate()
	if not data["wave_sets"].has(wave_set):
		_fail("未知 wave_set: " + wave_set)
		return
	wave_specs = data["wave_sets"][wave_set]
	for wid in wave_ids:
		if not wave_specs.has(wid):
			_fail("wave_set %s 缺少波次 %s" % [wave_set, str(wid)])
			continue
		var spec: Dictionary = wave_specs[wid]
		var spawns: Array = spec.get("spawns", [])
		if spawns.is_empty():
			_fail("波次 %s 没有 spawns" % str(wid))
		for sp in spawns:
			if not lane_ids.has(str(sp.get("lane", ""))):
				_fail("波次 %s 引用了未知车道: %s" % [str(wid), str(sp.get("lane", ""))])
			if not enemy_defs.has(str(sp.get("enemy", ""))):
				_fail("波次 %s 引用了未知敌人: %s" % [str(wid), str(sp.get("enemy", ""))])
			if int(sp.get("count", 0)) <= 0:
				_fail("波次 %s 的 count 必须 > 0" % str(wid))
			if float(sp.get("start_x", spawn_x)) > spawn_x + 0.0001:
				_fail("波次 %s 的 start_x 不能超过出怪口" % str(wid))

	# --- 教学文案 ---
	var tut: Dictionary = data.get("tutorial", {})
	tutorial_hints = (tut.get("hints", []) as Array).duplicate(true)

	# --- 秒 → tick / 格 → 内部单位 ---
	preview_ticks = seconds_to_ticks(preview_seconds)
	gap_ticks = seconds_to_ticks(gap_seconds)
	settle_ticks = seconds_to_ticks(settle_seconds)
	regen_ticks = seconds_to_ticks(regen_seconds)
	move_ticks = seconds_to_ticks(move_seconds)
	spawn_x_units = int(round(spawn_x * float(units_per_cell)))
	car_x_units = int(round(car_x * float(units_per_cell)))
	front_x_units = int(round(front_x * float(units_per_cell)))

	if preview_ticks <= 0:
		_fail("preview 秒数换算后不足 1 tick")
	if regen_ticks <= 0:
		_fail("regen 秒数换算后不足 1 tick")
	if move_ticks <= 0:
		_fail("move 秒数换算后不足 1 tick")
	if gap_ticks <= 0:
		_fail("gap 秒数换算后不足 1 tick")
	if settle_ticks <= 0:
		_fail("settle 秒数换算后不足 1 tick")
