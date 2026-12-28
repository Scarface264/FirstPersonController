extends Panel
class_name InventorySlot

# Emitted whenever the item in this slot changes.
signal item_changed
# Emitted (by an OUTPUT slot) after its item was dragged out successfully.
signal output_taken

# Tick this in the editor on result slots (crafting result, furnace output).
@export var is_output := false

# Crafting input slots set this to false so a crafted result can't be dropped into the grid.
var can_receive_output := true

# Optional rule for what this slot accepts, e.g. the furnace's fuel slot.
# Takes an ItemData and returns true/false. Empty = accepts anything.
var drop_filter: Callable = Callable()

@onready var icon: TextureRect = $Icon

var item_data: ItemData = null


func _ready() -> void:
	# The icon must not swallow mouse hovering, or the slot's tooltip never shows.
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE


# Hovering the slot shows the item's name (and description, if it has one).
func _update_tooltip() -> void:
	if item_data == null:
		tooltip_text = ""
	#elif item_data.description != "": #delete if i dont want description
		#tooltip_text = item_data.name + "\n" + item_data.description
	else:
		tooltip_text = item_data.name


# Set an item in this slot.
func set_item(item: ItemData) -> void:
	item_data = item

	if item_data != null:
		icon.texture = item_data.icon
	else:
		icon.texture = null

	_update_tooltip()
	item_changed.emit()


# Does this slot's filter allow the given item? (Empty slots are always fine.)
func accepts(item: ItemData) -> bool:
	if item == null or not drop_filter.is_valid():
		return true
	return drop_filter.call(item)


# Start dragging an item.
func _get_drag_data(_at_position: Vector2) -> Variant:
	if item_data == null:
		return null

	# Build a small icon-only preview (avoids duplicating the whole slot).
	var preview := TextureRect.new()
	preview.texture = item_data.icon
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.custom_minimum_size = Vector2(50, 50)
	preview.size = Vector2(50, 50)
	preview.position = -preview.size / 2.0
	preview.modulate = Color(1, 1, 1, 0.6)

	var container := Control.new()
	container.add_child(preview)
	set_drag_preview(container)

	return self


# Check whether this slot can receive the dragged item.
func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	# Nothing can be dropped onto a result slot.
	if is_output:
		return false

	if not (data is InventorySlot) or data == self:
		return false

	var source := data as InventorySlot

	# A result can only go into an EMPTY slot that accepts it.
	if source.is_output:
		return item_data == null and can_receive_output and accepts(source.item_data)

	# Normal swap: each side must accept what it would receive.
	return accepts(source.item_data) and source.accepts(item_data)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	var source := data as InventorySlot

	# Taking a result: place it here, then tell its owner to remove/consume it.
	if source.is_output:
		set_item(source.item_data)
		source.output_taken.emit()
		return

	# Normal swap between slots.
	var temp: ItemData = item_data
	set_item(source.item_data)
	source.set_item(temp)
