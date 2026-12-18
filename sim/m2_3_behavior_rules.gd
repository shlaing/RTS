class_name M23BehaviorRules
extends RefCounted

const CONFIG_PATH := "res://data/simulation/m2_3_behavior_rules.json"
const RULE_FIELDS: Array[String] = [
	"ticks_per_second", "behavior_interval_ticks", "prone_suppression_threshold",
	"cover_search_radius_tiles", "cover_resume_suppression", "cover_slot_minimum_hold_ticks",
	"rescue_treatment_ticks", "rescue_health_percent", "grenade_fuse_ticks",
	"grenade_damage", "grenade_blast_radius_tiles", "grenade_dodge_radius_tiles",
	"shot_line_duration_milliseconds"
]

var ticks_per_second: int
var behavior_interval_ticks: int
var prone_suppression_threshold: int
var cover_search_radius_tiles: int
var cover_resume_suppression: int
var cover_slot_minimum_hold_ticks: int
var rescue_treatment_ticks: int
var rescue_health_percent: int
var grenade_fuse_ticks: int
var grenade_damage: int
var grenade_blast_radius_tiles: int
var grenade_dodge_radius_tiles: int
var shot_line_duration_milliseconds: int


func _init(values: Dictionary) -> void:
	for field in RULE_FIELDS:
		set(field, int(values[field]))


func canonical_signature() -> String:
	var values: Array[String] = []
	for field in RULE_FIELDS:
		values.append(str(get(field)))
	return ",".join(values)


static func load_default() -> M23BehaviorRules:
	var file := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if file == null:
		return null
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary or not _is_valid(parsed):
		return null
	return M23BehaviorRules.new(parsed)


static func _is_valid(values: Dictionary) -> bool:
	if values.size() != RULE_FIELDS.size():
		return false
	for field in RULE_FIELDS:
		if not values.has(field) or not _is_integer(values[field]):
			return false
	return (
		values["ticks_per_second"] > 0
		and values["behavior_interval_ticks"] > 0
		and values["prone_suppression_threshold"] >= 0
		and values["prone_suppression_threshold"] <= 100
		and values["cover_search_radius_tiles"] >= 0
		and values["cover_resume_suppression"] >= 0
		and values["cover_resume_suppression"] <= 100
		and values["cover_slot_minimum_hold_ticks"] >= 0
		and values["rescue_treatment_ticks"] > 0
		and values["rescue_health_percent"] >= 0
		and values["rescue_health_percent"] <= 100
		and values["grenade_fuse_ticks"] > 0
		and values["grenade_damage"] >= 0
		and values["grenade_blast_radius_tiles"] >= 0
		and values["grenade_dodge_radius_tiles"] >= 0
		and values["shot_line_duration_milliseconds"] > 0
	)


static func _is_integer(value: Variant) -> bool:
	if value is int:
		return true
	return value is float and float(value) == floor(float(value))
