extends RefCounted
## FNV-1a style 32-bit hash over 64-bit integer words, masked explicitly so
## the result is identical on every platform.

const MASK32 := 0xFFFFFFFF
const OFFSET := 0x811C9DC5
const PRIME := 0x01000193

var value: int = OFFSET


func _init(start: int = OFFSET) -> void:
	value = start & MASK32


func add_int(v: int) -> void:
	# Feed low and high 32-bit halves so negative and large ints both count.
	_mix(v & MASK32)
	_mix((v >> 32) & MASK32)


func add_ints(words: Array[int]) -> void:
	for w in words:
		add_int(w)


func add_string(s: String) -> void:
	var bytes := s.to_utf8_buffer()
	add_int(bytes.size())
	for b in bytes:
		_mix(b)


## Hashes an event dictionary (int / String / bool values, keys in order).
func add_event(ev: Dictionary) -> void:
	add_int(ev.size())
	for key in ev:
		add_string(str(key))
		var v = ev[key]
		match typeof(v):
			TYPE_INT, TYPE_BOOL:
				add_int(int(v))
			TYPE_STRING, TYPE_STRING_NAME:
				add_string(str(v))
			_:
				add_string(var_to_str(v))


func _mix(word: int) -> void:
	for shift in [0, 8, 16, 24]:
		value = ((value ^ ((word >> shift) & 0xFF)) * PRIME) & MASK32
