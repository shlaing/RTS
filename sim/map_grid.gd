class_name MapGrid
extends RefCounted

const EDGE_DIRECTIONS: Array[String] = ["north", "east", "south", "west"]
const COVER_NONE := 0
const COVER_LOW := 1
const COVER_HIGH := 2

var width: int
var height: int
var blocked_tiles: Array[Vector2i] = []
var edge_cover_entries: Array[Dictionary] = []
var _blocked_lookup: Dictionary = {}
var _edge_cover_lookup: Dictionary = {}


func _init(
	map_width: int,
	map_height: int,
	blocked: Array[Vector2i],
	cover_entries: Array[Dictionary] = []
) -> void:
	width = map_width
	height = map_height
	for tile in blocked:
		_blocked_lookup[tile] = true
	for raw_tile: Variant in _blocked_lookup.keys():
		var tile: Vector2i = raw_tile
		blocked_tiles.append(tile)
	blocked_tiles.sort_custom(_tile_precedes)
	for entry in cover_entries:
		var tile: Vector2i = entry["tile"]
		var direction: String = entry["direction"]
		var level: int = entry["level"]
		var tile_edges: Dictionary = _edge_cover_lookup.get(tile, {})
		tile_edges[direction] = level
		_edge_cover_lookup[tile] = tile_edges
		edge_cover_entries.append(entry.duplicate(true))
	edge_cover_entries.sort_custom(_cover_entry_precedes)


func is_in_bounds(tile: Vector2i) -> bool:
	return tile.x >= 0 and tile.y >= 0 and tile.x < width and tile.y < height


func is_blocked(tile: Vector2i) -> bool:
	return not is_in_bounds(tile) or _blocked_lookup.has(tile)


func is_wall(tile: Vector2i) -> bool:
	return is_in_bounds(tile) and _blocked_lookup.has(tile)


func cover_level(tile: Vector2i, direction: String) -> int:
	var tile_edges: Dictionary = _edge_cover_lookup.get(tile, {})
	return int(tile_edges.get(direction, COVER_NONE))


func tile_center(tile: Vector2i) -> Vector2i:
	return Vector2i(tile.x * 1000 + 500, tile.y * 1000 + 500)


func canonical_signature() -> String:
	var signature_parts: Array[String] = [str(width), str(height)]
	for tile in blocked_tiles:
		signature_parts.append("%d,%d" % [tile.x, tile.y])
	if not edge_cover_entries.is_empty():
		signature_parts.append("cover")
		for entry in edge_cover_entries:
			var tile: Vector2i = entry["tile"]
			signature_parts.append(
				"%d,%d,%s,%d" % [tile.x, tile.y, entry["direction"], int(entry["level"])]
			)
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
	var parsed_cover: Variant = _parse_edge_cover(
		map_data.get("edge_cover", []), int(map_data["width"]), int(map_data["height"])
	)
	if parsed_cover == null:
		return null
	var cover_entries: Array[Dictionary] = parsed_cover
	return MapGrid.new(
		int(map_data["width"]), int(map_data["height"]), parsed_blocked, cover_entries
	)


static func _has_valid_fields(map_data: Dictionary) -> bool:
	var allowed_size := map_data.size() == 3 or map_data.size() == 4
	var has_valid_cover_field := map_data.size() != 4 or map_data.has("edge_cover")
	var has_required_fields := (
		map_data.has("width") and map_data.has("height") and map_data.has("blocked_tiles")
	)
	if not allowed_size or not has_valid_cover_field or not has_required_fields:
		return false
	if (
		not _is_positive_integer(map_data["width"])
		or not _is_positive_integer(map_data["height"])
		or int(map_data["width"]) > 192
		or int(map_data["height"]) > 192
		or not map_data["blocked_tiles"] is Array
	):
		return false
	return not map_data.has("edge_cover") or map_data["edge_cover"] is Array


static func _parse_edge_cover(
	raw_entries: Array, map_width: int, map_height: int
) -> Variant:
	var entries: Array[Dictionary] = []
	var seen_pairs: Dictionary = {}
	for raw_entry: Variant in raw_entries:
		if not _is_valid_edge_cover_entry(raw_entry, map_width, map_height):
			return null
		var raw_tile: Array = raw_entry["tile"]
		var tile := Vector2i(int(raw_tile[0]), int(raw_tile[1]))
		var direction: String = raw_entry["direction"]
		var level: String = raw_entry["level"]
		var pair_key := "%d,%d,%s" % [tile.x, tile.y, direction]
		if seen_pairs.has(pair_key):
			return null
		seen_pairs[pair_key] = true
		var cover_level := COVER_LOW if level == "low" else COVER_HIGH
		entries.append({"tile": tile, "direction": direction, "level": cover_level})
	entries.sort_custom(_cover_entry_precedes)
	return entries


static func _is_valid_edge_cover_entry(
	raw_entry: Variant, map_width: int, map_height: int
) -> bool:
	if not raw_entry is Dictionary or raw_entry.size() != 3:
		return false
	if not raw_entry.has("tile") or not raw_entry.has("direction") or not raw_entry.has("level"):
		return false
	var tile_value: Variant = raw_entry["tile"]
	if not tile_value is Array or tile_value.size() != 2:
		return false
	if not _is_nonnegative_integer(tile_value[0]) or not _is_nonnegative_integer(tile_value[1]):
		return false
	if int(tile_value[0]) >= map_width or int(tile_value[1]) >= map_height:
		return false
	var direction: Variant = raw_entry["direction"]
	var level: Variant = raw_entry["level"]
	return (
		direction is String
		and EDGE_DIRECTIONS.has(direction)
		and (level == "low" or level == "high")
	)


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


static func _cover_entry_precedes(left: Dictionary, right: Dictionary) -> bool:
	var left_tile: Vector2i = left["tile"]
	var right_tile: Vector2i = right["tile"]
	if left_tile != right_tile:
		return _tile_precedes(left_tile, right_tile)
	return EDGE_DIRECTIONS.find(String(left["direction"])) < EDGE_DIRECTIONS.find(
		String(right["direction"])
	)
