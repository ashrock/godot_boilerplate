# Test-only rule: runs first on on_turn (order 10)
extends Rule

func _init() -> void:
	hook = &"on_turn"
	order = 10

func run(sim: RefCounted, _ctx: Dictionary, _x: int) -> void:
	sim.log.append("first")
