# File: addons/empanada_kit/CutoutPuppet/CutoutPuppet.gd
# DOCU: A cut-out puppet: a character drawn once, in parts, and animated in code (from Yungib's HeroPuppet and
# EnemyPuppet). Image models can't draw animation frames that match, so the game poses the parts each frame instead.
# This holds what every such puppet needs; the game keeps its own poses (walk, run...) and what its hands hold.
#   1. Parts: a JSON layout, {"store_scale": 3, "parts": {"thigh": {"file": "thigh.png", "pivot": [x, y], "at": [x, y]}}}
#      (pivot: the joint in the picture, in its pixels; at: where that joint sits on the character, in world px, origin
#      on the ground). loadParts(), then addJoint() and addSprite() build the tree: children draw in the order added, so
#      add a far limb first (shade it darker), and a part's sprite after the joints that should draw under it.
#   2. Each frame the game turns the joints (joint.rotation) from its pose, and calls setBody(lean, sx, sy) for the
#      whole drawing (facing, lean, squash and stretch; land() squashes it for a moment).
#   3. Actions: play({"keys": [[second, v1, v2...], ...], "release": s, "active": [s, s], "hold": s}). actionStep(delta)
#      moves it on and returns its values blended in and out ("w"), and "released" on the frame it passes its release
#      (fire the stone, land the blow). isStriking(): in its active window, the only time a weapon's hit box hurts.
#      With hold, it waits at its hold key (a charge) until releaseHold().
#   4. reach(): a two-bone limb (shoulder, elbow, hand) aimed at a point, for a far hand on a two-handed grip.
#      stride(): one leg's angles in a walk or run cycle.
# Round every part around its pivot and tuck it under the part above it, so a turned joint shows no cut edge.
# Last Updated At: 2026-11-13
# @author Tenkai
class_name CutoutPuppet
extends Node2D

## 1 faces right (as drawn), -1 faces left
var facing: int = 1
## How fast actions play (1 = as keyed). A player's press wants the effect at once: Yungib's designed wind-ups felt slow
var action_speed: float = 1.0
## Seconds to blend into an action; out takes twice as long
var action_blend: float = 0.06
## Everything drawn hangs under this: facing, lean and squash turn it
var root: Node2D
## Parts are stored at this scale (the layout's store_scale)
var store_scale: float = 1.0

var _parts: Dictionary = {}           # name -> {"file", "pivot": Vector2, "at": Vector2}
var _dir: String = ""
var _joint_at: Dictionary = {}        # joint -> its place on the character (world px), for its children
var _squash: float = 0.0
var _action: Dictionary = {}
var _action_t: float = 0.0
var _holding: bool = false

func _init() -> void:
	root = Node2D.new()
	add_child(root)

func _process(delta: float) -> void:
	_squash = maxf(0.0, _squash - delta * 5.0)

# ==================== PARTS ====================
# DOCU: Reads a parts layout; the part pictures sit next to it
# @param json_path: String - res:// path of the layout
# Last Updated At: 2026-11-13
# @author Tenkai
func loadParts(json_path: String) -> void:
	var data: Dictionary = (load(json_path) as JSON).data
	_dir = json_path.get_base_dir() + "/"
	store_scale = float(data.get("store_scale", 1.0))
	for part_name: String in data.parts:
		var p: Dictionary = data.parts[part_name]
		_parts[part_name] = {"file": String(p.file), "pivot": Vector2(p.pivot[0], p.pivot[1]), "at": Vector2(p.at[0], p.at[1])}

# DOCU: Where a part's joint sits on the character (world px, origin on the ground)
# @param part_name: String
# @return: Vector2
# Last Updated At: 2026-11-13
# @author Tenkai
func partAt(part_name: String) -> Vector2:
	return _parts[part_name].at

