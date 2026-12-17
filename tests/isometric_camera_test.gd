extends GdUnitTestSuite


func test_startup_camera_uses_thirty_five_degree_pitch_and_forty_five_degree_yaw() -> void:
	var camera_rig: Variant = load("res://view/isometric_camera.gd")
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
