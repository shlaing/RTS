class_name MapGrid
extends RefCounted

var width: int
var height: int
var blocked_tiles: Array[Vector2i] = []
var _blocked_lookup: Dictionary = {}


func _init(map_width: int, map_height: int, blocked: Array[Vector2i]) -> void:
	width = map_width
	height = map_height
	for tile in blocked:
		_blocked_lookup[tile] = true
	for raw_tile: Variant in _blocked_lookup.keys():
		var tile: Vector2i = raw_tile
		blocked_tiles.append(tile)
	blocked_tiles.sort_custom(_tile_precedes)


func is_in_bounds(tile: Vector2i) -> bool:
	return tile.x >= 0 and tile.y >= 0 and tile.x < width and tile.y < height


func is_blocked(tile: Vector2i) -> bool:
	return not is_in_bounds(tile) or _blocked_lookup.has(tile)


func tile_center(tile: Vector2i) -> Vector2i:
	return Vector2i(tile.x * 1000 + 500, tile.y * 1000 + 500)


func canonical_signature() -> String:
	var signature_parts: Array[String] = [str(width), str(height)]
	for tile in blocked_tiles:
		signature_parts.append("%d,%d" % [tile.x, tile.y])
	return ";".join(signature_parts)


static func load_file(path: String) -> MapGrid:
	var map_file := FileAccess.open(path, FileAccess.READ)
	if map_file == null:
		return null
	var parsed: Variant = JSON.parse_string(map_file.get_as_text())
	map_file.close()
	if not parsed is Dictionary:
		return null
	var map_data: Dictionary = parsed
	if not _has_valid_fields(map_data):
		return null
	var parsed_blocked: Array[Vector2i] = []
	for raw_tile: Variant in map_data["blocked_tiles"]:
		var tile: Variant = _parse_blocked_tile(
			raw_tile, int(map_data["width"]), int(map_data["height"])
		)
		if tile == null:
			return null
		var blocked_tile: Vector2i = tile
		parsed_blocked.append(blocked_tile)
	return MapGrid.new(int(map_data["width"]), int(map_data["height"]), parsed_blocked)


static func _has_valid_fields(map_data: Dictionary) -> bool:
	if map_data.size() != 3:
		return false
	if not map_data.has("width") or not map_data.has("height") or not map_data.has("blocked_tiles"):
		return false
	if not _is_positive_integer(map_data["width"]) or not _is_positive_integer(map_data["height"]):
		return false
	if int(map_data["width"]) > 192 or int(map_data["height"]) > 192:
		return false
	return map_data["blocked_tiles"] is Array


static func _parse_blocked_tile(raw_tile: Variant, map_width: int, map_height: int) -> Variant:
	if not raw_tile is Array or raw_tile.size() != 2:
		return null
	if not _is_nonnegative_integer(raw_tile[0]) or not _is_nonnegative_integer(raw_tile[1]):
		return null
	var tile := Vector2i(int(raw_tile[0]), int(raw_tile[1]))
	if tile.x >= map_width or tile.y >= map_height:
		return null
	return tile


static func _is_positive_integer(value: Variant) -> bool:
	return _is_integer_number(value) and int(value) > 0


static func _is_nonnegative_integer(value: Variant) -> bool:
	return _is_integer_number(value) and int(value) >= 0


static func _is_integer_number(value: Variant) -> bool:
	if value is int:
		return true
	return value is float and float(value) == floor(float(value))


static func _tile_precedes(left: Vector2i, right: Vector2i) -> bool:
	if left.y == right.y:
		return left.x < right.x
	return left.y < right.y
