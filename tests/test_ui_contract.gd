extends "res://tests/m0_test_case.gd"

## F20 布局/触屏契约 + UI 交互链路（headless SubViewport 1280×720）。
## 视觉是否“好看/看懂”仍交用户，这里只做量化与接线验证。


func _tmp_path(tag: String) -> String:
	return "user://m0_ui_%s_%d_%d.jsonl" % [tag, Time.get_ticks_usec(), randi() % 100000]


func _rm(path: String) -> void:
	if path != "" and FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _new_viewport_1280() -> SubViewport:
	var st := Engine.get_main_loop() as SceneTree
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	st.root.add_child(vp)
	return vp


func test_safe_area_math_20_9_and_notch() -> void:
	# 2400×1080 屏幕、两侧刘海 88/24 → 1600×720 逻辑视口
	var ins := SafeArea.insets_for_viewport(Vector2i(2400, 1080), Rect2i(88, 0, 2288, 1080), Vector2(1600, 720))
	eq(int(ins["left"]), 59)
	eq(int(ins["right"]), 16)
	eq(int(ins["top"]), 0)
	eq(int(ins["bottom"]), 0)
	# 安全区完整 = 0
	var full: Dictionary = SafeArea.insets_for_viewport(Vector2i(2400, 1080), Rect2i(0, 0, 2400, 1080), Vector2(1280, 720))
	eq(int(full["left"]), 0); eq(int(full["right"]), 0); eq(int(full["top"]), 0); eq(int(full["bottom"]), 0)
	# 无显示信息 → 全 0（不炸）
	var z: Dictionary = SafeArea.insets_for_viewport(Vector2i(0, 0), Rect2i(0, 0, 0, 0), Vector2(1280, 720))
	eq(int(z["left"]), 0)


func test_battlefield_slot_hit_rects_at_1280x720() -> void:
	# 新的节点化战场：6 个落脚点是真正的 Button 节点，热区来自节点布局，不再自绘。
	var st := Engine.get_main_loop() as SceneTree
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 360)
	st.root.add_child(vp)
	await st.process_frame
	var view := BattlefieldView.new()
	view.configure(make_cfg("base"))
	view.size = Vector2(1280.0, 360.0)
	vp.add_child(view)
	await st.process_frame
	await st.process_frame
	var rects := view.get_slot_rects()
	eq(rects.size(), 6)
	for sid in rects.keys():
		var r: Rect2 = rects[sid]
		check(r.size.x >= 104.0 and r.size.y >= 104.0, "落脚点热区 ≥104×104: %s -> %s" % [str(sid), str(r.size)])
		check(r.position.x >= 0.0 and r.end.x <= 1280.0, "slot in field width")
		check(r.position.y >= 0.0 and r.end.y <= 360.0, "slot in field height")
	check(rects["top_front"].position.x > rects["top_back"].position.x, "前排在后排右边")
	approx(rects["mid_front"].position.y - rects["top_front"].position.y, 120.0, 0.01)
	approx(rects["bottom_front"].position.y - rects["mid_front"].position.y, 120.0, 0.01)
	# 6 个落脚点互不重叠
	var ids := rects.keys()
	for i in range(ids.size()):
		for j in range(i + 1, ids.size()):
			check(not (rects[ids[i]] as Rect2).intersects(rects[ids[j]] as Rect2), "slots must not overlap")
	# 节点化验证：Button / Label / ProgressBar 是真节点，不再 Line2D/GridContainer/_draw
	eq(view.find_children("*", "Button", true, false).size(), 6, "6 个落脚点都是 Button 节点")
	check(view.get_slot_button("top_front") is Button, "get_slot_button 返回 Button")
	check(view.find_children("*", "Label", true, false).size() >= 6, "车道/单位文字是 Label")
	check(view.find_children("*", "ProgressBar", true, false).size() >= 2, "单位血条是 ProgressBar 节点")
	check(view.find_children("*", "Line2D", true, false).is_empty(), "不应有棋盘格线节点")
	check(view.find_children("*", "GridContainer", true, false).is_empty(), "不应有 GridContainer 格线")
	var src := FileAccess.get_file_as_string("res://scripts/battle/battlefield_view.gd")
	check(not src.contains("func _draw"), "BattlefieldView 不再有 _draw")
	vp.remove_child(view); view.queue_free()
	await st.process_frame

	var view2 := BattlefieldView.new()
	view2.configure(make_cfg("2lane"))
	view2.size = Vector2(1280.0, 360.0)
	vp.add_child(view2)
	await st.process_frame
	await st.process_frame
	var rects2 := view2.get_slot_rects()
	eq(rects2.size(), 4)
	for sid2 in rects2.keys():
		var r2: Rect2 = rects2[sid2]
		check(r2.size.x >= 104.0 and r2.size.y >= 104.0)
	check(not rects2.has("mid_front"), "2lane 无中路")
	eq(view2.find_children("*", "Button", true, false).size(), 4, "2lane 4 个 Button")
	vp.remove_child(view2); view2.queue_free()
	st.root.remove_child(vp); vp.queue_free()
	await st.process_frame


