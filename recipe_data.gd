extends Resource
class_name RecipeData

# Shapeless recipe: the crafting grid must contain exactly these items,
# in any arrangement, and nothing else.
@export var recipe_name: String = ""
@export var ingredients: Array[ItemData] = []
@export var result: ItemData


# Sorted ingredient names, used for matching against the grid.
func get_ingredient_names() -> Array[String]:
	var names: Array[String] = []
	for item in ingredients:
		if item != null:
			names.append(item.name)
	names.sort()
	return names
