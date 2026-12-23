extends SceneTree
## Headless sim + match-logic tests. Exit code 0 = all pass, 1 = any failure.
## godot --headless --path /home/claude/deckhold --script res://game/tests/run_tests.gd

const Harness = preload("harness.gd")
const SUITES := [
	preload("suite_core.gd"),
	preload("suite_collision.gd"),
	preload("suite_towers.gd"),
	preload("suite_deck.gd"),
	preload("suite_maps.gd"),
	preload("suite_ground.gd"),
	preload("suite_ladder.gd"),
	preload("suite_patterns.gd"),
	preload("suite_cards.gd"),
	preload("suite_unit_data.gd"),
]

var h = Harness.new()


func _initialize() -> void:
	for suite in SUITES:
		suite.new().run(h, _run)
	print("checks: %d, failures: %d" % [h.checks, h.failures.size()])
	for f in h.failures.slice(0, 30):
		print("  FAIL: " + f)
	print("RESULT: " + ("PASS" if h.failures.is_empty() else "FAIL"))
	quit(0 if h.failures.is_empty() else 1)


func _run(name: String, fn: Callable) -> void:
	var before: int = h.failures.size()
	var t0 := Time.get_ticks_msec()
	fn.call()
	print("[%s] %s (%d ms)" % ["ok" if h.failures.size() == before else "FAIL", name,
			Time.get_ticks_msec() - t0])
