class_name SafeArea
extends RefCounted

## 安全区换算（纯函数，供真机与 UI 契约测试用）。
## DisplayServer.get_display_safe_area() 是屏幕像素坐标；这里按比例换到逻辑视口坐标。


static func insets_for_viewport(screen_size: Vector2i, safe_rect: Rect2i, viewport_size: Vector2) -> Dictionary:
	var out := {"left": 0, "top": 0, "right": 0, "bottom": 0}
	if screen_size.x <= 0 or screen_size.y <= 0:
		return out
	if safe_rect.size.x <= 0 or safe_rect.size.y <= 0:
		return out
	var left_px := maxi(0, safe_rect.position.x)
	var top_px := maxi(0, safe_rect.position.y)
	var right_px := maxi(0, screen_size.x - (safe_rect.position.x + safe_rect.size.x))
	var bottom_px := maxi(0, screen_size.y - (safe_rect.position.y + safe_rect.size.y))
	var rx := viewport_size.x / float(screen_size.x)
	var ry := viewport_size.y / float(screen_size.y)
	out["left"] = int(round(left_px * rx))
	out["top"] = int(round(top_px * ry))
	out["right"] = int(round(right_px * rx))
	out["bottom"] = int(round(bottom_px * ry))
	return out


static func insets_for_current_window(viewport_size: Vector2) -> Dictionary:
	var screen := DisplayServer.screen_get_size()
	if screen.x <= 0 or screen.y <= 0:
		return {"left": 0, "top": 0, "right": 0, "bottom": 0}
	return insets_for_viewport(screen, DisplayServer.get_display_safe_area(), viewport_size)
