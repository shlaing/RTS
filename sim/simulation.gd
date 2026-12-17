class_name Simulation
extends RefCounted


static func create_state(initial_seed: int, map: MapGrid = null) -> SimulationState:
	return SimulationState.new(initial_seed, map)


static func step(state: SimulationState, commands: Array[Dictionary]) -> bool:
	var move_paths: Array[Array] = []
	for command in commands:
		if not _is_valid_command(command):
			return false
		if command["type"] == "move":
			var destination := Vector2i(int(command["tile_x"]), int(command["tile_y"]))
			var start_tile := _position_tile(state.unit_position)
			var path: Array[Vector2i] = Pathfinding.find_path(
				state.map,
				start_tile,
				destination,
				state.rules.straight_step_cost,
				state.rules.diagonal_step_cost
			)
			if path.is_empty():
				return false
			move_paths.append(path)
	var path_index := 0
	for command in commands:
		if command["type"] == "test_adjust_counter":
			state.test_counter += int(command["amount"])
		else:
			var full_path: Array[Vector2i] = move_paths[path_index]
			path_index += 1
			var start_tile := full_path[0]
			state.last_move_target = Vector2i(int(command["tile_x"]), int(command["tile_y"]))
			if state.unit_position == state.map.tile_center(start_tile):
				state.unit_path = full_path.slice(1)
			else:
				state.unit_path = full_path
	state.tick_count += 1
	state.rng.randi()
	_advance_unit(state)
	return true


static func state_hash(state: SimulationState) -> String:
	# Canonical order: tick, seed, RNG, counter, map, rules, target, position, path.
	# Add future state fields here in a documented canonical order.
	var canonical_parts: Array[String] = [
		str(state.tick_count),
		str(state.seed_value),
		str(state.rng.state),
		str(state.test_counter),
		state.map.canonical_signature(),
		state.rules.canonical_signature(),
		"%d,%d" % [state.last_move_target.x, state.last_move_target.y],
		str(state.unit_position.x),
		str(state.unit_position.y),
	]
	for path_tile in state.unit_path:
		canonical_parts.append("%d,%d" % [path_tile.x, path_tile.y])
	var canonical_state := "|".join(canonical_parts)
	var hasher := HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256)
	hasher.update(canonical_state.to_utf8_buffer())
	return hasher.finish().hex_encode()


static func _is_valid_command(command: Dictionary) -> bool:
	if command.get("type") == "test_adjust_counter":
		return command.size() == 2 and _is_integer(command.get("amount"))
	if command.get("type") == "move":
		return (
			command.size() == 3
			and _is_integer(command.get("tile_x"))
			and _is_integer(command.get("tile_y"))
		)
	return false


static func _is_integer(value: Variant) -> bool:
	if value is int:
		return true
	return value is float and float(value) == floor(float(value))


static func _position_tile(position: Vector2i) -> Vector2i:
	return Vector2i(int(position.x / 1000), int(position.y / 1000))


static func _advance_unit(state: SimulationState) -> void:
	var remaining_distance := state.rules.test_unit_speed_per_tick
	while remaining_distance > 0 and not state.unit_path.is_empty():
		var next_tile := state.unit_path[0]
		var target := state.map.tile_center(next_tile)
		var delta := target - state.unit_position
		var distance := _integer_sqrt(delta.x * delta.x + delta.y * delta.y)
		if distance <= remaining_distance:
			state.unit_position = target
			state.unit_path.remove_at(0)
			remaining_distance -= distance
			continue
		var move_x: int = (delta.x * remaining_distance) / distance
		var move_y: int = (delta.y * remaining_distance) / distance
		state.unit_position += Vector2i(move_x, move_y)
		remaining_distance = 0


static func _integer_sqrt(value: int) -> int:
	if value <= 0:
		return 0
	var estimate := value
	var improved := (estimate + 1) >> 1
	while improved < estimate:
		estimate = improved
		improved = (estimate + int(value / estimate)) >> 1
	return estimate
