class_name Words
extends RefCounted
## The language of the game. The code and the data are written in Korean; data/tongues/words.json says each of those words
## in the other languages. Style.write, Style.wide, Goth.serif and every Label and Button look a plain word up by
## themselves. Words that are put together do it before: Words.of("카드 %d장") % n.

const UNSPACED := ["ja", "zh_CN", "zh_TW"] ## written without spaces
const FILE := "res://data/tongues/words.json"
const HOME := "ko"
## as Godot names it, its own name, and the font that has its letters; "" where our own fonts and those of ACCENTS do
const TONGUES: Array[Array] = [["ko", "한국어", ""], ["en", "English", ""], ["ja", "日本語", "ja"], ["zh_CN", "简体中文", "cn"], ["zh_TW", "繁體中文", "tw"],
	["fr", "Français", ""], ["es", "Español", ""], ["de", "Deutsch", ""]]
const NAMED := {"ja": "ja", "zh_CN": "zh", "zh_TW": "tw"} ## fonts with the letters of the names of players
const NAMES := preload("res://fonts/tongues.otf") ## only the letters of the names, and the dot that the headings lack
const ACCENTS: Array[Font] = [preload("res://fonts/lat_bold.otf"), preload("res://fonts/lat_text.otf"), preload("res://fonts/lat_serif.otf")] ## é, ñ, ß and the like
static var now := HOME
static var _said: Translation


## The language that was chosen, or that of the phone when none was
static func begin() -> void:
	var kept: Variant = Keeper.read(Profile.FILE)
	var tongue := str((kept as Dictionary).get("tongue", "")) if kept is Dictionary else ""
	use(tongue if _place(tongue) >= 0 else guess(OS.get_locale()))


## Which of ours fits a phone that speaks this; English for all others
static func guess(locale: String) -> String:
	var parts := locale.replace("-", "_").split("_")
	match parts[0].to_lower():
		"ko", "ja", "fr", "es", "de":
			return parts[0].to_lower()
		"zh":
			for part in parts.slice(1):
				if part in ["Hant", "TW", "HK", "MO"]:
					return "zh_CN" if "Hans" in parts else "zh_TW"
			return "zh_CN"
	return "en"


static func use(tongue: String) -> void:
	if _said:
		TranslationServer.remove_translation(_said)
		_said = null
	now = tongue
	var i := _place(tongue)
	if tongue != HOME:
		_said = Translation.new()
		_said.locale = tongue
		var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		for word: String in all:
			_said.add_message(word, all[word][i - 1])
		TranslationServer.add_translation(_said)
	TranslationServer.set_locale(tongue)
	for q: Array in [[Style.BOLD, "bold", ACCENTS[0]], [Style.TEXT, "text", ACCENTS[1]], [Goth.SERIF, "serif", ACCENTS[2]]]:
		var more: Array[Font] = [q[2]]
		if TONGUES[i][2]:
			more.append(load("res://fonts/%s_%s.otf" % [TONGUES[i][2], q[1]]))
		more.append(NAMES)
		(q[0] as FontFile).fallbacks = more


static func _place(tongue: String) -> int:
	for i in TONGUES.size():
		if TONGUES[i][0] == tongue:
			return i
	return -1


## The language by its own name
static func name_now() -> String:
	return TONGUES[_place(now)][1]


## The letters of an opponent's name, whatever language the game speaks
static func font_of(tongue: String) -> Font:
	return load("res://fonts/names_%s.otf" % NAMED[tongue]) if NAMED.has(tongue) else Style.BOLD


## The flag that stands for a language
static func flag(tongue: String) -> Texture2D:
	return load("res://art/flags/%s.png" % tongue)


static func of(word: String) -> String:
	return String(TranslationServer.translate(word)) if _said and word else word


## The name a person was given at the start is a word and a number
static func who(name: String) -> String:
	return of("용사") + name.trim_prefix("용사") if name.trim_prefix("용사").is_valid_int() else name


## Where a long name without spaces is best cut in two: after its last "of", or in the middle
static func cut(name_: String) -> int:
	var at := maxi(name_.rfind("の"), maxi(name_.rfind("た"), name_.rfind("的"))) + 1
	return at if at > 0 else name_.length() / 2


## A name of several words in two lines, the longer of them as short as can be
static func two(name_: String) -> PackedStringArray:
	var best := PackedStringArray([name_])
	for i in name_.length():
		if name_[i] == " " and (best.size() == 1 or maxi(i, name_.length() - i - 1) < maxi(best[0].length(), best[1].length())):
			best = PackedStringArray([name_.left(i), name_.substr(i + 1)])
	return best
