class_name M2CombatRules
extends RefCounted

const CONFIG_PATH := "res://data/simulation/m2_2_combat_rules.json"
const RULE_FIELDS: Array[String] = [
	"ticks_per_second", "rifle_range_tiles", "fire_interval_ticks", "first_shot_tick",
	"base_hit_chance_percent", "no_cover_multiplier_percent", "low_cover_multiplier_percent",
	"high_cover_multiplier_percent", "soldier_health", "rifle_damage", "downed_chance_percent",
	"downed_duration_ticks", "near_miss_suppression", "hit_suppression", "maximum_suppression",
	"suppression_decay_per_second", "maximum_suppression_hit_penalty_percent",
	"test_match_tick_limit", "balance_seed_start", "balance_seed_count", "minimum_high_cover_wins"
]

var ticks_per_second: int
var rifle_range_tiles: int
var fire_interval_ticks: int
var first_shot_tick: int
var base_hit_chance_percent: int
var no_cover_multiplier_percent: int
var low_cover_multiplier_percent: int
var high_cover_multiplier_percent: int
var soldier_health: int
var rifle_damage: int
var downed_chance_percent: int
var downed_duration_ticks: int
var near_miss_suppression: int
var hit_suppression: int
var maximum_suppression: int
var suppression_decay_per_second: int
var maximum_suppression_hit_penalty_percent: int
var test_match_tick_limit: int
var balance_seed_start: int
var balance_seed_count: int
var minimum_high_cover_wins: int


func _init(values: Dictionary) -> void:
	for field in RULE_FIELDS:
		set(field, int(values[field]))


func hit_chance_percent(cover_level: int, suppression: int) -> int:
	var cover_multiplier := no_cover_multiplier_percent
	if cover_level == MapGrid.COVER_LOW:
		cover_multiplier = low_cover_multiplier_percent
	elif cover_level == MapGrid.COVER_HIGH:
		cover_multiplier = high_cover_multiplier_percent
	var suppressed := mini(maximum_suppression, suppression)
	var penalty := int(suppressed * maximum_suppression_hit_penalty_percent / maximum_suppression)
	var suppression_factor := 100 - penalty
	return int(base_hit_chance_percent * cover_multiplier * suppression_factor / 10000)


func canonical_signature() -> String:
	var values: Array[String] = []
	for field in RULE_FIELDS:
		values.append(str(get(field)))
	return ",".join(values)


static func load_default() -> M2CombatRules:
	var file := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if file == null:
		return null
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary or not _valid(parsed):
		return null
	return M2CombatRules.new(parsed)


static func _valid(values: Dictionary) -> bool:
	if values.size() != RULE_FIELDS.size():
		return false
	var valid_types := true
	for field in RULE_FIELDS:
		valid_types = valid_types and values.has(field) and _is_integer(values[field])
	return valid_types and _valid_values(values)


static func _valid_values(values: Dictionary) -> bool:
	return (
		values["ticks_per_second"] > 0
		and values["rifle_range_tiles"] >= 0
		and values["fire_interval_ticks"] > 0
		and values["first_shot_tick"] > 0
		and _percent(values["base_hit_chance_percent"])
		and _percent(values["no_cover_multiplier_percent"])
		and _percent(values["low_cover_multiplier_percent"])
		and _percent(values["high_cover_multiplier_percent"])
		and values["soldier_health"] > 0
		and values["rifle_damage"] > 0
		and _percent(values["downed_chance_percent"])
		and values["downed_duration_ticks"] > 0
		and values["near_miss_suppression"] >= 0
		and values["hit_suppression"] >= 0
		and values["maximum_suppression"] > 0
		and values["suppression_decay_per_second"] >= 0
		and _percent(values["maximum_suppression_hit_penalty_percent"])
		and values["test_match_tick_limit"] > 0
		and values["balance_seed_start"] >= 0
		and values["balance_seed_count"] > 0
		and values["minimum_high_cover_wins"] >= 0
	)


static func _percent(value: int) -> bool:
	return value >= 0 and value <= 100


static func _is_integer(value: Variant) -> bool:
	if value is int:
		return true
	return value is float and float(value) == floor(float(value))