func test_battle_screen_layout_1280x720() -> void:
	var st := Engine.get_main_loop() as SceneTree
	var vp := _new_viewport_1280()
	await st.process_frame
	var logp := _tmp_path("layout_log")
	var seenp := _tmp_path("layout_seen")
	var scr := (load("res://scenes/battle_screen.tscn") as PackedScene).instantiate() as BattleScreen
	scr.process_mode = Node.PROCESS_MODE_DISABLED
	scr.configure("standard", "base", "T-UI", "PC", {"log_path": logp, "seed": 7, "tutorial_seen_path": seenp})
	vp.add_child(scr)
	await st.process_frame
	scr._sync_now()
	eq(scr.size, Vector2(1280, 720))
	eq(scr.field.size, Vector2(1280, 360))
	eq(scr.hud.size, Vector2(1280, 104))
	eq(scr.banner.size, Vector2(1280, 120))
	eq(scr.bottom.size, Vector2(1280, 136))
	approx(scr.hud.position.y, 0.0)
	approx(scr.banner.position.y, 104.0)
	approx(scr.field.position.y, 224.0)
	approx(scr.bottom.position.y, 584.0)
	check(scr.banner.position.y + scr.banner.size.y <= scr.field.position.y + 0.01, "banner 不压战场")
	check(scr.field.position.y + scr.field.size.y <= scr.bottom.position.y + 0.01, "底部条不压战场")
	var pause_btn := scr.hud.get_node("PauseButton") as Button
	eq(pause_btn.size, Vector2(104, 104))
	check(pause_btn.position.x + pause_btn.size.x <= 1280.01)
	var cancel_btn := scr.bottom.get_node("CancelButton") as Button
	eq(cancel_btn.size, Vector2(140, 104))
	var slot_rects := scr.field.get_slot_rects()
	eq(slot_rects.size(), 6)
	for sid in slot_rects.keys():
		var r: Rect2 = slot_rects[sid]
		check(r.size.x >= 104.0 and r.size.y >= 104.0, "slot target >=104")
	eq(scr.snapshot.wave_id, "W1")
	eq(scr.snapshot.points, 2)
	eq(scr.snapshot.car_hp, 40)
	check(scr.theme != null)
	# 节点化：这一屏的文字/血条/按钮都是真节点，不是 _draw
	check(scr.find_children("*", "Label", true, false).size() >= 20, "界面文字使用 Label 节点")
	check(scr.find_children("*", "Button", true, false).size() >= 8, "可点控件使用 Button 节点")
	check(scr.find_children("*", "ProgressBar", true, false).size() >= 3, "车耐久/单位血条使用 ProgressBar 节点")
	for sub in ["app", "battle", "core", "platform", "telemetry", "ui"]:
		for fn in DirAccess.get_files_at("res://scripts/" + sub):
			if fn.ends_with(".gd"):
				var src := FileAccess.get_file_as_string("res://scripts/%s/%s" % [sub, fn])
				check(not src.contains("func _draw"), "不再有 _draw 自绘: %s/%s" % [sub, fn])
				check(not src.contains("queue_redraw"), "不再有 queue_redraw: %s/%s" % [sub, fn])
	# no scroll container; anchors cover screen
	check(scr.find_children("*", "ScrollContainer", true, false).is_empty(), "整屏不滚动")
	# cleanup
	vp.remove_child(scr)
	scr.queue_free()
	st.root.remove_child(vp)
	vp.queue_free()
	await st.process_frame
	_rm(logp)
	_rm(seenp)


func _gui_click_slot(scr: BattleScreen, sid: String) -> void:
	# 节点化后：点是真正的 SlotView(Button)，pressed → view.slot_clicked → screen。
	var btn := scr.field.get_slot_button(sid) as Button
	if btn == null:
		check(false, "找不到 slot button: " + sid)
		return
	btn.pressed.emit()
	scr._flush_pending_inputs()
	scr._sync_now()


