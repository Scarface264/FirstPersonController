extends PathFollow3D
class_name PathWalker

# A PathFollow3D that moves itself along its parent Path3D.
# The path spawner creates one of these for every enemy and puts the enemy inside it.

signal arrived

enum ArrivalAction {
	DESPAWN, # remove the follower and the enemy inside it
	STOP,    # stand still at the end of the path
	REVERSE, # walk back along the path, then forward again, forever
	LOOP,    # wrap around to the start (use for closed loop paths)
}

# These are set by the spawner.
var speed := 3.0
var lane := 0.0              # sideways offset from the path centre (meters)
var wobble_amount := 0.0     # extra weaving (meters)
var wobble_speed := 1.5
var on_arrival: ArrivalAction = ArrivalAction.DESPAWN

var _dir := 1.0
var _time := 0.0
var _phase := 0.0
var _stopped := false


func _ready() -> void:
	_phase = randf() * TAU

	# If the enemy is destroyed or taken out of this follower (killed, caught by
	# the fishing rod, ...), remove the empty follower so nothing piles up.
	child_exiting_tree.connect(_on_child_exiting_tree)


func _on_child_exiting_tree(_child: Node) -> void:
	if not is_queued_for_deletion():
		queue_free()


func _physics_process(delta: float) -> void:
	if _stopped:
		return

	var path := get_parent() as Path3D
	if path == null or path.curve == null:
		return

	var length := path.curve.get_baked_length()
	if length <= 0.01:
		return

	_time += delta
	progress += _dir * speed * delta
	h_offset = lane + sin(_time * wobble_speed + _phase) * wobble_amount

	# Looping paths wrap around by themselves, so there's no "end" to reach.
	if on_arrival == ArrivalAction.LOOP:
		return

	if _dir > 0.0 and progress >= length - 0.05:
		_on_arrive()
	elif _dir < 0.0 and progress <= 0.05:
		_on_arrive()


func _on_arrive() -> void:
	arrived.emit()

	match on_arrival:
		ArrivalAction.DESPAWN:
			queue_free()
		ArrivalAction.STOP:
			_stopped = true
		ArrivalAction.REVERSE:
			_dir = -_dir
