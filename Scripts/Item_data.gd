extends Resource
class_name ItemData

@export var name: String = ""
@export var icon: Texture2D
@export var description: String = ""

@export_group("Equipping")
# Equippable items show something in the player's hand when selected on the hotbar.
@export var equippable: bool = false
# The scene that appears in the player's hand (a fishing rod, sword model, etc.)
@export var held_scene: PackedScene

@export_group("Placing")
# Placeable items can be placed in the world while held on the hotbar.
@export var placeable: bool = false
# The scene that gets placed (a chest, a table, a furnace, etc.)
@export var placeable_scene: PackedScene

@export_group("Consuming")
# Consumable items are eaten or drunk (right-click while held on the hotbar).
@export var consumable: bool = false
@export var hunger_restore: float = 0.0
@export var water_restore: float = 0.0
@export var health_restore: float = 0.0

@export_group("Fuel")
# How many seconds this item burns in a furnace. 0 = not a fuel.
@export var fuel_time: float = 0.0

@export_group("Blueprint")
# If set, this item is a blueprint: using it (right-click while held on the
# hotbar) teaches the player this recipe and uses the item up.
@export var blueprint_recipe: RecipeData

@export_group("Planting")
# If set, this item is a seed: right-click an empty crop plot while holding it
# (selected on the hotbar) to plant this crop.
@export var crop: CropData


func _init(p_name: String = "", p_description: String = "", p_icon: Texture2D = null):
	name = p_name
	icon = p_icon
	description = p_description
