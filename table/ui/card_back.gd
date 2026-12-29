class_name CardBack
extends RefCounted
## The back of the cards that the player has chosen.

const FIRST := preload("res://art/card_back.png")
static var _me: Profile
static var _all: Dictionary[String, Texture2D] = {}


static func follow(me: Profile) -> void:
	_me = me


static func now() -> Texture2D:
	return of(_me.back if _me else "")


static func of(key: String) -> Texture2D:
	if key not in _all: # kept, for a picture that nobody holds is gone before it is seen
		var file := "res://art/card_back_%s.webp" % key
		_all[key] = load(file) if key and ResourceLoader.exists(file) else FIRST
	return _all[key]
