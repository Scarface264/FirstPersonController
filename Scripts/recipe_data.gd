extends Resource
class_name RecipeData

@export var recipe_name: String = ""
@export var result: ItemData
# If true, the player already knows this recipe at the start of the game.
# Otherwise it stays blank in the Blueprints tab until they use its blueprint item.
@export var unlocked_by_default := false

# ---- Shapeless recipes (shaped = false) ----
# Grid must contain exactly these items, in any arrangement.
@export var ingredients: Array[ItemData] = []

# ---- Shaped recipes (shaped = true) ----
# Items must be arranged in this pattern. The pattern may be placed
# anywhere in the grid. Leave an entry empty for an empty cell.
@export var shaped := false
# Width of the pattern grid. Entries are listed row by row.
# For a 3x3 pattern: columns = 3, and 9 entries in `pattern`.
@export var pattern_columns := 3
@export var pattern: Array[ItemData] = []
# If true, the left-right mirror image of the pattern also works.
@export var allow_mirror := false


# Does the crafting grid match this recipe?
# grid_names: one entry per slot, row by row ("" = empty slot).
func matches(grid_names: Array[String], grid_columns: int) -> bool:
	if result == null:
		return false

	if shaped:
		return _matches_shaped(grid_names, grid_columns)
	return _matches_shapeless(grid_names)


func _matches_shapeless(grid_names: Array[String]) -> bool:
	var names: Array[String] = []
	for n in grid_names:
		if n != "":
			names.append(n)

	if names.is_empty():
		return false

	names.sort()
	return names == get_ingredient_names()


func _matches_shaped(grid_names: Array[String], grid_columns: int) -> bool:
	var g := _trim(grid_names, grid_columns)
	var p := _trim(get_pattern_names(), pattern_columns)

	if g.is_empty() or p.is_empty():
		return false

	# Shapes must have the same size.
	if g["w"] != p["w"] or g["h"] != p["h"]:
		return false

	if g["cells"] == p["cells"]:
		return true

	if allow_mirror:
		return g["cells"] == _mirror(p["cells"], p["w"])

	return false


func get_ingredient_names() -> Array[String]:
	var names: Array[String] = []
	for item in ingredients:
		if item != null:
			names.append(item.name)
	names.sort()
	return names


func get_pattern_names() -> Array[String]:
	var names: Array[String] = []
	for item in pattern:
		names.append(item.name if item != null else "")
	return names


# Cut away empty rows/columns around the items so position in the grid
# doesn't matter. Returns {} if there are no items at all.
@warning_ignore("integer_division")
func _trim(cells: Array[String], columns: int) -> Dictionary:
	if columns <= 0:
		return {}

	var rows := (cells.size() + columns - 1) / columns
	var min_x := columns
	var max_x := -1
	var min_y := rows
	var max_y := -1

	for i in range(cells.size()):
		if cells[i] != "":
			var x := i % columns
			var y := i / columns
			min_x = min(min_x, x)
			max_x = max(max_x, x)
			min_y = min(min_y, y)
			max_y = max(max_y, y)

	if max_x == -1:
		return {}

	var out: Array[String] = []
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var idx := y * columns + x
			out.append(cells[idx] if idx < cells.size() else "")

	return {"w": max_x - min_x + 1, "h": max_y - min_y + 1, "cells": out}


@warning_ignore("integer_division")
func _mirror(cells: Array[String], width: int) -> Array[String]:
	var out: Array[String] = []
	var rows := cells.size() / width
	for y in range(rows):
		for x in range(width - 1, -1, -1):
			out.append(cells[y * width + x])
	return out
