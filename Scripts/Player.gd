extends CharacterBody3D

const WALK_SPEED := 5.0
const SPRINT_SPEED := 8.0
const JUMP_VELOCITY := 4.8
const SENSITIVITY := 0.004

# Head bob
const BOB_FREQ := 2.4
const BOB_AMP := 0.08
var t_bob := 0.0

# FOV
const BASE_FOV := 75.0
const FOV_CHANGE := 1.5

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var speed: float = WALK_SPEED

# Set by the HUD whenever any UI (inventory / chest) is open.
var input_locked := false

# Object we're currently looking at (chest, etc.)
var current_target: Node = null

@onready var placement: Placement = $Placement
@onready var consumer: Consumer = $Consumer
@onready var planter: Planter = $Planter

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var raycast: RayCast3D = $Head/Camera3D/RayCast3D

# Where the equipped item appears.
@onready var hand: Node3D = $Head/Camera3D/Hand
var held_instance: Node = null

# Remember the camera's editor position so head bob is an offset, not an overwrite.
var camera_base_pos := Vector3.ZERO


func _ready() -> void:
	add_to_group("player")
	camera_base_pos = camera.transform.origin
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	# Wait a frame so the HUD/hotbar exist regardless of load order.
	await get_tree().process_frame
	var hotbar := get_tree().get_first_node_in_group("hotbar") as Hotbar
	if hotbar != null:
		hotbar.held_item_changed.connect(_on_held_item_changed)
		_on_held_item_changed(hotbar.get_selected_item())


func _unhandled_input(event: InputEvent) -> void:
	if input_locked:
		return

	if event is InputEventMouseMotion:
		head.rotate_y(-event.relative.x * SENSITIVITY)
		camera.rotate_x(-event.relative.y * SENSITIVITY)
		camera.rotation.x = clamp(camera.rotation.x, deg_to_rad(-90), deg_to_rad(60))

	if event.is_action_pressed("interact"):
		if is_instance_valid(current_target) and current_target.has_method("interact"):
			current_target.interact()


func _process(_delta: float) -> void:
	if input_locked:
		clear_target()
		return
	update_interaction_target()


func _physics_process(delta: float) -> void:
	# Gravity always applies, even while the UI is open.
	if not is_on_floor():
		velocity.y -= gravity * delta

	# Read input only when unlocked; otherwise treat everything as "not pressed".
	var input_dir := Vector2.ZERO
	var wants_jump := false
	var wants_sprint := false
	if not input_locked:
		input_dir = Input.get_vector("left", "right", "up", "down")
		wants_jump = Input.is_action_just_pressed("jump")
		wants_sprint = Input.is_action_pressed("sprint")

	if wants_jump and is_on_floor():
		velocity.y = JUMP_VELOCITY

	speed = SPRINT_SPEED if wants_sprint else WALK_SPEED

	var direction := (head.global_transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	if is_on_floor():
		if direction != Vector3.ZERO:
			velocity.x = direction.x * speed
			velocity.z = direction.z * speed
		else:
			velocity.x = lerp(velocity.x, 0.0, delta * 7.0)
			velocity.z = lerp(velocity.z, 0.0, delta * 7.0)
	else:
		velocity.x = lerp(velocity.x, direction.x * speed, delta * 3.0)
		velocity.z = lerp(velocity.z, direction.z * speed, delta * 3.0)

	# Head bob
	t_bob += delta * velocity.length() * float(is_on_floor())
	camera.transform.origin = camera_base_pos + _headbob(t_bob)

	# FOV
	var velocity_clamped: float = clamp(velocity.length(), 0.5, SPRINT_SPEED * 2)
	var target_fov := BASE_FOV + FOV_CHANGE * velocity_clamped
	camera.fov = lerp(camera.fov, target_fov, delta * 8.0)

	move_and_slide()


func _headbob(time: float) -> Vector3:
	var pos := Vector3.ZERO
	pos.y = sin(time * BOB_FREQ) * BOB_AMP
	pos.x = cos(time * BOB_FREQ / 2.0) * BOB_AMP
	return pos


# ---------- Equipping ----------

# Called by the hotbar whenever the selected slot's item changes.
func _on_held_item_changed(item: ItemData) -> void:
	# Tell each item-using component what's in hand now.
	placement.set_item(item)
	consumer.set_item(item)
	planter.set_item(item)

	if is_instance_valid(held_instance):
		held_instance.queue_free()
		held_instance = null

	if item != null and item.equippable and item.held_scene != null:
		held_instance = item.held_scene.instantiate()
		hand.add_child(held_instance)


# ---------- Interaction ----------

func update_interaction_target() -> void:
	var new_target: Node = null

	if raycast.is_colliding():
		# Walk up the tree in case the script is on a parent of the collider.
		var node := raycast.get_collider() as Node
		while node != null and not node.has_method("set_highlight"):
			node = node.get_parent()
		new_target = node

	if current_target != new_target:
		if is_instance_valid(current_target):
			current_target.set_highlight(false)
		current_target = new_target

	if is_instance_valid(current_target):
		current_target.set_highlight(true)


func clear_target() -> void:
	if is_instance_valid(current_target):
		current_target.set_highlight(false)
	current_target = null
