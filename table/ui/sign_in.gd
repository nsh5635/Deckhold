class_name SignIn
extends CanvasLayer
## Signing in, and the record that then follows the person to another phone. Nobody has to: without it the game is the same.
## The pages only need SignIn.ask("google"), SignIn.state() and SignIn.one.changed; everything else happens here.

signal changed ## state() is another one
signal renewed ## the record of the phone was replaced: read it anew

const PAUSE := 20.0 ## seconds between a change and its way into the net, so that ten changes make one save
const BEFORE := "user://profile_before.json" ## the record that was replaced last, in case someone regrets it

static var one: SignIn
var cloud: Cloud
var door: GoogleDoor
var calm := func() -> bool: return true ## may the record be replaced now?
var _file: String ## the record of this phone
var _busy: bool ## the person is at the door
var _at_work: bool ## a save is on its way
var _again: bool ## something changed while it was
var _later: bool ## the person did not want to choose now
var _due := -1.0 ## seconds until the next save, below 0 for none
var _fails: int
var _sheet: Sheet


func _init(file: String = Profile.FILE, kept: String = Cloud.FILE, place: Variant = null) -> void:
	_file = file
	cloud = Cloud.new(kept, place)
	door = GoogleDoor.new(cloud.place)
	layer = 5
	process_mode = PROCESS_MODE_ALWAYS
	add_child(cloud)
	add_child(door)


func _enter_tree() -> void:
	one = self


func _exit_tree() -> void:
	if one == self:
		one = null


func _ready() -> void:
	if cloud.who and cloud.ready_to_use():
		_due = 1


## "off": not to be had here, "out", "busy", "in"
static func state(by: String = "google") -> String:
	if not one or not one.cloud.ready_to_use():
		return "off"
	if one.cloud.who:
		return "in" if one.cloud.who.get("by", "google") == by else "off"
	if by != "google" or not one.door.can():
		return "off"
	return "busy" if one._busy else "out"


## The button of the page: signs in, or shows the account of who is in
static func ask(by: String) -> void:
	if not one:
		return
	match state(by):
		"off":
			one._tell("준비 중")
		"out":
			one.enter()
		"in":
			one._show_account()


## The record of this profile is the one that is kept
func follow(me: Profile) -> void:
	me.changed.connect(touch)


func touch() -> void:
	if not cloud.who:
		return
	if _at_work:
		_again = true
	elif _due < 0:
		_due = PAUSE


func enter() -> void:
	_busy = true
	changed.emit()
	_open(["구글 계정을 골라 주세요"], [["그만두기", door.stop]])
	var got := await door.ask()
	var wrong: String = got[1]
	if got[0]:
		_open(["기록을 살펴보는 중입니다"], [])
		wrong = await cloud.enter("google", got[0])
		if not wrong:
			Tally.note("login", {"method": "google"})
	_busy = false
	_close()
	changed.emit()
	if wrong:
		if wrong != "stopped":
			_tell(_word(wrong))
		return
	_later = false
	await sync(true)


## Brings both sides together. loud: the person waits for it and wants to hear how it went
func sync(loud: bool = false) -> void:
	if not cloud.who or not cloud.ready_to_use():
		return
	if _at_work:
		_again = true
		return
	_at_work = true
	_due = -1
	var wrong := await _match_up(loud)
	_at_work = false
	if wrong in ["net", "full", "changed", "wait"]: # later once more, and less and less often
		_fails += 1
		_due = 5.0 if wrong == "wait" else minf(30 * pow(2, _fails), 900)
	else:
		_fails = 0
		if _again:
			_due = PAUSE
	_again = false
	if wrong == "again":
		changed.emit()
	if loud and wrong not in ["", "wait", "asked"]:
		_tell(_word(wrong))


func _match_up(loud: bool) -> String:
	var got := await cloud.fetch()
	if got.has("error"):
		return got["error"]
	var theirs: Dictionary = got["save"]
	var ours := _ours()
	match cloud.weigh(ours, _untouched(), theirs):
		Cloud.SAME:
			cloud.agree(ours, theirs["time"])
		Cloud.UP:
			return await cloud.bring(ours, theirs.get("time", ""))
		Cloud.DOWN:
			if not calm.call():
				return "wait"
			_take(theirs)
		Cloud.OLD:
			if not loud and _later:
				return "asked"
			_later = true
			_tell("다른 기기에서 더 새로운 버전으로 하셨습니다. 이 기기의 게임을 업데이트하면 이어집니다")
			return "asked"
		Cloud.ASK:
			if _later and not loud:
				return "asked"
			if not calm.call():
				return "wait"
			_choose(theirs)
			return "asked"
	if loud:
		_tell("이제 기록을 인터넷에 보관합니다")
	return ""


func _record() -> Dictionary:
	var got: Variant = Keeper.read(_file)
	return got if got is Dictionary else {}


func _ours() -> String:
	return Cloud.pack(_record())


func _untouched() -> bool:
	var r := _record()
	return ["met", "wins", "losses", "draws"].all(func(key: String) -> bool: return not r.get(key, 0))


