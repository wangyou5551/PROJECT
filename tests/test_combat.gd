extends "res://tests/m0_test_case.gd"

## S2 战斗规则内核：选敌、射程、首击/间隔、锁敌、挡路、死亡、胜负。


func _clear_enemies(sim: BattleSim) -> void:
	sim.state.enemies.clear()


func _add_enemy(sim: BattleSim, etype: String, lane: String, x_units: int, hp_override: int = -1, seq: int = 900) -> BattleState.EnemyState:
	var ed: Dictionary = sim.cfg.enemy_defs[etype]
	var e := BattleState.EnemyState.new()
	e.seq = seq
	e.id = "x%d" % seq
	e.type = etype
	e.name = str(ed.get("name", etype))
	e.lane = lane
	e.x_units = x_units
	e.max_hp = int(ed["max_hp"]) if hp_override < 0 else hp_override
	e.hp = e.max_hp
	e.damage = int(ed["damage"])
	e.attack_interval_ticks = int(ed["attack_interval_ticks"])
	e.attack_cd = 0
	e.speed_units_per_tick = int(ed["speed_units_per_tick"])
	e.car_damage = int(ed["car_damage"])
	e.alive = true
	e.spawn_tick = -1000
	sim.state.enemies.append(e)
	return e


func test_targeting_unit_priorities() -> void:
	var sim := make_sim()
	_clear_enemies(sim)
	var gunner: BattleState.UnitState = sim.state.unit_by_id("gunner")
	var shield: BattleState.UnitState = sim.state.unit_by_id("shield")
	var far := _add_enemy(sim, "walker", "mid", 361, 999, 1)
	var near := _add_enemy(sim, "walker", "mid", 120, 999, 2)
	var other_lane := _add_enemy(sim, "runner", "top", 10, 999, 3)
	check(Targeting.unit_target(sim.state, gunner) == near, "枪手应优先打本车道最近的（x=120）")
	eq(Targeting.unit_target(sim.state, gunner).id, "x2")
	# 平手时先生成的优先
	var tie := _add_enemy(sim, "walker", "mid", 120, 999, 4)
	eq(Targeting.unit_target(sim.state, gunner).id, "x2")
	near.alive = false
	eq(Targeting.unit_target(sim.state, gunner).id, "x4")
	# 盾卫近战 ≤120：x=121 仍打不到，x=120 能打
	check(Targeting.unit_target(sim.state, shield) == tie, "盾卫近战应能打到 x=120")
	tie.x_units = 121
	check(Targeting.unit_target(sim.state, shield) == null, "盾卫近战打不到 x=121")
	tie.alive = false
	# 枪手射程 360：x=361 不行，x=360 行
	far.x_units = 360
	eq(Targeting.unit_target(sim.state, gunner).id, "x1")
	far.x_units = 361
	check(Targeting.unit_target(sim.state, gunner) == null, "枪手打不到 x=361")
	# 其他 lanes 的敌人永远不是本 lane 单位的目标
	far.alive = false
	check(Targeting.unit_target(sim.state, gunner) == null, "只打本车道")
	check(other_lane.alive, "sanity")


func test_targeting_enemy_front_then_back_and_lanes() -> void:
	var sim := make_sim()
	_clear_enemies(sim)
	var e_mid := _add_enemy(sim, "walker", "mid", 0, 999, 10)
	var e_top := _add_enemy(sim, "walker", "top", 0, 999, 11)
	var e_bottom := _add_enemy(sim, "walker", "bottom", 0, 999, 12)
	# 默认：中路盾卫前、枪手后 → 敌先打盾卫
	eq(Targeting.enemy_target(sim.state, e_mid).id, "shield")
	# 分路场景：把枪手挪到上路前排，则上路打枪手，中路仍打盾卫
	var gunner: BattleState.UnitState = sim.state.unit_by_id("gunner")
	gunner.slot_id = "top_front"
	gunner.lane = "top"
	gunner.row = "front"
	eq(Targeting.enemy_target(sim.state, e_top).id, "gunner")
	eq(Targeting.enemy_target(sim.state, e_mid).id, "shield")
	check(Targeting.enemy_target(sim.state, e_bottom) == null, "下路没人 → 无目标（应走车）")
	# 盾卫倒地 → 中路改打后排枪手（先把枪手放回中路后排）
	gunner.slot_id = "mid_back"
	gunner.lane = "mid"
	gunner.row = "back"
	sim.state.unit_by_id("shield").alive = false
	eq(Targeting.enemy_target(sim.state, e_mid).id, "gunner")
	# 未到前排线（x>0）不能打
	e_mid.x_units = 1
	check(Targeting.enemy_target(sim.state, e_mid) == null, "x>0 还未到前线，不能打")


