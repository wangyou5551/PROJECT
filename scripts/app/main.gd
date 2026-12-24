extends Control

## App 外壳：主题、安全区、主菜单 ↔ 战场屏切换；持有当前标准局变体与测试者信息。
## 不写战斗规则（BattleSim）也不写具体界面（MainMenu / BattleScreen）。

const MENU_SCENE_PATH := "res://scenes/main_menu.tscn"
const BATTLE_SCENE_PATH := "res://scenes/battle_screen.tscn"
const PREFS_PATH := "user://m0_prefs.cfg"

var current_variant: String = "base"
var tester_id: String = ""
var device_model: String = ""

# 测试/脚本可覆盖：不碰真实 prefs 与真实日志。
var persist_prefs: bool = true
var log_path_override: String = ""
var tutorial_seen_path_override: String = ""
var safe_insets_override: Dictionary = {}

var _screen: Control = null
var _safe_host: Control
var _bg: ColorRect


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = M0Theme.make_theme()
	ThemeDB.fallback_font = theme.default_font
	ThemeDB.fallback_font_size = 22
	_build_shell()
	_load_prefs()
	_show_menu()
	resized.connect(_apply_safe_insets)


func _build_shell() -> void:
	_bg = ColorRect.new()
	_bg.name = "AppBackground"
	_bg.color = M0Theme.BG
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_fill(_bg)

	_safe_host = Control.new()
	_safe_host.name = "SafeHost"
	add_child(_safe_host)
	_safe_host.anchor_left = 0.0
	_safe_host.anchor_top = 0.0
	_safe_host.anchor_right = 1.0
	_safe_host.anchor_bottom = 1.0
	_apply_safe_insets()


func _fill(c: Control) -> void:
	c.anchor_left = 0.0
	c.anchor_top = 0.0
	c.anchor_right = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = 0.0
	c.offset_top = 0.0
	c.offset_right = 0.0
	c.offset_bottom = 0.0


func _apply_safe_insets() -> void:
	if _safe_host == null:
		return
	var vp := get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = size
	var ins := {"left": 0, "top": 0, "right": 0, "bottom": 0}
	# 安全区只对移动端有意义；PC 窗口化时 DisplayServer 的屏幕/安全工作区
	# 和 1280×720 窗口不是同一坐标空间，套用会把画面莫名压扁。
	if not safe_insets_override.is_empty():
		ins = {
			"left": int(safe_insets_override.get("left", 0)),
			"top": int(safe_insets_override.get("top", 0)),
			"right": int(safe_insets_override.get("right", 0)),
			"bottom": int(safe_insets_override.get("bottom", 0)),
		}
	elif OS.has_feature("mobile"):
		ins = SafeArea.insets_for_current_window(vp)
	_safe_host.offset_left = float(ins.get("left", 0))
	_safe_host.offset_top = float(ins.get("top", 0))
	_safe_host.offset_right = -float(ins.get("right", 0))
	_safe_host.offset_bottom = -float(ins.get("bottom", 0))


# ---------------------------------------------------------------------------
# 偏好（测试者编号、设备型号、当前变体）
# ---------------------------------------------------------------------------

func _load_prefs() -> void:
	if not persist_prefs:
		return
	var cf := ConfigFile.new()
	if cf.load(PREFS_PATH) != OK:
		return
	var v := str(cf.get_value("m0", "variant", "base"))
	if VariantCatalog.is_standard_variant(v):
		current_variant = v
	tester_id = str(cf.get_value("m0", "tester_id", ""))
	device_model = str(cf.get_value("m0", "device_model", ""))


func _save_prefs() -> void:
	if not persist_prefs:
		return
	var cf := ConfigFile.new()
	cf.set_value("m0", "variant", current_variant)
	cf.set_value("m0", "tester_id", tester_id)
	cf.set_value("m0", "device_model", device_model)
	cf.save(PREFS_PATH)


# ---------------------------------------------------------------------------
# 切屏
# ---------------------------------------------------------------------------

func _clear_screen() -> void:
	if _screen != null:
		if _screen.get_parent() == _safe_host:
			_safe_host.remove_child(_screen)
		_screen.queue_free()
		_screen = null


func _show_menu() -> void:
	_clear_screen()
	var menu := (load(MENU_SCENE_PATH) as PackedScene).instantiate() as MainMenu
	menu.initial_variant = current_variant
	menu.initial_tester = tester_id
	menu.initial_device = device_model
	menu.start_standard_requested.connect(_on_start_standard)
	menu.start_preset_requested.connect(_on_start_preset)
	menu.variant_changed.connect(_on_variant_changed)
	_safe_host.add_child(menu)
	_screen = menu


func _on_variant_changed(v: String) -> void:
	if VariantCatalog.is_standard_variant(v):
		current_variant = v
		_save_prefs()


func _on_start_standard(v: String, tester: String, device: String) -> void:
	current_variant = v if VariantCatalog.is_standard_variant(v) else "base"
	tester_id = tester
	device_model = device
	_save_prefs()
	_start_battle("standard", current_variant)


func _on_start_preset(tester: String, device: String) -> void:
	tester_id = tester
	device_model = device
	_save_prefs()
	_start_battle("preset", "preset")


func _start_battle(rt: String, var_id: String) -> void:
	_clear_screen()
	var scr := (load(BATTLE_SCENE_PATH) as PackedScene).instantiate() as BattleScreen
	var extra: Dictionary = {}
	if log_path_override != "":
		extra["log_path"] = log_path_override
	if tutorial_seen_path_override != "":
		extra["tutorial_seen_path"] = tutorial_seen_path_override
	scr.configure(rt, var_id, tester_id, device_model, extra)
	scr.request_restart_same.connect(_on_request_restart_same)
	scr.request_preset.connect(_on_request_preset)
	scr.request_standard.connect(_on_request_standard)
	scr.request_menu.connect(_on_request_menu)
	_safe_host.add_child(scr)
	_screen = scr


func _on_request_restart_same() -> void:
	if _screen is BattleScreen:
		var b := _screen as BattleScreen
		var rt := b.run_type
		var vid := b.variant
		_start_battle(rt, vid if rt == "standard" else "preset")


func _on_request_preset() -> void:
	_start_battle("preset", "preset")


func _on_request_standard() -> void:
	_start_battle("standard", current_variant)


func _on_request_menu() -> void:
	_show_menu()
