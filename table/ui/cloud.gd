class_name Cloud
extends Node
## The record of a person who signed in, kept in the net as well (Firebase): who it is, and one save for each of them.
## Knows nothing of the screen. data/cloud.json names the place; without that file there is no net.
## A save is never written over one that this phone has not seen: weigh() says what is to be done.

enum { SAME, UP, DOWN, ASK, OLD } ## nothing to do, bring ours, take theirs, the person must say, theirs is of a newer game

const PLACE := "res://data/cloud.json"
const FILE := "user://account.json"
const HERE := ["buzz", "effects", "tunes", "bigness", "tongue", "hints", "tips", "wide", "advice", "zooms", "tempo", "trial_cards", "frames"] ## belongs to this phone, not to the person
const URLS := {
	"identity": "https://identitytoolkit.googleapis.com/v1/accounts:%s?key=%s",
	"token": "https://securetoken.googleapis.com/v1/token?key=%s",
	"save": "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/%s/%s",
}

var place: Dictionary ## project, key, and the names of the app for Google
var who: Dictionary ## id, mail, refresh; and of the last save that both sides had: time, sum
var room := "saves" ## another one for a game in which everything is free
var _urls: Dictionary
var _file: String
var _pass: String ## opens the store for an hour
var _until: int


func _init(file: String = FILE, where: Variant = null) -> void:
	_file = file
	var got: Variant = where if where != null else Keeper.read(PLACE)
	place = got if got is Dictionary else {}
	_urls = place.get("urls", URLS)
	var old: Variant = Keeper.read(file)
	if old is Dictionary and (old as Dictionary).get("refresh"):
		who = old


func ready_to_use() -> bool:
	return place.get("project", "") != "" and place.get("key", "") != ""


# ---- who it is

## With what Google or Apple gave. "" when it went well, else what went wrong
func enter(provider: String, token: String) -> String:
	var got := await _ask(HTTPClient.METHOD_POST, _urls["identity"] % ["signInWithIdp", place["key"]], {
		"postBody": "id_token=%s&providerId=%s.com" % [token.uri_encode(), provider],
		"requestUri": "http://localhost", "returnSecureToken": true, "returnIdpCredential": false})
	if got["code"] != 200 or not got["body"].get("localId") or not got["body"].get("refreshToken"):
		return _why(got)
	var b: Dictionary = got["body"]
	who = {"id": b["localId"], "mail": b.get("email", ""), "by": provider, "refresh": b["refreshToken"]}
	_open_for(b["idToken"], b.get("expiresIn", "0"))
	_keep()
	return ""


func leave() -> void:
	who = {}
	_pass = ""
	Keeper.drop(_file)


## The saves and the account are gone for good; the record on the phone stays
func erase() -> String:
	if not await _let_in():
		return "net" if who else "again"
	for r: String in ["saves", "saves_test"]:
		var gone := await _ask(HTTPClient.METHOD_DELETE, _save_url(r))
		if gone["code"] not in [200, 404]:
			return _why(gone)
	var got := await _ask(HTTPClient.METHOD_POST, _urls["identity"] % ["delete", place["key"]], {"idToken": _pass})
	if got["code"] != 200:
		return _why(got)
	leave()
	return ""


func _open_for(token: String, seconds: Variant) -> void:
	_pass = token
	_until = Time.get_ticks_msec() + (int(seconds) - 120) * 1000


## False when there is no net; who is empty afterwards when the account is gone or was locked
func _let_in() -> bool:
	if not who:
		return false
	if _pass and Time.get_ticks_msec() < _until:
		return true
	var got := await _ask(HTTPClient.METHOD_POST, _urls["token"] % place["key"], "grant_type=refresh_token&refresh_token=" + str(who["refresh"]).uri_encode())
	if not who: # signed out meanwhile
		return false
	if got["code"] == 200 and got["body"].get("id_token"):
		who["refresh"] = got["body"].get("refresh_token", who["refresh"])
		_open_for(got["body"]["id_token"], got["body"].get("expires_in", "0"))
		_keep()
		return true
	if _why(got) == "again":
		leave()
	return false


# ---- the save

## What a phone gives away: all but what belongs to the phone
static func pack(profile: Dictionary) -> String:
	var out := profile.duplicate()
	for key: String in HERE:
		out.erase(key)
	return JSON.stringify(out)


## A record from the net for this phone, whose own settings stay
static func unpack(save: Dictionary, profile: Dictionary) -> Dictionary:
	var out := save.duplicate()
	for key: String in HERE:
		out.erase(key)
		if profile.has(key):
			out[key] = profile[key]
	return out


## The same for the same record, whether its numbers come from the game or from a file
static func sum(save: String) -> String:
	return JSON.stringify(JSON.parse_string(save)).sha256_text()


