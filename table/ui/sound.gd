class_name Sound
extends Node
## Everything that is heard. data/sounds.json says which files a sound has, how loud it is and how many of it may be heard
## at once. Anyone may call Sound.play and Sound.tune; without this node, as in most tests, nothing happens.

const FILE := "res://data/sounds.json"
const VOICES := 12 ## more are never heard at once
const FULL := 10 ## the loudest step of the settings
const CROSS := 1.2 ## seconds from one music to the next
const HUSH := -14.0 ## how much softer the music is during a great moment
const LIFT := 6.0 ## decibels for the whole
static var _one: Sound
var heard: Array[String] = [] ## the names of all that sounded, for the tests
var music := "" ## what plays, or shall play
var _me: Profile
var _all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
var _files: Dictionary[String, AudioStream] = {}
var _voices: Array[AudioStreamPlayer] = []
var _what: Array[String] = [] ## which sound each voice has
var _since: Array[float] = []
var _last: Dictionary[String, float] = {} ## when each sound began last
var _took: Dictionary[String, String] = {} ## which of its files it was
var _decks: Array[AudioStreamPlayer] = [] ## one music comes while the other goes
var _parts: Array[float] = [0.0, 0.0] ## how far each of them is there
var _loud: Array[float] = [0.0, 0.0]
var _on: int
var _now: float
var _still: float ## the music stays soft so long
var _soft: float ## 0 to 1


func _init() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_one = self
	for bus: String in ["Effects", "Music"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	if AudioServer.get_bus_effect_count(0) == 0: # loud enough for a phone, and never torn when much happens at once
		var limit := AudioEffectHardLimiter.new()
		limit.pre_gain_db = LIFT
		AudioServer.add_bus_effect(0, limit)
	for i in VOICES:
		_voices.append(_player("Effects"))
		_what.append("")
		_since.append(0.0)
	for i in 2:
		_decks.append(_player("Music"))
	for row: Dictionary in _all["effects"].values(): # they are small, and must be there at once
		for file: String in row["files"]:
			_load(file)


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _load(file: String) -> AudioStream:
	if not _files.has(file):
		_files[file] = load("res://audio/%s.ogg" % file)
	return _files[file]


func _enter_tree() -> void:
	get_tree().node_added.connect(_meet)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_meet)
	if _one == self:
		_one = null


## Every button of the game is heard when it is pressed
func _meet(n: Node) -> void:
	if n is BaseButton and not (n as BaseButton).pressed.is_connected(_tap):
		(n as BaseButton).pressed.connect(_tap)


func _tap() -> void:
	_play("tap")


## Whose settings say how loud it is
static func follow(me: Profile) -> void:
	if _one:
		_one._me = me
		me.changed.connect(_one._set_loud)
		_one._set_loud()


func _set_loud() -> void:
	for q: Array in [["Effects", _me.effects], ["Music", _me.tunes]]:
		var i := AudioServer.get_bus_index(q[0])
		var k := clampf(q[1] / float(FULL), 0, 1)
		AudioServer.set_bus_mute(i, k == 0)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(k * k, 0.0001))) # the ear hears steps, not amounts


static func play(what: String) -> void:
	if _one:
		_one._play(what)


## Goes over to this music, "" for silence; what plays already plays on
static func tune(what: String) -> void:
	if _one:
		_one._tune(what)


## The music steps back for so many seconds
static func hush(seconds: float) -> void:
	if _one:
		_one._still = maxf(_one._still, seconds)


func _play(what: String) -> void:
	var row: Dictionary = _all["effects"][what]
	if _me and _me.effects == 0 or _now - _last.get(what, -9.0) < row["gap"]:
		return
	var free := -1
	var oldest := -1
	var same := 0
	for i in VOICES:
		if not _voices[i].playing:
			free = i
			continue
		same += int(_what[i] == what)
		if not _all["effects"][_what[i]].get("first", false) and (oldest < 0 or _since[i] < _since[oldest]):
			oldest = i
	if free < 0 and row.get("first", false):
		free = oldest
	if same >= row["most"] or free < 0:
		return
	var files: Array = row["files"]
	var file: String = files.pick_random()
	if files.size() > 1 and file == _took.get(what): # never the same one twice
		file = files[(files.find(file) + 1) % files.size()]
	_took[what] = file
	_last[what] = _now
	_what[free] = what
	_since[free] = _now
	heard.append(what)
	if heard.size() > 400:
		heard = heard.slice(200)
	var v := _voices[free]
	v.stream = _load(file)
	v.volume_db = row["db"]
	v.pitch_scale = 1 + randf_range(-1, 1) * float(row.get("wide", 0))
	v.play()


func _tune(what: String) -> void:
	if what == music:
		return
	music = what
	_on = 1 - _on
	var p := _decks[_on]
	p.stop()
	_parts[_on] = 0
	if not what:
		p.stream = null
		return
	var row: Dictionary = _all["music"][what]
	var files: Array = row["files"]
	var file: String = files.pick_random()
	if files.size() > 1 and file == _took.get(what):
		file = files[(files.find(file) + 1) % files.size()]
	_took[what] = file
	var s: AudioStreamOggVorbis = load("res://audio/%s.ogg" % file) # not kept: only what plays is held
	s.loop = not row.get("once", false)
	if row.has("back"): # an opening that is heard only once
		s.loop_offset = row["back"][files.find(file)]
	p.stream = s
	_loud[_on] = row["db"]
	p.volume_db = -80
	p.play()
	_parts[_on] = 1.0 if row.get("once", false) else 0.0 # a fanfare begins with its first note


func _process(dt: float) -> void:
	_now += dt
	_still -= dt
	_soft = move_toward(_soft, 1.0 if _still > 0 else 0.0, dt * (4 if _still > 0 else 0.8))
	for i in 2:
		var p := _decks[i]
		_parts[i] = move_toward(_parts[i], float(i == _on), dt / CROSS)
		if p.stream and i != _on and _parts[i] == 0:
			p.stop()
			p.stream = null
		elif p.stream:
			p.volume_db = _loud[i] + linear_to_db(maxf(sin(_parts[i] * PI / 2), 0.0001)) + HUSH * _soft


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_RESUMED: # another app is in front
		for p: AudioStreamPlayer in _voices + _decks:
			p.stream_paused = what == NOTIFICATION_APPLICATION_PAUSED