func _gui_click_blank(scr: BattleScreen) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = Vector2(1000.0, 300.0)
	scr.field._gui_input(ev)
	scr._flush_pending_inputs()
	scr._sync_now()


func test_battle_screen_click_flow_through_ui() -> void:
	# 真正的屏幕接线：field.slot_clicked / blank_clicked → BattleScreen → 命令 → 快照 → 子视图
	var st := Engine.get_main_loop() as SceneTree
	var vp := _new_viewport_1280()
	await st.process_frame
	var logp := _tmp_path("click_log")
	var seenp := _tmp_path("click_seen")
	var scr := (load("res://scenes/battle_screen.tscn") as PackedScene).instantiate() as BattleScreen
	scr.process_mode = Node.PROCESS_MODE_DISABLED
	scr.configure("standard", "base", "T-UI", "PC", {"log_path": logp, "seed": 7, "tutorial_seen_path": seenp})
	vp.add_child(scr)
	await st.process_frame
	eq(scr.snapshot.tick, 0, "process_mode=DISABLED 后不会被帧驱动")
	# 点盾卫 → 选中；合法目标 5（4 空 + 队友）——走 SlotView(Button).pressed → 信号接线
	_gui_click_slot(scr, "mid_front")
	eq(scr.snapshot.selected_unit, "shield")
	eq(scr.snapshot.valid_targets.size(), 5)
	check(scr.hints.get_text().contains("点亮的落脚点"), "首次选中+有合法目标 → 教学①")
	# 呼吸高亮：每帧 set_state 不能把脉动时钟归零（评审 P1 回归）
	var glow_slot := scr.field.get_slot_button("top_front")
	glow_slot._process(0.12)
	var g_a1: float = glow_slot._glow.modulate.a
	scr._sync_now()
	approx(glow_slot._glow.modulate.a, g_a1, 0.0001, "set_snapshot 每帧不重置呼吸高亮")
	glow_slot._process(0.12)
	var g_a2: float = glow_slot._glow.modulate.a
	check(absf(g_a2 - g_a1) > 0.005, "合法目标高亮在呼吸（alpha 应变化）")
	# 点空白 → 取消，不扣点
	_gui_click_blank(scr)
	eq(scr.snapshot.selected_unit, "")
	eq(scr.snapshot.points, 2)
	# 选中 → 点上路空位：立刻扣点；0.6 秒后落位
	_gui_click_slot(scr, "mid_front")
	_gui_click_slot(scr, "top_front")
	eq(scr.snapshot.points, 1)
	eq(scr.snapshot.selected_unit, "")
	eq(str(scr.snapshot.unit_by_id("shield").get("slot", "")), "mid_front")
	scr.session.advance_ticks(36)
	scr._sync_now()
	eq(str(scr.snapshot.unit_by_id("shield").get("slot", "")), "top_front")
	# 0 点时选人可查看但无亮格；点目标 → toast「换位点不足」
	scr.session.sim.state.points = 0
	scr._sync_now()
	_gui_click_slot(scr, "top_front")   # 选中盾卫
	eq(scr.snapshot.selected_unit, "shield")
	eq(scr.snapshot.valid_targets.size(), 0)
	_gui_click_slot(scr, "bottom_front")
	check(scr.toast.visible, "应弹 toast")
	eq(scr.toast.text, "换位点不足")
	eq(scr.snapshot.points, 0)
	eq(str(scr.snapshot.unit_by_id("shield").get("slot", "")), "top_front")
	# 暂停按钮 → 暂停层；继续 → 恢复
	(scr.hud.get_node("PauseButton") as Button).pressed.emit()
	check(scr._paused, "暂停按钮应进入暂停")
	check(scr.pause_overlay.visible, "暂停层可见")
	eq(scr.snapshot.selected_unit, "shield", "暂停保留已选中的高亮")
	_gui_click_slot(scr, "bottom_front")  # 暂停中点击应被忽略（不排队、不移动）
	eq(scr.snapshot.selected_unit, "shield", "暂停中点击不改变选中")
	eq(scr.snapshot.points, 0, "暂停中点击不扣点")
	var tick_paused := scr.session.get_snapshot().tick
	scr.session.advance_ticks(30)
	eq(scr.session.get_snapshot().tick, tick_paused, "暂停中 tick 不动")
	scr._resume()
	check(not scr._paused and not scr.pause_overlay.visible, "继续后恢复")
	eq(scr.toast.text, "换位点不足")
	# 切后台通知 → 自动暂停；返回键：进入暂停 → 再按恢复
	scr.lifecycle.handle_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(scr._paused and scr.pause_overlay.visible, "FOCUS_OUT 自动暂停")
	scr._resume()
	scr.lifecycle.handle_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(scr._paused, "返回键先暂停")
	scr.lifecycle.handle_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not scr._paused, "暂停层再按返回键=继续")
	# 长按车耐久 3 秒 → 调试叠加层
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(80.0, 40.0)
	scr.hud._gui_input(press)
	scr.hud._process(3.1)
	check(scr.debug_overlay.visible, "长按车耐久 3 秒 → 调试叠加")
	scr._on_debug_toggle()
	check(not scr.debug_overlay.visible, "再按/再切可关")
	# cleanup
	vp.remove_child(scr); scr.queue_free(); st.root.remove_child(vp); vp.queue_free()
	await st.process_frame
	_rm(logp); _rm(seenp)


