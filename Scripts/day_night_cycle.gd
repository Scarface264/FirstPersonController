extends Node
class_name DayNightCycle

# Drives a sun (and optional moon), dims the environment at night, and counts days.
# Add it as a node anywhere in your level and assign the sun / environment below.

#var cycle := get_tree().get_first_node_in_group("day_night") as DayNightCycle
#cycle.became_night.connect(func(): enabled = true)
#cycle.became_day.connect(func(): enabled = false)
#make spawner run at night

signal hour_changed(hour: int)
signal day_passed(day: int)   # a new day just started
signal became_day             # the sun just rose
signal became_night           # the sun just set

@export_group("Time")
# Real seconds for one full 24-hour in-game day.
@export var day_length := 600.0
# In-game hour the game starts at (0 = midnight, 6 = sunrise, 12 = noon).
@export_range(0.0, 24.0) var start_hour := 8.0
# Speeds time up or slows it down (handy for testing).
@export var time_scale := 1.0
@export var paused := false

@export_group("Nodes")
@export var sun: DirectionalLight3D
@export var moon: DirectionalLight3D          # optional
@export var world_environment: WorldEnvironment  # optional

@export_group("Lighting")
@export var sun_max_energy := 1.0
@export var moon_max_energy := 0.15
# Sun color across the day. Left = midnight, middle = noon, right = midnight.
# Leave empty to use a default (orange at sunrise/sunset, white at noon).
@export var sun_color: Gradient
# How bright the environment/ambient light is at night (0.15 = 15% of daytime).
@export_range(0.0, 1.0) var night_light_level := 0.15

# Current state (read these from other scripts).
var day := 1                 # starts at day 1
var time_of_day := 0.0       # 0.0 = midnight, 0.5 = noon, 1.0 = next midnight

var _last_hour := -1
var _was_night := false
var _sun_yaw := 0.0
var _day_ambient := 1.0
var _day_background := 1.0


func _ready() -> void:
	add_to_group("day_night")

	# If you didn't assign the nodes, try the default names.
	var root := get_tree().current_scene
	if sun == null:
		sun = root.find_child("DirectionalLight3D", true, false) as DirectionalLight3D
	if world_environment == null:
		world_environment = root.find_child("WorldEnvironment", true, false) as WorldEnvironment

	if sun != null:
		_sun_yaw = sun.rotation_degrees.y

	# Remember the editor's daytime values so we scale from them.
	if world_environment != null and world_environment.environment != null:
		_day_ambient = world_environment.environment.ambient_light_energy
		_day_background = world_environment.environment.background_energy_multiplier

	if sun_color == null:
		sun_color = _make_default_gradient()

	time_of_day = start_hour / 24.0
	_was_night = is_night()
	_last_hour = get_hour()
	_apply_lighting()


func _process(delta: float) -> void:
	if paused or day_length <= 0.0:
		return

	time_of_day += (delta * time_scale) / day_length

	# A new day starts at midnight.
	while time_of_day >= 1.0:
		time_of_day -= 1.0
		day += 1
		day_passed.emit(day)

	# Hour change.
	var hour := get_hour()
	if hour != _last_hour:
		_last_hour = hour
		hour_changed.emit(hour)

	# Sunrise / sunset.
	var night := is_night()
	if night != _was_night:
		_was_night = night
		if night:
			became_night.emit()
		else:
			became_day.emit()

	_apply_lighting()


# ---------- Use these from other scripts ----------

func get_hour() -> int:
	return int(time_of_day * 24.0) % 24


func get_minute() -> int:
	return int(fposmod(time_of_day * 24.0, 1.0) * 60.0)


# "14:30" or "2:30 PM"
func get_time_string(use_24_hour := true) -> String:
	var h := get_hour()
	var m := get_minute()
	if use_24_hour:
		return "%02d:%02d" % [h, m]

	var suffix := "AM" if h < 12 else "PM"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, m, suffix]


# True while the sun is below the horizon.
func is_night() -> bool:
	return _sun_height() < 0.0


# 0.0 = full night, 1.0 = full day (smooth through sunrise and sunset).
func get_daylight() -> float:
	return smoothstep(-0.1, 0.25, _sun_height())


# Jump to a specific hour (0-24).
func set_hour(hour: float) -> void:
	time_of_day = clampf(hour / 24.0, 0.0, 0.9999)
	_last_hour = get_hour()
	_was_night = is_night()
	_apply_lighting()


# ---------- Internals ----------

# +1 at noon, -1 at midnight, 0 at sunrise (6:00) and sunset (18:00).
func _sun_height() -> float:
	return sin((time_of_day - 0.25) * TAU)


func _apply_lighting() -> void:
	var daylight := get_daylight()

	if sun != null:
		# Noon = light pointing straight down; sunrise/sunset = along the horizon.
		var angle := -(time_of_day - 0.25) * 360.0
		sun.rotation_degrees = Vector3(angle, _sun_yaw, 0.0)
		sun.light_energy = daylight * sun_max_energy
		sun.light_color = sun_color.sample(time_of_day)
		# Below the horizon the sun would light things from underneath.
		sun.visible = daylight > 0.01

	if moon != null:
		var moon_angle := -(time_of_day - 0.25) * 360.0 + 180.0
		moon.rotation_degrees = Vector3(moon_angle, _sun_yaw, 0.0)
		moon.light_energy = (1.0 - daylight) * moon_max_energy
		moon.visible = daylight < 0.99

	if world_environment != null and world_environment.environment != null:
		var level := lerpf(night_light_level, 1.0, daylight)
		world_environment.environment.ambient_light_energy = _day_ambient * level
		world_environment.environment.background_energy_multiplier = _day_background * level


func _make_default_gradient() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.22, 0.28, 0.38, 0.62, 0.72, 0.78, 1.0])
	g.colors = PackedColorArray([
		Color(0.4, 0.5, 0.8),    # midnight
		Color(1.0, 0.55, 0.3),   # just before sunrise
		Color(1.0, 0.65, 0.4),   # sunrise
		Color(1.0, 0.97, 0.9),   # morning
		Color(1.0, 0.97, 0.9),   # afternoon
		Color(1.0, 0.65, 0.4),   # sunset
		Color(1.0, 0.5, 0.3),    # just after sunset
		Color(0.4, 0.5, 0.8),    # midnight
	])
	return g
