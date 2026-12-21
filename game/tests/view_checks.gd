extends SceneTree
## Static view checks. Exit 0 = pass.
## godot --headless --path . --script res://game/tests/view_checks.gd
## 1. Layout: arena size from the sim config, safe zones respected, hand fits.
## 2. Palette: every view colour and every generated texture uses master68
##    only, with fully opaque or fully clear pixels.
## 3. No hardcoded arena size (32 rows / 768 px) left in view / input / main.
## 4. Result banner shows 승리/패배/무승부 on match_over (short match).

const Sim = preload("res://game/sim/sim.gd")
const SimConfig = preload("res://game/sim/sim_config.gd")
const Layout = preload("res://game/view/layout.gd")
const HandLayout = preload("res://game/view/hud/hand_layout.gd")
const ViewColors = preload("res://game/view/view_colors.gd")
const Palette = preload("res://game/view/palette.gd")
const Provider = preload("res://game/view/art/procedural_sprite_provider.gd")
const TowerArt = preload("res://game/view/art/tower_art.gd")
const FxArt = preload("res://game/view/art/fx_art.gd")
const Dither = preload("res://game/view/art/dither.gd")
const DemoUnits = preload("res://game/view/demo/demo_units.gd")
const HudView = preload("res://game/view/hud/hud_view.gd")
const BattleClock = preload("res://game/view/battle_clock.gd")

var _checks := 0
var _failures: Array[String] = []


func _initialize() -> void:
	_layout()
	_palette()
	_no_hardcoded_size()
	_banner()
	print("checks: %d, failures: %d" % [_checks, _failures.size()])
	for f in _failures.slice(0, 20):
		print("  FAIL: " + f)
	print("RESULT: " + ("PASS" if _failures.is_empty() else "FAIL"))
	quit(0 if _failures.is_empty() else 1)


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(msg)


func _layout() -> void:
	var cfg: Dictionary = DemoUnits.config()
	Layout.configure(cfg)
	_check(Layout.rows == cfg["arena_rows"] and Layout.cols == cfg["arena_cols"], "layout ignores config")
	_check(Layout.arena_h() == 672 and Layout.arena_w() == 432, "arena %dx%d" % [Layout.arena_w(), Layout.arena_h()])
	_check(Layout.ARENA_Y >= Layout.SAFE_TOP + 16, "top HUD row does not clear the 62 px zone")
	var hand_h := Layout.SCREEN_H - Layout.hand_y()
	_check(hand_h >= 150, "hand area only %d px" % hand_h)
	_check(HandLayout.bottom() <= Layout.HOME_ZONE_Y, "hand reaches into the home zone (%d)" % HandLayout.bottom())
	_check(HandLayout.card_rect(0).position.y - HandLayout.LIFT > Layout.hand_y(), "lifted card hits the arena")
	_check(HandLayout.card_rect(3).end.x <= Layout.SCREEN_W - 4, "cards off screen")
	_check(HandLayout.next_rect().end.x < HandLayout.card_rect(0).position.x, "next slot overlaps cards")
	_check(HandLayout.pip_rect(9).end.x <= Layout.SCREEN_W - 4, "mana bar off screen")
	_check(HandLayout.slot_at(Vector2(200, Layout.HOME_ZONE_Y + 5)) == -1, "home zone is tappable")
	print("    arena y %d..%d, hand %d px (cards to y %d), home zone from y %d" % [Layout.ARENA_Y,
			Layout.hand_y(), hand_h, HandLayout.bottom(), Layout.HOME_ZONE_Y])


