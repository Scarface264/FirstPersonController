extends Node
class_name Placement

# How far away you can place things.
@export var place_range := 5.0
# Snap placement to a grid (in meters). 0 = no snapping.
@export var grid_snap := 0.0
# Steepest surface you can place on (0 = flat floors only).
@export var max_slope_degrees := 35.0
# Physics layers that count as "the world" (ground, walls, other objects).
@export_flags_3d_physics var world_mask := 1

@export var valid_color := Color(0.2, 1.0, 0.2, 0.4)
@export var invalid_color := Color(1.0, 0.2, 0.2, 0.4)

var player: CharacterBody3D
var current_item: ItemData = null
var ghost: Node3D = null
var can_place := false

var _yaw := 0.0
var _overlay := StandardMaterial3D.new()
var _hotbar: Hotbar = null


func _ready() -> void:
	player = get_parent() as CharacterBody3D

	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.albedo_color = invalid_color


# Called by the player whenever the held hotbar item changes.
func set_item(item: ItemData) -> void:
	_clear_ghost()
	current_item = null
	can_place = false

	if item != null and item.placeable and item.placeable_scene != null:
		current_item = item
		_create_ghost()


func _unhandled_input(event: InputEvent) -> void:
	if current_item == null or player.input_locked:
		return

	# R rotates the object 90 degrees.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		_yaw += PI / 2.0

	# Right click places it.
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if can_place:
			_place()


func _process(_delta: float) -> void:
	if ghost == null:
		return

	# Hide the preview while the inventory is open.
	if player.input_locked:
		ghost.hide()
		can_place = false
		return

	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return

	var from := cam.global_position
	var to := from - cam.global_transform.basis.z * place_range
	var query := PhysicsRayQueryParameters3D.create(from, to, world_mask, [player.get_rid()])
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(query)

	if hit.is_empty():
		ghost.hide()
		can_place = false
		return

	var pos: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]

	if grid_snap > 0.0:
		pos.x = snappedf(pos.x, grid_snap)
		pos.z = snappedf(pos.z, grid_snap)

	ghost.global_transform = Transform3D(Basis(Vector3.UP, _yaw), pos)
	ghost.show()

	var flat_enough := normal.angle_to(Vector3.UP) <= deg_to_rad(max_slope_degrees)
	can_place = flat_enough and not _overlaps_world()
	_overlay.albedo_color = valid_color if can_place else invalid_color


# ---------- Ghost preview ----------

func _create_ghost() -> void:
	ghost = current_item.placeable_scene.instantiate() as Node3D
	if ghost == null:
		return

	# The preview is only visual: no scripts running, no collisions.
	ghost.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().current_scene.add_child(ghost)
	ghost.hide()

	for shape in ghost.find_children("*", "CollisionShape3D", true, false):
		(shape as CollisionShape3D).disabled = true

	for mesh in ghost.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_overlay = _overlay


func _clear_ghost() -> void:
	if is_instance_valid(ghost):
		ghost.queue_free()
	ghost = null


# Does the ghost intersect anything solid?
func _overlaps_world() -> bool:
	var space := ghost.get_world_3d().direct_space_state

	for node in ghost.find_children("*", "CollisionShape3D", true, false):
		var cs := node as CollisionShape3D
		if cs.shape == null:
			continue

		var params := PhysicsShapeQueryParameters3D.new()
		params.shape = cs.shape
		# Lift slightly so resting on the ground doesn't count as overlapping.
		params.transform = cs.global_transform.translated(Vector3.UP * 0.03)
		params.collision_mask = world_mask
		params.exclude = [player.get_rid()]

		if not space.intersect_shape(params, 1).is_empty():
			return true

	return false


# ---------- Placing ----------

func _place() -> void:
	var obj := current_item.placeable_scene.instantiate() as Node3D
	get_tree().current_scene.add_child(obj)
	obj.global_transform = ghost.global_transform

	# Use up the item (this also clears the ghost via the hotbar signal).
	if not is_instance_valid(_hotbar):
		_hotbar = get_tree().get_first_node_in_group("hotbar") as Hotbar
	if _hotbar != null:
		_hotbar.consume_selected()