func _take(theirs: Dictionary) -> void:
	var old := _record()
	Keeper.write(BEFORE, old)
	if Keeper.write(_file, Cloud.unpack(JSON.parse_string(theirs["save"]), old)):
		cloud.agree(theirs["save"], theirs["time"])
		renewed.emit()


func _process(dt: float) -> void:
	if _due >= 0:
		_due -= dt
		if _due < 0:
			sync()


## The phone puts the game away: what is not kept yet goes now, there may be no later
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and _due >= 0 and not _fails:
		sync()


# ---- what the person sees

static func _word(wrong: String) -> String:
	return {
		"net": "인터넷에 연결되지 않았습니다. 잠시 뒤 다시 해 주세요",
		"changed": "인터넷에 연결되지 않았습니다. 잠시 뒤 다시 해 주세요",
		"full": "지금은 보관할 수 없습니다. 기록은 이 기기에 남아 있습니다",
		"again": "다시 로그인해 주세요",
	}.get(wrong, "로그인하지 못했습니다")


## A few lines and the buttons below them: [word, what it does, is it the main one]
func _open(lines: Array, buttons: Array) -> void:
	_close()
	_sheet = Sheet.new()
	_sheet.color.a = 0.94
	for i in lines.size():
		var l := Style.label(lines[i], 22 if i == 0 else 15, Style.CREAM if i == 0 else Style.SAND, Style.BOLD if i == 0 else Style.TEXT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 300
		_sheet.put(l)
	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	_sheet.put(gap)
	for b: Array in buttons:
		var main: Button = GoldButton.new(b[0], "", b[1]) if b.size() > 2 else Style.button(b[0], b[1])
		main.custom_minimum_size.y = 54
		_sheet.put(main)
	add_child(_sheet)
	_sheet.visible = true


func _close() -> void:
	if _sheet:
		_sheet.queue_free()
	_sheet = null


func is_open() -> bool:
	return _sheet != null


## The back button of the phone. False when nothing was open
func back() -> bool:
	if not _sheet:
		return false
	if _busy:
		door.stop()
	else:
		_close()
	return true


func _tell(what: String) -> void:
	_open([what], [["확인", _close, true]])


func _show_account() -> void:
	_open(["구글 계정", cloud.who.get("mail", ""), "다른 기기에서도 이 계정으로 이어집니다"], [
		["닫기", _close, true],
		["지금 보관하기", func() -> void:
			_later = false
			_close()
			sync(true)],
		["로그아웃", leave],
		["계정 삭제", func() -> void: _open(["정말 계정을 삭제할까요?", "인터넷에 보관한 기록이 모두 지워지고 되돌릴 수 없습니다. 이 기기의 기록은 남습니다"],
			[["그만두기", _close, true], ["계정 삭제", erase]])]])


func leave() -> void:
	door.forget()
	cloud.leave()
	_due = -1
	_close()
	changed.emit()


func erase() -> void:
	_open(["지우는 중입니다"], [])
	_due = -1
	var wrong := await cloud.erase()
	if not wrong:
		door.forget()
	elif wrong == "again" and cloud.who: # Google wants to be sure who it is
		cloud.leave()
	changed.emit()
	_tell(_word(wrong) if wrong else "계정을 삭제했습니다")


## Two records, and only the person knows which one is the right one
func _choose(theirs: Dictionary) -> void:
	_later = true # asked once; the button of the account asks again
	var words := func(r: Dictionary) -> String:
		return Words.of("레벨 %d, 금화 %s, 카드 %d장") % [r.get("level", 1), Profile.number(int(r.get("gold", 0))), (r.get("cards", {}) as Dictionary).size()]
	var day := Time.get_date_string_from_unix_time(int(theirs["at"]) + Time.get_time_zone_from_system()["bias"] * 60)
	_open(["어느 기록으로 이어서 할까요?", "고르지 않은 기록은 사라집니다"], [])
	for q: Array in [["이 기기의 기록", _record(), "", func() -> void:
			_close()
			_later = false
			_at_work = true
			var wrong := await cloud.bring(_ours(), theirs["time"])
			_at_work = false
			_tell(_word(wrong) if wrong else "이제 기록을 인터넷에 보관합니다")
			if wrong:
				_due = PAUSE],
		["인터넷의 기록", JSON.parse_string(theirs["save"]), day, func() -> void:
			_close()
			_later = false
			_take(theirs)]]:
		var b := Style.button("", q[3], false, 84)
		b.draw.connect(func() -> void:
			Style.write(b, q[0], Vector2(b.size.x / 2, 30), Style.fit(q[0], 19, b.size.x - 30), Style.CREAM)
			var small: String = words.call(q[1]) + (" · " + q[2] if q[2] else "")
			Style.write(b, small, Vector2(b.size.x / 2, 58), Style.fit(small, 14, b.size.x - 24, Style.TEXT), Style.SAND, 0.5, 0, Style.TEXT))
		_sheet.put(b)
	_sheet.put(Style.button("나중에", _close))
