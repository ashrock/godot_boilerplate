# Test-only value rule: adds 5 on the bonus hook
extends Rule

func _init() -> void:
	hook = &"bonus"
	order = 10

func amount(_sim: RefCounted, _ctx: Dictionary) -> int:
	return 5
