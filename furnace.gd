extends StaticBody3D
class_name Furnace

# A furnace you can place in the world. It holds its own input / fuel / output
# and keeps smelting even while its menu is closed.
#
# Scene layout: this script on a StaticBody3D root, with a MeshInstance3D and a
# CollisionShape3D (origin at the base). Optionally add a "Fire" node (light,
# particles, glowing mesh) and assign it to fire_node.

# Emitted when the item in any slot changes by itself (fuel used, smelting done).
signal changed

@export var recipes: Array[SmeltRecipe] = []
# 2.0 = smelts twice as fast. (Fuel burns at the normal rate.)
@export var speed_multiplier := 1.0
# Shown only while the furnace is burning.
@export var fire_node: Node3D

var input_item: ItemData = null
var fuel_item: ItemData = null
var output_item: ItemData = null

var burn_left := 0.0    # seconds of fuel remaining
var burn_total := 0.0   # length of the fuel currently burning (for the flame bar)
var progress := 0.0     # seconds smelted so far on the current item

var _current_recipe: SmeltRecipe = null
var _meshes: Array[MeshInstance3D] = []
var _highlight_material := StandardMaterial3D.new()


func _ready() -> void:
	# Look-at highlight: a faint white overlay on the furnace's meshes.
	_highlight_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_highlight_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_highlight_material.albedo_color = Color(1, 1, 1, 0.15)

	for node in find_children("*", "MeshInstance3D", true, false):
		# Don't tint the fire effects.
		if fire_node != null and fire_node.is_ancestor_of(node):
			continue
		_meshes.append(node as MeshInstance3D)

	_update_visuals()


func _process(delta: float) -> void:
	var recipe := get_recipe_for(input_item)

	# Switching to a different item restarts progress.
	if recipe != _current_recipe:
		_current_recipe = recipe
		progress = 0.0

	# Smelting needs a recipe and a free output slot (items don't stack).
	var can_smelt := recipe != null and output_item == null

	# Light the furnace with a fuel item if there's work to do.
	if can_smelt and burn_left <= 0.0 and fuel_item != null and fuel_item.fuel_time > 0.0:
		burn_left = fuel_item.fuel_time
		burn_total = burn_left
		fuel_item = null
		changed.emit()

	if burn_left > 0.0:
		# Once lit, the fuel burns down whether or not anything is smelting.
		burn_left = maxf(0.0, burn_left - delta)

		if can_smelt:
			progress += delta * speed_multiplier
			if progress >= recipe.smelt_time:
				_finish(recipe)
	elif progress > 0.0:
		# Fire's out: progress cools off.
		progress = maxf(0.0, progress - delta * 2.0)

	_update_visuals()


func _finish(recipe: SmeltRecipe) -> void:
	output_item = recipe.result
	input_item = null
	progress = 0.0
	_current_recipe = null
	changed.emit()


# ---------- Queries (used by the menu) ----------

func get_recipe_for(item: ItemData) -> SmeltRecipe:
	if item == null:
		return null
	for recipe in recipes:
		if recipe != null and recipe.input != null and recipe.input.name == item.name:
			return recipe
	return null


func is_smeltable(item: ItemData) -> bool:
	return get_recipe_for(item) != null


# 0 to 1: how far through the current item.
func get_smelt_ratio() -> float:
	if _current_recipe == null or _current_recipe.smelt_time <= 0.0:
		return 0.0
	return clampf(progress / _current_recipe.smelt_time, 0.0, 1.0)


# 0 to 1: how much of the current fuel is left.
func get_burn_ratio() -> float:
	if burn_total <= 0.0:
		return 0.0
	return clampf(burn_left / burn_total, 0.0, 1.0)


func is_burning() -> bool:
	return burn_left > 0.0


# ---------- Player interaction (same functions the Chest uses) ----------

func interact() -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("open_furnace_ui"):
		hud.open_furnace_ui(self)


func set_highlight(on: bool) -> void:
	var mat: Material = _highlight_material if on else null
	for mesh in _meshes:
		mesh.material_overlay = mat


func _update_visuals() -> void:
	if fire_node != null:
		fire_node.visible = burn_left > 0.0