func test_main_menu_contract() -> void:
	var st := Engine.get_main_loop() as SceneTree
	var vp := _new_viewport_1280()
	await st.process_frame
	var menu := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	menu.initial_variant = "base"
	vp.add_child(menu)
	await st.process_frame
	eq(menu.size, Vector2(1280, 720))
	eq(menu._variant_opt.item_count, 6)
	eq(str(menu._variant_opt.get_item_metadata(menu._variant_opt.selected)), "base")
	# 主行动按钮 ≥104 高；配置控件 ≥96（最紧的 720p@320dpi 下 96px=48dp；1080p@420dpi@1.5 下≈55dp）
	var b_std := menu.find_child("StartStandardButton", true, false) as Button
	var b_pre := menu.find_child("StartPresetButton", true, false) as Button
	check(b_std.size.y >= 104.0, "开始标准局 ≥104")
	check(b_pre.size.y >= 104.0, "1 点题入口 ≥104")
	for nm in ["VariantOption", "TesterIdEdit", "DeviceModelEdit", "ResetTutorialButton", "ExportLogButton"]:
		var c := menu.find_child(nm, true, false) as Control
		check(c != null, "menu control exists: " + nm)
		if c != null:
			check(c.size.y >= 96.0, "%s 高度 ≥96 逻辑px（≥48dp）" % nm)
	# 无可见的页面滚动容器（OptionButton 的弹出列表内部可能自带 ScrollContainer，但它不显示）
	for scnode in menu.find_children("*", "ScrollContainer", true, false):
		check(not (scnode as Control).is_visible_in_tree(), "主菜单不应有可见的页面滚动容器")
	# 从主菜单发「标准局」和「1 点题」信号（入口）
	(menu.find_child("TesterIdEdit", true, false) as LineEdit).text = "T01"
	(menu.find_child("DeviceModelEdit", true, false) as LineEdit).text = "PC-Test"
	var got_std: Array = []
	var got_pre: Array = []
	var got_var: Array = []
	menu.start_standard_requested.connect(func(v, t, d): got_std.append([v, t, d]))
	menu.start_preset_requested.connect(func(t, d): got_pre.append([t, d]))
	menu.variant_changed.connect(func(v): got_var.append(v))
	b_std.pressed.emit()
	eq(got_std.size(), 1)
	eq(str(got_std[0][0]), "base")
	eq(str(got_std[0][1]), "T01")
	eq(str(got_std[0][2]), "PC-Test")
	b_pre.pressed.emit()
	eq(got_pre.size(), 1)
	eq(str(got_pre[0][1]), "PC-Test")
	# 变体下拉：选第 3 项（preview2）→ variant_changed
	menu._variant_opt.select(2)
	menu._variant_opt.item_selected.emit(2)
	eq(str(got_var[got_var.size() - 1]), "preview2")
	# 按钮仍不溢出 720：主菜单内容最小高度 ≤720
	var root_v := menu.find_child("MenuRoot", true, false) as Control
	check(root_v.size.y <= 720.01, "主菜单内容应在 720 内")
	vp.remove_child(menu); menu.queue_free(); st.root.remove_child(vp); vp.queue_free()
	await st.process_frame


