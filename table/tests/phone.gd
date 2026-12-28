extends Node
## Walks through the main pages by itself on a virtual iPhone, which cannot be tapped from a script. tools/ios/try.sh adds it to a copy of the game.
## It writes user://at_<page> when a page stands, and try.sh takes the picture.

const PAGES: PackedStringArray = ["title", "lobby", "deck", "match", "near"]


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var game := get_tree().current_scene
	while not game or not game.get("hud"):
		await get_tree().process_frame
		game = get_tree().current_scene
	print("deckhold: open after %d ms on %s" % [Time.get_ticks_msec(), RenderingServer.get_video_adapter_name()])
	for page in PAGES:
		match page:
			"lobby", "deck":
				game.hud._go(page)
			"match":
				game.hud.choice.deck = "own"
				game.hud.begin(0)
				for i in 10:
					await get_tree().create_timer(1).timeout
					var g: MatchSim = game.fight.game
					g.mana[0] = 10
					g.play(0, 8, 330, 487)
					for k in g.hands[0].size():
						if k < 8:
							g.play(0, k, 110 if (k + i) % 2 else 330, 470)
			"near":
				game.hud._change_eye()
		await get_tree().create_timer(4).timeout
		print("deckhold: %s at %d frames a second" % [page, Engine.get_frames_per_second()])
		FileAccess.open("user://at_" + page, FileAccess.WRITE).store_string(page)
		await get_tree().create_timer(6).timeout
	print("deckhold: walked through")
