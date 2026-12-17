class_name IsometricCamera
extends RefCounted

const PITCH_DEGREES := 35.0


static func place_camera(
	camera: Camera3D, target: Vector3, horizontal_distance: float, yaw_degrees: float
) -> void:
	var yaw_radians := deg_to_rad(yaw_degrees)
	var pitch_radians := deg_to_rad(PITCH_DEGREES)
	var offset := Vector3(
		sin(yaw_radians) * horizontal_distance,
		tan(pitch_radians) * horizontal_distance,
		cos(yaw_radians) * horizontal_distance
	)
	camera.position = target + offset
	camera.look_at(target, Vector3.UP)


static func frame_size(map_width: int, map_height: int, aspect_ratio: float) -> float:
	var yaw_radians := deg_to_rad(45.0)
	var pitch_radians := deg_to_rad(PITCH_DEGREES)
	var horizontal_span := map_width * cos(yaw_radians) + map_height * sin(yaw_radians)
	var vertical_span := (map_width * sin(yaw_radians) + map_height * cos(yaw_radians)) * sin(
		pitch_radians
	)
	var safe_aspect := maxf(aspect_ratio, 0.1)
	return maxf(vertical_span, horizontal_span / safe_aspect) * 1.2
