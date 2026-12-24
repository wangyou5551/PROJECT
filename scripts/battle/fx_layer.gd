class_name FxLayer
extends Control

## 飘字层（节点版）：每个伤害数字是一个临时 Label，用 Tween 上浮淡出；不拦输入、无 _draw。


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func spawn_damage(amount: int, pos: Vector2, color: Color = Color("#ffe08a"), font_size: int = 30) -> void:
	var lab := Label.new()
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lab.text = "-%d" % amount
	lab.position = pos + Vector2(-70.0, -26.0)
	lab.size = Vector2(140.0, 44.0)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lab.add_theme_font_size_override("font_size", font_size)
	lab.add_theme_color_override("font_color", color)
	lab.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	lab.add_theme_constant_override("outline_size", 5)
	add_child(lab)

	var tw := create_tween()
	tw.tween_property(lab, "position:y", lab.position.y - 42.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lab, "modulate:a", 0.0, 0.8).set_delay(0.2)
	tw.tween_callback(lab.queue_free)