func test_pause_overlay_contract() -> void:
	var st := Engine.get_main_loop() as SceneTree
	var vp := _new_viewport_1280()
	await st.process_frame
	var po := (load("res://scenes/pause_overlay.tscn") as PackedScene).instantiate() as PauseOverlay
	vp.add_child(po)
	await st.process_frame
	eq(po.visible, false, "初始隐藏")
	po.visible = true
	var got := {"resume": 0, "restart": 0, "menu": 0}
	po.resume_requested.connect(func(): got["resume"] += 1)
	po.restart_requested.connect(func(): got["restart"] += 1)
	po.menu_requested.connect(func(): got["menu"] += 1)
	for nm in ["PauseContinueButton", "PauseRestartButton", "PauseMenuButton"]:
		var b := po.find_child(nm, true, false) as Button
		check(b != null, "pause button exists: " + nm)
		if b != null:
			check(b.size.y >= 104.0, "暂停按钮 ≥104 高: " + nm)
	(po.find_child("PauseContinueButton", true, false) as Button).pressed.emit()
	eq(int(got["resume"]), 1)
	(po.find_child("PauseRestartButton", true, false) as Button).pressed.emit()
	eq(int(got["restart"]), 1)
	(po.find_child("PauseMenuButton", true, false) as Button).pressed.emit()
	eq(int(got["menu"]), 1)
	vp.remove_child(po); po.queue_free(); st.root.remove_child(vp); vp.queue_free()
	await st.process_frame


func _fake_result(win: bool, reason: String = "clear") -> SessionResult:
	var r := SessionResult.new()
	r.result = "win" if win else "lose"
	r.reason = "clear" if win else reason
	r.total_ms = 25800 if win else 7000
	r.total_moves = 2 if win else 0
	r.leaks = 2 if win else 4
	r.car_hp = 20 if win else 0
	r.units_hp = {"shield": 140, "gunner": 85}
	return r


func test_result_overlay_contract_standard_and_preset() -> void:
	var st := Engine.get_main_loop() as SceneTree
	var vp := _new_viewport_1280()
	await st.process_frame
	# 标准局胜利：有「重来 / 来一道 1 点题 / 返回主菜单」
	var ro := (load("res://scenes/result_overlay.tscn") as PackedScene).instantiate() as ResultOverlay
	ro.configure(_fake_result(true), "standard", "base", make_cfg("base").car_max_hp)
	vp.add_child(ro)
	await st.process_frame
	eq((ro.find_child("ResultTitle", true, false) as Label).text, "清场！")
	var stats_text := (ro.find_child("ResultStats", true, false) as Label).text
	check(stats_text.contains("25.8"), "stats 用时")
	check(stats_text.contains("换位次数"), "stats 换位次数")
	check(stats_text.contains("漏怪数"), "stats 漏怪数")
	check(stats_text.contains("剩余车耐久"), "stats 车耐久")
	check(ro.find_child("ResultPresetButton", true, false) != null, "标准局结算可进 1 点题")
	for nm in ["ResultRestartButton", "ResultPresetButton", "ResultMenuButton"]:
		var b := ro.find_child(nm, true, false) as Button
		check(b != null and b.size.y >= 104.0, "result button ≥104: " + nm)
	var got_preset := [false]
	ro.preset_requested.connect(func(): got_preset[0] = true)
	(ro.find_child("ResultPresetButton", true, false) as Button).pressed.emit()
	check(got_preset[0], "标准局结算 → 1 点题入口")
	# P 结算：再刷一次 / 回标准局 / 返回主菜单
	var ro2 := (load("res://scenes/result_overlay.tscn") as PackedScene).instantiate() as ResultOverlay
	ro2.configure(_fake_result(true), "preset", "preset", make_cfg("base").car_max_hp)
	vp.add_child(ro2)
	await st.process_frame
	check((ro2.find_child("ResultTitle", true, false) as Label).text.contains("1 点题"), "P 结算显示 1 点题")
	check(ro2.find_child("ResultStandardButton", true, false) != null, "P 结算可回标准局")
	check(ro2.find_child("ResultRestartButton", true, false) != null, "P 结算可再刷")
	var got_std := [false]
	ro2.standard_requested.connect(func(): got_std[0] = true)
	(ro2.find_child("ResultStandardButton", true, false) as Button).pressed.emit()
	check(got_std[0], "P 结算 → 回到标准局入口")
	# 失败标题示例
	var ro3 := (load("res://scenes/result_overlay.tscn") as PackedScene).instantiate() as ResultOverlay
	ro3.configure(_fake_result(false, "all_units_down"), "standard", "base", make_cfg("base").car_max_hp)
	vp.add_child(ro3)
	await st.process_frame
	eq((ro3.find_child("ResultTitle", true, false) as Label).text, "全员倒地")
	vp.remove_child(ro); ro.queue_free()
	vp.remove_child(ro2); ro2.queue_free()
	vp.remove_child(ro3); ro3.queue_free()
	st.root.remove_child(vp); vp.queue_free()
	await st.process_frame


