class_name Simulation
extends RefCounted

const FORMATION_OFFSETS: Array[Vector2i] = [
	Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
	Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0)
]


static func create_state(initial_seed: int, map: MapGrid = null) -> SimulationState:
	return SimulationState.new(initial_seed, map)


static func step(state: SimulationState, commands: Array[Dictionary]) -> bool:
	var move_assignments: Array[Dictionary] = []
	for command in commands:
		if not _is_valid_command(command):
			return false
		if command["type"] == "move":
			var anchor := Vector2i(int(command["tile_x"]), int(command["tile_y"]))
			var assignment := _assign_destinations(state, anchor)
			if assignment.is_empty():
				return false
			move_assignments = assignment
	for command in commands:
		if command["type"] == "test_adjust_counter":
			state.test_counter += int(command["amount"])
	if not move_assignments.is_empty():
		for index in range(state.squad.size()):
			var soldier: Dictionary = state.squad[index]
			var assigned: Dictionary = move_assignments[index]
			soldier["destination_tile"] = assigned["tile"]
			var full_path: Array = assigned["path"]
			var start_tile: Vector2i = full_path[0]
			var position: Vector2i = soldier["position"]
			if position == state.map.tile_center(start_tile):
				soldier["path"] = full_path.slice(1)
			else:
				soldier["path"] = full_path
			state.squad[index] = soldier
	state.tick_count += 1
	state.rng.randi()
	_advance_squad(state)
	return true


static func _assign_destinations(state: SimulationState, anchor: Vector2i) -> Array[Dictionary]:
	var empty: Array[Dictionary] = []
	if state.map.is_blocked(anchor):
		return empty
	var anchor_reachable := false
	for soldier: Dictionary in state.squad:
		var start_tile := _position_tile(soldier["position"])
		var path := Pathfinding.find_path(
			state.map, start_tile, anchor,
			state.rules.straight_step_cost, state.rules.diagonal_step_cost
		)
		if not path.is_empty():
			anchor_reachable = true
			break
	if not anchor_reachable:
		return empty
	var taken: Dictionary = {}
	var assignments: Array[Dictionary] = []
	for index in range(state.squad.size()):
		var desired: Vector2i = anchor + FORMATION_OFFSETS[index]
		var candidates: Array[Vector2i] = []
		for y in range(state.map.height):
			for x in range(state.map.width):
				var tile := Vector2i(x, y)
				if state.map.is_blocked(tile) or taken.has(tile):
					continue
				candidates.append(tile)
		candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			var da := _octile_distance(a, desired)
			var db := _octile_distance(b, desired)
			if da != db:
				return da < db
			if a.y != b.y:
				return a.y < b.y
			return a.x < b.x
		)
		var chosen := Vector2i(-1, -1)
		var chosen_path: Array[Vector2i] = []
		var soldier: Dictionary = state.squad[index]
		for candidate in candidates:
			var path := Pathfinding.find_path(
				state.map,
				_position_tile(soldier["position"]),
				candidate,
				state.rules.straight_step_cost,
				state.rules.diagonal_step_cost
			)
			if not path.is_empty():
				chosen = candidate
				chosen_path = path
				break
		if chosen.x < 0:
			return empty
		taken[chosen] = true
		assignments.append({"tile": chosen, "path": chosen_path})
	return assignments


static func state_hash(state: SimulationState) -> String:
	# Canonical order: tick, seed, RNG, counter, map, movement rules, cover rules,
	# then each soldier's position, destination, path.
	# Every new state field must be appended here and documented in DECISIONS.md.
	var parts: Array[String] = [
		str(state.tick_count), str(state.seed_value), str(state.rng.state),
		str(state.test_counter), state.map.canonical_signature(),
		state.rules.canonical_signature(), state.cover_rules.canonical_signature()
	]
	for soldier: Dictionary in state.squad:
		var position: Vector2i = soldier["position"]
		var destination: Vector2i = soldier["destination_tile"]
		parts.append("%d,%d" % [position.x, position.y])
		parts.append("%d,%d" % [destination.x, destination.y])
		for tile: Vector2i in soldier["path"]:
			parts.append("%d,%d" % [tile.x, tile.y])
	var hasher := HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256)
	hasher.update("|".join(parts).to_utf8_buffer())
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


static func _octile_distance(a: Vector2i, b: Vector2i) -> int:
	var delta := (a - b).abs()
	return mini(delta.x, delta.y) * 14 + (maxi(delta.x, delta.y) - mini(delta.x, delta.y)) * 10


static func _advance_squad(state: SimulationState) -> void:
	for index in range(state.squad.size()):
		var soldier: Dictionary = state.squad[index]
		var position: Vector2i = soldier["position"]
		var path: Array = soldier["path"]
		var remaining := state.rules.test_unit_speed_per_tick
		while remaining > 0 and not path.is_empty():
			var next_tile: Vector2i = path[0]
			var target := state.map.tile_center(next_tile)
			var delta := target - position
			var distance := _integer_sqrt(delta.x * delta.x + delta.y * delta.y)
			if distance <= remaining:
				position = target
				path.remove_at(0)
				remaining -= distance
			else:
				var move_x: int = (delta.x * remaining) / distance
				var move_y: int = (delta.y * remaining) / distance
				position += Vector2i(move_x, move_y)
				remaining = 0
		soldier["position"] = position
		soldier["path"] = path
		state.squad[index] = soldier


static func _integer_sqrt(value: int) -> int:
	if value <= 0:
		return 0
	var estimate := value
	var improved := (estimate + 1) >> 1
	while improved < estimate:
		estimate = improved
		improved = (estimate + int(value / estimate)) >> 1
	return estimate
