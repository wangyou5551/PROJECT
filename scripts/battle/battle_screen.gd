class_name BattleScreen
extends Control

## 战场屏总装：拥有 BattleSession，接住 UI 输入并发命令；只读快照刷新子视图。
## 规则不在这里：选敌、扣点、移动合法性都归 BattleSim。

signal request_restart_same
signal request_preset
signal request_standard
signal request_menu

const TOP_H := 104.0
const PREVIEW_H := 120.0
const BOTTOM_H := 136.0
const PAUSE_SCENE_PATH := "res://scenes/pause_overlay.tscn"
const RESULT_SCENE_PATH := "res://scenes/result_overlay.tscn"

var run_type: String = "standard"
var variant: String = "base"
var tester_id: String = ""
var device_model: String = ""
var log_path_override: String = ""
var seed_override: int = -1
var tutorial_seen_path: String = TutorialHints.SEEN_PATH

var cfg: M0Config
var session: BattleSession
var snapshot: BattleSnapshot
var logger: TelemetryLogger
var hints: TutorialHints
var lifecycle: Lifecycle

var hud: BattleHud
var banner: PreviewBanner
var field: BattlefieldView
var bottom: SelectionPanel
var fx: FxLayer
var debug_overlay: DebugOverlay
var toast: Toast
var pause_overlay: PauseOverlay
var result_overlay: ResultOverlay

var _paused := false
var _result_shown := false
var _pending_events: Array = []
var _pending_taps: Array = []
var _built := false
var _started := false


func configure(rt: String, var_id: String, tester: String, device: String, extra: Dictionary = {}) -> void:
	run_type = rt
	variant = var_id if rt != "preset" else "preset"
	tester_id = tester
	device_model = device
	if extra.has("log_path"):
		log_path_override = str(extra["log_path"])
	if extra.has("seed"):
		seed_override = int(extra["seed"])
	if extra.has("tutorial_seen_path"):
		tutorial_seen_path = str(extra["tutorial_seen_path"])


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if theme == null:
		theme = M0Theme.make_theme()
	_build_ui()
	_start_run()


# ---------------------------------------------------------------------------
# 构建界面
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	if _built:
		return
	_built = true

	var bg := ColorRect.new()
	bg.name = "ScreenBg"
	bg.color = M0Theme.BG
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_fill(bg)

	hud = BattleHud.new()
	hud.name = "Hud"
	add_child(hud)
	hud.anchor_left = 0.0; hud.anchor_top = 0.0; hud.anchor_right = 1.0; hud.anchor_bottom = 0.0
	hud.offset_left = 0.0; hud.offset_top = 0.0; hud.offset_right = 0.0; hud.offset_bottom = TOP_H
	hud.pause_pressed.connect(_on_pause_pressed)
	hud.debug_toggle_requested.connect(_on_debug_toggle)

	banner = PreviewBanner.new()
	banner.name = "PreviewBanner"
	add_child(banner)
	banner.anchor_left = 0.0; banner.anchor_top = 0.0; banner.anchor_right = 1.0; banner.anchor_bottom = 0.0
	banner.offset_left = 0.0; banner.offset_top = TOP_H; banner.offset_right = 0.0; banner.offset_bottom = TOP_H + PREVIEW_H

	field = BattlefieldView.new()
	field.name = "Battlefield"
	add_child(field)
	field.anchor_left = 0.0; field.anchor_top = 0.0; field.anchor_right = 1.0; field.anchor_bottom = 1.0
	field.offset_left = 0.0; field.offset_top = TOP_H + PREVIEW_H; field.offset_right = 0.0; field.offset_bottom = -BOTTOM_H
	field.slot_clicked.connect(_on_slot_clicked)
	field.blank_clicked.connect(_on_blank_clicked)

	bottom = SelectionPanel.new()
	bottom.name = "SelectionPanel"
	add_child(bottom)
	bottom.anchor_left = 0.0; bottom.anchor_top = 1.0; bottom.anchor_right = 1.0; bottom.anchor_bottom = 1.0
	bottom.offset_left = 0.0; bottom.offset_top = -BOTTOM_H; bottom.offset_right = 0.0; bottom.offset_bottom = 0.0
	bottom.cancel_pressed.connect(_on_cancel_pressed)

	fx = FxLayer.new()
	fx.name = "FxLayer"
	add_child(fx)
	_fill(fx)

	toast = Toast.new()
	toast.name = "Toast"
	add_child(toast)
	toast.anchor_left = 0.5; toast.anchor_right = 0.5; toast.anchor_top = 1.0; toast.anchor_bottom = 1.0
	toast.offset_left = -330.0; toast.offset_right = 330.0; toast.offset_top = -(BOTTOM_H + 68.0); toast.offset_bottom = -(BOTTOM_H - 4.0)

	debug_overlay = DebugOverlay.new()
	debug_overlay.name = "DebugOverlay"
	add_child(debug_overlay)
	_fill(debug_overlay)

	pause_overlay = (load(PAUSE_SCENE_PATH) as PackedScene).instantiate() as PauseOverlay
	pause_overlay.name = "PauseOverlay"
	add_child(pause_overlay)
	_fill(pause_overlay)
	pause_overlay.resume_requested.connect(_resume)
	pause_overlay.restart_requested.connect(func(): request_restart_same.emit())
	pause_overlay.menu_requested.connect(func(): request_menu.emit())

	lifecycle = Lifecycle.new()
	lifecycle.name = "Lifecycle"
	add_child(lifecycle)
	lifecycle.auto_pause_requested.connect(_on_auto_pause)
	lifecycle.back_requested.connect(_on_back)