func test_first_hit_immediate_and_attack_interval() -> void:
	# W1 基线：枪手 t=2.0 第一次出手（进入 3 格射程时冷却 0），之后每 0.9 秒。
	var sim := make_sim()
	sim.drain_events()
	var ev: Array = []
	while sim.state.tick < 510 and not sim.is_over():
		sim.step_tick()
		ev.append_array(sim.drain_events())
	var shots: Array = []
	for a in all_of(ev, "attack_resolved"):
		if str(a.get("attacker", "")) == "gunner":
			shots.append(a)
	check(shots.size() >= 5, "W1 枪手至少开 5 枪")
	eq(int(shots[0].get("t_ms", -1)), 2000)
	eq(int(shots[1].get("t_ms", -1)), 2900)
	eq(int(shots[2].get("t_ms", -1)), 3800)
	eq(int(shots[3].get("t_ms", -1)), 4700)
	# 敌人首击：到达前排线的同一 tick（t=8.0）立即打，先前不挨打
	var first_enemy: Dictionary = {}
	for a in all_of(ev, "attack_resolved"):
		if str(a.get("attacker_kind", "")) == "enemy":
			first_enemy = a
			break
	eq(int(first_enemy.get("t_ms", -1)), 8000)
	eq(str(first_enemy.get("target", "")), "shield")
	eq(int(first_enemy.get("target_hp", -1)), 152)


func test_shield_tanks_front_gunner_unharmed() -> void:
	# F09：同车道盾卫在前，敌人先打盾卫；W1 全程枪手不掉血。
	var sim := make_sim()
	sim.drain_events()
	var ev: Array = []
	for i in range(510):
		if sim.is_over():
			break
		sim.step_tick()
		ev.append_array(sim.drain_events())
	eq(sim.state.unit_by_id("shield").hp, 152, "W1 盾卫只吃 e2 的 8 点")
	eq(sim.state.unit_by_id("gunner").hp, 85, "枪手全程没掉血")
	# 所有敌方攻击（W1 只有最后一只行尸到达前台）都打在盾卫上
	for a in all_of(ev, "attack_resolved"):
		if str(a.get("attacker_kind", "")) == "enemy":
			eq(str(a.get("target", "")), "shield")
	eq(count_event(ev, "unit_down"), 0)


func test_attack_tick_before_same_tick_move_and_lock() -> void:
	# F10：t=8.0 的敌方攻击照常命中；玩家在战斗 tick 之后才开始换位。
	var sim := make_sim()
	sim.drain_events()
	step_collect(sim, 479)
	sim.apply_command({"type": "select_unit", "unit": "shield"})
	sim.drain_events()
	var ev480 := step_collect(sim, 1)
	var enemy_hit: Dictionary = {}
	for a in all_of(ev480, "attack_resolved"):
		if str(a.get("attacker_kind", "")) == "enemy":
			enemy_hit = a
	eq(int(enemy_hit.get("t_ms", -1)), 8000)
	eq(str(enemy_hit.get("target", "")), "shield")
	eq(sim.state.unit_by_id("shield").hp, 152)
	# 同 tick 选完人之后发 move_to：先打后走，伤害不被取消
	var ok := sim.apply_command({"type": "move_to", "slot": "top_front"})
	check(ok, "应能在攻击 tick 后开始换位")
	var mv := sim.drain_events()
	var ms := find_event(mv, "move_start")
	eq(int(ms.get("t_ms", -1)), 8000)
	eq(str(ms.get("from", "")), "mid_front")
	eq(int(ms.get("points_before", -1)), 2)
	eq(int(ms.get("points_after", -1)), 1)


func test_landing_tick_attack_uses_origin_slot() -> void:
	# 到期 tick 仍按出发格先挨打，之后才落位；下一 tick 起按新格选敌。
	var sim := make_sim()
	sim.drain_events()
	_clear_enemies(sim)
	var e := _add_enemy(sim, "walker", "mid", 0, 9999, 50)
	sim.state.unit_by_id("shield").attack_cd = 9999
	sim.state.unit_by_id("gunner").attack_cd = 9999
	var ok := sim.apply_command({"type": "select_unit", "unit": "shield"})
	check(ok, "select shield")
	ok = sim.apply_command({"type": "move_to", "slot": "top_front"})
	check(ok, "move shield to top_front")
	sim.drain_events()
	# 移动开始后设敌攻冷却 = 36：第 36 个 step 顶部减到 0 → 在落位之前出手
	e.attack_cd = 36
	var ev: Array = []
	for i in range(36):
		sim.step_tick()
		ev.append_array(sim.drain_events())
	eq(sim.state.tick, 36)
	eq(sim.state.unit_by_id("shield").slot_id, "top_front", "到期 tick 结尾应已落位")
	eq(sim.state.unit_by_id("shield").hp, 152, "到期 tick 的攻击仍按出发格命中盾卫")
	var hit: Dictionary = {}
	for a in all_of(ev, "attack_resolved"):
		if str(a.get("attacker_kind", "")) == "enemy":
			hit = a
	eq(str(hit.get("target", "")), "shield")
	eq(int(hit.get("t_ms", -1)), 600)
	# 下一 tick 起按新格选敌：中路敌人现在只看到枪手
	eq(Targeting.enemy_target(sim.state, e).id, "gunner")


