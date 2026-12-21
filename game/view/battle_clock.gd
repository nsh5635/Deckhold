extends Node
## Fixed 20 Hz driver for the sim, decoupled from the display rate.
## Integer microsecond accumulator so 60 fps gives exactly 3 frames per tick.
## View effects (hit-stop, shake) never touch this clock.

signal before_step(next_tick: int) # queue commands for `next_tick` here

const TICK_US := 50000
const MAX_STEPS_PER_FRAME := 5

var sim
var running := true
var alpha := 0.0 # 0..1 progress from the last finished tick to the next
var _acc_us := 0


func setup(p_sim) -> void:
	sim = p_sim
	process_priority = -100 # step before any view reads the sim this frame


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if not running or sim == null:
		return
	_acc_us += int(roundf(delta * 1000000.0))
	var steps := 0
	while _acc_us >= TICK_US and steps < MAX_STEPS_PER_FRAME:
		step_once()
		_acc_us -= TICK_US
		steps += 1
	_acc_us = mini(_acc_us, TICK_US - 1) # drop time we could not catch up
	alpha = float(_acc_us) / TICK_US


func step_once() -> void:
	before_step.emit(sim.tick)
	sim.step()


## Index of the last finished tick (-1 before the first step).
func last_tick() -> int:
	return sim.tick - 1


func seconds() -> float:
	return (sim.tick + alpha) / 20.0
