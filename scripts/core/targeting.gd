class_name Targeting
extends RefCounted

## 「谁打谁」的纯函数——只有这两个入口会决定目标。


static func unit_target(state: BattleState, unit: BattleState.UnitState):
	# 只打本车道、射程内；越靠近我方（x 越小）越优先；平手先生成的优先。
	var best = null
	for e in state.enemies:
		if not e.alive or e.lane != unit.lane:
			continue
		if e.x_units > unit.range_units:
			continue
		if best == null or e.x_units < best.x_units or (e.x_units == best.x_units and e.seq < best.seq):
			best = e
	return best


static func enemy_target(state: BattleState, enemy: BattleState.EnemyState):
	# 同车道先前排活人、再后排活人。x>0 时还未到前排线，不能打。
	if enemy.x_units > 0:
		return null
	var front = null
	var back = null
	for u in state.units:
		if not u.alive or u.lane != enemy.lane:
			continue
		if u.row == "front":
			front = u
		elif u.row == "back":
			back = u
	if front != null:
		return front
	return back


static func has_lane_target(state: BattleState, enemy: BattleState.EnemyState) -> bool:
	return enemy_target(state, enemy) != null
