extends GdUnitTestSuite

const MapGrid = preload("res://sim/map_grid.gd")
const Pathfinding = preload("res://sim/pathfinding.gd")
const Simulation = preload("res://sim/simulation.gd")
const Replay = preload("res://sim/replay.gd")
const TEST_MAP_PATH := "res://data/maps/m1_1_test.json"


func test_astar_uses_ten_and_fourteen_step_costs() -> void:
	var map := MapGrid.new(2, 2, [])
	var rules: M1MovementRules = M1MovementRules.load_default()
	var diagonal_path: Array[Vector2i] = Pathfinding.find_path(
		map, Vector2i.ZERO, Vector2i.ONE, rules.straight_step_cost, rules.diagonal_step_cost
	)
	var straight_path: Array[Vector2i] = Pathfinding.find_path(
		map, Vector2i.ZERO, Vector2i(1, 0), rules.straight_step_cost, rules.diagonal_step_cost
	)

	assert_int(Pathfinding.path_cost(diagonal_path, 10, 14)).is_equal(14)
	assert_int(Pathfinding.path_cost(straight_path, 10, 14)).is_equal(10)


func test_astar_does_not_cut_diagonal_corners() -> void:
	var blocked_tiles: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1)]
	var map := MapGrid.new(2, 2, blocked_tiles)
	var rules: M1MovementRules = M1MovementRules.load_default()
	var path: Array[Vector2i] = Pathfinding.find_path(
		map, Vector2i.ZERO, Vector2i.ONE, rules.straight_step_cost, rules.diagonal_step_cost
	)

	assert_array(path).is_empty()


func test_blocked_move_is_rejected_without_changing_state() -> void:
	var map := MapGrid.new(3, 3, [Vector2i(1, 0)])
	var state := Simulation.create_state(73, map)
	var original_hash := Simulation.state_hash(state)
	var commands: Array[Dictionary] = [{"type": "move", "tile_x": 1, "tile_y": 0}]

	var accepted: bool = Simulation.step(state, commands)

	assert_bool(accepted).is_false()
	assert_str(Simulation.state_hash(state)).is_equal(original_hash)


func test_unreachable_move_is_rejected_without_changing_state() -> void:
	var blocked_tiles: Array[Vector2i] = []
	for y in range(8):
		blocked_tiles.append(Vector2i(3, y))
	var map := MapGrid.new(8, 8, blocked_tiles)
	var state := Simulation.create_state(81, map)
	var original_hash := Simulation.state_hash(state)
	var commands: Array[Dictionary] = [{"type": "move", "tile_x": 7, "tile_y": 7}]

	assert_bool(Simulation.step(state, commands)).is_false()
	assert_str(Simulation.state_hash(state)).is_equal(original_hash)


func test_unit_moves_at_most_one_hundred_fifty_units_per_tick() -> void:
	var map: MapGrid = MapGrid.load_file(TEST_MAP_PATH)
	var state := Simulation.create_state(83, map)
	var start_soldier: Dictionary = state.squad[0]
	var start_position: Vector2i = start_soldier["position"]
	var commands: Array[Dictionary] = [{"type": "move", "tile_x": 2, "tile_y": 0}]

	assert_bool(Simulation.step(state, commands)).is_true()
	var moved_soldier: Dictionary = state.squad[0]
	var moved_position: Vector2i = moved_soldier["position"]
	assert_int(moved_position.x - start_position.x).is_equal(150)
	assert_int(moved_position.y - start_position.y).is_equal(0)
	assert_array(moved_soldier["path"]).is_not_empty()


func test_state_hash_changes_when_the_remaining_path_changes() -> void:
	var map: MapGrid = MapGrid.load_file(TEST_MAP_PATH)
	var first_state := Simulation.create_state(89, map)
	var second_state := Simulation.create_state(89, map)
	var soldier: Dictionary = second_state.squad[0]
	soldier["path"] = [Vector2i(1, 0), Vector2i(2, 0)]
	second_state.squad[0] = soldier

	assert_str(Simulation.state_hash(first_state)).is_not_equal(
		Simulation.state_hash(second_state)
	)


