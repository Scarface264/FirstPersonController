extends Node3D
class_name CropPlot

# Attach this to the root of your crop plot scene.
# The root needs a collision body so the player's look-at ray can hit it
# (a StaticBody3D with a CollisionShape3D works well).
#
# Planting:   hold a seed and right-click the plot (handled by the Planter on the player).
# Harvesting: press interact while looking at a fully grown crop.

signal planted(crop: CropData)
signal harvested(crop: CropData)

# Where the plant appears. Add a Marker3D named "PlantPoint" in the middle of the
# soil and it's found automatically, or assign one here. If there isn't one,
# the plant appears at the plot's origin.
@export var plant_point: Node3D
# Multiplies growth speed for this plot (2.0 = twice as fast). Handy for fertilizer later.
@export var growth_speed := 1.0

var crop: CropData = null
var stage := 0    # 0 = first stage

var _timer := 0.0
var _stage_duration := 0.0
var _plant_root: Node3D = null
var _stage_nodes: Array[Node3D] = []   # one per stage (may contain null if a name wasn't found)
var _meshes: Array[MeshInstance3D] = []
var _highlight_material := StandardMaterial3D.new()


func _ready() -> void:
	if plant_point == null:
		plant_point = find_child("PlantPoint", true, false) as Node3D
	if plant_point == null:
		plant_point = Node3D.new()
		plant_point.name = "PlantPoint"
		add_child(plant_point)

	# Look-at highlight: a faint white overlay on the plot's meshes.
	_highlight_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_highlight_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_highlight_material.albedo_color = Color(1, 1, 1, 0.15)

	for node in find_children("*", "MeshInstance3D", true, false):
		if plant_point.is_ancestor_of(node):
			continue
		_meshes.append(node as MeshInstance3D)


func _process(delta: float) -> void:
	if crop == null or is_ready_to_harvest():
		return

	_timer += delta * growth_speed
	if _timer >= _stage_duration:
		_timer = 0.0
		stage += 1
		_roll_duration()
		_show_stage()


# ---------- Queries ----------

func is_empty() -> bool:
	return crop == null


func is_ready_to_harvest() -> bool:
	return crop != null and stage >= _last_stage()


func _last_stage() -> int:
	return _stage_nodes.size() - 1


# ---------- Planting ----------

# Returns true if the crop was planted.
func plant(new_crop: CropData) -> bool:
	if crop != null or new_crop == null:
		return false

	crop = new_crop
	if not _build_plant():
		crop = null
		_free_plant()
		return false

	stage = 0
	_timer = 0.0
	_roll_duration()
	_show_stage()
	planted.emit(crop)
	return true


# Creates the plant's model under the plant point and finds the stage parts.
func _build_plant() -> bool:
	_free_plant()

	_plant_root = Node3D.new()
	_plant_root.name = "Plant"
	plant_point.add_child(_plant_root)

	if crop.model_scene != null:
		# One model containing every stage.
		var model := crop.model_scene.instantiate() as Node3D
		if model == null:
			push_warning("CropPlot: the crop's Model Scene doesn't have a Node3D root.")
			return false
		_plant_root.add_child(model)

		_stage_nodes = _find_stage_nodes(model, crop.stage_node_names)

		if crop.center_stages:
			for node in _stage_nodes:
				if node != null:
					node.position.x = 0.0
					node.position.z = 0.0
	else:
		# One scene per stage. A missing scene leaves an empty stage.
		for scene in crop.stage_scenes:
			var holder := Node3D.new()
			_plant_root.add_child(holder)
			if scene != null:
				var instance := scene.instantiate() as Node3D
				if instance != null:
					holder.add_child(instance)
			_stage_nodes.append(holder)

	if _stage_nodes.is_empty():
		push_warning("CropPlot: couldn't find any growth stages. Set Stage Node Names on the crop, or check its Model Scene.")
		return false

	return true


func _find_stage_nodes(model: Node3D, names: Array[String]) -> Array[Node3D]:
	var result: Array[Node3D] = []

	# Stages were named explicitly.
	if not names.is_empty():
		for part_name in names:
			var node := model.find_child(part_name, true, false) as Node3D
			if node == null:
				push_warning("CropPlot: no part named '%s' in the crop's model." % part_name)
			result.append(node)
		return result

	# Otherwise: go down through wrapper nodes that have a single child
	# (imported models often have a few), then use the parts in order.
	var kids := _node3d_children(model)
	while kids.size() == 1:
		kids = _node3d_children(kids[0])
	return kids


func _node3d_children(parent: Node) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for child in parent.get_children():
		if child is Node3D:
			out.append(child)
	return out


func _free_plant() -> void:
	if is_instance_valid(_plant_root):
		_plant_root.hide()
		_plant_root.queue_free()
	_plant_root = null
	_stage_nodes.clear()


# Show only the current stage's part.
func _show_stage() -> void:
	for i in range(_stage_nodes.size()):
		var node := _stage_nodes[i]
		if node != null:
			node.visible = (i == stage)


# ---------- Harvesting ----------

# Returns true if the crop was harvested.
func harvest() -> bool:
	if not is_ready_to_harvest():
		return false

	var item := crop.harvest_item
	var amount := randi_range(crop.harvest_min, maxi(crop.harvest_min, crop.harvest_max))

	if item != null and amount > 0:
		var hud := get_tree().get_first_node_in_group("hud")
		if hud == null:
			push_warning("CropPlot: no HUD found to put the harvest in.")
			return false

		# Don't harvest if the items wouldn't fit (nothing is lost; try again later).
		if hud.has_method("free_slot_count") and hud.free_slot_count() < amount:
			_message("Inventory full")
			return false

		for i in range(amount):
			hud.add_item(item)
		_message("Harvested %d x %s" % [amount, item.name])

	var finished := crop

	if crop.regrow_to_stage > 0:
		# Drop back to an earlier stage and grow again.
		stage = clampi(crop.regrow_to_stage - 1, 0, maxi(_last_stage() - 1, 0))
		_timer = 0.0
		_roll_duration()
		_show_stage()
	else:
		_clear()

	harvested.emit(finished)
	return true


func _clear() -> void:
	crop = null
	stage = 0
	_timer = 0.0
	_free_plant()


# ---------- Player interaction (same functions the Chest uses) ----------

func interact() -> void:
	if crop == null:
		return

	if is_ready_to_harvest():
		harvest()
	else:
		_message("%s: growing (%d/%d)" % [_crop_label(), stage + 1, _stage_nodes.size()])


func set_highlight(on: bool) -> void:
	var mat: Material = _highlight_material if on else null
	for mesh in _meshes:
		mesh.material_overlay = mat


# ---------- Internals ----------

func _roll_duration() -> void:
	var variation := randf_range(-crop.time_variation, crop.time_variation)
	_stage_duration = maxf(0.1, crop.seconds_per_stage * (1.0 + variation))


func _crop_label() -> String:
	if crop.crop_name != "":
		return crop.crop_name
	if crop.harvest_item != null:
		return crop.harvest_item.name
	return "Crop"


func _message(text: String) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("show_message"):
		hud.show_message(text)
