# Test-only rule: takes order 10 on on_turn, already B_First's, so the loader refuses it
extends Rule

func _init() -> void:
	hook = &"on_turn"
	order = 10

func run(sim: RefCounted, _ctx: Dictionary, _x: int) -> void:
	sim.log.append("clash")
