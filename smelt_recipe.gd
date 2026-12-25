extends Resource
class_name SmeltRecipe

# One thing a furnace can smelt: put `input` in, get `result` out after `smelt_time`.
@export var input: ItemData
@export var result: ItemData
# Seconds of burning needed (before the furnace's speed multiplier).
@export var smelt_time := 10.0