# DOCU: A part's picture (to measure it: where a hand is on an arm)
# @param part_name: String
# @return: Texture2D
# Last Updated At: 2026-11-13
# @author Tenkai
func partPicture(part_name: String) -> Texture2D:
	return load(_dir + String(_parts[part_name].file))

# DOCU: A part's joint in its picture, in the picture's pixels
# @param part_name: String
# @return: Vector2
# Last Updated At: 2026-11-13
# @author Tenkai
func partPivot(part_name: String) -> Vector2:
	return _parts[part_name].pivot

# DOCU: A pivot node at a part's joint, under `parent` (root when null). Turn it to turn the part and all under it
# @param part_name: String - whose `at` places the joint
# @param parent: Node2D - a joint made here, or null for root
# @return: Node2D - the joint
# Last Updated At: 2026-11-13
# @author Tenkai
func addJoint(part_name: String, parent: Node2D = null) -> Node2D:
	return addPivot(partAt(part_name), parent)

# DOCU: A pivot node at any place on the character (a hip both legs hang from, a shoulder), under `parent`
# @param at: Vector2 - the place, world px
# @param parent: Node2D - a joint made here, or null for root
# @return: Node2D
# Last Updated At: 2026-11-13
# @author Tenkai
func addPivot(at: Vector2, parent: Node2D = null) -> Node2D:
	var under := parent if parent != null else root
	var joint := Node2D.new()
	joint.position = at - _joint_at.get(under, Vector2.ZERO)
	under.add_child(joint)
	_joint_at[joint] = at
	return joint

# DOCU: A part's picture on a joint, its pivot on the joint's centre. Draws over what the joint already holds
# @param joint: Node2D
# @param part_name: String
# @return: Sprite2D
# Last Updated At: 2026-11-13
# @author Tenkai
func addSprite(joint: Node2D, part_name: String) -> Sprite2D:
	var p: Dictionary = _parts[part_name]
	var sprite := Sprite2D.new()
	sprite.texture = partPicture(part_name)
	sprite.centered = false
	sprite.offset = -p.pivot
	sprite.scale = Vector2.ONE / store_scale
	joint.add_child(sprite)
	return sprite

# ==================== BODY ====================
# DOCU: Squashes the drawing for a moment, as when it lands from a jump
# Last Updated At: 2026-11-13
# @author Tenkai
func land() -> void:
	_squash = 1.0

# DOCU: Call each frame: faces the drawing, leans it and stretches it, with any landing squash on top
# @param lean_deg: float - forward lean in degrees
# @param sx: float - stretch across
# @param sy: float - stretch up
# Last Updated At: 2026-11-13
# @author Tenkai
func setBody(lean_deg: float = 0.0, sx: float = 1.0, sy: float = 1.0) -> void:
	root.scale = Vector2(facing * sx * (1.0 + 0.12 * _squash), sy * (1.0 - 0.14 * _squash))
	root.rotation = deg_to_rad(lean_deg) * facing

# ==================== ACTIONS ====================
# DOCU: Plays an action over the pose; starts over if one is playing
# @param action: Dictionary - {"keys": [[second, values...]...], "release"?, "active"?: [from, to], "hold"?}
# @param hold: bool - stop at the "hold" key until releaseHold() (a charge)
# Last Updated At: 2026-11-13
# @author Tenkai
func play(action: Dictionary, hold: bool = false) -> void:
	_action = action
	_action_t = 0.0
	_holding = hold

# DOCU: Lets a held action go on to its strike
# Last Updated At: 2026-11-13
# @author Tenkai
func releaseHold() -> void:
	_holding = false

# DOCU: Whether an action is playing
# @return: bool
# Last Updated At: 2026-11-13
# @author Tenkai
func isPlaying() -> bool:
	return not _action.is_empty()

# DOCU: Whether the action is in its active window (and not held at a charge): only then does a weapon hurt
# @return: bool
# Last Updated At: 2026-11-13
# @author Tenkai
func isStriking() -> bool:
	if _action.is_empty() or not _action.has("active") or (_holding and _action.has("hold")):
		return false
	return _action_t >= _action.active[0] and _action_t <= _action.active[1]