func _fill(c: Control) -> void:
	c.anchor_left = 0.0
	c.anchor_top = 0.0
	c.anchor_right = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = 0.0
	c.offset_top = 0.0
	c.offset_right = 0.0
	c.offset_bottom = 0.0


# ---------------------------------------------------------------------------
# 启动一局
# ---------------------------------------------------------------------------

func _start_run() -> void:
	if _started:
		return
	_started = true
	cfg = M0Config.load_variant(variant)
	if not cfg.is_valid():
		var err := Label.new()
		err.name = "ConfigError"
		err.text = "配置错误：" + "\n".join(cfg.errors)
		err.add_theme_font_size_override("font_size", 26)
		err.add_theme_color_override("font_color", M0Theme.BAD)
		add_child(err)
		return

	field.configure(cfg)
	bottom.configure(cfg)
	hud.configure(cfg)

	var vp := get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = size
	var screen := DisplayServer.screen_get_size()
	if screen.x <= 0 or screen.y <= 0:
		screen = Vector2i(int(round(vp.x)), int(round(vp.y)))

	var seed_value := seed_override
	if seed_value < 0:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		seed_value = rng.randi() & 0x7fffffff

	logger = TelemetryLogger.new(log_path_override if log_path_override != "" else TelemetryLogger.DEFAULT_LOG_PATH)
	var meta := {
		"epoch_ms": int(Time.get_unix_time_from_system() * 1000.0),
		"screen_w": screen.x,
		"screen_h": screen.y,
		"viewport_w": int(round(vp.x)),
		"viewport_h": int(round(vp.y)),
		"device_model": device_model,
		"tester_id": tester_id,
		"seed": seed_value,
	}
	session = BattleSession.new(cfg, logger, meta)
	session.events_emitted.connect(_on_session_events)
	hints = TutorialHints.new(cfg, run_type == M0Types.RUN_TYPE_STANDARD, tutorial_seen_path)
	session.start()
	_sync_now()


func _on_session_events(events: Array) -> void:
	_pending_events.append_array(events)


func _sync_now() -> void:
	if session == null:
		return
	snapshot = session.get_snapshot()
	_flush_pending_events()
	_apply_snapshot()


func _apply_snapshot() -> void:
	if snapshot == null:
		return
	hud.set_snapshot(snapshot)
	banner.set_snapshot(snapshot)
	field.set_snapshot(snapshot)
	bottom.set_state(snapshot, hints.get_text() if hints != null else "")
	debug_overlay.set_snapshot(snapshot)


func _flush_pending_events() -> void:
	if _pending_events.is_empty():
		return
	var evs: Array = _pending_events.duplicate()
	_pending_events.clear()
	if hints != null:
		for e in evs:
			hints.notify_event(e)
	for e in evs:
		var ev_name := str(e.get("event", ""))
		if ev_name == "move_rejected":
			_show_reject_toast(e)
		elif ev_name == "attack_resolved":
			var local := field.anchor_for_event(e)
			var pos := field.position + local + Vector2(0.0, -26.0)
			var col: Color = M0Theme.BAD if str(e.get("target_kind", "")) == "unit" else Color("#ffe08a")
			fx.spawn_damage(int(e.get("damage", 0)), pos, col)
	field.play_events(evs)


func _show_reject_toast(e: Dictionary) -> void:
	var reason := str(e.get("reason", ""))
	var msg := "这里不是可去的位置"
	if reason == M0Types.REASON_NO_POINTS:
		msg = "换位点不足"
	elif reason == M0Types.REASON_MOVING:
		msg = "移动中，等这一步走完"
	toast.show_message(msg)


