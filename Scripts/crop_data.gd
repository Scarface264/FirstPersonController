extends Resource
class_name CropData

# Everything about one type of crop. Make a new CropData resource for each
# crop (wheat, carrots, ...) and point a seed item at it.

@export var crop_name: String = ""

@export_group("Model")
# ONE model file that contains every growth stage as separate parts.
@export var model_scene: PackedScene
# The names of the parts inside the model that are stage 1, 2, 3, ... in order
# (e.g. Stage1, Stage2, ...). Leave empty to use the model's top-level parts in the
# order they appear in the scene tree.
@export var stage_node_names: Array[String] = []
# Moves each stage to the middle of the plot sideways. Turn this on if your model
# has the stages laid out side by side. It keeps their height.
@export var center_stages := true
# Alternative: a separate scene for each stage, in order. Only used when
# Model Scene is empty.
@export var stage_scenes: Array[PackedScene] = []

@export_group("Growth")
# Seconds spent in each stage before moving to the next.
@export var seconds_per_stage := 30.0
# 0.15 = each stage takes up to 15% longer or shorter, randomly.
@export_range(0.0, 1.0) var time_variation := 0.15

@export_group("Harvest")
# What the player gets. Don't use the seed item itself here.
@export var harvest_item: ItemData
@export var harvest_min := 1
@export var harvest_max := 3
# 0 = the plot is empty again after harvesting.
# 3 = the crop drops back to stage 3 and grows again (berries, etc.).
@export var regrow_to_stage := 0
