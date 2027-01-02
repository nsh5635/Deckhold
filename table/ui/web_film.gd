class_name WebFilm
extends RefCounted
## The opening film as the browser plays it itself, over the game: tools/web/film.js. Everywhere else there is none, and the film in Theora is shown.

const MOST_LATE := 0.12 ## seconds by which sound and picture may differ before the sound is set right
static var _page: JavaScriptObject
static var _asked := false


static func _js() -> JavaScriptObject:
	if not _asked:
		_asked = true
		if OS.has_feature("web"):
			_page = JavaScriptBridge.get_interface("deckFilm")
	return _page


## Begins to fetch it, so that it is there when it is wanted
static func fetch() -> void:
	if _js():
		_js().load()


static func state() -> String:
	return str(_js().state) if _js() else "broken"


static func show(most_cut: float) -> void:
	_js().show(most_cut)


static func at() -> float:
	return float(_js().at())


static func say(text: String, strong: float) -> void:
	_js().say(text, strong)


static func hide() -> void:
	if _js():
		_js().hide()


## By how much the sound differs from the picture, for a look from outside
static func heard(late: float) -> void:
	_js().late(late)
