extends Control
class_name Hotbar

# Emitted whenever the item in the selected slot changes
# (you switched slots, or the selected slot's contents changed).
signal held_item_changed(item: ItemData)

# The container holding the InventorySlot nodes (e.g. an HBoxContainer).
# Assign in the inspector, or name it "HBoxContainer" and it is found automatically.
@export var slot_container: Container
@export var selected_tint := Color(1.0, 0.85, 0.3)

var slots: Array[InventorySlot] = []
var selected_index := 0

var _last_held: ItemData = null

func _ready() -> void:
	add_to_group("hotbar")

	if slot_container == null:
		slot_container = get_node_or_null("HBoxContainer")

	for child in slot_container.get_children():
		if child is InventorySlot:
			var slot := child as InventorySlot
			slot.item_changed.connect(_refresh_held)
			slots.append(slot)

	# TEMP: test item for slots
	slots[0].set_item(preload("res://resources/Items/fishing_rod.tres"))
	slots[1].set_item(preload("res://resources/Items/chest_item.tres"))
	slots[2].set_item(preload("res://resources/Items/food.tres"))
	slots[3].set_item(preload("res://resources/Items/SpawnRod.tres"))
	slots[4].set_item(preload("res://resources/Items/PlantTest.tres"))
	_update_highlight()
	_last_held = get_selected_item()


func _unhandled_input(event: InputEvent) -> void:
	# Only change slots while playing, not while the inventory is open.
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or slots.is_empty():
		return

	# Number keys 1-9
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			var index: int = event.keycode - KEY_1
			if index < slots.size():
				select(index)

	# Scroll wheel
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			select(posmod(selected_index - 1, slots.size()))
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			select(posmod(selected_index + 1, slots.size()))


func select(index: int) -> void:
	selected_index = index
	_update_highlight()
	_refresh_held()


func get_selected_item() -> ItemData:
	if slots.is_empty():
		return null
	return slots[selected_index].item_data


# Put an item in the first free hotbar slot. Returns false if full.
func add_item(item: ItemData) -> bool:
	for slot in slots:
		if slot.item_data == null:
			slot.set_item(item)
			return true
	return false


func _update_highlight() -> void:
	for i in range(slots.size()):
		slots[i].self_modulate = selected_tint if i == selected_index else Color.WHITE


# Only emit when the held item actually changed.
func _refresh_held() -> void:
	var item := get_selected_item()
	if item != _last_held:
		_last_held = item
		held_item_changed.emit(item)
		
# Remove the item in the selected slot (used when it gets placed).
func consume_selected() -> void:
	if not slots.is_empty():
		slots[selected_index].set_item(null)
