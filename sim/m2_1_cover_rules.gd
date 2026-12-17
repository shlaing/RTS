class_name M2CoverRules
extends RefCounted

const CONFIG_PATH := "res://data/simulation/m2_1_cover_rules.json"

var low_cover_hit_chance_penalty: int
var high_cover_hit_chance_penalty: int


func _init(low_penalty: int, high_penalty: int) -> void:
	low_cover_hit_chance_penalty = low_penalty
	high_cover_hit_chance_penalty = high_penalty


func canonical_signature() -> String:
	return "%d,%d" % [low_cover_hit_chance_penalty, high_cover_hit_chance_penalty]


static func load_default() -> M2CoverRules:
	var config_file := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if config_file == null:
		return null
	var parsed: Variant = JSON.parse_string(config_file.get_as_text())
	config_file.close()
	if not parsed is Dictionary or not _is_valid_config(parsed):
		return null
	var config_data: Dictionary = parsed
	return M2CoverRules.new(
		int(config_data["low_cover_hit_chance_penalty"]),
		int(config_data["high_cover_hit_chance_penalty"])
	)


static func _is_valid_config(config_data: Dictionary) -> bool:
	if config_data.size() != 2:
		return false
	if not config_data.has("low_cover_hit_chance_penalty"):
		return false
	if not config_data.has("high_cover_hit_chance_penalty"):
		return false
	return (
		_is_percentage(config_data["low_cover_hit_chance_penalty"])
		and _is_percentage(config_data["high_cover_hit_chance_penalty"])
	)


static func _is_percentage(value: Variant) -> bool:
	if value is int:
		return value >= 0 and value <= 100
	return (
		value is float
		and float(value) >= 0.0
		and float(value) <= 100.0
		and float(value) == floor(float(value))
	)
