class_name Replay
extends RefCounted

const FORMAT_VERSION := 1


static func run_file(path: String) -> Dictionary:
	var replay_file := FileAccess.open(path, FileAccess.READ)
	if replay_file == null:
		return _failure("Cannot open replay file: %s" % path)
	var parsed: Variant = JSON.parse_string(replay_file.get_as_text())
	replay_file.close()
	if not parsed is Dictionary:
		return _failure("Replay root must be a JSON object.")
	var replay_data: Dictionary = parsed
	var validation_error := _validate_replay(replay_data)
	if not validation_error.is_empty():
		return _failure(validation_error)

	var initial_seed := String(replay_data["seed"]).to_int()
	var state := Simulation.create_state(initial_seed)
	var command_log: Array = replay_data["commands"]
	for tick_commands_variant: Variant in command_log:
		var tick_commands: Array[Dictionary] = []
		for command_variant: Variant in tick_commands_variant:
			var command: Dictionary = command_variant
			command["amount"] = int(command["amount"])
			tick_commands.append(command)
		Simulation.step(state, tick_commands)

	var actual_hash := Simulation.state_hash(state)
	var expected_hash := String(replay_data["expected_final_hash"])
	return {
		"matches": actual_hash == expected_hash,
		"actual_hash": actual_hash,
		"expected_hash": expected_hash,
		"error": "" if actual_hash == expected_hash else "Final state hash mismatch.",
	}


static func _validate_replay(replay_data: Dictionary) -> String:
	var header_error := _validate_header(replay_data)
	if not header_error.is_empty():
		return header_error
	return _validate_commands(replay_data["commands"])


static func _validate_header(replay_data: Dictionary) -> String:
	var expected_keys: Array[String] = [
		"format_version", "seed", "commands", "expected_final_hash"
	]
	if replay_data.size() != expected_keys.size():
		return "Replay must contain exactly the required fields."
	for key: String in expected_keys:
		if not replay_data.has(key):
			return "Replay is missing required field: %s" % key
	var metadata_error := _validate_metadata(replay_data)
	if not metadata_error.is_empty():
		return metadata_error
	if not replay_data["commands"] is Array:
		return "Replay commands must be an array of per-tick command lists."
	return ""


static func _validate_metadata(replay_data: Dictionary) -> String:
	if not _is_integer_number(replay_data["format_version"]):
		return "Replay format_version must be an integer."
	if int(replay_data["format_version"]) != FORMAT_VERSION:
		return "Unsupported replay format_version."
	if not replay_data["seed"] is String or not String(replay_data["seed"]).is_valid_int():
		return "Replay seed must be a decimal integer string."
	if not replay_data["expected_final_hash"] is String:
		return "Replay expected_final_hash must be a string."
	if String(replay_data["expected_final_hash"]).length() != 64:
		return "Replay expected_final_hash must be a SHA-256 hex string."
	return ""


static func _validate_commands(command_log: Array) -> String:
	for tick_commands: Variant in command_log:
		if not tick_commands is Array:
			return "Each replay tick must contain a command list."
		for command: Variant in tick_commands:
			var command_error := _validate_command(command)
			if not command_error.is_empty():
				return command_error
	return ""


static func _validate_command(command: Variant) -> String:
	if not command is Dictionary:
		return "Each command must be a JSON object."
	if command.size() != 2 or command.get("type") != "test_adjust_counter":
		return "Unsupported test command."
	if not _is_integer_number(command.get("amount")):
		return "test_adjust_counter amount must be an integer."
	return ""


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
