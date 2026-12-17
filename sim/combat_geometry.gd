class_name CombatGeometry
extends RefCounted

static func is_in_range(shooter: Vector2i, target: Vector2i, range_tiles: int) -> bool:
	if range_tiles < 0:
		return false
	var delta := target - shooter
	return delta.x * delta.x + delta.y * delta.y <= range_tiles * range_tiles


static func cover_modifier(
	map: MapGrid, shooter: Vector2i, target: Vector2i, rules: M2CoverRules
) -> int:
	var delta := shooter - target
	if delta == Vector2i.ZERO:
		return 0
	var directions: Array[String] = []
	if delta.x < 0:
		directions.append("west")
	elif delta.x > 0:
		directions.append("east")
	if delta.y < 0:
		directions.append("north")
	elif delta.y > 0:
		directions.append("south")
	var modifier := 0
	for direction in directions:
		var level := map.cover_level(target, direction)
		if level == MapGrid.COVER_HIGH:
			modifier = mini(modifier, -rules.high_cover_hit_chance_penalty)
		elif level == MapGrid.COVER_LOW:
			modifier = mini(modifier, -rules.low_cover_hit_chance_penalty)
	return modifier


static func has_line_of_sight(map: MapGrid, shooter: Vector2i, target: Vector2i) -> bool:
	if not map.is_in_bounds(shooter) or not map.is_in_bounds(target):
		return false
	var dx := absi(target.x - shooter.x)
	var dy := absi(target.y - shooter.y)
	var step_x := 0 if target.x == shooter.x else (1 if target.x > shooter.x else -1)
	var step_y := 0 if target.y == shooter.y else (1 if target.y > shooter.y else -1)
	var current := shooter
	var traversed_x := 0
	var traversed_y := 0
	while current != target:
		var cross_x := (1 + 2 * traversed_x) * dy
		var cross_y := (1 + 2 * traversed_y) * dx
		if cross_x == cross_y:
			var side_x := current + Vector2i(step_x, 0)
			var side_y := current + Vector2i(0, step_y)
			if map.is_wall(side_x) and map.is_wall(side_y):
				return false
			current += Vector2i(step_x, step_y)
			traversed_x += 1
			traversed_y += 1
		elif cross_x < cross_y:
			current.x += step_x
			traversed_x += 1
		else:
			current.y += step_y
			traversed_y += 1
		if current != target and map.is_wall(current):
			return false
	return true