func test_main_scene_flow_and_entries() -> void:
	# App 外壳：主菜单 ↔ 标准局 ↔ 1 点题 ↔ 主菜单；用覆盖路径避免污染真实 prefs/log。
	var st := Engine.get_main_loop() as SceneTree
	var vp := _new_viewport_1280()
	await st.process_frame
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var logp := _tmp_path("mainflow_log")
	var seenp := _tmp_path("mainflow_seen")
	main.persist_prefs = false
	main.log_path_override = logp
	main.tutorial_seen_path_override = seenp
	vp.add_child(main)
	await st.process_frame
	await st.process_frame
	check(main._screen is MainMenu, "主场景启动进主菜单")
	main._screen.process_mode = Node.PROCESS_MODE_DISABLED
	# 主菜单按「开始标准局」
	main._screen.start_standard_requested.emit("base", "T01", "PC-Main")
	await st.process_frame
	await st.process_frame
	check(main._screen is BattleScreen, "应切到战场屏")
	var bs := main._screen as BattleScreen
	bs.process_mode = Node.PROCESS_MODE_DISABLED
	bs._sync_now()
	eq(bs.run_type, "standard")
	eq(bs.tester_id, "T01")
	eq(bs.device_model, "PC-Main")
	eq(bs.snapshot.wave_id, "W1")
	eq(bs.snapshot.points, 2)
	var old_sid := bs.session.logger.session_id
	# 重来 → 新一局（新 session_id，回初始）
	bs.request_restart_same.emit()
	var bs2 := main._screen as BattleScreen
	check(bs2 != null and bs2 != bs, "重来应是新屏幕/新会话")
	if bs2 != null:
		bs2.process_mode = Node.PROCESS_MODE_DISABLED  # 在下一帧前先关掉，断言 tick 必须 0 才不 flaky
	await st.process_frame
	if bs2 != null:
		bs2._sync_now()
		eq(bs2.snapshot.wave_id, "W1")
		eq(bs2.snapshot.tick, 0, "重来后新局 tick 0")
		eq(bs2.snapshot.points, 2)
	ne(bs2.session.logger.session_id, old_sid, "重来应新 session_id")
	# 回标准局入口在 P 结果页；这里直接验证 main 的 P/标准切换
	main._on_request_preset()
	await st.process_frame
	var bs3 := main._screen as BattleScreen
	bs3.process_mode = Node.PROCESS_MODE_DISABLED
	bs3._sync_now()
	eq(bs3.run_type, "preset")
	eq(bs3.snapshot.points, 1)
	eq(bs3.snapshot.wave_id, "P")
	check(not bs3.snapshot.preview.is_empty(), "P 开场即有 3 秒预告")
	main._on_request_standard()
	await st.process_frame
	var bs4 := main._screen as BattleScreen
	check(bs4.run_type == "standard", "回标准局用当前变体")
	main._on_request_menu()
	await st.process_frame
	check(main._screen is MainMenu, "返回主菜单")
	vp.remove_child(main); main.queue_free(); st.root.remove_child(vp); vp.queue_free()
	await st.process_frame
	_rm(logp); _rm(seenp)



