extends FishingRod

# A fishing rod that, instead of putting the catch in your inventory,
# spawns something in the world in front of the player when you reel it in.
# Everything else (casting, reeling, the line) is inherited from FishingRod.
#
# Anything with a "spawn_scene" variable can be caught by this rod, and the
# scene assigned to that variable is what spawns. Add this line to the script
# of anything you want to be catchable (the zombie, the backpack, ...):
#     @export var spawn_scene: PackedScene

@export_group("Spawning")
# How far in front of the player it appears (meters).
@export var spawn_distance := 2.0
# Height above the player's feet it appears at when there's no ground to snap to.
@export var spawn_height := 1.0
# Drop it onto the ground in front of the player instead of floating.
@export var snap_to_ground := true
@export_flags_3d_physics var ground_mask := 1
# Turn the spawned thing to face the player.
@export var face_player := true


# This rod catches anything that has a spawn_scene variable
# (the "catchable" group isn't needed).
func _on_bobber_body_entered(body: Node3D) -> void:
	if not is_cast or caught_object != null:
		return

	if "spawn_scene" in body:
		catch_object(body)


func _deliver_catch(object: Node3D) -> void:
	# Spawn whatever scene the caught object has assigned.
	var scene = object.get("spawn_scene")
	if not (scene is PackedScene):
		push_warning("SpawnFishingRod: '%s' has no spawn_scene assigned, so nothing was spawned." % object.name)
		return

	var spawned := (scene as PackedScene).instantiate() as Node3D
	if spawned == null:
		push_warning("SpawnFishingRod: the spawn_scene on '%s' doesn't have a Node3D root." % object.name)
		return

	get_tree().current_scene.add_child(spawned)
	spawned.global_position = _find_spawn_position()

	if face_player and is_instance_valid(player):
		var player_pos := (player as Node3D).global_position
		var look_target := Vector3(player_pos.x, spawned.global_position.y, player_pos.z)
		if look_target.distance_to(spawned.global_position) > 0.01:
			spawned.look_at(look_target, Vector3.UP)


# A spot on the ground in front of where the player is looking.
func _find_spawn_position() -> Vector3:
	var forward := Vector3.FORWARD
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		forward = -cam.global_transform.basis.z

	# Flatten so looking up or down doesn't change the distance.
	forward.y = 0.0
	if forward.length() < 0.001:
		forward = Vector3.FORWARD
	forward = forward.normalized()

	var base := global_position
	if is_instance_valid(player):
		base = (player as Node3D).global_position

	var pos := base + forward * spawn_distance

	if snap_to_ground:
		var space := get_world_3d().direct_space_state
		var query := PhysicsRayQueryParameters3D.create(
			pos + Vector3.UP * 3.0,
			pos + Vector3.DOWN * 10.0,
			ground_mask
		)
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			return hit["position"] + Vector3.UP * 0.1

	return pos + Vector3.UP * spawn_height
