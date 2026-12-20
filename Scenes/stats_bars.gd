extends Control
class_name StatsHud

# Shows health, hunger and water as three ProgressBars.
# Name your bars HealthBar, HungerBar and WaterBar (anywhere inside this node)
# and they're found automatically, or assign them in the inspector.

@export var health_bar: ProgressBar
@export var hunger_bar: ProgressBar
@export var water_bar: ProgressBar


func _ready() -> void:
	if health_bar == null:
		health_bar = find_child("HealthBar", true, false) as ProgressBar
	if hunger_bar == null:
		hunger_bar = find_child("HungerBar", true, false) as ProgressBar
	if water_bar == null:
		water_bar = find_child("WaterBar", true, false) as ProgressBar

	# Wait a frame so the player exists regardless of load order.
	await get_tree().process_frame

	var stats := get_tree().get_first_node_in_group("player_stats") as PlayerStats
	if stats == null:
		push_warning("StatsHud: no PlayerStats found. Add a PlayerStats node to the player.")
		return

	stats.stat_changed.connect(_on_stat_changed)
	stats.emit_all()  # show the starting values right away


func _on_stat_changed(stat_name: String, value: float, max_value: float) -> void:
	var bar: ProgressBar = null

	match stat_name:
		"health":
			bar = health_bar
		"hunger":
			bar = hunger_bar
		"water":
			bar = water_bar

	if bar == null:
		return

	bar.max_value = max_value
	bar.value = value