func test_ui_input_is_processed_after_combat_tick() -> void:
	# 先打、后走：t=8.0 的敌攻 tick 之后才处理这一帧的点击；move_start 落在 t_ms=8000。
	var st := Engine.get_main_loop() as SceneTree
	var vp := _new_viewport_1280()
	await st.process_frame
	var logp := _tmp_path("queue_log")
	var seenp := _tmp_path("queue_seen")
	var scr := (load("res://scenes/battle_screen.tscn") as PackedScene).instantiate() as BattleScreen
	scr.process_mode = Node.PROCESS_MODE_DISABLED
	scr.configure("standard", "base", "T-UI", "PC", {"log_path": logp, "seed": 7, "tutorial_seen_path": seenp})
	vp.add_child(scr)
	await st.process_frame
	scr._sync_now()
	scr.session.advance_ticks(479)
	scr._sync_now()
	eq(scr.snapshot.tick, 479)
	eq(int(scr.snapshot.unit_by_id("shield").get("hp", 0)), 160)
	check(scr.banner._preview_box.visible, "tick479 预告箱可见")
	var pb_rect := scr.banner._preview_box.get_global_rect()
	var bb_rect := scr.banner.get_global_rect()
	check(pb_rect.end.y <= bb_rect.end.y + 0.01, "预告条内容不越出 banner: %.1f vs %.1f" % [pb_rect.end.y, bb_rect.end.y])
	_gui_click_slot(scr, "mid_front")   # 选中（helper 会 flush 输入）
	eq(scr.snapshot.selected_unit, "shield")
	# 只排队，不立刻 flush：等下一次 _process 先跑 tick 480 的敌攻，再处理这次点击
	scr._on_slot_clicked("top_front")
	eq(scr.snapshot.points, 2, "排队阶段还没扣点")
	eq(scr.snapshot.selected_unit, "shield")
	scr._process(1.0 / 60.0)
	eq(scr.snapshot.tick, 480)
	eq(int(scr.snapshot.unit_by_id("shield").get("hp", 0)), 152, "先吃 tick480 的 8 点")
	eq(scr.snapshot.points, 1, "clicks after combat tick")
	eq(str(scr.snapshot.unit_by_id("shield").get("slot", "")), "mid_front")
	eq(bool(scr.snapshot.unit_by_id("shield").get("moving", false)), true)
	eq(int(scr.session.sim.state.pending_move.end_tick), 516, "480 + 36 tick")
	# 日志里的 move_start 应是 t_ms=8000（不是 7983）
	var last_move: Dictionary = {}
	for line in read_log_lines(scr.logger):
		if str(line.get("event", "")) == "move_start":
			last_move = line
	eq(int(last_move.get("t_ms", -1)), 8000)
	vp.remove_child(scr); scr.queue_free(); st.root.remove_child(vp); vp.queue_free()
	await st.process_frame
	_rm(logp); _rm(seenp)



func test_main_20_9_with_notch_insets_stays_in_safe_area() -> void:
	# 20:9 逻辑视口 1600×720 + 注入刘海 inset（左 44 / 右 24）：套在 safe_host 上，关键控件都在安全区内。
	var st := Engine.get_main_loop() as SceneTree
	var vp := _new_viewport_1280()
	vp.size = Vector2i(1600, 720)
	await st.process_frame
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var logp := _tmp_path("209_log")
	var seenp := _tmp_path("209_seen")
	main.persist_prefs = false
	main.log_path_override = logp
	main.tutorial_seen_path_override = seenp
	main.safe_insets_override = {"left": 44, "top": 0, "right": 24, "bottom": 0}
	vp.add_child(main)
	await st.process_frame
	await st.process_frame
	var safe_rect := Rect2(44.0, 0.0, 1532.0, 720.0)
	var host_rect: Rect2 = main._safe_host.get_global_rect()
	check(absf(host_rect.position.x - 44.0) <= 1.0, "safe_host left 44")
	check(absf(host_rect.size.x - 1532.0) <= 1.0, "safe_host width 1532")
	eq(main._screen.size, Vector2(1532, 720))
	var menu := main._screen as MainMenu
	check(menu != null, "menu")
	for nm in ["StartStandardButton", "StartPresetButton", "VariantOption", "ExportLogButton"]:
		var c := menu.find_child(nm, true, false) as Control
		check(c != null, nm)
		if c != null:
			var r := c.get_global_rect()
			check(r.position.x >= safe_rect.position.x - 0.5 and r.end.x <= safe_rect.end.x + 0.5, "%s 在安全区内" % nm)
			check(r.size.y >= 96.0, "%s 触控高度" % nm)
	# 菜单 root 内容不应宽过 safe_host（1160 < 1532）
	var root_v := menu.find_child("MenuRoot", true, false) as Control
	check(root_v.size.x <= 1532.0 + 0.5 and root_v.size.y <= 720.0 + 0.5, "菜单内容在 20:9 + 安全区内")
	# 进标准局：战场也按 1532 宽渲染；落点在安全区、HUD 不越界
	main._on_start_standard("base", "T20", "PC-209")
	await st.process_frame
	await st.process_frame
	var scr := main._screen as BattleScreen
	check(scr != null and scr.size == Vector2(1532, 720), "battle 1532×720")
	scr.process_mode = Node.PROCESS_MODE_DISABLED
	scr._sync_now()
	eq(scr.field.size, Vector2(1532, 360))
	var field_rect := scr.field.get_global_rect()
	check(field_rect.position.x >= 44.0 and field_rect.end.x <= 1576.0 + 0.5, "field in safe area")
	var rects := scr.field.get_slot_rects()
	eq(rects.size(), 6)
	for sid in rects.keys():
		var local: Rect2 = rects[sid]
		var gr := Rect2(field_rect.position + local.position, local.size)
		check(gr.position.x >= 44.0 and gr.end.x <= 1576.0 + 0.5, "slot in safe width: " + str(sid))
		check(gr.size.x >= 104.0 and gr.size.y >= 104.0, "slot hit size")
	var pb_rect := (scr.hud.get_node("PauseButton") as Control).get_global_rect()
	check(pb_rect.end.x <= 1576.0 + 0.5 and pb_rect.position.x >= 44.0, "pause in safe width")
	var cb_rect := (scr.bottom.get_node("CancelButton") as Control).get_global_rect()
	check(cb_rect.end.x <= 1576.0 + 0.5 and cb_rect.position.x >= 44.0, "cancel in safe width")
	vp.remove_child(main); main.queue_free(); st.root.remove_child(vp); vp.queue_free()
	await st.process_frame
	_rm(logp); _rm(seenp)



