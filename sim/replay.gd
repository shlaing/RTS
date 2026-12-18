class_name Replay
extends RefCounted

const LEGACY_FORMAT_VERSION := 1
const FORMAT_VERSION := 2


static func run_file(path: String) -> Dictionary:
	var load_result := _load_validated_replay(path)
	if load_result.has("error"):
		return _failure(String(load_result["error"]))
	var replay_data: Dictionary = load_result["data"]
	return _execute_replay(replay_data)


static func _load_validated_replay(path: String) -> Dictionary:
	var replay_file := FileAccess.open(path, FileAccess.READ)
	if replay_file == null:
		return {"error": "Cannot open replay file: %s" % path}
	var parsed: Variant = JSON.parse_string(replay_file.get_as_text())
	replay_file.close()
	if not parsed is Dictionary:
		return {"error": "Replay root must be a JSON object."}
	var replay_data: Dictionary = parsed
	var validation_error := _validate_replay(replay_data)
	if not validation_error.is_empty():
		return {"error": validation_error}
	return {"data": replay_data}


static func _execute_replay(replay_data: Dictionary) -> Dictionary:
	var format_version := int(replay_data["format_version"])
	var map_result := _load_replay_map(replay_data, format_version)
	if map_result.has("error"):
		return _failure(String(map_result["error"]))
	var map: MapGrid = map_result["map"]
	var initial_seed := String(replay_data["seed"]).to_int()
	var state := Simulation.create_state(initial_seed, map)
	var command_log: Array = replay_data["commands"]
	for tick_index in range(command_log.size()):
		var tick_commands_variant: Variant = command_log[tick_index]
		var tick_commands: Array[Dictionary] = []
		for command_variant: Variant in tick_commands_variant:
			var command: Dictionary = command_variant
			_normalize_command(command)
			tick_commands.append(command)
		if not Simulation.step(state, tick_commands):
			return _failure("Rejected command in replay tick %d." % tick_index)

	var actual_hash := Simulation.state_hash(state)
	var expected_hash := String(replay_data["expected_final_hash"])
	return {
		"matches": actual_hash == expected_hash,
		"actual_hash": actual_hash,
		"expected_hash": expected_hash,
		"error": "" if actual_hash == expected_hash else "Final state hash mismatch.",
	}


static func _load_replay_map(replay_data: Dictionary, format_version: int) -> Dictionary:
	if format_version == LEGACY_FORMAT_VERSION:
		return {"map": MapGrid.new(192, 192, [])}
	var map_path := String(replay_data["map"])
	var map := MapGrid.load_file(map_path)
	if map == null:
		return {"error": "Replay map is missing or invalid: %s" % map_path}
	if map.is_blocked(Vector2i.ZERO):
		return {"error": "Replay map blocks the test unit's start tile."}
	return {"map": map}


static func _validate_replay(replay_data: Dictionary) -> String:
	var header_error := _validate_header(replay_data)
	if not header_error.is_empty():
		return header_error
	return _validate_commands(replay_data["commands"], int(replay_data["format_version"]))


static func _validate_header(replay_data: Dictionary) -> String:
	var version_error := _validate_format_version(replay_data)
	if not version_error.is_empty():
		return version_error
	var format_version := int(replay_data["format_version"])
	var fields_error := _validate_required_fields(replay_data, format_version)
	if not fields_error.is_empty():
		return fields_error
	var metadata_error := _validate_metadata(replay_data)
	if not metadata_error.is_empty():
		return metadata_error
	if not replay_data["commands"] is Array:
		return "Replay commands must be an array of per-tick command lists."
	return ""


static func _validate_format_version(replay_data: Dictionary) -> String:
	if not replay_data.has("format_version"):
		return "Replay is missing required field: format_version"
	if not _is_integer_number(replay_data["format_version"]):
		return "Replay format_version must be an integer."
	var format_version := int(replay_data["format_version"])
	if format_version != LEGACY_FORMAT_VERSION and format_version != FORMAT_VERSION:
		return "Unsupported replay format_version."
	return ""