## Is version a later than b
static func later(a: String, b: String) -> bool:
	var x := a.split(".")
	var y := b.split(".")
	for i in maxi(x.size(), y.size()):
		var d := (x[i].to_int() if i < x.size() else 0) - (y[i].to_int() if i < y.size() else 0)
		if d:
			return d > 0
	return false


## ours: the save of this phone; untouched: nothing was played on it yet; theirs: {} when there is none, else save, time, version
func weigh(ours: String, untouched: bool, theirs: Dictionary) -> int:
	if not theirs:
		return UP
	if later(theirs["version"], version()):
		return OLD
	var mine := sum(ours)
	if mine == sum(theirs["save"]):
		return SAME
	if who.get("room", "") == room and who.get("sum"):
		if theirs["time"] == who["time"]:
			return UP
		if mine == who["sum"]:
			return DOWN
	elif untouched:
		return DOWN
	return ASK


static func version() -> String:
	return ProjectSettings.get_setting("application/config/version")


## {"error": why} or {"save": {}} for none or {"save": {save, time, version, at}}
func fetch() -> Dictionary:
	if not await _let_in():
		return {"error": "net" if who else "again"}
	var got := await _ask(HTTPClient.METHOD_GET, _save_url(room))
	if got["code"] == 404:
		return {"save": {}}
	if got["code"] != 200:
		return {"error": _why(got)}
	var f: Dictionary = got["body"].get("fields", {})
	var text: String = f.get("save", {}).get("stringValue", "")
	if not _parsed(text) is Dictionary:
		return {"error": "broken"}
	return {"save": {"save": text, "time": got["body"]["updateTime"], "version": f.get("version", {}).get("stringValue", "0"), "at": f.get("at", {}).get("integerValue", "0").to_int()}}


## over: the time of the save that this one follows, "" when there was none. "changed" when another phone was faster
func bring(save: String, over: String) -> String:
	if not await _let_in():
		return "net" if who else "again"
	var url := _save_url(room) + ("?currentDocument.updateTime=" + over.uri_encode() if over else "?currentDocument.exists=false")
	var got := await _ask(HTTPClient.METHOD_PATCH, url, {"fields": {
		"save": {"stringValue": save},
		"version": {"stringValue": version()},
		"at": {"integerValue": str(int(Time.get_unix_time_from_system()))}}})
	if got["code"] != 200:
		return "changed" if got["code"] in [404, 409, 412] or got["said"] == "FAILED_PRECONDITION" else _why(got)
	agree(save, got["body"]["updateTime"])
	return ""


## Both sides have this save now
func agree(save: String, time: String) -> void:
	if who:
		who["sum"] = sum(save)
		who["time"] = time
		who["room"] = room
		_keep()


func _save_url(r: String) -> String:
	return _urls["save"] % [place["project"], r, who["id"]]


func _keep() -> void:
	Keeper.write(_file, who)


# ---- the net

static func _parsed(text: String) -> Variant:
	var json := JSON.new()
	return json.data if json.parse(text) == OK else null


## body: a Dictionary goes as JSON, a String as a form
func _ask(how: HTTPClient.Method, url: String, body: Variant = null) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 15
	add_child(http)
	var head := PackedStringArray()
	if body != null:
		head.append("Content-Type: " + ("application/json" if body is Dictionary else "application/x-www-form-urlencoded"))
	if _pass and "/documents/" in url:
		head.append("Authorization: Bearer " + _pass)
	var out := {"code": 0, "body": {}, "said": ""}
	if http.request(url, head, how, "" if body == null else JSON.stringify(body) if body is Dictionary else str(body)) == OK:
		var got: Array = await http.request_completed
		var read: Variant = _parsed((got[3] as PackedByteArray).get_string_from_utf8())
		out["code"] = got[1] if got[0] == HTTPRequest.RESULT_SUCCESS else 0
		out["body"] = read if read is Dictionary else {}
		var wrong: Variant = out["body"].get("error")
		if wrong is Dictionary:
			var word: String = wrong.get("message", "")
			out["said"] = wrong["status"] if wrong.get("status", "") == "FAILED_PRECONDITION" else word.get_slice(" ", 0)
	http.queue_free()
	return out


## again: the person must sign in anew; full: too much for today; net: try later
static func _why(got: Dictionary) -> String:
	if got["said"] in ["TOKEN_EXPIRED", "USER_DISABLED", "USER_NOT_FOUND", "INVALID_REFRESH_TOKEN", "INVALID_ID_TOKEN", "CREDENTIAL_TOO_OLD_LOGIN_AGAIN"]:
		return "again"
	if got["code"] == 429:
		return "full"
	return "net" if got["code"] == 0 or got["code"] >= 500 else "refused"