func test_slot_button_receives_real_mouse_click() -> void:
	# 节点化回归：不调方法，直接用 SubViewport.push_input 发真实鼠标事件。
	# 需要 process 开启（process_mode=DISABLED 时 Control 不接收 GUI 输入）；用 set_process(false) 只停 _process，输入仍走。
	var st := Engine.get_main_loop() as SceneTree
	var vp := _new_viewport_1280()
	await st.process_frame
	var logp := _tmp_path("realclick_log")
	var seenp := _tmp_path("realclick_seen")
	var scr := (load("res://scenes/battle_screen.tscn") as PackedScene).instantiate() as BattleScreen
	scr.configure("standard", "base", "T-UI", "PC", {"log_path": logp, "seed": 7, "tutorial_seen_path": seenp})
	vp.add_child(scr)
	await st.process_frame
	scr.set_process(false)
	scr._sync_now()
	var t0 := scr.snapshot.tick

	var c1 := (scr.field.get_slot_rects()["mid_front"] as Rect2).get_center() + scr.field.position
	for ph in ["move", "press", "release"]:
		var ev: InputEvent
		if ph == "move":
			var mm := InputEventMouseMotion.new()
			mm.position = c1
			mm.global_position = c1
			ev = mm
		else:
			var mb := InputEventMouseButton.new()
			mb.button_index = MOUSE_BUTTON_LEFT
			mb.pressed = ph == "press"
			mb.position = c1
			mb.global_position = c1
			mb.button_mask = MOUSE_BUTTON_MASK_LEFT if ph == "press" else 0
			ev = mb
		vp.push_input(ev, true)
		await st.process_frame
	scr._flush_pending_inputs()
	scr._sync_now()
	eq(scr.snapshot.tick, t0, "set_process(false) 冻结 tick")
	eq(scr.snapshot.selected_unit, "shield", "真实鼠标点击 SlotView(Button) → 选中盾卫")
	eq(scr.snapshot.valid_targets.size(), 5)
	# 再点一个合法目标：真实鼠标 → 扣 1 点并开始移动
	var c2 := (scr.field.get_slot_rects()["top_front"] as Rect2).get_center() + scr.field.position
	var mm2 := InputEventMouseMotion.new(); mm2.position = c2; mm2.global_position = c2; vp.push_input(mm2, true); await st.process_frame
	var p1 := InputEventMouseButton.new(); p1.button_index = MOUSE_BUTTON_LEFT; p1.pressed = true; p1.position = c2; p1.global_position = c2; p1.button_mask = MOUSE_BUTTON_MASK_LEFT; vp.push_input(p1, true); await st.process_frame
	var p2 := InputEventMouseButton.new(); p2.button_index = MOUSE_BUTTON_LEFT; p2.pressed = false; p2.position = c2; p2.global_position = c2; vp.push_input(p2, true); await st.process_frame
	scr._flush_pending_inputs()
	scr._sync_now()
	eq(scr.snapshot.points, 1, "真实鼠标点 top_front → 扣 1 点")
	eq(scr.snapshot.selected_unit, "", "移动开始后清空选中")
	check(bool(scr.snapshot.unit_by_id("shield").get("moving", false)), "真实鼠标点击让盾卫开始移动")
	vp.remove_child(scr); scr.queue_free(); st.root.remove_child(vp); vp.queue_free()
	await st.process_frame
	_rm(logp); _rm(seenp)
