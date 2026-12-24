class_name Lifecycle
extends Node

## 生命周期通知 → 信号。BattleScreen 负责「收到信号后暂停/返回」。
## 不自动恢复：切后台/来电后回前台仍停暂停层，由玩家点「继续」。

signal auto_pause_requested
signal back_requested


func _notification(what: int) -> void:
	handle_notification(what)


func handle_notification(what: int) -> bool:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			auto_pause_requested.emit()
			return true
		NOTIFICATION_WM_GO_BACK_REQUEST:
			back_requested.emit()
			return true
	return false
