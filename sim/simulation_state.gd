class_name SimulationState
extends RefCounted

var tick_count: int = 0
var seed_value: int
var rng: RandomNumberGenerator
var test_counter: int = 0
var map: MapGrid
var squad: Array[Dictionary] = []
var rules: M1MovementRules
var cover_rules: M2CoverRules


func _init(initial_seed: int, initial_map: MapGrid = null) -> void:
	seed_value = initial_seed
	rng = RandomNumberGenerator.new()
	rng.seed = initial_seed
	map = initial_map if initial_map != null else MapGrid.new(192, 192, [])
	rules = M1MovementRules.load_default()
	assert(rules != null, "M1.1 movement rules are missing or invalid.")
	cover_rules = M2CoverRules.load_default()
	assert(cover_rules != null, "M2.1 cover rules are missing or invalid.")
	var start_tiles: Array[Vector2i] = [
		Vector2i.ZERO, Vector2i(1, 0), Vector2i(2, 0),
		Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)
	]
	var occupied: Dictionary = {}
	for desired_tile in start_tiles:
		var tile := desired_tile
		if map.is_blocked(tile) or occupied.has(tile):
			var found := false
			for y in range(map.height):
				for x in range(map.width):
					var candidate := Vector2i(x, y)
					if not map.is_blocked(candidate) and not occupied.has(candidate):
						tile = candidate
						found = true
						break
				if found:
					break
			assert(found, "Map must contain at least six open tiles for the squad.")
		occupied[tile] = true
		squad.append({"position": map.tile_center(tile), "destination_tile": tile, "path": []})
