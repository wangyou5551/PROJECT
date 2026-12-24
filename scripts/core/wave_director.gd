class_name WaveDirector
extends RefCounted

## 波次时间表的纯规划函数：把 data 的 spawns 换算成 tick 与预告内容。
## 不保存状态、不修改 BattleState；BattleSim 调用它拿计划并统一落账。


static func build_plan(cfg: M0Config, wave_id: String) -> Dictionary:
	var spec: Dictionary = cfg.wave_specs.get(wave_id, {})
	var raw_spawns: Array = spec.get("spawns", [])
	var spawns: Array = []
	var earliest_arrival := -1
	for s in raw_spawns:
		var enemy_type := str(s.get("enemy", ""))
		if not cfg.enemy_defs.has(enemy_type):
			continue
		var edef: Dictionary = cfg.enemy_defs[enemy_type]
		var start_x_units: int = int(round(float(s.get("start_x", cfg.spawn_x)) * float(cfg.units_per_cell)))
		var at_tick: int = int(round(float(s.get("at", 0.0)) * float(cfg.tick_hz)))
		var speed: int = max(1, int(edef["speed_units_per_tick"]))
		var travel_ticks: int = int(ceil(float(start_x_units) / float(speed)))
		var arrival_offset: int = at_tick + travel_ticks
		spawns.append({
			"at_tick": at_tick,
			"lane": str(s.get("lane", "")),
			"enemy": enemy_type,
			"count": int(s.get("count", 1)),
			"start_x_units": start_x_units,
			"arrival_offset_tick": arrival_offset,
		})
		if earliest_arrival < 0 or arrival_offset < earliest_arrival:
			earliest_arrival = arrival_offset
	spawns.sort_custom(func(a, b): return int(a["at_tick"]) < int(b["at_tick"]))
	if earliest_arrival < 0:
		earliest_arrival = 0
	return {
		"wave_id": wave_id,
		"spawns": spawns,
		"earliest_arrival_offset_tick": earliest_arrival,
		"preview_offset_tick": maxi(0, earliest_arrival - cfg.preview_ticks),
		"preview_lanes": build_preview_lanes(cfg, spawns),
	}


static func build_preview_lanes(cfg: M0Config, spawns: Array) -> Array:
	var by_lane: Dictionary = {}
	var total_by_lane: Dictionary = {}
	for sp in spawns:
		var lane := str(sp["lane"])
		if not by_lane.has(lane):
			by_lane[lane] = []
			total_by_lane[lane] = 0
		var content: Array = by_lane[lane]
		var found := false
		for item in content:
			if item["type"] == sp["enemy"]:
				item["count"] = int(item["count"]) + int(sp["count"])
				found = true
				break
		if not found:
			content.append({
				"type": str(sp["enemy"]),
				"name": str(cfg.enemy_defs[sp["enemy"]]["name"]),
				"count": int(sp["count"]),
			})
		total_by_lane[lane] = int(total_by_lane[lane]) + int(sp["count"])
	var out: Array = []
	for lane in cfg.lanes:
		var lid := str(lane["id"])
		out.append({
			"lane": lid,
			"lane_name": str(lane.get("name", lid)),
			"content": by_lane.get(lid, []),
		})
	return out