func _palette() -> void:
	_check(Palette.colors().size() == 68, "master68 not loaded (%d)" % Palette.colors().size())
	for c in ViewColors.all_colors():
		_check(Palette.has(c), "view colour %s is not in master68" % c.to_html(false))
	var texes: Dictionary = {}
	var prov = Provider.new()
	for card in ["swordsman", "goblin_warrior"]:
		for team in 2:
			var f: Dictionary = prov.get_frames(card, team)
			for i in f["walk"].size():
				texes["%s%d walk%d" % [card, team, i]] = f["walk"][i]
			for i in f["attack"].size():
				texes["%s%d attack%d" % [card, team, i]] = f["attack"][i]
			texes["%s%d ghost" % [card, team]] = Dither.checker(f["walk"][0])
			texes["%s%d dim" % [card, team]] = Dither.dimmed(f["walk"][0])
	for kind in ["side", "keep"]:
		for team in 2:
			texes["%s%d" % [kind, team]] = TowerArt.intact(kind, team)
			texes["%s%d rubble" % [kind, team]] = TowerArt.destroyed(kind, team)
			var sz := TowerArt.size_of(kind)
			_check(sz == (Vector2i(72, 96) if kind == "side" else Vector2i(96, 128)), "tower size %s" % sz)
	texes["shadow"] = FxArt.shadow(26, 9)
	var fprov = DemoUnits.sprite_provider()
	for card in ["swordsman", "goblin_warrior"]:
		for team in 2:
			for facing in ["ne", "sw"]:
				for name in ["idle", "walk", "attack", "special", "spin", "fall", "getup", "hit",
						"knockback", "death"]:
					var c = fprov.clip(card, team, facing, name, false, {"total_ticks": 10, "hit_ticks": [3]})
					if c.source != "art":
						continue
					for i in c.frames.size():
						texes["art %s%d %s %s %d" % [card, team, facing, name, i]] = c.frames[i]
					for i in c.fx.size():
						texes["fx %s %s %s %d" % [card, facing, name, i]] = c.fx[i]
	for i in FxArt.big_spark_frames().size():
		texes["big spark%d" % i] = FxArt.big_spark_frames()[i]
	for i in FxArt.dust_frames().size():
		texes["dust%d" % i] = FxArt.dust_frames()[i]
	var sparks := FxArt.spark_frames()
	for i in sparks.size():
		texes["spark%d" % i] = sparks[i]
	for name in texes:
		var bad := _bad_pixels(texes[name].get_image())
		_check(bad == "", "%s: %s" % [name, bad])
	print("    %d textures and %d view colours checked against master68" % [texes.size(),
			ViewColors.all_colors().size()])


func _bad_pixels(img: Image) -> String:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a8 == 0:
				continue
			if c.a8 != 255:
				return "alpha %d at %d,%d" % [c.a8, x, y]
			if not Palette.has(c):
				return "colour %s at %d,%d" % [c.to_html(false), x, y]
	return ""


func _no_hardcoded_size() -> void:
	var pat := RegEx.create_from_string("\\b(32|768)\\b")
	for dir_path in ["res://game/view", "res://game/view/hud", "res://game/input", "res://game"]:
		var dir := DirAccess.open(dir_path)
		for name in dir.get_files():
			if not name.ends_with(".gd"):
				continue
			var path: String = dir_path + "/" + name
			var lines := FileAccess.get_file_as_string(path).split("\n")
			for i in lines.size():
				var code: String = lines[i].split("#")[0]
				if pat.search(code) != null and (code.contains("row") or code.contains("ROW") \
						or code.contains("ARENA") or code.contains("arena")):
					_failures.append("%s:%d looks like a hardcoded arena size: %s" % [path, i + 1, lines[i].strip_edges()])
			_checks += 1


func _banner() -> void:
	var sim = Sim.new(DemoUnits.config({"match_ticks": 40, "overtime_ticks": 20}), 1)
	var clock = BattleClock.new()
	clock.setup(sim)
	clock.running = false
	root.add_child(clock)
	var hud = HudView.new()
	hud.setup(sim, clock)
	root.add_child(hud)
	_check(hud.banner.title() == "", "banner visible before the end")
	for i in 100:
		sim.step()
	_check(sim.winner() == 2, "untouched short match should be a draw, got %d" % sim.winner())
	_check(hud.banner.title() == "무승부", "banner shows '%s'" % hud.banner.title())
