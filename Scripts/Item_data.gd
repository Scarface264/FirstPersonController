extends Resource
class_name ItemData

@export var name: String = ""
@export var icon: Texture2D
@export var description: String = ""

# Equippable items show something in the player's hand when selected on the hotbar.
@export var equippable: bool = false
# The scene that appears in the player's hand (a fishing rod, sword model, etc.)
@export var held_scene: PackedScene


func _init(p_name: String = "", p_description: String = "", p_icon: Texture2D = null):
	name = p_name
	icon = p_icon
	description = p_description
