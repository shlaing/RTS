extends GdUnitTestSuite


func test_project_has_a_main_scene() -> void:
	var main_scene_path := ProjectSettings.get_setting("application/run/main_scene") as String

	assert_str(main_scene_path).is_equal("res://game/main.tscn")
	assert_bool(FileAccess.file_exists(main_scene_path)).is_true()


func test_project_runs_on_pinned_godot_minor_version() -> void:
	var engine_version := Engine.get_version_info()
	var major_version: int = int(engine_version["major"])
	var minor_version: int = int(engine_version["minor"])

	assert_int(major_version).is_equal(4)
	assert_int(minor_version).is_equal(7)
