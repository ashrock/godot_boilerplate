# File: addons/empanada_kit/MeleeSweep/MeleeSweep.gd
# DOCU: Melee hits that don't skip (register row 63, from Yungib). A weapon's hit box is a CollisionShape2D over its
# striking part (the blade, a spearhead), made a child of the weapon's sprite so it turns with it. Checked once a frame,
# a fast swing jumps past whatever is in the middle of its arc (at 3x speed a bolo went from overhead to the ground in
# one frame). MeleeSweep checks the shape at `steps` poses from last frame's to this one, and gives each body once a
# swing. The poses turn the hit box's parent (the weapon sprite or the arm, whose origin is the grip or the shoulder)
# and carry the hit box with it, so the blade follows its arc: moving the blade itself in a straight line cut across
# the arc and, in a half-turn swing, missed everything along it.
#   var sweep := MeleeSweep.new(blade_shape, 2)     # 2 = the enemies' collision layer
#   sweep.startSwing()                               # when a strike starts
#   for body in sweep.step(hero.isStriking()):       # every physics frame
#       hurt(body)
# Hurt only during the strike's active window (pass false the rest of the time), and keep enemies within the swing's
# reach: Yungib's bats came down from 72 to 46 px over the ground.
# Last Updated At: 2026-11-13
# @author Tenkai
class_name MeleeSweep
extends RefCounted

## The weapon's hit box
var blade: CollisionShape2D
## Which collision layers it hits
var mask: int
## Poses checked between one frame and the next (6 found every enemy in Yungib's swings)
var steps: int = 6
## The most bodies one pose can find
var max_results: int = 8

var _was: Transform2D
var _seen: bool = false
var _hit: Array[Object] = []

# DOCU: A sweep for one weapon
# @param hit_box: CollisionShape2D - the weapon's hit box
# @param collision_mask: int - the layers it hits
# @param sweep_steps: int - poses checked between frames
# Last Updated At: 2026-11-13
# @author Tenkai
func _init(hit_box: CollisionShape2D, collision_mask: int, sweep_steps: int = 6) -> void:
	blade = hit_box
	mask = collision_mask
	steps = maxi(1, sweep_steps)

# DOCU: A new swing: every body can be hit again
# Last Updated At: 2026-11-13
# @author Tenkai
func startSwing() -> void:
	_hit.clear()

# DOCU: Forget last frame's pose (after a weapon change or a teleport), so the next step doesn't sweep from there
# Last Updated At: 2026-11-13
# @author Tenkai
func reset() -> void:
	_seen = false
	_hit.clear()

# DOCU: Call every physics frame. While striking, sweeps from last frame's pose to this one
# @param striking: bool - true during the strike's active window
# @return: Array[Object] - bodies hit for the first time this swing
# Last Updated At: 2026-11-13
# @author Tenkai
func step(striking: bool) -> Array[Object]:
	var found: Array[Object] = []
	var parent := blade.get_parent() as Node2D
	var now := parent.global_transform if parent else blade.global_transform
	var local := blade.transform if parent else Transform2D.IDENTITY
	if striking and blade.shape != null:
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = blade.shape
		query.collision_mask = mask
		var space := blade.get_world_2d().direct_space_state
		var from := _was if _seen else now
		for i in steps + 1:
			query.transform = from.interpolate_with(now, float(i) / steps) * local
			for hit in space.intersect_shape(query, max_results):
				var body: Object = hit.collider
				if body not in _hit:
					_hit.append(body)
					found.append(body)
	_was = now
	_seen = true
	return found
