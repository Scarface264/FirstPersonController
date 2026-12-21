extends Node
class_name PlayerStats

# Add this as a child Node of the Player. It tracks health, hunger and water.
# Hunger and water drain over time. When either hits zero, health drains.
# When both are comfortably high, health slowly regenerates.

signal stat_changed(stat_name: String, value: float, max_value: float)
signal died

@export_group("Health")
@export var max_health := 100.0
# Health lost per second for EACH of: hunger at zero, water at zero.
@export var starvation_damage := 2.0
# Health gained per second while hunger and water are both above the threshold.
@export var health_regen := 1.0
# 0.5 = hunger and water must both be at least 50% for health to regenerate.
@export_range(0.0, 1.0) var regen_threshold := 0.5

@export_group("Hunger")
@export var max_hunger := 100.0
# Units lost per second (0.4 = empty in about 4 minutes).
@export var hunger_drain := 0.4

@export_group("Water")
@export var max_water := 100.0
# Units lost per second (0.6 = empty in about 2.8 minutes).
@export var water_drain := 0.6

@export_group("Other")
# Set to true to freeze all draining (cutscenes, menus, etc.).
@export var paused := false
# Scales how fast hunger and water drain. Set this above 1 while sprinting, for example.
var drain_multiplier := 1.0

var health := 0.0
var hunger := 0.0
var water := 0.0

var _dead := false


func _ready() -> void:
	add_to_group("player_stats")
	health = max_health
	hunger = max_hunger
	water = max_water


func _process(delta: float) -> void:
	if _dead or paused:
		return

	# Hunger and water drain over time.
	hunger = maxf(0.0, hunger - hunger_drain * drain_multiplier * delta)
	water = maxf(0.0, water - water_drain * drain_multiplier * delta)

	# Health reacts to them.
	var damage_rate := 0.0
	if hunger <= 0.0:
		damage_rate += starvation_damage
	if water <= 0.0:
		damage_rate += starvation_damage

	if damage_rate > 0.0:
		health = maxf(0.0, health - damage_rate * delta)
	elif health < max_health \
			and hunger / max_hunger >= regen_threshold \
			and water / max_water >= regen_threshold:
		health = minf(max_health, health + health_regen * delta)

	emit_all()

	if health <= 0.0:
		_dead = true
		died.emit()


# ---------- Use these from other scripts (food, water, enemies, ...) ----------

func eat(amount: float) -> void:
	hunger = minf(max_hunger, hunger + amount)
	emit_all()


func drink(amount: float) -> void:
	water = minf(max_water, water + amount)
	emit_all()


func heal(amount: float) -> void:
	health = minf(max_health, health + amount)
	emit_all()


func damage(amount: float) -> void:
	if _dead:
		return
	health = maxf(0.0, health - amount)
	emit_all()

	if health <= 0.0:
		_dead = true
		died.emit()
		get_tree().quit()


func is_dead() -> bool:
	return _dead


# Announce all three values (the HUD uses this to stay in sync).
func emit_all() -> void:
	stat_changed.emit("health", health, max_health)
	stat_changed.emit("hunger", hunger, max_hunger)
	stat_changed.emit("water", water, max_water)
