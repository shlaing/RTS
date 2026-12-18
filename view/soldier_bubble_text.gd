class_name SoldierBubbleText
extends RefCounted

const CONFIG_PATH := "res://data/view/soldier_bubbles.json"
const ACTIONS: Array[String] = [
	"order", "prone", "seeking_cover", "in_cover", "rescue_approach", "rescue_drag",
	"rescue_assigned", "treating", "dodging_grenade", "dodging_grenade_fallback"
]
const STATUSES: Array[String] = ["active", "downed", "dead"]

static var _config: Dictionary = {}


static func text_for_state(soldier_state: Dictionary, team: String) -> String:
	var config := _load_config()
	if config.is_empty():
		return "? Unknown"
	var prefix := String(config["team_prefixes"].get(team, "?"))
	var status := String(soldier_state.get("status", ""))
	var label := String(config["unknown_label"])
	if status != "active":
		label = String(config["status_labels"].get(status, config["unknown_label"]))
	else:
		label = String(
			config["action_labels"].get(
				String(soldier_state.get("action", "")), config["unknown_label"]
			)
		)
	return "%s %s" % [prefix, label]


static func is_config_valid() -> bool:
	return not _load_config().is_empty()


static func appearance() -> Dictionary:
	return _load_config().get("appearance", {}).duplicate()


static func _load_config() -> Dictionary:
	if not _config.is_empty():
		return _config
	var file := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary or not _is_valid(parsed):
		return {}
	_config = parsed
	return _config


static func _is_valid(values: Dictionary) -> bool:
	if values.size() != 5:
		return false
	if (
		not values["appearance"] is Dictionary
		or not values["team_prefixes"] is Dictionary
		or not values["status_labels"] is Dictionary
		or not values["action_labels"] is Dictionary
	):
		return false
	if not values["unknown_label"] is String or String(values["unknown_label"]).is_empty():
		return false
	var prefixes: Dictionary = values["team_prefixes"]
	var statuses: Dictionary = values["status_labels"]
	var actions: Dictionary = values["action_labels"]
	return (
		_appearance_valid(values["appearance"])
		and _prefixes_valid(prefixes)
		and _statuses_valid(statuses)
		and _actions_valid(actions)
	)


static func _appearance_valid(appearance_values: Dictionary) -> bool:
	if appearance_values.size() != 1 or not appearance_values.has("font_size"):
		return false
	var font_size: Variant = appearance_values["font_size"]
	return (
		(font_size is int or font_size is float)
		and float(font_size) == float(int(font_size))
		and int(font_size) >= 6
		and int(font_size) <= 24
	)


static func _prefixes_valid(prefixes: Dictionary) -> bool:
	return (
		prefixes.size() == 2
		and prefixes.has("blue")
		and prefixes.has("red")
		and not String(prefixes["blue"]).is_empty()
		and not String(prefixes["red"]).is_empty()
	)


static func _statuses_valid(statuses: Dictionary) -> bool:
	if statuses.size() != STATUSES.size():
		return false
	for status in STATUSES:
		if not statuses.has(status) or not statuses[status] is String:
			return false
	return (
		String(statuses["active"]).is_empty()
		and not String(statuses["downed"]).is_empty()
		and not String(statuses["dead"]).is_empty()
	)


static func _actions_valid(actions: Dictionary) -> bool:
	if actions.size() != ACTIONS.size():
		return false
	for action in ACTIONS:
		if not actions.has(action) or not actions[action] is String:
			return false
		if String(actions[action]).is_empty():
			return false
	return true
