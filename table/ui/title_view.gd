class_name TitleView
extends Page
## The very first page: the company before the castle, and the name of the game.

const STAY := 2.0 ## seconds a painting is seen, and how long the next one takes to come
const FADE := 0.6
var is_new: bool ## the player has not learned the game on this phone
var _on: GoldButton
var _old: Button ## for who has played on another phone
var _pictures: Array[Texture2D] = [] ## only while the page is seen
var _t: float


func _init() -> void:
	super()
	_on = GoldButton.new("시작하기", "swords", func() -> void: go.emit("lobby"))
	add_child(_on)
	_old = Style.button("하던 기록 이어서 하기", func() -> void: SignIn.ask("google"), false, 40)
	_old.visible = false
	add_child(_old)


func _place() -> void:
	lay(_old, Rect2(size.x / 2 - 120, size.y - 68, 240, 40))
	lay(_on, Rect2(size.x / 2 - 150, size.y - 158, 300, 78))


func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_READY:
		_pictures.clear()
		if is_visible_in_tree():
			for i in range(1, 6):
				var file := "res://art/scene/title_%d.jpg" % i
				if ResourceLoader.exists(file):
					_pictures.append(load(file))
		_t = 0
		set_process(_pictures.size() > 1)


## The way in for who has a record already, once there is a door
func open() -> void:
	super()
	if SignIn.one and not SignIn.one.changed.is_connected(_ask_door):
		SignIn.one.changed.connect(_ask_door)
	_ask_door.call_deferred() # the door is made after the pages


func _ask_door() -> void:
	_old.visible = is_new and SignIn.state("google") == "out"


func _process(dt: float) -> void:
	_t += dt
	queue_redraw()


func _draw() -> void:
	var all := Rect2(Vector2.ZERO, size)
	if _pictures:
		var n := floori(_t / STAY)
		var k := smoothstep(STAY - FADE, STAY, fmod(_t, STAY))
		Style.cover(self, _pictures[n % _pictures.size()], all, Vector2(0.5, 0.25))
		if k > 0:
			Style.cover(self, _pictures[(n + 1) % _pictures.size()], all, Vector2(0.5, 0.25), Color(1, 1, 1, k))
	else:
		Style.cover(self, art("title"), all, Vector2(0.5, 0.25))
	Style.fade(self, Rect2(0, size.y - 330, size.x, 331), Color("0c140c", 0), Color("0c140c", 0.92))
	Style.logo(self, Vector2(size.x / 2, 108), 71)