func test_state_hash_changes_when_the_last_move_target_changes() -> void:
	var map := MapGrid.new(4, 4, [])
	var first_state := Simulation.create_state(93, map)
	var second_state := Simulation.create_state(93, map)
	var soldier: Dictionary = second_state.squad[0]
	soldier["destination_tile"] = Vector2i(1, 0)
	second_state.squad[0] = soldier

	assert_str(Simulation.state_hash(first_state)).is_not_equal(
		Simulation.state_hash(second_state)
	)


func test_retargeting_mid_tile_can_return_to_current_tile_center() -> void:
	var map := MapGrid.new(4, 4, [])
	var state := Simulation.create_state(97, map)
	var first_move: Array[Dictionary] = [{"type": "move", "tile_x": 2, "tile_y": 0}]
	var replacement_move: Array[Dictionary] = [{"type": "move", "tile_x": 0, "tile_y": 0}]
	Simulation.step(state, first_move)

	assert_bool(Simulation.step(state, replacement_move)).is_true()
	var soldier: Dictionary = state.squad[0]
	assert_vector(soldier["position"]).is_equal(map.tile_center(Vector2i.ZERO))
	assert_array(soldier["path"]).is_empty()


func test_one_hundred_seeded_reachable_moves_all_arrive() -> void:
	var map: MapGrid = MapGrid.load_file(TEST_MAP_PATH)
	var state := Simulation.create_state(991, map)
	var selection_rng := RandomNumberGenerator.new()
	selection_rng.seed = 481516

	for _move_number in range(100):
		var destination := Vector2i(
			selection_rng.randi_range(0, map.width - 1),
			selection_rng.randi_range(0, map.height - 1)
		)
		while map.is_blocked(destination):
			destination = Vector2i(
				selection_rng.randi_range(0, map.width - 1),
				selection_rng.randi_range(0, map.height - 1)
			)
		var move_commands: Array[Dictionary] = [
			{"type": "move", "tile_x": destination.x, "tile_y": destination.y}
		]

		assert_bool(Simulation.step(state, move_commands)).is_true()
		for _tick in range(1000):
			var all_arrived := true
			for soldier_value: Variant in state.squad:
				var soldier: Dictionary = soldier_value
				if soldier["position"] != map.tile_center(soldier["destination_tile"]):
					all_arrived = false
			if all_arrived:
				break
			var empty_commands: Array[Dictionary] = []
			Simulation.step(state, empty_commands)
		for soldier_value: Variant in state.squad:
			var soldier: Dictionary = soldier_value
			assert_vector(soldier["position"]).is_equal(map.tile_center(soldier["destination_tile"]))
			assert_array(soldier["path"]).is_empty()


func test_saved_move_replay_reproduces_hash_of_position_and_path() -> void:
	var replay_path := "res://data/replays/m1_1_move.json"
	var result: Dictionary = Replay.run_file(replay_path)

	assert_bool(result["matches"]).is_true()
	assert_int(_run_cli(replay_path)).is_equal(0)


func test_changing_saved_move_target_changes_replay_hash() -> void:
	var replay_path := "res://data/replays/m1_1_move.json"
	var replay_file := FileAccess.open(replay_path, FileAccess.READ)
	var replay: Dictionary = JSON.parse_string(replay_file.get_as_text()) as Dictionary
	replay_file.close()
	var command_log: Array = replay["commands"]
	var first_tick_commands: Array = command_log[0]
	var move_command: Dictionary = first_tick_commands[0]
	move_command["tile_x"] = 3
	first_tick_commands[0] = move_command
	command_log[0] = first_tick_commands
	replay["commands"] = command_log
	var altered_path := ProjectSettings.globalize_path("res://.godot/m1_1_changed_move.json")
	var altered_file := FileAccess.open(altered_path, FileAccess.WRITE)
	altered_file.store_string(JSON.stringify(replay))
	altered_file.close()
	var altered_result: Dictionary = Replay.run_file(altered_path)

	assert_bool(altered_result["matches"]).is_false()
	assert_str(altered_result["actual_hash"]).is_not_equal(altered_result["expected_hash"])


func _run_cli(replay_path: String) -> int:
	var output: Array[String] = []
	var project_path := ProjectSettings.globalize_path("res://")
	var arguments := [
		"--headless",
		"--path",
		project_path,
		"--script",
		"res://tools/replay_runner.gd",
		"--",
		replay_path,
	]
	return OS.execute(OS.get_executable_path(), arguments, output, true)
