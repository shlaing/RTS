extends GdUnitTestSuite

const ReplayRunner = preload("res://sim/replay.gd")
const REPLAY_PATH := "res://data/replays/m0_3_test.json"


func test_saved_replay_reproduces_its_expected_final_hash() -> void:
	var result: Dictionary = ReplayRunner.run_file(REPLAY_PATH)

	assert_bool(result["matches"]).is_true()
	assert_str(result["actual_hash"]).is_equal(result["expected_hash"])
	assert_int(_run_cli(REPLAY_PATH)).is_equal(0)


func test_removing_test_command_causes_a_hash_mismatch() -> void:
	var replay: Dictionary = _load_saved_replay()
	var command_log: Array = replay["commands"]
	command_log[0] = []
	replay["commands"] = command_log
	var altered_path := _write_replay(replay, "removed_command")
	var result: Dictionary = ReplayRunner.run_file(altered_path)

	assert_bool(result["matches"]).is_false()
	assert_str(result["actual_hash"]).is_not_equal(result["expected_hash"])


func test_changing_test_command_parameter_causes_a_hash_mismatch() -> void:
	var replay: Dictionary = _load_saved_replay()
	var command_log: Array = replay["commands"]
	var first_tick_commands: Array = command_log[0]
	var adjust_command: Dictionary = first_tick_commands[0]
	adjust_command["amount"] = 2
	first_tick_commands[0] = adjust_command
	command_log[0] = first_tick_commands
	replay["commands"] = command_log
	var altered_path := _write_replay(replay, "changed_command")
	var result: Dictionary = ReplayRunner.run_file(altered_path)

	assert_bool(result["matches"]).is_false()
	assert_str(result["actual_hash"]).is_not_equal(result["expected_hash"])


func test_runner_exits_nonzero_for_hash_mismatch_and_invalid_file() -> void:
	var replay: Dictionary = _load_saved_replay()
	var command_log: Array = replay["commands"]
	command_log[0] = []
	replay["commands"] = command_log
	var altered_path := _write_replay(replay, "cli_mismatch")
	var mismatch_exit_code := _run_cli(altered_path)
	var invalid_path := ProjectSettings.globalize_path("res://.godot/m0_3_invalid.json")
	var invalid_file := FileAccess.open(invalid_path, FileAccess.WRITE)
	invalid_file.store_string("not json")
	invalid_file.close()
	var invalid_exit_code := _run_cli(ProjectSettings.globalize_path(invalid_path))

	assert_int(mismatch_exit_code).is_not_equal(0)
	assert_int(invalid_exit_code).is_not_equal(0)


func _load_saved_replay() -> Dictionary:
	var replay_file := FileAccess.open(REPLAY_PATH, FileAccess.READ)
	return JSON.parse_string(replay_file.get_as_text()) as Dictionary


func _write_replay(replay: Dictionary, suffix: String) -> String:
	var replay_path := ProjectSettings.globalize_path("res://.godot/m0_3_%s.json" % suffix)
	var replay_file := FileAccess.open(replay_path, FileAccess.WRITE)
	replay_file.store_string(JSON.stringify(replay))
	replay_file.close()
	return replay_path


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
