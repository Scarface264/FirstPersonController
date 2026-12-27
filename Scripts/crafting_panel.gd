extends Control
class_name CraftingPanel

# Fired when the player learns a new recipe (e.g. by using a blueprint item).
signal recipe_learned(recipe: RecipeData)

# Assign these in the inspector.
# This list is also the master list of recipes shown in the Blueprints tab.
@export var recipes: Array[RecipeData] = []
@export var input_grid: GridContainer
@export var output_slot: InventorySlot

var input_slots: Array[InventorySlot] = []

# Recipes the player knows. Only these can be crafted.
var learned: Array[RecipeData] = []


func _ready() -> void:
	add_to_group("crafting_panel")

	# Recipes that are known from the start.
	for recipe in recipes:
		if recipe != null and recipe.unlocked_by_default:
			learned.append(recipe)

	for child in input_grid.get_children():
		if child is InventorySlot:
			var slot := child as InventorySlot
			slot.can_receive_output = false
			slot.item_changed.connect(update_result)
			input_slots.append(slot)

	output_slot.is_output = true
	output_slot.output_taken.connect(_on_output_taken)

	update_result()


# ---------- Learning recipes ----------

func is_learned(recipe: RecipeData) -> bool:
	return learned.has(recipe)


# Teach the player a recipe. Returns false if they already knew it.
func learn_recipe(recipe: RecipeData) -> bool:
	if recipe == null or learned.has(recipe):
		return false

	# A recipe that isn't in the master list would never show or craft.
	if not recipes.has(recipe):
		push_warning("CraftingPanel: learned a recipe that isn't in its Recipes list. Adding it.")
		recipes.append(recipe)

	learned.append(recipe)
	recipe_learned.emit(recipe)
	update_result()
	return true


# For a save system: the file paths of all learned recipes...
func get_learned_paths() -> PackedStringArray:
	var out := PackedStringArray()
	for recipe in learned:
		if recipe.resource_path != "":
			out.append(recipe.resource_path)
	return out


# ...and a way to restore them when loading.
func set_learned_from_paths(paths: PackedStringArray) -> void:
	for path in paths:
		var recipe := load(path) as RecipeData
		if recipe == null or learned.has(recipe):
			continue
		if not recipes.has(recipe):
			recipes.append(recipe)
		learned.append(recipe)
		recipe_learned.emit(recipe)
	update_result()


# ---------- Crafting ----------

# Look at the grid and show (or clear) the matching result.
func update_result() -> void:
	var recipe := find_recipe()
	output_slot.set_item(recipe.result if recipe != null else null)


func find_recipe() -> RecipeData:
	# One entry per slot, in grid order ("" = empty).
	var grid_names: Array[String] = []
	for slot in input_slots:
		grid_names.append(slot.item_data.name if slot.item_data != null else "")

	for recipe in recipes:
		if recipe == null or not learned.has(recipe):
			continue
		if recipe.matches(grid_names, input_grid.columns):
			return recipe

	return null


# The result was dragged into the inventory: consume the ingredients.
func _on_output_taken() -> void:
	for slot in input_slots:
		if slot.item_data != null:
			slot.set_item(null)

	update_result()


# Move everything in the grid back to the player's inventory.
# Items that don't fit stay in the grid so nothing is ever lost.
func return_items(hud: Node) -> void:
	for slot in input_slots:
		if slot.item_data != null and hud.add_item(slot.item_data):
			slot.set_item(null)
