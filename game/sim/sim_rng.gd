extends RefCounted
## Seeded xorshift32. All arithmetic is masked to 32 bits so results are
## identical on every platform (GDScript ints are 64-bit signed).
## One instance per match. Not used by gameplay yet; its state is part of
## the state hash so future random features stay replay-safe.

const MASK32 := 0xFFFFFFFF
const ZERO_SEED_REPLACEMENT := 0x9E3779B9

var state: int = ZERO_SEED_REPLACEMENT


func _init(seed_value: int) -> void:
	state = seed_value & MASK32
	if state == 0:
		state = ZERO_SEED_REPLACEMENT


## Next raw value in 1..2^32-1.
func next_u32() -> int:
	var x := state
	x ^= (x << 13) & MASK32
	x ^= x >> 17
	x ^= (x << 5) & MASK32
	state = x & MASK32
	return state


## Uniform-ish integer in [0, bound). bound must be > 0.
func next_below(bound: int) -> int:
	return next_u32() % bound
