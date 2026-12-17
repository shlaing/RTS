class_name MouseTileMapper
extends RefCounted


static func screen_to_tile(camera: Camera3D, screen_position: Vector2, map: MapGrid) -> Vector2i:
	var origin := camera.project_ray_origin(screen_position)
	var direction := camera.project_ray_normal(screen_position)
	if absf(direction.y) < 0.00001:
		return Vector2i(-1, -1)
	var distance := -origin.y / direction.y
	if distance < 0.0:
		return Vector2i(-1, -1)
	var point := origin + direction * distance
	var tile := Vector2i(floori(point.x), floori(point.z))
	if map.is_blocked(tile):
		return Vector2i(-1, -1)
	return tile
