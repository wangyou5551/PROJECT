class_name BattleSession
extends RefCounted

## 一局的生命周期：按 cfg.tick_hz 的固定步长累加器、暂停、命令入口、遥测转发、结果摘要。
## 这里不写规则；规则全在 BattleSim。

signal events_emitted(events: Array)
signal run_finished(result: SessionResult)

const MAX_FRAME_DELTA := 0.25
const EPS := 0.000001

var cfg: M0Config
var sim: BattleSim
var logger: TelemetryLogger
var run_type: String = "standard"
var variant: String = "base"
var run_seed: int = 0
var paused: bool = false
var accumulator: float = 0.0
var finished: bool = false
var result: SessionResult = null

var _meta: Dictionary = {}
var _started := false
var _run_end_sent := false
var _preset_logged := false
var _preset_had_input := false
var _preset_first_action_ms: Variant = null


func _init(config: M0Config, telemetry_logger: TelemetryLogger, meta: Dictionary = {}) -> void:
	cfg = config
	logger = telemetry_logger
	run_type = config.run_type
	variant = config.variant
	_meta = meta.duplicate(true)
	run_seed = int(meta.get("seed", -1))
	if run_seed < 0:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		run_seed = rng.randi() & 0x7fffffff
	sim = BattleSim.new(cfg, run_seed)


func start() -> void:
	if _started:
		return
	_started = true
	var meta: Dictionary = _meta.duplicate(true)
	meta["seed"] = run_seed
	if not meta.has("epoch_ms"):
		meta["epoch_ms"] = int(Time.get_unix_time_from_system() * 1000.0)
	for k in ["screen_w", "screen_h", "viewport_w", "viewport_h"]:
		if not meta.has(k):
			meta[k] = 0
	meta["device_model"] = str(meta.get("device_model", ""))
	meta["tester_id"] = str(meta.get("tester_id", ""))
	logger.start_session(run_type, variant, meta)
	_drain_and_dispatch()


func get_snapshot() -> BattleSnapshot:
	return sim.get_snapshot()


# ---------------------------------------------------------------------------
# 时间推进：墙钟 → 60Hz 固定 tick；暂停不累计；恢复清零累加器（绝不补帧）
# ---------------------------------------------------------------------------

func advance(delta_sec: float) -> void:
	if paused or finished or delta_sec <= 0.0:
		return
	accumulator += minf(delta_sec, MAX_FRAME_DELTA)
	var tick_seconds := 1.0 / float(cfg.tick_hz)
	var guard := 0
	while accumulator + EPS >= tick_seconds:
		accumulator -= tick_seconds
		sim.step_tick()
		_drain_and_dispatch()
		guard += 1
		if finished or guard > 64:
			break
	if accumulator < EPS:
		accumulator = 0.0
	if finished:
		accumulator = 0.0


func advance_ticks(count: int) -> void:
	## 测试/回放用：直接步进整数 tick，不走墙钟累加。
	for i in range(count):
		if paused or finished:
			return
		sim.step_tick()
		_drain_and_dispatch()


func pause() -> void:
	if finished:
		return
	paused = true
	accumulator = 0.0


func resume() -> void:
	if finished:
		return
	paused = false
	accumulator = 0.0


func dispatch(command: Dictionary) -> bool:
	if paused or finished:
		return false
	var cmd_type := str(command.get("type", ""))
	if run_type == M0Types.RUN_TYPE_PRESET and not _preset_logged:
		if cmd_type in [M0Types.CMD_SELECT, M0Types.CMD_MOVE, M0Types.CMD_CANCEL]:
			_preset_had_input = true
			if _preset_first_action_ms == null:
				_preset_first_action_ms = sim.time_ms()
	var ok: bool = sim.apply_command(command)
	_drain_and_dispatch()
	return ok


func close() -> void:
	## 会话被丢弃前调用：若 P 在 3 秒预告内就被重开/回菜单，补一条 preset_shown。
	if run_type == M0Types.RUN_TYPE_PRESET and not _preset_logged:
		_emit_preset_shown(sim.state.tick >= sim.state.preview_end_tick)


# ---------------------------------------------------------------------------
# 事件 → 遥测白名单
# ---------------------------------------------------------------------------

func _drain_and_dispatch() -> void:
	var events: Array = sim.drain_events()
	var ended_now := false
	for e in events:
		var ev_name := str(e.get("event", ""))
		if TelemetrySchema.is_telemetry_event(ev_name):
			logger.log_event(ev_name, e)
		if ev_name == "run_end":
			result = SessionResult.from_dict(e)
			finished = true
			ended_now = true
	if run_type == M0Types.RUN_TYPE_PRESET:
		_maybe_log_preset_shown()
	if not events.is_empty():
		events_emitted.emit(events)
	if ended_now and not _run_end_sent:
		_run_end_sent = true
		run_finished.emit(result)


func _maybe_log_preset_shown() -> void:
	if _preset_logged:
		return
	if sim.state.tick >= sim.state.preview_end_tick:
		_emit_preset_shown(true)


func _emit_preset_shown(full_played: bool) -> void:
	if _preset_logged:
		return
	_preset_logged = true
	logger.log_event("preset_shown", {
		"t_ms": sim.time_ms(),
		"preview_seconds": cfg.preview_seconds,
		"full_preview_played": full_played,
		"no_input": not _preset_had_input,
		"first_action_t_ms": _preset_first_action_ms,
	})
