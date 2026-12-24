extends "res://tests/m0_test_case.gd"

## 教学提示：3 条、队列、只出现一次（跨实例/重启 via 文件）、可重置、只标准局。


func _tmp_seen(tag: String) -> String:
	return "user://m0_test_tutorial_%s_%d.json" % [tag, Time.get_ticks_usec()]


func _cleanup(p: String) -> void:
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func test_tutorial_triggers_queue_and_order() -> void:
	var cfg := make_cfg("base")
	var path := _tmp_seen("order")
	TutorialHints.reset_seen(path)
	var th := TutorialHints.new(cfg, true, path)
	eq(th.get_text(), "")
	# 第一次预告 → ②
	th.notify_event({"event": "preview_shown"})
	check(th.get_text().contains("看车道和数量"), "预告提示")
	check(th.get_text().contains("3 秒后接敌"), "预告占位符替换成 3")
	th.tick(TutorialHints.SHOW_SECONDS + 0.01)
	eq(th.get_text(), "", "播完即消失")
	# 首次选中盾卫且有可去位置 → ① 然后 ③
	th.notify_event({"event": "unit_selected", "unit": "shield", "has_legal_targets": true})
	check(th.get_text().contains("点亮的落脚点"), "先出①")
	th.tick(TutorialHints.SHOW_SECONDS + 0.01)
	check(th.get_text().contains("盾卫先挨打"), "队列里接着出③")
	th.tick(TutorialHints.SHOW_SECONDS + 0.01)
	eq(th.get_text(), "")
	# 已看过之后同事件不再触发
	th.notify_event({"event": "preview_shown"})
	th.notify_event({"event": "unit_selected", "unit": "shield", "has_legal_targets": true})
	eq(th.get_text(), "")
	_cleanup(path)


func test_tutorial_seen_persists_across_instances_and_reset() -> void:
	var cfg := make_cfg("base")
	var path := _tmp_seen("persist")
	TutorialHints.reset_seen(path)
	var th := TutorialHints.new(cfg, true, path)
	th.notify_event({"event": "preview_shown"})
	check(th.get_text() != "", "第一次触发")
	th.tick(TutorialHints.SHOW_SECONDS + 0.01)
	th.notify_event({"event": "unit_selected", "unit": "shield", "has_legal_targets": true})
	check(th.get_text() != "", "首次选盾卫触发①")
	th.tick(TutorialHints.SHOW_SECONDS + 0.01)
	check(th.get_text() != "", "队列里还有③")
	th.tick(TutorialHints.SHOW_SECONDS + 0.01)
	# 新实例（模拟重开一局 / 重启 App）读 seen → 3 条都不再出现
	var th2 := TutorialHints.new(cfg, true, path)
	th2.notify_event({"event": "preview_shown"})
	eq(th2.get_text(), "", "跨实例只出现一次")
	th2.notify_event({"event": "unit_selected", "unit": "shield", "has_legal_targets": true})
	eq(th2.get_text(), "")
	# 主菜单「重置教学」→ 清 seen → 再次触发
	TutorialHints.reset_seen(path)
	var th3 := TutorialHints.new(cfg, true, path)
	th3.notify_event({"event": "preview_shown"})
	check(th3.get_text().contains("3 秒后接敌"), "重置后可再次出现")
	_cleanup(path)


func test_tutorial_only_standard_and_conditions() -> void:
	var cfg := make_cfg("base")
	var path := _tmp_seen("cond")
	TutorialHints.reset_seen(path)
	# preset / disabled 不触发、不写 seen
	var off := TutorialHints.new(cfg, false, path)
	off.notify_event({"event": "preview_shown"})
	eq(off.get_text(), "")
	eq(off.seen.size(), 0)
	# 没有合法目标时不触发①；选枪手不触发③
	var th := TutorialHints.new(cfg, true, path)
	th.notify_event({"event": "unit_selected", "unit": "gunner", "has_legal_targets": false})
	eq(th.get_text(), "")
	th.notify_event({"event": "unit_selected", "unit": "gunner", "has_legal_targets": true})
	check(th.get_text().contains("点亮的落脚点"), "有合法目标触发①")
	th.tick(TutorialHints.SHOW_SECONDS + 0.01)
	eq(th.get_text(), "", "选枪手不触发③")
	_cleanup(path)


func test_tutorial_preview_text_uses_variant_seconds() -> void:
	var cfg := make_cfg("preview2")
	var path := _tmp_seen("preview2")
	TutorialHints.reset_seen(path)
	var th := TutorialHints.new(cfg, true, path)
	th.notify_event({"event": "preview_shown"})
	check(th.get_text().contains("2 秒后接敌"), "preview2 文案应变成 2 秒")
	_cleanup(path)