# DOCU: Moves the action on by `delta`. Values ease between keys (smoothstep); "w" blends the action in at its start
# and out at its end, so lay it over the pose as lerp(pose, value, w) or pose + value * w
# @param delta: float - seconds
# @return: Dictionary - {"w": float, "values": Array[float], "released": bool}; w 0 and no values when none plays
# Last Updated At: 2026-11-13
# @author Tenkai
func actionStep(delta: float) -> Dictionary:
	if _action.is_empty():
		return {"w": 0.0, "values": [] as Array[float], "released": false}
	var keys: Array = _action.keys
	var before := _action_t
	_action_t += delta * action_speed
	if _holding and _action.has("hold"):
		_action_t = minf(_action_t, _action.hold)
	var t := _action_t
	var end: float = keys[-1][0]
	var w := clampf(minf(t / action_blend, (end - t) / (2.0 * action_blend)), 0.0, 1.0)
	var i := 0
	while i < keys.size() - 2 and t >= keys[i + 1][0]:
		i += 1
	var a: Array = keys[i]
	var b: Array = keys[i + 1]
	var u := smoothstep(0.0, 1.0, clampf((t - a[0]) / (b[0] - a[0]), 0.0, 1.0))
	var values: Array[float] = []
	for c in range(1, a.size()):
		values.append(lerpf(a[c], b[c], u))
	var released: bool = _action.has("release") and before < _action.release and t >= _action.release
	if t >= end:
		_action = {}
	return {"w": w, "values": values, "released": released}

# ==================== LIMBS ====================
# DOCU: A two-bone limb aimed at a point: where its elbow goes and how far it stretches. Out of reach, it points
# straight at the target, stretched at most `max_stretch` past its length
# @param from: Vector2 - the shoulder (or hip)
# @param target: Vector2 - where the hand (or foot) should be
# @param upper: float - shoulder to elbow length
# @param lower: float - elbow to hand length
# @param away: Vector2 - the elbow bends to the side away from this direction (e.g. a weapon's tip)
# @param max_stretch: float - 0.1 lets it reach 10% past straight
# @return: Dictionary - {"elbow": Vector2, "stretch": float, "reached": bool}
# Last Updated At: 2026-11-13
# @author Tenkai
static func reach(from: Vector2, target: Vector2, upper: float, lower: float, away: Vector2 = Vector2.UP, max_stretch: float = 0.0) -> Dictionary:
	var to := target - from
	var stretch := clampf(to.length() / (upper + lower), 1.0, 1.0 + max_stretch)
	var a := upper * stretch
	var b := lower * stretch
	var d := clampf(to.length(), absf(a - b) + 0.01, a + b)
	var open := acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0))
	var e1 := from + Vector2.from_angle(to.angle() + open) * a
	var e2 := from + Vector2.from_angle(to.angle() - open) * a
	var elbow := e1 if (e1 - from).dot(away) < (e2 - from).dot(away) else e2
	return {"elbow": elbow, "stretch": stretch, "reached": to.length() <= (upper + lower) * (1.0 + max_stretch) + 0.01}

# DOCU: One leg in a walk or run cycle: the thigh swings (negative = forward), the knee bends while the leg swings
# forward, and the foot turns back to stay near flat. Give the far leg phase + PI
# @param phase: float - radians through the cycle
# @param swing: float - thigh swing, degrees either way
# @param bend: float - most knee bend, degrees
# @return: Vector3 - (thigh, knee, foot) in degrees
# Last Updated At: 2026-11-13
# @author Tenkai
static func stride(phase: float, swing: float, bend: float) -> Vector3:
	var thigh := -swing * sin(phase)
	var knee := 4.0 + bend * pow(maxf(0.0, cos(phase)), 2.0)
	return Vector3(thigh, knee, -0.8 * (thigh + knee))
