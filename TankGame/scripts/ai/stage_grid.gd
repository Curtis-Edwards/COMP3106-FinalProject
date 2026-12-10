extends RefCounted
class_name StageGrid
"""
stage_grid.gd

The representaion of the stage environment used in the code.
"""

enum TileType {
	OPEN,
	HOLE,
	WALL,
	UNKNOWN
}

const ATLAS_OPEN := Vector2i(0, 0)
const ATLAS_HOLE := Vector2i(0, 1)
const ATLAS_WALL := Vector2i(0, 2)

var stage_layout: TileMapLayer

var grid_width: int
var grid_height: int
var grid_origin: Vector2i

# Stores the type of every tile, indexed by its grid coordinates.
var _tile_types: Dictionary = {}


func _init(tile_map: TileMapLayer) -> void:
	stage_layout = tile_map
	_initialize_grid()


func _initialize_grid() -> void:
	var used_rect := stage_layout.get_used_rect()

	grid_origin = used_rect.position
	grid_width = used_rect.size.x
	grid_height = used_rect.size.y

	_tile_types.clear()

	for cell in stage_layout.get_used_cells():
		var atlas_coords := stage_layout.get_cell_atlas_coords(cell)

		match atlas_coords:
			ATLAS_OPEN:
				_tile_types[cell] = TileType.OPEN

			ATLAS_HOLE:
				_tile_types[cell] = TileType.HOLE

			ATLAS_WALL:
				_tile_types[cell] = TileType.WALL

			_:
				_tile_types[cell] = TileType.UNKNOWN
				push_warning(
					"StageGrid: Unknown tile at " + str(cell)
				)


# Returns the type of a tile at the specified grid coordinate.
func get_tile_type(cell: Vector2i) -> int:
	return _tile_types.get(cell, TileType.UNKNOWN)


# Checks whether a grid coordinate is inside the stage.
func is_inside_grid(cell: Vector2i) -> bool:
	return _tile_types.has(cell)


# Checks whether a tank can occupy a tile.
func is_tank_cell_passable(cell: Vector2i) -> bool:
	return get_tile_type(cell) == TileType.OPEN


# Checks whether a projectile can travel through a tile.
func is_projectile_cell_passable(cell: Vector2i) -> bool:
	var tile_type := get_tile_type(cell)

	return (
		tile_type == TileType.OPEN
		or tile_type == TileType.HOLE
	)


# Converts a world position into a grid coordinate.
func world_to_cell(world_position: Vector2) -> Vector2i:
	var local_position := stage_layout.to_local(world_position)
	return stage_layout.local_to_map(local_position)


# Converts a grid coordinate into a world position.
func cell_to_world(cell: Vector2i) -> Vector2:
	var local_position := stage_layout.map_to_local(cell)
	return stage_layout.to_global(local_position)


# Returns the dimensions of the stage.
func get_grid_size() -> Vector2i:
	return Vector2i(grid_width, grid_height)


# Returns all occupied grid coordinates.
func get_all_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []

	for cell in _tile_types:
		cells.append(cell)

	return cells
