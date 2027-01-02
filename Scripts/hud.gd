extends CanvasLayer

const TAB_INVENTORY := 0
const TAB_BLUEPRINTS := 1

@onready var main_invent: Control = $MainInvent
@onready var player_invent: Control = $MainInvent/Inventory
@onready var chest_invent: Control = $MainInvent/Chest

@onready var inventory_grid: GridContainer = $MainInvent/Inventory/MarginContainer/GridContainer
@onready var chest_grid: GridContainer = $MainInvent/Chest/MarginContainer/GridContainer

# Optional nodes: everything still works if you haven't added these yet.
@onready var crafting_panel: CraftingPanel = get_node_or_null("MainInvent/Crafting")
@onready var furnace_panel: FurnacePanel = get_node_or_null("MainInvent/Furnace")
@onready var blueprint_panel: BlueprintPanel = get_node_or_null("MainInvent/Blueprints")
# The two tab buttons, found by name anywhere inside MainInvent.
@onready var _inventory_button: Button = main_invent.find_child("InventoryButton", true, false) as Button
@onready var _blueprints_button: Button = main_invent.find_child("BlueprintsButton", true, false) as Button
@onready var hotbar: Hotbar = get_node_or_null("Hotbar")

var slots: Array[InventorySlot] = []
var chest_slots: Array[InventorySlot] = []

var active_chest: Chest = null
var active_furnace: Furnace = null
var player: Node = null

# Which tab the plain inventory screen is on.
var _tab := TAB_INVENTORY

var _message_label: Label = null
var _message_tween: Tween = null


func _ready() -> void:
	add_to_group("hud")

	main_invent.hide()
	chest_invent.hide()
	if furnace_panel != null:
		furnace_panel.hide()
	if blueprint_panel != null:
		blueprint_panel.hide()

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# Set up the two tab buttons. Only one can be "pressed" at a time.
	var tab_group := ButtonGroup.new()
	if _inventory_button != null:
		_inventory_button.toggle_mode = true
		_inventory_button.button_group = tab_group
		_inventory_button.focus_mode = Control.FOCUS_NONE
		_inventory_button.pressed.connect(_on_tab_chosen.bind(TAB_INVENTORY))
	if _blueprints_button != null:
		_blueprints_button.toggle_mode = true
		_blueprints_button.button_group = tab_group
		_blueprints_button.focus_mode = Control.FOCUS_NONE
		_blueprints_button.pressed.connect(_on_tab_chosen.bind(TAB_BLUEPRINTS))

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


# ---------- Tabs ----------

func _on_tab_chosen(index: int) -> void:
	_tab = index
	_apply_tab(index)


# The tab buttons are only shown on the plain inventory screen.
func _set_tabs_visible(show_it: bool) -> void:
	if _inventory_button != null:
		_inventory_button.visible = show_it
	if _blueprints_button != null:
		_blueprints_button.visible = show_it


# Make the right button look pressed for the current tab.
func _sync_buttons() -> void:
	if _tab == TAB_INVENTORY:
		if _inventory_button != null:
			_inventory_button.button_pressed = true
	else:
		if _blueprints_button != null:
			_blueprints_button.button_pressed = true


# Show either the inventory side (inventory + crafting) or the blueprints side.
# Chests and furnaces always use the inventory side and pass allow_crafting = false.
func _apply_tab(index: int, allow_crafting := true) -> void:
	var on_blueprints := index == TAB_BLUEPRINTS and blueprint_panel != null

	if blueprint_panel != null:
		blueprint_panel.visible = on_blueprints
		if on_blueprints:
			blueprint_panel.refresh()

	player_invent.visible = not on_blueprints
	_show_crafting(allow_crafting and not on_blueprints)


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
	chest_invent.hide()
	_hide_furnace_panel()
	# The inventory always opens on the Inventory tab.
	_tab = TAB_INVENTORY
	_set_tabs_visible(true)
	_sync_buttons()
	_apply_tab(TAB_INVENTORY)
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


# How many more items fit (inventory plus hotbar).
func free_slot_count() -> int:
	var count := 0
	for slot in slots:
		if slot.item_data == null:
			count += 1
	if hotbar != null:
		for slot in hotbar.slots:
			if slot.item_data == null:
				count += 1
	return count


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
	chest_invent.show()
	_hide_furnace_panel()
	_set_tabs_visible(false)
	_apply_tab(TAB_INVENTORY, false)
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
	chest_invent.hide()
	_set_tabs_visible(false)
	_apply_tab(TAB_INVENTORY, false)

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


# ---------- Pop-up messages ----------

# Briefly shows a line of text near the top of the screen, e.g. "Learned: Pickaxe".
func show_message(text: String, duration := 2.5) -> void:
	if _message_label == null:
		_message_label = Label.new()
		_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_message_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_message_label.add_theme_font_size_override("font_size", 28)
		_message_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_message_label.add_theme_constant_override("outline_size", 6)
		add_child(_message_label)
		_message_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		_message_label.offset_top = 90.0
		_message_label.offset_bottom = 140.0

	_message_label.text = text
	_message_label.modulate.a = 1.0

	if _message_tween != null:
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_interval(duration)
	_message_tween.tween_property(_message_label, "modulate:a", 0.0, 0.6)
