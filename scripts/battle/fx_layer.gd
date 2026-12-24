class_name FxLayer
extends Control

## 飘字层：只画伤害数字（受击闪白由 BattlefieldView 负责）；不拦输入。
## 坐标是 BattleScreen 逻辑坐标（由 BattleScreen 把 battlefield 局部坐标换算过来）。

var _items: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func spawn_damage(amount: int, pos: Vector2, color: Color = Color("#ffe08a"), font_size: int = 30) -> void:
	_items.append({"text": "-%d" % amount, "pos": pos, "color": color, "age": 0.0, "life": 0.8, "size": font_size})
	queue_redraw()


func _process(delta: float) -> void:
	if _items.is_empty():
		return
	for it in _items:
		it["age"] = float(it["age"]) + delta
	_items = _items.filter(func(it): return float(it["age"]) < float(it["life"]))
	queue_redraw()


func _draw() -> void:
	if _items.is_empty():
		return
	var font := get_theme_default_font()
	if font == null:
		return
	for it in _items:
		var age: float = float(it["age"])
		var life: float = float(it["life"])
		var alpha: float = clampf(1.0 - age / life, 0.0, 1.0)
		var p: Vector2 = (it["pos"] as Vector2) + Vector2(0.0, -age * 42.0)
		var col: Color = it["color"]
		col.a = alpha
		var shadow := Color(0, 0, 0, alpha * 0.85)
		M0Theme.draw_center_text(self, font, str(it["text"]), p + Vector2(2.0, 2.0), int(it["size"]), shadow)
		M0Theme.draw_center_text(self, font, str(it["text"]), p, int(it["size"]), col)
