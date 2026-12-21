extends Label
class_name ClockLabel

# Put this on a Label in your HUD. It shows e.g. "Day 3  -  14:30".

@export var use_24_hour := true
@export var show_day := true
@export var show_time := true

var _cycle: DayNightCycle = null


func _process(_delta: float) -> void:
	if not is_instance_valid(_cycle):
		_cycle = get_tree().get_first_node_in_group("day_night") as DayNightCycle
		if _cycle == null:
			return

	var parts: Array[String] = []
	if show_day:
		parts.append("Day %d" % _cycle.day)
	if show_time:
		parts.append(_cycle.get_time_string(use_24_hour))

	text = "  -  ".join(parts)
