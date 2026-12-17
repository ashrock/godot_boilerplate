# File: scripts/game/catch/CatchGame.gd
# DOCU: The starter game's rules: glowing critters wander a field; each tap takes one HP; a critter at 0 HP is caught
# (score +1) and a new one appears. A round lasts ROUND_TICKS ticks. Pure rules: RefCounted, seeded with Mulberry32,
# integers only (positions in field units), no nodes, signals, timers or Platform calls. The screen calls step() each
# tick and tap() for a player's tap, and draws the events these return. Same seed and taps, same game.
# Replace these rules with your game's; keep the shape: state + step() + actions, each returning events.
# Last Updated At: 2026-11-13
# @author EMPANADA
class_name CatchGame
extends RefCounted

const WIDTH: int = 1000                  # field size, in field units (the screen decides how big a unit is)
const HEIGHT: int = 1600
const CRITTERS: int = 10
const HP: int = 2
const SPEED: int = 40                    # field units per tick
const ROUND_TICKS: int = 120             # 30 s at 4 ticks a second

var rng: Mulberry32
var tick: int = 0
var score: int = 0
var critters: Array[Dictionary] = []     # {id, x, y, dx, dy, hp}; id = index, kept when a critter respawns

func _init(seed_value: int) -> void:
	rng = Mulberry32.new(seed_value)
	for i in CRITTERS:
		critters.append(_fresh(i))

# DOCU: Advance one tick: every critter walks, turning now and then and bouncing off the edges
# @return: Array[Dictionary] - events: {type:"move", id, x, y} per critter, and {type:"over", score} at the end
# Last Updated At: 2026-11-13
# @author EMPANADA
func step() -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if isOver():
		return events
	tick += 1
	for c in critters:
		if rng.ri(8) == 0:
			_turn(c)
		c.x += c.dx
		c.y += c.dy
		if c.x < 0 or c.x > WIDTH:
			c.dx = -c.dx
			c.x = clampi(c.x, 0, WIDTH)
		if c.y < 0 or c.y > HEIGHT:
			c.dy = -c.dy
			c.y = clampi(c.y, 0, HEIGHT)
		events.append({"type": "move", "id": c.id, "x": c.x, "y": c.y})
	if isOver():
		events.append({"type": "over", "score": score})
	return events

# DOCU: The player tapped critter `id`
# @return: Array[Dictionary] - {type:"hit", id, hp}; at 0 HP also {type:"caught", id, score} and {type:"spawn", id, x, y, hp}
# Last Updated At: 2026-11-13
# @author EMPANADA
func tap(id: int) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if isOver() or id < 0 or id >= critters.size():
		return events
	var c: Dictionary = critters[id]
	c.hp -= 1
	events.append({"type": "hit", "id": id, "hp": c.hp})
	if c.hp <= 0:
		score += 1
		events.append({"type": "caught", "id": id, "score": score})
		var n := _fresh(id)
		critters[id] = n
		events.append({"type": "spawn", "id": id, "x": n.x, "y": n.y, "hp": n.hp})
	return events

# DOCU: Ticks left in the round
func ticksLeft() -> int:
	return maxi(ROUND_TICKS - tick, 0)

# DOCU: Is the round over?
func isOver() -> bool:
	return tick >= ROUND_TICKS

func _fresh(id: int) -> Dictionary:
	var c := {"id": id, "x": rng.ri(WIDTH + 1), "y": rng.ri(HEIGHT + 1), "dx": 0, "dy": 0, "hp": HP}
	_turn(c)
	return c

func _turn(c: Dictionary) -> void:
	var dirs := [[SPEED, 0], [-SPEED, 0], [0, SPEED], [0, -SPEED], [SPEED, SPEED], [-SPEED, SPEED], [SPEED, -SPEED], [-SPEED, -SPEED]]
	var d: Array = dirs[rng.ri(dirs.size())]
	c.dx = d[0]
	c.dy = d[1]
