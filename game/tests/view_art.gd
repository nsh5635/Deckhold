extends SceneTree
## Real-art view checks. Exit 0 = pass.
## godot --headless --path . --script res://game/tests/view_art.gd
## 1. For every attack of both units, team and facing: the frame shown on
##    each sim hit tick is one of the clip's hit frames (and every hit frame
##    is reached on a hit tick).
## 2. Walk clips change frame exactly on the sim's step ticks.
## 3. Mirrored clips are pixel-exact flips with a mirrored feet anchor.
## 4. Facing per team, flip by heading, fallback logged once, card portrait.

const DemoUnits = preload("res://game/view/demo/demo_units.gd")
const UnitView = preload("res://game/view/unit_view.gd")
const Entity = preload("res://game/sim/sim_entity.gd")
const AttackPatterns = preload("res://game/sim/attack_patterns.gd")

var _checks := 0
var _failures: Array[String] = []
var _prov


func _initialize() -> void:
	_prov = DemoUnits.sprite_provider()
	var cards: Dictionary = DemoUnits.cards()
	_hit_sync(cards)
	_walk_steps(cards)
	_mirror()
	_facing_and_fallback(cards)
	print("checks: %d, failures: %d" % [_checks, _failures.size()])
	for f in _failures.slice(0, 20):
		print("  FAIL: " + f)
	print("RESULT: " + ("PASS" if _failures.is_empty() else "FAIL"))
	quit(0 if _failures.is_empty() else 1)


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(msg)


func _hit_sync(cards: Dictionary) -> void:
	for id in cards:
		for team in 2:
			for facing in ["ne", "sw"]:
				for flip in [false, true]:
					for name in cards[id]["attacks"]:
						var a: Dictionary = cards[id]["attacks"][name]
						var c = _prov.clip(id, team, facing, a["clip"], flip, a)
						var reached := {}
						for h in a["hit_ticks"]:
							var f: int = c.frame_at(h)
							reached[f] = true
							_check(f in c.hit_frames, "%s/%d/%s %s: tick %d shows frame %d, hit frames %s (%s)" % [
									id, team, facing, name, h, f, c.hit_frames, c.source])
						for f in c.hit_frames:
							_check(reached.has(f), "%s %s: hit frame %d never on a hit tick" % [id, name, f])
						if c.source == "art":
							_check(c.total_ticks() * a["loops"] == a["total_ticks"], "%s %s: clip %d ticks x%d, sim %d" % [
									id, name, c.total_ticks(), a["loops"], a["total_ticks"]])
						if team == 0 and facing == "ne" and not flip:
							print("    %s %s: hit ticks %s -> frames %s (%s)" % [id, name, a["hit_ticks"],
									a["hit_ticks"].map(func(h): return c.frame_at(h)), c.source])


func _walk_steps(cards: Dictionary) -> void:
	for id in cards:
		var step: int = cards[id]["walk_step"]
		var c = _prov.clip(id, 0, "ne", "walk")
		if c.source != "art":
			print("    %s: no walk art (%s)" % [id, c.source])
			continue
		_check(step > 1, "%s walks with art but walk_step %d" % [id, step])
		for t in range(1, 64):
			var changed: bool = c.frame_at(t) != c.frame_at(t - 1)
			_check(changed == (t % step == 0), "%s walk frame change at tick %d, step %d" % [id, t, step])


func _mirror() -> void:
	var n := 0
	for id in ["swordsman", "goblin_warrior"]:
		for facing in ["ne", "sw"]:
			for name in ["idle", "walk", "attack", "spin", "special", "fall"]:
				var a = _prov.clip(id, 1, facing, name, false)
				var b = _prov.clip(id, 1, facing, name, true)
				if a.source != "art":
					continue
				for i in a.frames.size():
					var ia: Image = a.frames[i].get_image()
					ia.flip_x()
					_check(ia.get_data() == b.frames[i].get_image().get_data(), "%s %s %s frame %d mirror differs" % [
							id, facing, name, i])
					n += 1
				var w: int = a.frames[0].get_width()
				_check(-b.offset.x == w - 1 + a.offset.x and b.offset.y == a.offset.y,
						"%s %s %s anchor %s vs mirrored %s" % [id, facing, name, a.offset, b.offset])
	_check(n > 20, "too few mirrored frames compared (%d)" % n)
	print("    %d mirrored frames pixel-identical" % n)


func _facing_and_fallback(cards: Dictionary) -> void:
	for team in 2:
		var e = Entity.make_unit(1, team, "goblin_warrior",
				AttackPatterns.normalized(cards["goblin_warrior"]), Vector2i(1000, 1000), 0, 0)
		var uv = UnitView.new()
		uv.setup(e, _prov, ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8)), null)
		uv._heading_left = false
		var right_flipped: bool = uv.flipped()
		uv._heading_left = true
		var left_flipped: bool = uv.flipped()
		# ne art looks up-right: mirrored when heading left. sw looks down-left: mirrored heading right.
		_check(right_flipped == (team == 1) and left_flipped == (team == 0),
				"team %d flips: right %s left %s" % [team, right_flipped, left_flipped])
		uv.free()
	var logs_before: int = _prov.logged.size()
	for i in 3:
		_prov.clip("no_such_unit", 0, "ne", "attack", false, {"total_ticks": 10, "hit_ticks": [4]})
	_check(_prov.logged.size() == logs_before + 1, "missing art should be logged exactly once")
	for id in cards:
		var p: Dictionary = _prov.portrait(id, 0)
		_check(p["tex"] != null and p["src"].size == Vector2(32, 40), "%s portrait %s" % [id, p])
		var img: Image = p["tex"].get_image().get_region(Rect2i(p["src"]))
		_check(not img.is_invisible(), "%s portrait crop is empty" % id)
