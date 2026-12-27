extends Control
class_name BlueprintPanel

# The Blueprints tab. Shows one card per recipe in the CraftingPanel's Recipes list.
# Recipes the player hasn't learned are blank cards; learned ones show the result,
# its name, and what it needs. It builds its own UI, so just add a Control with
# this script and size it to fill the same area as your inventory panel.

@export var columns := 4
@export var card_size := Vector2(130, 170)
@export var icon_size := 56.0
@export var ingredient_icon_size := 26.0
@export var learned_card_color := Color(0.2, 0.22, 0.28, 0.95)
@export var blank_card_color := Color(0.08, 0.08, 0.1, 0.55)

var _grid: GridContainer
var _crafting: CraftingPanel = null


func _ready() -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_grid = GridContainer.new()
	_grid.columns = columns
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid)

	# Wait a frame so the crafting panel exists regardless of load order.
	await get_tree().process_frame
	_find_crafting()
	if is_visible_in_tree():
		refresh()


func _find_crafting() -> void:
	if is_instance_valid(_crafting):
		return
	_crafting = get_tree().get_first_node_in_group("crafting_panel") as CraftingPanel
	if _crafting != null and not _crafting.recipe_learned.is_connected(_on_recipe_learned):
		_crafting.recipe_learned.connect(_on_recipe_learned)


func _on_recipe_learned(_recipe: RecipeData) -> void:
	if is_visible_in_tree():
		refresh()


# Rebuild every card. The HUD calls this when you switch to the tab.
func refresh() -> void:
	if _grid == null:
		return

	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()

	_find_crafting()
	if _crafting == null:
		return

	for recipe in _crafting.recipes:
		if recipe == null or recipe.result == null:
			continue
		_grid.add_child(_make_card(recipe, _crafting.is_learned(recipe)))


# ---------- Building a card ----------

func _make_card(recipe: RecipeData, learned: bool) -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = card_size

	var style := StyleBoxFlat.new()
	style.bg_color = learned_card_color if learned else blank_card_color
	style.set_corner_radius_all(6)
	style.set_content_margin_all(6)
	card.add_theme_stylebox_override("panel", style)

	# Not learned yet: leave the card completely blank.
	if not learned:
		return card

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)

	var icon := TextureRect.new()
	icon.texture = recipe.result.icon
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(icon_size, icon_size)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(icon)

	var label := Label.new()
	label.text = _recipe_title(recipe)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 14)
	box.add_child(label)

	box.add_child(_make_recipe_view(recipe))

	card.tooltip_text = _make_tooltip(recipe)
	return card


# A picture of what the recipe needs: the actual pattern for shaped recipes,
# or just the ingredient icons for shapeless ones.
func _make_recipe_view(recipe: RecipeData) -> Control:
	if recipe.shaped:
		var grid := GridContainer.new()
		grid.columns = maxi(1, recipe.pattern_columns)
		grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		grid.add_theme_constant_override("h_separation", 2)
		grid.add_theme_constant_override("v_separation", 2)
		for item in recipe.pattern:
			grid.add_child(_make_mini_icon(item, true))
		return grid

	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	for item in recipe.ingredients:
		flow.add_child(_make_mini_icon(item, false))
	return flow


func _make_mini_icon(item: ItemData, with_backing: bool) -> Control:
	var cell := Control.new()
	cell.custom_minimum_size = Vector2(ingredient_icon_size, ingredient_icon_size)

	if with_backing:
		var bg := ColorRect.new()
		bg.color = Color(1, 1, 1, 0.07)
		cell.add_child(bg)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	if item != null and item.icon != null:
		var tex := TextureRect.new()
		tex.texture = item.icon
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cell.add_child(tex)
		tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	return cell


func _recipe_title(recipe: RecipeData) -> String:
	if recipe.recipe_name != "":
		return recipe.recipe_name
	return recipe.result.name


func _make_tooltip(recipe: RecipeData) -> String:
	var items: Array[ItemData] = recipe.pattern if recipe.shaped else recipe.ingredients

	# Count each ingredient, e.g. "Plank x3, Stick x2".
	var counts := {}
	for item in items:
		if item != null:
			counts[item.name] = int(counts.get(item.name, 0)) + 1

	var parts := PackedStringArray()
	for item_name in counts:
		parts.append("%s x%d" % [item_name, counts[item_name]])

	var text := _recipe_title(recipe)
	if recipe.result.description != "":
		text += "\n" + recipe.result.description
	text += "\nRequires: " + ", ".join(parts)
	if recipe.shaped:
		text += "\n(Must be placed in this pattern)"
	return text
