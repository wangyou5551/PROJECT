extends SceneTree

## headless 测试入口：
##   & $env:GODOT_PATH --headless --path PROJECT --script res://tests/run_tests.gd

const TEST_DIR := "res://tests"
const BASE := "res://tests/m0_test_case.gd"


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func():
		print("=== WATCHDOG TIMEOUT: 测试超过 120 秒，强制退出 ===")
		quit(2)
	)
	var files: Array = []
	var da := DirAccess.open(TEST_DIR)
	if da != null:
		for f in da.get_files():
			if f.begins_with("test_") and f.ends_with(".gd"):
				files.append(f)
	files.sort()
	var filter := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--filter="):
			filter = a.substr(9)
	var total := 0
	var passed := 0
	var failed := 0
	var failed_names: Array = []
	for fname in files:
		var script = load(TEST_DIR.path_join(fname))
		if script == null or not script.can_instantiate():
			print("[FAIL] could not load ", fname)
			failed += 1
			failed_names.append(fname + " (load)")
			continue
		var inst = script.new()
		var methods: Array = []
		for m in inst.get_method_list():
			var mn := str(m.get("name", ""))
			if mn.begins_with("test_") and not methods.has(mn):
				methods.append(mn)
		methods.sort()
		for mn in methods:
			if filter != "" and not (fname + "::" + mn).contains(filter) and not fname.contains(filter):
				continue
			total += 1
			inst.failures.clear()
			await inst.call(mn)
			if inst.failures.is_empty():
				passed += 1
				print("[PASS] %s::%s" % [fname, mn])
			else:
				failed += 1
				failed_names.append("%s::%s" % [fname, mn])
				print("[FAIL] %s::%s" % [fname, mn])
				for msg in inst.failures:
					print("       - ", msg)
	print("")
	print("=== TEST SUMMARY total=%d passed=%d failed=%d ===" % [total, passed, failed])
	if failed > 0:
		print("FAILED: ", failed_names)
	quit(1 if failed > 0 else 0)
