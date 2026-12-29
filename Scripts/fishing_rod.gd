extends Node3D
class_name FishingRod

@export var cast_force := 15.0
@export var reel_force := 10.0
@export var reel_stop_distance := 0.3

@onready var bobber: RigidBody3D = $Bobber
@onready var rod: Node3D = $Rod
@onready var line: MeshInstance3D = $Line

@export var inventory_hud: CanvasLayer

var is_cast := false

# The player, used to check whether any UI (inventory / chest) is open.
var player: Node = null

# The bobber's starting position relative to the fishing rod.
var starting_local_position: Vector3

# The object currently caught by the bobber.
var caught_object: Node3D = null


func _ready():
	player = get_tree().get_first_node_in_group("player")

	# Remember where the bobber starts relative to the rod.
	starting_local_position = to_local(bobber.global_position)

	# Keep the bobber in place until we cast.
	bobber.freeze = true
	bobber.linear_velocity = Vector3.ZERO
	bobber.angular_velocity = Vector3.ZERO

	# Enable collision detection.
	bobber.contact_monitor = true
	bobber.max_contacts_reported = 5

	# Detect when the bobber hits another physics body.
	if not bobber.body_entered.is_connected(_on_bobber_body_entered):
		bobber.body_entered.connect(_on_bobber_body_entered)

	update_line()


# True whenever the inventory or a chest is open.
func is_ui_locked() -> bool:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
	return is_instance_valid(player) and player.input_locked


func get_hud() -> Node:
	if not is_instance_valid(inventory_hud):
		inventory_hud = get_tree().get_first_node_in_group("hud")
	return inventory_hud


func _process(_delta):
	# Cast when the player presses the cast button (and no UI is open).
	if Input.is_action_just_pressed("cast") and not is_cast and not is_ui_locked():
		cast()

	# Keep the fishing line connected to the rod and bobber.
	update_line()


func _physics_process(_delta):
	# Reel while the reel button is being held (and no UI is open).
	if is_cast and Input.is_action_pressed("reel") and not is_ui_locked():
		reel_bobber()


# ============================================================
# CAST
# ============================================================

func cast():
	is_cast = true

	# Make sure there isn't an old caught object.
	caught_object = null

	# Put the bobber back at its starting position.
	bobber.global_position = to_global(starting_local_position)

	# Reset any previous movement.
	bobber.linear_velocity = Vector3.ZERO
	bobber.angular_velocity = Vector3.ZERO

	# Allow the bobber to move.
	bobber.freeze = false

	# Cast straight forward from the fishing rod.
	var direction := -global_transform.basis.z

	# Launch the bobber.
	bobber.apply_central_impulse(direction * cast_force)


# ============================================================
# REEL
# ============================================================

func reel_bobber():
	# Calculate the position the bobber needs to return to.
	var target := to_global(starting_local_position)

	var direction := target - bobber.global_position
	var distance := direction.length()

	# Stop when the bobber reaches the rod.
	if distance <= reel_stop_distance:
		finish_reel()
		return

	# Make sure we have a valid direction.
	if distance > 0.001:
		direction = direction.normalized()

	# Directly control the bobber's velocity while reeling.
	bobber.linear_velocity = direction * reel_force

	# Prevent the bobber from spinning while being reeled.
	bobber.angular_velocity = Vector3.ZERO


# ============================================================
# BOBBER COLLISION
# ============================================================

func _on_bobber_body_entered(body: Node3D):
	# Don't catch anything if we're not casting.
	if not is_cast:
		return

	# Don't catch multiple objects.
	if caught_object != null:
		return

	# Only catch objects in the "catchable" group.
	if not body.is_in_group("catchable"):
		return

	catch_object(body)


# ============================================================
# CATCH OBJECT
# ============================================================

func catch_object(object: Node3D):
	caught_object = object

	# Save the object's exact position and rotation
	# before attaching it to the bobber.
	var caught_transform := object.global_transform

	# If the object is a RigidBody3D, stop its physics movement.
	if object is RigidBody3D:
		object.freeze = true
		object.linear_velocity = Vector3.ZERO
		object.angular_velocity = Vector3.ZERO

	# Find every CollisionShape3D inside the caught object.
	var collision_shapes := object.find_children("*", "CollisionShape3D", true, false)

	# Disable all of its collision shapes.
	for shape in collision_shapes:
		shape.set_deferred("disabled", true)

	# Prevent the bobber from colliding with the caught object.
	if object is CollisionObject3D:
		bobber.add_collision_exception_with(object)

	# Stop the bobber when it catches something.
	bobber.linear_velocity = Vector3.ZERO
	bobber.angular_velocity = Vector3.ZERO

	# Attach the object to the bobber, keeping its global transform.
	object.reparent(bobber, true)

	# Restore the exact position where the object was caught.
	object.global_transform = caught_transform


# ============================================================
# FINISH REEL
# ============================================================

func finish_reel():
	is_cast = false

	bobber.linear_velocity = Vector3.ZERO
	bobber.angular_velocity = Vector3.ZERO

	if is_instance_valid(caught_object):
		# What happens to the catch is decided here. Other rods override it.
		_deliver_catch(caught_object)

		if caught_object is CollisionObject3D:
			bobber.remove_collision_exception_with(caught_object)

		caught_object.queue_free()

	caught_object = null

	bobber.global_position = to_global(starting_local_position)
	bobber.freeze = true

	update_line()


# Called when a catch is reeled all the way in. The caught object is removed
# afterwards. This version puts its ItemData in the inventory. A child script
# can override this to do something else (see spawn_fishing_rod.gd).
func _deliver_catch(object: Node3D) -> void:
	var item_data = object.get("item_data")

	if item_data is ItemData:
		var hud := get_hud()
		if hud != null:
			if not hud.add_item(item_data):
				print("Inventory full, couldn't keep: ", item_data.name)
		else:
			print("Inventory HUD is missing!")
	else:
		print("Object does not have valid ItemData!")


# ============================================================
# FISHING LINE
# ============================================================

func update_line():
	if not is_instance_valid(line):
		return

	if not is_instance_valid(rod):
		return

	if not is_instance_valid(bobber):
		return

	var rod_position := rod.global_position
	var bobber_position := bobber.global_position

	var direction := bobber_position - rod_position
	var distance := direction.length()

	# Put the center of the line halfway between the rod and bobber.
	line.global_position = rod_position + direction / 2.0

	if distance > 0.01:
		# Assuming the Line mesh is a CylinderMesh oriented along its Y axis.
		line.scale.y = distance / 2.0

		# Rotate the line so it points toward the bobber.
		line.look_at(bobber_position, Vector3.UP)
