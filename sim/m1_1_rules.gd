class_name M1MovementRules
extends RefCounted

const CONFIG_PATH := "res://data/simulation/m1_1_rules.json"

var straight_step_cost: int
var diagonal_step_cost: int
var test_unit_speed_per_tick: int


func _init(straight_cost: int, diagonal_cost: int, speed_per_tick: int) -> void:
	straight_step_cost = straight_cost
	diagonal_step_cost = diagonal_cost
	test_unit_speed_per_tick = speed_per_tick


func canonical_signature() -> String:
	return "%d,%d,%d" % [straight_step_cost, diagonal_step_cost, test_unit_speed_per_tick]


static func load_default() -> M1MovementRules:
	var config_file := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if config_file == null:
		return null
	var parsed: Variant = JSON.parse_string(config_file.get_as_text())
	config_file.close()
	if not parsed is Dictionary:
		return null
	var config_data: Dictionary = parsed
	if not _is_valid_config(config_data):
		return null
	var straight_cost: Variant = config_data["straight_step_cost"]
	var diagonal_cost: Variant = config_data["diagonal_step_cost"]
	var speed_per_tick: Variant = config_data["test_unit_speed_per_tick"]
	return M1MovementRules.new(
		int(straight_cost), int(diagonal_cost), int(speed_per_tick)
	)


static func _is_valid_config(config_data: Dictionary) -> bool:
	var required_keys: Array[String] = [
		"straight_step_cost", "diagonal_step_cost", "test_unit_speed_per_tick"
	]
	if config_data.size() != required_keys.size():
		return false
	for key: String in required_keys:
		if not config_data.has(key):
			return false
	var straight_cost: Variant = config_data["straight_step_cost"]
	var diagonal_cost: Variant = config_data["diagonal_step_cost"]
	var speed_per_tick: Variant = config_data["test_unit_speed_per_tick"]
	return (
		_is_positive_integer(straight_cost)
		and _is_positive_integer(diagonal_cost)
		and _is_positive_integer(speed_per_tick)
		and int(diagonal_cost) <= int(straight_cost) * 2
	)


static func _is_positive_integer(value: Variant) -> bool:
	if value is int:
		return int(value) > 0
	return value is float and float(value) >= 1 and float(value) == floor(float(value))
