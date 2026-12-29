extends Control
class_name FurnacePanel

# The furnace menu in your HUD: an input slot, a fuel slot, an output slot,
# a smelting progress bar and a flame bar.
#
# Name the nodes InputSlot, FuelSlot, OutputSlot (InventorySlots) and
# SmeltBar, FireBar (ProgressBars) and they're found automatically,
# or assign them in the inspector.

@export var input_slot: InventorySlot
@export var fuel_slot: InventorySlot
@export var output_slot: InventorySlot
@export var smelt_bar: ProgressBar
@export var fire_bar: ProgressBar

var furnace: Furnace = null

# Stops the slots and the furnace from endlessly updating each other.
var _syncing := false


func _ready() -> void:
	if input_slot == null:
		input_slot = find_child("InputSlot", true, false) as InventorySlot
	if fuel_slot == null:
		fuel_slot = find_child("FuelSlot", true, false) as InventorySlot
	if output_slot == null:
		output_slot = find_child("OutputSlot", true, false) as InventorySlot
	if smelt_bar == null:
		smelt_bar = find_child("SmeltBar", true, false) as ProgressBar
	if fire_bar == null:
		fire_bar = find_child("FireBar", true, false) as ProgressBar

	# Only smeltable items may go in the input, only fuel in the fuel slot.
	input_slot.drop_filter = func(item: ItemData) -> bool:
		return furnace != null and furnace.is_smeltable(item)
	fuel_slot.drop_filter = func(item: ItemData) -> bool:
		return item.fuel_time > 0.0

	output_slot.is_output = true

	input_slot.item_changed.connect(_on_slot_changed)
	fuel_slot.item_changed.connect(_on_slot_changed)
	output_slot.output_taken.connect(_on_output_taken)

	set_process(false)


# Called by the HUD when the player opens a furnace.
func open(f: Furnace) -> void:
	furnace = f
	furnace.changed.connect(_refresh)
	_refresh()
	set_process(true)


# Called by the HUD when the menu closes. The furnace keeps its contents
# and keeps working.
func close() -> void:
	if is_instance_valid(furnace) and furnace.changed.is_connected(_refresh):
		furnace.changed.disconnect(_refresh)
	furnace = null
	set_process(false)


func _process(_delta: float) -> void:
	if not is_instance_valid(furnace):
		return

	if smelt_bar != null:
		smelt_bar.max_value = 1.0
		smelt_bar.value = furnace.get_smelt_ratio()
	if fire_bar != null:
		fire_bar.max_value = 1.0
		fire_bar.value = furnace.get_burn_ratio()


# Copy the furnace's contents into the slots.
func _refresh() -> void:
	if not is_instance_valid(furnace):
		return

	_syncing = true
	input_slot.set_item(furnace.input_item)
	fuel_slot.set_item(furnace.fuel_item)
	output_slot.set_item(furnace.output_item)
	_syncing = false


# The player moved something in or out of the input / fuel slots.
func _on_slot_changed() -> void:
	if _syncing or not is_instance_valid(furnace):
		return

	furnace.input_item = input_slot.item_data
	furnace.fuel_item = fuel_slot.item_data


# The player dragged the result out into their inventory.
func _on_output_taken() -> void:
	if not is_instance_valid(furnace):
		return

	furnace.output_item = null
	_refresh()
