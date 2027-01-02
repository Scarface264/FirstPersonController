extends Node
class_name Planter

# Add this as a child Node of the Player.
# When the held hotbar item is a seed (its ItemData has a Crop set), right-clicking
# an empty crop plot you're looking at plants it and uses up the seed.
#
# NOTE: this version has temporary debug prints (marked DEBUG). Delete them once
# planting works.

var player: CharacterBody3D
var current_item: ItemData = null

var _hotbar: Hotbar = null


func _ready() -> void:
	player = get_parent() as CharacterBody3D


# Called by the player whenever the held hotbar item changes.
func set_item(item: ItemData) -> void:
	current_item = item if (item != null and item.crop != null) else null


func _unhandled_input(event: InputEvent) -> void:
	if current_item == null or player.input_locked:
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_try_plant()


func _try_plant() -> void:
	# The thing the player is currently looking at (already tracked by the player).
	var target = player.current_target

	# DEBUG
	print("Planter: looking at = ", target, " | has plant(): ", is_instance_valid(target) and target.has_method("plant"))

	if not is_instance_valid(target) or not target.has_method("plant"):
		return

	var planted: bool = target.plant(current_item.crop)

	# DEBUG
	print("Planter: plant() returned ", planted)

	if planted:
		_use_up_item()
	else:
		_show_message("Can't plant here (already growing, or the crop isn't set up)")


func _use_up_item() -> void:
	if not is_instance_valid(_hotbar):
		_hotbar = get_tree().get_first_node_in_group("hotbar") as Hotbar
	if _hotbar != null:
		_hotbar.consume_selected()


func _show_message(text: String) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("show_message"):
		hud.show_message(text)
