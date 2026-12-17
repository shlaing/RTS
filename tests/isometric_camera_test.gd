extends GdUnitTestSuite

const CameraRig = preload("res://view/isometric_camera.gd")


func test_startup_camera_uses_thirty_five_degree_pitch_and_forty_five_degree_yaw() -> void:
	var camera_rig: Variant = CameraRig
	assert_object(camera_rig).is_not_null()
	var viewport := SubViewport.new()
	add_child(viewport)
	var camera := Camera3D.new()
	var target := Vector3.ZERO
	viewport.add_child(camera)
	camera_rig.place_camera(camera, target, 12.0, 45.0)
	var offset := camera.global_position - target
	var horizontal_length := Vector2(offset.x, offset.z).length()
	var pitch := rad_to_deg(atan2(offset.y, horizontal_length))
	var yaw := rad_to_deg(atan2(offset.x, offset.z))

	assert_float(pitch).is_equal_approx(35.0, 0.01)
	assert_float(yaw).is_equal_approx(45.0, 0.01)
	camera_rig.place_camera(camera, target, 12.0, 135.0)
	offset = camera.global_position - target
	horizontal_length = Vector2(offset.x, offset.z).length()
	pitch = rad_to_deg(atan2(offset.y, horizontal_length))
	yaw = rad_to_deg(atan2(offset.x, offset.z))
	assert_float(pitch).is_equal_approx(35.0, 0.01)
	assert_float(yaw).is_equal_approx(135.0, 0.01)
	viewport.queue_free()


func test_wasd_pan_directions_follow_all_four_camera_rotations() -> void:
	var camera_rig: Variant = CameraRig
	assert_object(camera_rig).is_not_null()
	if not camera_rig.has_method("pan_direction"):
		assert_bool(false).override_failure_message("Camera panning helper is missing.").is_true()
		return
	var rotations: Array[Dictionary] = [
		{
			"yaw": 0.0,
			"w": Vector3(0.0, 0.0, 1.0),
			"s": Vector3(0.0, 0.0, -1.0),
			"a": Vector3(-1.0, 0.0, 0.0),
			"d": Vector3(1.0, 0.0, 0.0),
		},
		{
			"yaw": 90.0,
			"w": Vector3(1.0, 0.0, 0.0),
			"s": Vector3(-1.0, 0.0, 0.0),
			"a": Vector3(0.0, 0.0, 1.0),
			"d": Vector3(0.0, 0.0, -1.0),
		},
		{
			"yaw": 180.0,
			"w": Vector3(0.0, 0.0, -1.0),
			"s": Vector3(0.0, 0.0, 1.0),
			"a": Vector3(1.0, 0.0, 0.0),
			"d": Vector3(-1.0, 0.0, 0.0),
		},
		{
			"yaw": 270.0,
			"w": Vector3(-1.0, 0.0, 0.0),
			"s": Vector3(1.0, 0.0, 0.0),
			"a": Vector3(0.0, 0.0, -1.0),
			"d": Vector3(0.0, 0.0, 1.0),
		},
	]
	var key_directions := {
		"w": Vector2(0.0, -1.0),
		"s": Vector2(0.0, 1.0),
		"a": Vector2(-1.0, 0.0),
		"d": Vector2(1.0, 0.0),
	}
	for rotation in rotations:
		for key_name: String in key_directions:
			var actual: Vector3 = camera_rig.pan_direction(
				key_directions[key_name], rotation["yaw"]
			)
			_assert_vector_approximately(actual, rotation[key_name])
		var diagonal: Vector3 = camera_rig.pan_direction(Vector2(1.0, -1.0), rotation["yaw"])
		assert_float(diagonal.length()).is_equal_approx(1.0, 0.0001)
		assert_float(diagonal.y).is_equal_approx(0.0, 0.0001)


func _assert_vector_approximately(actual: Vector3, expected: Vector3) -> void:
	assert_float(actual.x).is_equal_approx(expected.x, 0.0001)
	assert_float(actual.y).is_equal_approx(expected.y, 0.0001)
	assert_float(actual.z).is_equal_approx(expected.z, 0.0001)
