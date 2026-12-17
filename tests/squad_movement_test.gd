extends GdUnitTestSuite

const MapGrid = preload("res://sim/map_grid.gd")
const Simulation = preload("res://sim/simulation.gd")
const WALL_MAP_PATH := "res://data/maps/m1_1_test.json"


func test_open_map_uses_fixed_map_oriented_three_by_two_destinations() -> void:
	var map := MapGrid.new(8, 8, [])
	var state: Variant = Simulation.create_state(201, map)
	var commands: Array[Dictionary] = [_move_command(Vector2i(4, 4))]

	assert_bool(Simulation.step(state, commands)).is_true()
	assert_array(_destinations(state)).is_equal(
		[
			Vector2i(3, 3),
			Vector2i(4, 3),
			Vector2i(5, 3),
			Vector2i(3, 4),
			Vector2i(4, 4),
			Vector2i(5, 4),
		]
	)


func test_move_beside_wall_reassigns_invalid_slots_to_nearest_free_reachable_tiles() -> void:
	var map: MapGrid = MapGrid.load_file(WALL_MAP_PATH)
	var state: Variant = Simulation.create_state(203, map)
	var commands: Array[Dictionary] = [_move_command(Vector2i(4, 5))]

	assert_bool(Simulation.step(state, commands)).is_true()
	assert_array(_destinations(state)).is_equal(
		[
			Vector2i(3, 4),
			Vector2i(4, 4),
			Vector2i(6, 4),
			Vector2i(3, 5),
			Vector2i(4, 5),
			Vector2i(6, 5),
		]
	)
	_assert_distinct_and_reachable(state, map)


func test_move_at_map_corner_finds_six_distinct_valid_tiles() -> void:
	var map := MapGrid.new(6, 6, [])
	var state: Variant = Simulation.create_state(205, map)
	var commands: Array[Dictionary] = [_move_command(Vector2i.ZERO)]

	assert_bool(Simulation.step(state, commands)).is_true()
	assert_array(_destinations(state)).is_equal(
		[
			Vector2i(0, 0),
			Vector2i(1, 0),
			Vector2i(2, 0),
			Vector2i(0, 1),
			Vector2i(1, 1),
			Vector2i(2, 1),
		]
	)
	_assert_distinct_and_reachable(state, map)


func test_blocked_clicked_tile_rejects_move_without_changing_state() -> void:
	var map := MapGrid.new(8, 8, [Vector2i(4, 4)])
	var state: Variant = Simulation.create_state(207, map)
	var hash_before: String = Simulation.state_hash(state)
	var commands: Array[Dictionary] = [_move_command(Vector2i(4, 4))]

	assert_bool(Simulation.step(state, commands)).is_false()
	assert_str(Simulation.state_hash(state)).is_equal(hash_before)


func _move_command(tile: Vector2i) -> Dictionary:
	return {"type": "move", "tile_x": tile.x, "tile_y": tile.y}


func _destinations(state: Variant) -> Array[Vector2i]:
	var destinations: Array[Vector2i] = []
	var squad_value: Variant = state.get("squad")
	if not squad_value is Array:
		return destinations
	var squad: Array = squad_value
	for soldier: Variant in squad:
		destinations.append(soldier.destination_tile)
	return destinations


func _assert_distinct_and_reachable(state: Variant, map: MapGrid) -> void:
	var destinations := _destinations(state)
	assert_int(destinations.size()).is_equal(6)
	for index in range(destinations.size()):
		var destination := destinations[index]
		assert_bool(map.is_in_bounds(destination)).is_true()
		assert_bool(map.is_blocked(destination)).is_false()
		for previous_index in range(index):
			assert_bool(destination == destinations[previous_index]).is_false()
		var squad: Array = state.get("squad")
		var soldier: Variant = squad[index]
		assert_bool(
			not soldier.path.is_empty()
			or soldier.position == map.tile_center(destination)
		).is_true()
