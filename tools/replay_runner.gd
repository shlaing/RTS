extends SceneTree

const Replay = preload("res://sim/replay.gd")


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 1:
		printerr(
			"Usage: godot --headless --path . --script "
			+ "res://tools/replay_runner.gd -- <replay.json>"
		)
		quit(1)
		return
	var result: Dictionary = Replay.run_file(arguments[0])
	if not String(result["error"]).is_empty():
		printerr(
			"%s Expected %s; got %s."
			% [result["error"], result["expected_hash"], result["actual_hash"]]
		)
		quit(1)
		return
	if not bool(result["matches"]):
		printerr(
			"Replay hash mismatch: expected %s, got %s."
			% [result["expected_hash"], result["actual_hash"]]
		)
		quit(1)
		return
	print("Replay matched final hash: %s" % result["actual_hash"])
	quit(0)
