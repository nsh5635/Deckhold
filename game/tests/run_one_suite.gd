extends SceneTree
## Runs one sim test suite: godot --headless --path . --script res://game/tests/run_one_suite.gd -- suite_patterns
const Harness = preload("harness.gd")
var h = Harness.new()


func _initialize() -> void:
	var name: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "suite_patterns"
	load("res://game/tests/%s.gd" % name).new().run(h, func(n, fn):
		var before: int = h.failures.size()
		fn.call()
		print("[%s] %s" % ["ok" if h.failures.size() == before else "FAIL", n]))
	print("checks: %d, failures: %d" % [h.checks, h.failures.size()])
	for f in h.failures.slice(0, 30):
		print("  FAIL: " + f)
	print("RESULT: " + ("PASS" if h.failures.is_empty() else "FAIL"))
	quit(0 if h.failures.is_empty() else 1)
