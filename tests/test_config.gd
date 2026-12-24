extends "res://tests/m0_test_case.gd"

## S1 数据/配置：唯一数值表、变体、可调参数、波次规划。


func test_base_config_numbers() -> void:
	var c := M0Config.load_variant("base")
	check(c.is_valid(), "base config invalid: " + str(c.errors))
	eq(c.variant, "base")
	eq(c.run_type, "standard")
	eq(c.tick_hz, 60)
	eq(c.units_per_cell, 120)
	eq(c.preview_ticks, 180)
	approx(c.preview_seconds, 3.0)
	eq(c.gap_ticks, 240)
	approx(c.gap_seconds, 4.0)
	eq(c.settle_ticks, 90)
	approx(c.settle_seconds, 1.5)
	eq(c.regen_ticks, 900)
	approx(c.regen_seconds, 15.0)
	eq(c.move_ticks, 36)
	approx(c.move_seconds, 0.6)
	eq(c.start_points, 2)
	eq(c.max_points, 3)
	eq(c.car_max_hp, 40)
	eq(c.unit_ids, ["shield", "gunner"])
	eq(c.lane_ids, ["top", "mid", "bottom"])
	eq(c.slot_ids.size(), 6)
	eq(str(c.initial_units.get("shield", "")), "mid_front")
	eq(str(c.initial_units.get("gunner", "")), "mid_back")
	eq(c.wave_ids, ["W1", "W2"])
	eq(str(c.unit_defs["shield"]["name"]), "盾卫")
	eq(int(c.unit_defs["shield"]["max_hp"]), 160)
	eq(int(c.unit_defs["shield"]["damage"]), 8)
	eq(int(c.unit_defs["shield"]["attack_interval_ticks"]), 60)
	eq(int(c.unit_defs["shield"]["range_units"]), 120)
	eq(int(c.unit_defs["gunner"]["max_hp"]), 85)
	eq(int(c.unit_defs["gunner"]["damage"]), 18)
	eq(int(c.unit_defs["gunner"]["attack_interval_ticks"]), 54)
	eq(int(c.unit_defs["gunner"]["range_units"]), 360)
	eq(int(c.enemy_defs["walker"]["max_hp"]), 45)
	eq(int(c.enemy_defs["walker"]["damage"]), 8)
	eq(int(c.enemy_defs["walker"]["attack_interval_ticks"]), 72)
	eq(int(c.enemy_defs["walker"]["speed_units_per_tick"]), 1)
	eq(int(c.enemy_defs["walker"]["car_damage"]), 10)
	eq(int(c.enemy_defs["runner"]["max_hp"]), 30)
	eq(int(c.enemy_defs["runner"]["damage"]), 6)
	eq(int(c.enemy_defs["runner"]["attack_interval_ticks"]), 48)
	eq(int(c.enemy_defs["runner"]["speed_units_per_tick"]), 2)
	eq(int(c.enemy_defs["runner"]["car_damage"]), 15)


func test_required_variants_resolve() -> void:
	var expected := ["base", "preset", "2lane", "preview2", "preview3", "regen8", "regen15"]
	for v in expected:
		var c := M0Config.load_variant(v)
		check(c.is_valid(), "%s valid: %s" % [v, str(c.errors)])
		eq(c.variant, v)
	eq(M0Config.load_variant("preview2").preview_ticks, 120)
	eq(M0Config.load_variant("preview3").preview_ticks, 180)
	eq(M0Config.load_variant("regen8").regen_ticks, 480)
	eq(M0Config.load_variant("regen15").regen_ticks, 900)
	var p := M0Config.load_variant("preset")
	eq(p.run_type, "preset")
	eq(p.wave_ids, ["P"])
	eq(p.start_points, 1)
	eq(p.preview_ticks, 180)
	eq(p.regen_ticks, 900)
	eq(p.slot_ids.size(), 6)


func test_2lane_variant_definition() -> void:
	var c := M0Config.load_variant("2lane")
	check(c.is_valid(), "2lane valid: " + str(c.errors))
	eq(c.layout_id, "2lane")
	eq(c.lane_ids, ["top", "bottom"])
	eq(c.slot_ids.size(), 4)
	eq(c.wave_ids, ["W1", "W2"])
	eq(str(c.initial_units.get("shield", "")), "top_front")
	eq(str(c.initial_units.get("gunner", "")), "top_back")