static func _validate_required_fields(replay_data: Dictionary, format_version: int) -> String:
	var expected_keys: Array[String] = ["format_version", "seed", "commands", "expected_final_hash"]
	if format_version == FORMAT_VERSION:
		expected_keys.insert(2, "map")
	if replay_data.size() != expected_keys.size():
		return "Replay must contain exactly the required fields."
	for key: String in expected_keys:
		if not replay_data.has(key):
			return "Replay is missing required field: %s" % key
	return ""


static func _validate_metadata(replay_data: Dictionary) -> String:
	var identity_error := _validate_replay_identity(replay_data)
	if not identity_error.is_empty():
		return identity_error
	return _validate_hash_field(replay_data["expected_final_hash"])


static func _validate_replay_identity(replay_data: Dictionary) -> String:
	if not replay_data["seed"] is String or not String(replay_data["seed"]).is_valid_int():
		return "Replay seed must be a decimal integer string."
	if (
		int(replay_data["format_version"]) == FORMAT_VERSION
		and (not replay_data["map"] is String or String(replay_data["map"]).is_empty())
	):
		return "Replay map must be a non-empty path string."
	return ""


static func _validate_hash_field(hash_value: Variant) -> String:
	if not hash_value is String:
		return "Replay expected_final_hash must be a string."
	if String(hash_value).length() != 64:
		return "Replay expected_final_hash must be a SHA-256 hex string."
	return ""


static func _validate_commands(command_log: Array, format_version: int) -> String:
	for tick_commands: Variant in command_log:
		if not tick_commands is Array:
			return "Each replay tick must contain a command list."
		for command: Variant in tick_commands:
			var command_error := _validate_command(command, format_version)
			if not command_error.is_empty():
				return command_error
	return ""


static func _validate_command(command: Variant, format_version: int) -> String:
	if not command is Dictionary:
		return "Each command must be a JSON object."
	if command.get("type") == "test_adjust_counter":
		return _validate_adjust_counter(command)
	var command_type := String(command.get("type"))
	if command_type == "move" or command_type == "test_grenade":
		if format_version != FORMAT_VERSION:
			return "%s commands require replay format version 2." % command_type
		if command_type == "test_grenade":
			return _validate_test_grenade(command)
		return _validate_move(command)
	return "Unsupported replay command."


static func _validate_adjust_counter(command: Dictionary) -> String:
	if command.size() != 2 or not _is_integer_number(command.get("amount")):
		return "test_adjust_counter amount must be an integer."
	return ""


static func _validate_move(command: Dictionary) -> String:
	if command.size() != 3:
		return "move command must contain tile_x and tile_y."
	if not _is_integer_number(command.get("tile_x")):
		return "move tile_x must be an integer."
	if not _is_integer_number(command.get("tile_y")):
		return "move tile_y must be an integer."
	return ""


static func _validate_test_grenade(command: Dictionary) -> String:
	if command.size() != 3:
		return "test_grenade command must contain tile_x and tile_y."
	if not _is_integer_number(command.get("tile_x")):
		return "test_grenade tile_x must be an integer."
	if not _is_integer_number(command.get("tile_y")):
		return "test_grenade tile_y must be an integer."
	return ""


static func _normalize_command(command: Dictionary) -> void:
	if command["type"] == "test_adjust_counter":
		command["amount"] = int(command["amount"])
	else:
		command["tile_x"] = int(command["tile_x"])
		command["tile_y"] = int(command["tile_y"])


static func _is_integer_number(value: Variant) -> bool:
	if value is int:
		return true
	return value is float and float(value) == floor(float(value))


static func _failure(message: String) -> Dictionary:
	return {
		"matches": false,
		"actual_hash": "",
		"expected_hash": "",
		"error": message,
	}
