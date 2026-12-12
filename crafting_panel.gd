extends Control
class_name CraftingPanel

# Assign these in the inspector.
@export var recipes: Array[RecipeData] = []
@export var input_grid: GridContainer
@export var output_slot: InventorySlot

var input_slots: Array[InventorySlot] = []


func _ready() -> void:
	for child in input_grid.get_children():
		if child is InventorySlot:
			var slot := child as InventorySlot
			slot.can_receive_output = false
			slot.item_changed.connect(update_result)
			input_slots.append(slot)

	output_slot.is_output = true
	output_slot.output_taken.connect(_on_output_taken)

	update_result()


# Look at the grid and show (or clear) the matching result.
func update_result() -> void:
	var recipe := find_recipe()
	output_slot.set_item(recipe.result if recipe != null else null)


func find_recipe() -> RecipeData:
	var names: Array[String] = []
	for slot in input_slots:
		if slot.item_data != null:
			names.append(slot.item_data.name)

	if names.is_empty():
		return null

	names.sort()

	for recipe in recipes:
		if recipe == null or recipe.result == null:
			continue
		if recipe.get_ingredient_names() == names:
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
