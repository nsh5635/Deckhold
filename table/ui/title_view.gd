class_name TitleView
extends Page
## The very first page: the company before the castle, and the name of the game.

const PICTURE := preload("res://art/ui/title.jpg")
var _on: GoldButton


func _init() -> void:
	super()
	_on = GoldButton.new("시작하기", "swords", func() -> void: go.emit("lobby"))
	add_child(_on)


func _place() -> void:
	lay(_on, Rect2(size.x / 2 - 150, size.y - 158, 300, 78))


func _draw() -> void:
	Style.cover(self, PICTURE, Rect2(Vector2.ZERO, size), Vector2(0.5, 0.25))
	Style.fade(self, Rect2(0, size.y - 330, size.x, 331), Color("0c140c", 0), Color("0c140c", 0.92))
	Style.title(self, "DECKHOLD", Vector2(size.x / 2, 104), 62, 1, Color("5b3413"), 16, 6)