func test_enemy_walks_to_car_then_car_hit_and_reacts_to_landing() -> void:
	# 无目标敌人过线后继续走车；同车道有人落位 → 下一 tick 停步改打。
	var sim := make_sim()
	sim.drain_events()
	_clear_enemies(sim)
	# 原 W1 的三只怪已被清掉：把两个我方单位都放到中路也没关系。
	# 让一个敌人位于上路前排线后（已过线），上路此时没人。
	var e := _add_enemy(sim, "walker", "top", -60, 9999, 60)
	e.attack_cd = 50
	e.speed_units_per_tick = 1
	sim.state.unit_by_id("shield").attack_cd = 9999
	sim.state.unit_by_id("gunner").attack_cd = 9999
	sim.drain_events()
	# 先往 tick 走 1：无目标 → 走上路的车
	sim.step_tick()
	sim.drain_events()
	eq(e.x_units, -61, "无目标时继续走向车")
	# 盾卫在上路落位大约需 0.6s：从 t=1 开始选+移，end_tick=1+36=37
	sim.apply_command({"type": "select_unit", "unit": "shield"})
	sim.apply_command({"type": "move_to", "slot": "top_front"})
	sim.drain_events()
	# 走到落位 tick 前：期间敌人继续走向车
	for i in range(35):
		sim.step_tick()
		sim.drain_events()
	eq(sim.state.tick, 36)
	check(e.x_units < -61, "落位前无目标，敌继续走车")
	var x_before_land := e.x_units
	# tick 37：本 tick 的敌人移动仍在落位之前 → 按旧站位再走一步；随后才落位。
	sim.step_tick()
	sim.drain_events()
	eq(sim.state.tick, 37)
	eq(sim.state.unit_by_id("shield").slot_id, "top_front", "tick 37 结尾完成了落位")
	eq(e.x_units, x_before_land - 1, "落位 tick 的敌人移动还看不到新格")
	var x_after_land := e.x_units
	# 下一 tick：同车道有人 → 停步改打（这里把冷却置 0，直接验证这一 tick 出手）
	e.attack_cd = 0
	sim.step_tick()
	var ev_next := sim.drain_events()
	eq(sim.state.tick, 38)
	eq(e.x_units, x_after_land, "下一 tick 停步（不改 x）")
	var enemy_attack: Dictionary = {}
	for a in all_of(ev_next, "attack_resolved"):
		if str(a.get("attacker_kind", "")) == "enemy":
			enemy_attack = a
	eq(str(enemy_attack.get("target", "")), "shield", "过线敌人被落位拉回后改打盾卫")


func test_all_units_down_immediate_loss() -> void:
	# 用 W1 的 t=8.0 行尸收尾：把两人血量调残且让枪手停火，等行尸二次攻击打穿。
	var sim := make_sim()
	sim.drain_events()
	step_collect(sim, 479)
	sim.state.unit_by_id("shield").hp = 8
	sim.state.unit_by_id("gunner").hp = 6
	sim.state.unit_by_id("shield").attack_cd = 9999
	sim.state.unit_by_id("gunner").attack_cd = 9999
	var ev: Array = []
	for i in range(200):
		if sim.is_over():
			break
		sim.step_tick()
		ev.append_array(sim.drain_events())
	check(sim.is_over(), "应已结束")
	eq(sim.state.phase, M0Types.Phase.LOST)
	eq(str(sim.state.run_result.get("result", "")), "lose")
	eq(str(sim.state.run_result.get("reason", "")), "all_units_down")
	eq(count_event(ev, "unit_down"), 2)
	var re := find_event(ev, "run_end")
	eq(str(re.get("reason", "")), "all_units_down")
	# 两人都倒地后不再接受任何操作
	check(not sim.apply_command({"type": "select_unit", "unit": "shield"}), "结束后命令无效")
	eq(sim.state.tick, int(re.get("total_ms", -1)) * 60 / 1000 + (0 if int(re.get("total_ms", -1)) * 60 % 1000 == 0 else 0), "sanity: tick/time一致近似")


func test_car_zero_loss_via_preset_no_move() -> void:
	var sim := make_sim("preset")
	sim.drain_events()
	var ev: Array = []
	for i in range(500):
		if sim.is_over():
			break
		sim.step_tick()
		ev.append_array(sim.drain_events())
	eq(sim.state.phase, M0Types.Phase.LOST)
	eq(str(sim.state.run_result.get("reason", "")), "car_destroyed")
	eq(int(sim.state.run_result.get("car_hp", -1)), 0)
	eq(int(sim.state.run_result.get("leaks", -1)), 4)
	eq(count_event(ev, "car_hit"), 4)
	eq(count_event(ev, "enemy_down"), 4)
	# 撞车一次敌人就消失（没有存活敌人）
	var alive := 0
	for e in sim.state.enemies:
		if e.alive:
			alive += 1
	eq(alive, 0)
	# 车归零先判失败：不应再有 wave_clear
	eq(count_event(ev, "wave_clear"), 0)
