extends CanvasLayer

@onready var main_invent: Control = $MainInvent
@onready var player_invent: Control = $MainInvent/Inventory
@onready var chest_invent: Control = $MainInvent/Chest

@onready var inventory_grid: GridContainer = $MainInvent/Inventory/MarginContainer/GridContainer
@onready var chest_grid: GridContainer = $MainInvent/Chest/MarginContainer/GridContainer

# Optional panels: everything still works if you haven't added these nodes yet.
@onready var crafting_panel: CraftingPanel = get_node_or_null("MainInvent/Crafting")
@onready var furnace_panel: FurnacePanel = get_node_or_null("MainInvent/Furnace")
@onready var hotbar: Hotbar = get_node_or_null("Hotbar")

var slots: Array[InventorySlot] = []
var chest_slots: Array[InventorySlot] = []

var active_chest: Chest = null
var active_furnace: Furnace = null
var player: Node = null


func _ready() -> void:
	add_to_group("hud")

	main_invent.hide()
	chest_invent.hide()
	if furnace_panel != null:
		furnace_panel.hide()

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# Collect player inventory slots.
	for child in inventory_grid.get_children():
		if child is InventorySlot:
			slots.append(child)

	# Collect chest inventory slots.
	for child in chest_grid.get_children():
		if child is InventorySlot:
			chest_slots.append(child)


func _exit_tree() -> void:
	# Don't lose chest contents if the HUD is removed (scene change, etc.).
	save_chest_inventory()


func _input(event: InputEvent) -> void:
	# Close a chest or furnace when interact is pressed again.
	if event.is_action_pressed("interact") and _station_is_open():
		close_station_ui()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("inventory"):
		get_viewport().set_input_as_handled()

		# If a chest or furnace is open, close it first.
		if _station_is_open():
			close_station_ui()
			return

		if main_invent.visible:
			close_inventory_ui()
		else:
			open_inventory_ui()


# ---------- Central lock: the ONLY place mouse mode / player lock are set ----------

func set_ui_open(open: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED

	if not open:
		# Cancel any drag in progress (only exists on newer Godot 4 versions).
		var vp := get_viewport()
		if vp.has_method("gui_cancel_drag"):
			vp.call("gui_cancel_drag")

		# Never leave items stranded in the crafting grid.
		if crafting_panel != null:
			crafting_panel.return_items(self)

	# Fetch lazily so it doesn't matter whether the HUD or player loads first.
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
	if is_instance_valid(player):
		player.input_locked = open


func _chest_is_open() -> bool:
	return active_chest != null and is_instance_valid(active_chest)


func _furnace_is_open() -> bool:
	return active_furnace != null and is_instance_valid(active_furnace)


func _station_is_open() -> bool:
	return _chest_is_open() or _furnace_is_open()


func close_station_ui() -> void:
	if _furnace_is_open():
		close_furnace_ui()
	elif _chest_is_open():
		close_chest_ui()


# Crafting is only available in the plain inventory, not alongside a chest or furnace.
func _show_crafting(show_it: bool) -> void:
	if crafting_panel == null:
		return
	if not show_it:
		crafting_panel.return_items(self)
	crafting_panel.visible = show_it


func _hide_furnace_panel() -> void:
	if furnace_panel == null:
		return
	furnace_panel.close()
	furnace_panel.hide()


# ---------- Player inventory ----------

func open_inventory_ui() -> void:
	main_invent.show()
	player_invent.show()
	chest_invent.hide()
	_hide_furnace_panel()
	_show_crafting(true)
	set_ui_open(true)


func close_inventory_ui() -> void:
	main_invent.hide()
	chest_invent.hide()
	set_ui_open(false)


# Returns true if the item was added, false if everything is full.
func add_item(item: ItemData) -> bool:
	for slot in slots:
		if slot.item_data == null:
			slot.set_item(item)
			print("Added to inventory: ", item.name)
			return true

	if hotbar != null and hotbar.add_item(item):
		print("Added to hotbar: ", item.name)
		return true

	print("Inventory is full!")
	return false


# ---------- Chest ----------

func open_chest_ui(chest: Chest) -> void:
	# Save the previous chest if switching directly.
	if _chest_is_open() and active_chest != chest:
		save_chest_inventory()
		active_chest.is_open = false

	active_chest = chest

	# Make sure the chest has the correct number of slots.
	if active_chest.inventory_items.size() != chest_slots.size():
		active_chest.inventory_items.resize(chest_slots.size())

	# Load chest items into the UI.
	for i in range(chest_slots.size()):
		chest_slots[i].set_item(active_chest.inventory_items[i])

	main_invent.show()
	player_invent.show()
	chest_invent.show()
	_hide_furnace_panel()
	_show_crafting(false)
	set_ui_open(true)


func save_chest_inventory() -> void:
	if not _chest_is_open():
		return

	active_chest.inventory_items.clear()
	for slot in chest_slots:
		active_chest.inventory_items.append(slot.item_data)


func close_chest_ui() -> void:
	if _chest_is_open():
		save_chest_inventory()
		active_chest.is_open = false

	active_chest = null

	chest_invent.hide()
	main_invent.hide()
	set_ui_open(false)


# ---------- Furnace ----------

func open_furnace_ui(furnace: Furnace) -> void:
	if furnace_panel == null:
		push_warning("HUD: no node at MainInvent/Furnace. Add the furnace panel to the HUD scene.")
		return

	active_furnace = furnace

	main_invent.show()
	player_invent.show()
	chest_invent.hide()
	_show_crafting(false)

	furnace_panel.open(furnace)
	furnace_panel.show()
	set_ui_open(true)


# The furnace keeps its contents and keeps working after the menu closes.
func close_furnace_ui() -> void:
	_hide_furnace_panel()
	active_furnace = null

	chest_invent.hide()
	main_invent.hide()
	set_ui_open(false)
