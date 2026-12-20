extends Node3D
class_name PathSpawner

# Spawns enemies onto one or more Path3D nodes. For each enemy it creates a
# PathFollow3D on a randomly chosen path and puts the enemy inside it:
#     Path3D -> PathWalker (PathFollow3D) -> your enemy scene
# This node can sit anywhere in the level; its own position doesn't matter.

enum SpawnAt {
	PATH_START,    # always at the beginning of the path
	RANDOM_ALONG,  # anywhere along the path
}

@export_group("What to spawn")
@export var enemy_scenes: Array[PackedScene] = []

@export_group("Paths")
# Drag your Path3D nodes in here. Each spawn picks one at random.
@export var paths: Array[Path3D] = []
@export var spawn_at: SpawnAt = SpawnAt.PATH_START

@export_group("How many / how often")
@export var max_alive := 8
# Seconds between spawn attempts.
@export var spawn_interval := 3.0
# How many to spawn right away when the level starts.
@export var initial_spawn := 3
@export var enabled := true

@export_group("Movement")
@export var speed := 3.0
# 0.2 = each enemy's speed is randomly 20% faster or slower.
@export_range(0.0, 1.0) var speed_variation := 0.2
# Each enemy walks in its own lane, up to this far left or right of the path.
@export var lane_spread := 1.5
# Extra side-to-side weaving while walking (meters) and how fast.
@export var wobble_amount := 0.5
@export var wobble_speed := 1.5
@export var on_arrival: PathWalker.ArrivalAction = PathWalker.ArrivalAction.DESPAWN

@export_group("Placement")
# Lift enemies above the path line (use this if they sink into the ground).
@export var height_offset := 0.0
# If your zombie faces the wrong way along the path, rotate it here (try 180 or 90).
@export var model_forward_offset_degrees := 0.0

@export_group("Limits")
# Only spawn while the player is within this distance of the spawn point (0 = always).
@export var player_distance_limit := 0.0

var _alive: Array[Node] = []
var _timer: Timer


func _ready() -> void:
	_timer = Timer.new()
	_timer.wait_time = spawn_interval
	_timer.one_shot = false
	_timer.timeout.connect(try_spawn)
	add_child(_timer)

	# Wait a physics frame so everything in the level is ready.
	await get_tree().physics_frame

	for i in range(initial_spawn):
		try_spawn()

	_timer.start()


# Spawn one enemy if the rules allow it. Returns the enemy, or null.
func try_spawn() -> Node3D:
	if not enabled or enemy_scenes.is_empty():
		return null

	_prune_dead()
	if _alive.size() >= max_alive:
		return null

	var path := _pick_path()
	if path == null:
		return null

	var scene: PackedScene = enemy_scenes.pick_random()
	if scene == null:
		return null

	# Where along the path to start.
	var length := path.curve.get_baked_length()
	var offset := 0.0
	if spawn_at == SpawnAt.RANDOM_ALONG:
		offset = randf() * length

	if player_distance_limit > 0.0:
		var spawn_pos := path.to_global(path.curve.sample_baked(offset, true))
		if not _player_is_near(spawn_pos):
			return null

	var enemy := scene.instantiate() as Node3D
	if enemy == null:
		push_warning("PathSpawner: a spawned scene's root isn't a Node3D.")
		return null

	# Build Path3D -> PathWalker -> enemy.
	var follower := PathWalker.new()
	follower.speed = speed * (1.0 + randf_range(-speed_variation, speed_variation))
	follower.lane = randf_range(-lane_spread, lane_spread)
	follower.wobble_amount = wobble_amount
	follower.wobble_speed = wobble_speed
	follower.on_arrival = on_arrival
	follower.loop = (on_arrival == PathWalker.ArrivalAction.LOOP)
	follower.v_offset = height_offset

	path.add_child(follower)
	follower.progress = offset

	follower.add_child(enemy)
	enemy.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(model_forward_offset_degrees)), Vector3.ZERO)

	# If the enemy is destroyed or taken out of the follower (killed, caught by
	# the fishing rod, ...), clean up the empty follower so nothing piles up.
	enemy.tree_exited.connect(func():
		if is_instance_valid(follower):
			follower.queue_free()
	)

	_alive.append(follower)
	return enemy


# Pick a random usable path (skips empty slots and paths with no curve).
func _pick_path() -> Path3D:
	var usable: Array[Path3D] = []
	for p in paths:
		if is_instance_valid(p) and p.curve != null and p.curve.get_baked_length() > 0.01:
			usable.append(p)

	if usable.is_empty():
		push_warning("PathSpawner: no usable paths. Add Path3D nodes with a drawn curve.")
		return null

	return usable.pick_random()


func _prune_dead() -> void:
	_alive = _alive.filter(func(f): return is_instance_valid(f))


func _player_is_near(pos: Vector3) -> bool:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return false
	return pos.distance_to(player.global_position) <= player_distance_limit
