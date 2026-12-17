# Test-only rule: runs second on on_turn (order 20), though its file sorts first
extends Rule

func _init() -> void:
	hook = &"on_turn"
	order = 20

func run(sim: RefCounted, _ctx: Dictionary, _x: int) -> void:
	sim.log.append("second")
