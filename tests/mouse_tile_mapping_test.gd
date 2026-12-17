extends GdUnitTestSuite

const MapGrid = preload("res://sim/map_grid.gd")


func test_orthographic_camera_center_click_maps_to_ground_tile() -> void:
	var map := MapGrid.new(12, 12, [])
	var viewport := SubViewport.new()
	viewport.size = Vector2i(800, 600)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 8.0
	viewport.add_child(camera)
	camera.position = Vector3(4.5, 8.0, 4.5)
	camera.look_at(Vector3(4.5, 0.0, 4.5), Vector3.UP)
	camera.current = true
	await get_tree().process_frame
	var click_mapper: Variant = load("res://view/mouse_tile_mapper.gd")
	if click_mapper == null:
		assert_object(click_mapper).is_not_null()
		viewport.queue_free()
		return
	var clicked_tile: Vector2i = click_mapper.screen_to_tile(camera, Vector2(400.0, 300.0), map)

	assert_int(clicked_tile.x).is_equal(4)
	assert_int(clicked_tile.y).is_equal(4)
	viewport.queue_free()
