class_name GoogleDoor
extends Node
## Asks Google who the person is and gives back an ID token. On a phone with Android the sheet of the system does it
## (tools/android/google), on a computer the browser, which comes back to a small door on this computer only.

const ASK := "https://accounts.google.com/o/oauth2/v2/auth"
const TRADE := "https://oauth2.googleapis.com/token"
const PLUGIN := "DeckholdGoogle"
const PATIENCE := 300.0 ## seconds

signal _back(token: String, error: String)

var _place: Dictionary
var _door: TCPServer
var _guests: Array[Dictionary] = []
var _state: String
var _proof: String
var _left: float
var _plugin: Object


func _init(place: Dictionary) -> void:
	_place = place
	if Engine.has_singleton(PLUGIN):
		_plugin = Engine.get_singleton(PLUGIN)
		_plugin.connect("signed_in", func(token: String) -> void: _back.emit(token, ""))
		_plugin.connect("failed", func(why: String) -> void: _back.emit("", why))


func can() -> bool:
	return _place.get("web_id", "") != "" if _plugin else OS.has_feature("pc") and _place.get("desktop_id", "") != ""


## [token, what went wrong]: "stopped" when the person thought better of it
func ask() -> Array:
	if _plugin:
		_plugin.call("signIn", _place["web_id"])
	elif not _knock():
		return ["", "net"]
	return await _back


func stop() -> void:
	if _plugin:
		_plugin.call("cancel")
	_shut()
	_back.emit("", "stopped")


## Google forgets which account was taken, so that the next time it asks again
func forget() -> void:
	if _plugin:
		_plugin.call("signOut")


# ---- the browser of a computer

static func secret() -> String:
	return url64(Crypto.new().generate_random_bytes(32))


static func url64(bytes: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(bytes).replace("+", "-").replace("/", "_").trim_suffix("=")


func _knock() -> bool:
	_shut()
	_door = TCPServer.new()
	if _door.listen(0, "127.0.0.1") != OK:
		_door = null
		return false
	_state = secret()
	_proof = secret()
	_left = PATIENCE
	return OS.shell_open(address()) == OK


func address() -> String:
	return ASK + "?" + HTTPClient.new().query_string_from_dict({
		"client_id": _place["desktop_id"], "redirect_uri": _home(), "response_type": "code", "scope": "openid email",
		"state": _state, "code_challenge": url64(_proof.sha256_buffer()), "code_challenge_method": "S256", "prompt": "select_account"})


func _home() -> String:
	return "http://127.0.0.1:%d" % _door.get_local_port()


func _shut() -> void:
	if _door:
		_door.stop()
	_door = null
	_guests.clear()


func _process(dt: float) -> void:
	if not _door:
		return
	_left -= dt
	if _left < 0:
		stop()
		return
	while _door.is_connection_available():
		_guests.append({"peer": _door.take_connection(), "said": ""})
	for g in _guests.duplicate():
		var peer: StreamPeerTCP = g["peer"]
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED or (g["said"] as String).length() > 8000:
			_guests.erase(g)
			continue
		var n := peer.get_available_bytes()
		if n:
			g["said"] += (peer.get_data(n)[1] as PackedByteArray).get_string_from_ascii()
		if "\r\n\r\n" in g["said"]:
			_guests.erase(g)
			if _hear(peer, (g["said"] as String).get_slice("\r\n", 0)):
				return


## The first line of what a browser asks. True when it was the answer of Google
func _hear(peer: StreamPeerTCP, line: String) -> bool:
	var said := {}
	for part in line.get_slice(" ", 1).get_slice("?", 1).split("&"):
		said[part.get_slice("=", 0)] = part.get_slice("=", 1).uri_decode()
	var ours: bool = said.get("state", "") == _state and (said.has("code") or said.has("error"))
	var text := Words.of("덱홀드로 돌아가 주세요. 이 창은 닫으셔도 됩니다") if ours else "Deckhold"
	var page := ("<!doctype html><meta charset=utf-8><meta name=viewport content='width=device-width'><title>Deckhold</title><body style='background:#111a1b;color:#fff3d2;font:20px sans-serif;text-align:center;padding-top:30vh'>" + text).to_utf8_buffer()
	peer.put_data(("HTTP/1.1 %s\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % ["200 OK" if ours else "404 Not Found", page.size()]).to_ascii_buffer() + page)
	if not ours:
		return false
	var home := _home()
	_shut()
	DisplayServer.window_move_to_foreground()
	if said.has("code"):
		_trade(said["code"], home)
	else:
		_back.emit("", "stopped")
	return true


func _trade(code: String, home: String) -> void:
	var http := HTTPRequest.new()
	http.timeout = 20
	add_child(http)
	var form := {"code": code, "client_id": _place["desktop_id"], "code_verifier": _proof, "grant_type": "authorization_code", "redirect_uri": home}
	if _place.get("desktop_secret"): # Google gives one to apps on computers too; it is not a secret there
		form["client_secret"] = _place["desktop_secret"]
	var token := ""
	if http.request(_place.get("trade", TRADE), ["Content-Type: application/x-www-form-urlencoded"], HTTPClient.METHOD_POST, HTTPClient.new().query_string_from_dict(form)) == OK:
		var got: Array = await http.request_completed
		var read: Variant = JSON.parse_string((got[3] as PackedByteArray).get_string_from_utf8()) if got[1] == 200 else null
		if read is Dictionary:
			token = (read as Dictionary).get("id_token", "")
	http.queue_free()
	_back.emit(token, "" if token else "net")