# ---------------------------------------------------------------------------
# 玩家输入 → 命令（只发命令，判定在 BattleSim）
# ---------------------------------------------------------------------------

func _on_slot_clicked(slot_id: String) -> void:
	if _paused or _result_shown or session == null:
		return
	# 先排队：本帧的 session.advance（战斗 tick）之后才在 _flush_pending_inputs 里生效。
	_pending_taps.append({"kind": "slot", "slot": slot_id})


func _on_blank_clicked() -> void:
	if _paused or _result_shown or session == null:
		return
	_pending_taps.append({"kind": "blank"})


func _on_cancel_pressed() -> void:
	if _paused or _result_shown or session == null:
		return
	_pending_taps.append({"kind": "cancel"})


func _flush_pending_inputs() -> void:
	# 「先打、后走」：每个第 N 帧先跑完 session.advance(delta)（可跑多个 tick），
	# 再处理这一帧收进来的点击 —— 命令逐个看最新快照，所以连点两次也能正确接上。
	while not _pending_taps.is_empty():
		if _paused or _result_shown or session == null or session.finished:
			_pending_taps.clear()
			return
		var tap: Dictionary = _pending_taps.pop_front()
		snapshot = session.get_snapshot()
		if not snapshot.action_allowed:
			continue
		var kind := str(tap.get("kind", ""))
		if kind == "cancel":
			if snapshot.selected_unit != "":
				session.dispatch({"type": M0Types.CMD_CANCEL})
				_sync_now()
		elif kind == "blank":
			if snapshot.selected_unit != "":
				session.dispatch({"type": M0Types.CMD_CANCEL})
				_sync_now()
		elif kind == "slot":
			var slot_id := str(tap.get("slot", ""))
			if snapshot.selected_unit == "":
				var u := snapshot.unit_at_slot(slot_id)
				if not u.is_empty():
					session.dispatch({"type": M0Types.CMD_SELECT, "unit": str(u.get("id", ""))})
					_sync_now()
				continue
			var sel := snapshot.unit_by_id(snapshot.selected_unit)
			if sel.is_empty():
				continue
			if str(sel.get("slot", "")) == slot_id:
				session.dispatch({"type": M0Types.CMD_CANCEL})
			else:
				session.dispatch({"type": M0Types.CMD_MOVE, "slot": slot_id})
			_sync_now()


func _on_pause_pressed() -> void:
	if _paused or _result_shown or session == null or session.finished:
		return
	_pause()


func _pause() -> void:
	if _paused or session == null or session.finished or _result_shown:
		return
	# 暂停前已经收进来的点击仍先按「先打后走」生效；暂停后不再接新指令。
	_flush_pending_inputs()
	session.pause()
	_paused = true
	pause_overlay.visible = true


func _resume() -> void:
	if not _paused:
		return
	session.resume()
	_paused = false
	pause_overlay.visible = false


func _on_auto_pause() -> void:
	if _paused or _result_shown or session == null or session.finished:
		return
	_pause()


func _on_back() -> void:
	if _result_shown:
		request_menu.emit()
		return
	if _paused:
		_resume()
	else:
		_pause()


func _on_debug_toggle() -> void:
	debug_overlay.visible = not debug_overlay.visible
	if debug_overlay.visible:
		debug_overlay.set_snapshot(snapshot)
	debug_overlay.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _result_shown:
			return
		if _paused:
			_resume()
		else:
			_pause()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------
# 每帧推进
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if session == null:
		return
	if not _paused and not session.finished:
		session.advance(delta)
		if hints != null:
			hints.tick(delta)
	_sync_now()
	if not _paused and not _result_shown and not session.finished:
		_flush_pending_inputs()
	if session.finished and not _result_shown:
		_show_result()


func _show_result() -> void:
	if _result_shown or session == null or session.result == null:
		return
	_result_shown = true
	result_overlay = (load(RESULT_SCENE_PATH) as PackedScene).instantiate() as ResultOverlay
	result_overlay.name = "ResultOverlay"
	result_overlay.configure(session.result, run_type, variant, cfg.car_max_hp)
	add_child(result_overlay)
	_fill(result_overlay)
	result_overlay.restart_requested.connect(func(): request_restart_same.emit())
	result_overlay.preset_requested.connect(func(): request_preset.emit())
	result_overlay.standard_requested.connect(func(): request_standard.emit())
	result_overlay.menu_requested.connect(func(): request_menu.emit())


func _exit_tree() -> void:
	if session != null and not session.finished:
		session.close()