func test_wave_plans() -> void:
	var c := M0Config.load_variant("base")
	var w1 := WaveDirector.build_plan(c, "W1")
	eq(int(w1["earliest_arrival_offset_tick"]), 480)
	eq(int(w1["preview_offset_tick"]), 300)
	eq((w1["spawns"] as Array).size(), 1)
	eq(str(w1["spawns"][0]["lane"]), "mid")
	eq(str(w1["spawns"][0]["enemy"]), "walker")
	eq(int(w1["spawns"][0]["count"]), 3)
	var w2 := WaveDirector.build_plan(c, "W2")
	eq(int(w2["earliest_arrival_offset_tick"]), 480)
	eq(int(w2["preview_offset_tick"]), 300)
	eq((w2["spawns"] as Array).size(), 2)
	eq(int(w2["spawns"][0]["at_tick"]), 0)
	eq(str(w2["spawns"][0]["lane"]), "bottom")
	eq(int(w2["spawns"][1]["at_tick"]), 240)
	eq(str(w2["spawns"][1]["lane"]), "top")
	eq(int(w2["spawns"][0]["arrival_offset_tick"]), 480)
	eq(int(w2["spawns"][1]["arrival_offset_tick"]), 480)
	var p := WaveDirector.build_plan(c, "P")
	eq(int(p["earliest_arrival_offset_tick"]), 180)
	eq(int(p["preview_offset_tick"]), 0)
	eq((p["spawns"] as Array).size(), 2)
	eq(int(p["spawns"][0]["start_x_units"]), 360)
	eq(int(p["spawns"][1]["start_x_units"]), 180)
	# preview lanes 覆盖全部三条车道（空车道 content=[]）
	var lanes: Array = w2["preview_lanes"]
	eq(lanes.size(), 3)
	eq(str(lanes[0]["lane"]), "top")
	eq(int(lanes[0]["content"][0]["count"]), 2)
	eq(str(lanes[0]["content"][0]["type"]), "runner")
	eq((lanes[1]["content"] as Array).size(), 0)
	eq(str(lanes[2]["lane"]), "bottom")
	eq(str(lanes[2]["content"][0]["type"]), "walker")


func test_2lane_wave_plan_lanes() -> void:
	var c := M0Config.load_variant("2lane")
	var w1 := WaveDirector.build_plan(c, "W1")
	eq((w1["spawns"] as Array).size(), 1)
	eq(str(w1["spawns"][0]["lane"]), "top")
	eq(str(w1["spawns"][0]["enemy"]), "walker")
	eq(int(w1["spawns"][0]["count"]), 3)
	var w2 := WaveDirector.build_plan(c, "W2")
	eq((w2["spawns"] as Array).size(), 2)
	eq(str(w2["spawns"][0]["lane"]), "bottom")
	eq(str(w2["spawns"][1]["lane"]), "top")
	eq(str(w2["spawns"][1]["enemy"]), "runner")
	eq(w2["preview_lanes"].size(), 2)


func test_config_override_knobs() -> void:
	# 可调配置：改一份数据 dict（点位、站位、时长）应直接驱动 M0Config 与模拟。
	var c := M0Config.load_variant("base")
	var data: Dictionary = c.source_data.duplicate(true)
	data["points"]["start"] = 1
	data["points"]["max"] = 5
	data["points"]["move_seconds"] = 0.3
	data["timing"]["preview_seconds"] = 1.0
	data["layouts"]["3lane"]["initial_units"]["shield"] = "top_front"
	var c2 := M0Config.from_dict(data, "base")
	check(c2.is_valid(), "override config valid: " + str(c2.errors))
	eq(c2.start_points, 1)
	eq(c2.max_points, 5)
	eq(c2.move_ticks, 18)
	eq(c2.preview_ticks, 60)
	eq(str(c2.initial_units.get("shield", "")), "top_front")
	var sim := BattleSim.new(c2, 1)
	var snap := sim.get_snapshot()
	eq(int(snap.points), 1)
	eq(int(snap.points_max), 5)
	eq(str(snap.unit_by_id("shield").get("slot", "")), "top_front")
	# 站位合法目标数 = 全部落点 − 自己
	sim.apply_command({"type": "select_unit", "unit": "shield"})
	eq(sim.get_snapshot().valid_targets.size(), 5)
	# move_seconds 0.3 → 18 tick 落位
	sim.apply_command({"type": "move_to", "slot": "bottom_front"})
	for i in range(17):
		sim.step_tick()
	eq(str(sim.get_snapshot().unit_by_id("shield").get("slot", "")), "top_front")
	sim.step_tick()
	eq(str(sim.get_snapshot().unit_by_id("shield").get("slot", "")), "bottom_front")


func test_invalid_config_is_reported() -> void:
	var bad := M0Config.load_variant("no_such_variant")
	check(not bad.is_valid(), "unknown variant should be invalid")
	check(bad.errors.size() > 0, "unknown variant should carry an error")
	var c := M0Config.load_variant("base")
	var data: Dictionary = c.source_data.duplicate(true)
	data.erase("units")
	var broken := M0Config.from_dict(data, "base")
	check(not broken.is_valid(), "missing top-level key should be invalid")
	check(str(broken.errors).contains("units"), "error should name missing field")


func test_tutorial_hints_present() -> void:
	var c := M0Config.load_variant("base")
	eq(c.tutorial_hints.size(), 3)
	var ids: Array = []
	for h in c.tutorial_hints:
		ids.append(str(h.get("id", "")))
	eq(ids, ["hint_targets", "hint_preview", "hint_shield"])
	check(str(c.tutorial_hints[1].get("text", "")).contains("{preview_s}"), "preview hint should be templated")
