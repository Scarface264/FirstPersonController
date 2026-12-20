extends Node
class_name Consumer

# Add this as a child Node of the Player.
# When the held hotbar item is consumable, right-click uses it up
# and restores hunger, water and/or health.

var player: CharacterBody3D
var current_item: ItemData = null

var _hotbar: Hotbar = null
var _stats: PlayerStats = null


func _ready() -> void:
	player = get_parent() as CharacterBody3D


# Called by the player whenever the held hotbar item changes.
func set_item(item: ItemData) -> void:
	current_item = item if (item != null and item.consumable) else null


func _unhandled_input(event: InputEvent) -> void:
	if current_item == null or player.input_locked:
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_consume()


func _consume() -> void:
	if not is_instance_valid(_stats):
		_stats = get_tree().get_first_node_in_group("player_stats") as PlayerStats
	if _stats == null:
		push_warning("Consumer: no PlayerStats found.")
		return

	# Don't waste the item if it wouldn't help right now.
	if not _would_help():
		return

	if current_item.hunger_restore > 0.0:
		_stats.eat(current_item.hunger_restore)
	if current_item.water_restore > 0.0:
		_stats.drink(current_item.water_restore)
	if current_item.health_restore > 0.0:
		_stats.heal(current_item.health_restore)

	# Use up the item.
	if not is_instance_valid(_hotbar):
		_hotbar = get_tree().get_first_node_in_group("hotbar") as Hotbar
	if _hotbar != null:
		_hotbar.consume_selected()


# True if at least one stat the item restores isn't already full.
func _would_help() -> bool:
	if current_item.hunger_restore > 0.0 and _stats.hunger < _stats.max_hunger:
		return true
	if current_item.water_restore > 0.0 and _stats.water < _stats.max_water:
		return true
	if current_item.health_restore > 0.0 and _stats.health < _stats.max_health:
		return true
	return false
