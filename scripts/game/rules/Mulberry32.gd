# File: scripts/game/rules/Mulberry32.gd
# DOCU: The seeded random number generator every game's rules use (never randi()/randf()). Same seed, same
# numbers on every machine, so a seed plus the player's choices replays a game exactly. From Tenkai Clash
# (handoff section 6). Values are unsigned 32-bit numbers kept inside GDScript's 64-bit int.
# Last Updated At: 2026-11-11
# @author Tenkai
class_name Mulberry32
extends RefCounted

const M: int = 0xFFFFFFFF

var _a: int

func _init(seed_value: int) -> void:
	_a = seed_value & M

# DOCU: 32-bit multiply (JS Math.imul) without overflowing int64
# @param x: uint32
# @param y: uint32
# @return: int - low 32 bits of x * y
# Last Updated At: 2026-10-27
# @author Tenkai
static func imul(x: int, y: int) -> int:
	return (((x & 0xFFFF) * y) + ((((x >> 16) * y) & 0xFFFF) << 16)) & M

# DOCU: Next raw output, before the prototype divides it by 2^32
# @return: int - uint32
# Last Updated At: 2026-10-27
# @author Tenkai
func nextUint() -> int:
	_a = (_a + 0x6D2B79F5) & M
	var t := imul(_a ^ (_a >> 15), 1 | _a)
	t = ((t + imul(t ^ (t >> 7), 61 | t)) & M) ^ t
	return (t ^ (t >> 14)) & M

# DOCU: Next float in [0, 1), the prototype's rand()
# @return: float
# Last Updated At: 2026-10-27
# @author Tenkai
func nextFloat() -> float:
	return float(nextUint()) / 4294967296.0

# DOCU: Random int in [0, n), the prototype's ri(n)
# @param n: Upper bound, > 0
# @return: int
# Last Updated At: 2026-10-27
# @author Tenkai
func ri(n: int) -> int:
	return int(floor(nextFloat() * n))

# DOCU: Fisher-Yates shuffle in place, from the end, exactly as the prototype shuffles a deck
# @param items: Array to shuffle
# Last Updated At: 2026-10-27
# @author Tenkai
func shuffle(items: Array) -> void:
	for j in range(items.size() - 1, 0, -1):
		var k := ri(j + 1)
		var swap = items[j]
		items[j] = items[k]
		items[k] = swap
