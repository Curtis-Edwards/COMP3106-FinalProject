extends Node2D
class_name Stage

@onready var outer_wall: StaticBody2D = $OuterWall
@onready var player_spawn_point: Marker2D = $PlayerSpawnPoint
@onready var enemy_spawn_point: Marker2D = $EnemySpawnPoint

@onready var stage_layout: TileMapLayer = $StageLayout

var stage_grid: StageGrid

const GRID_WIDTH: int = 16
const GRID_HEIGHT: int = 9

enum TileType {
	OPEN,
	HOLE,
	WALL
}

func _ready() -> void:
	show()
	stage_grid = StageGrid.new(stage_layout)
#
#func get_stage_grid() -> Array:
	#var grid: Array = []
	#
	#for y in range(GRID_HEIGHT):
		#var row: Array = []
		#
		#for x in range(GRID_WIDTH):
			#var cell := Vector2i(x, y)
			#var atlas := stage_layout.get_cell_atlas_coords(cell)
			#
			#match atlas:
				#Vector2i(0, 0):
					#row.append(TileType.OPEN)
				#Vector2i(0, 1):
					#row.append(TileType.HOLE)
				#Vector2i(0, 2):
					#row.append(TileType.WALL)
				#_:
					#push_warning("Unknown tile at: " + str(cell))
					#row.append(TileType.WALL)
		#
		#grid.append(row)
	#
	#return grid
#
#func is_tank_passable(cell: Vector2i) -> bool:
	#if cell.x < 0 or cell.x >= GRID_WIDTH:
		#return false
	#
	#if cell.y < 0 or cell.y >= GRID_HEIGHT:
		#return false
	#
	#return get_stage_grid()[cell.y][cell.x] == TileType.OPEN
#
#
#func is_projectile_passable(cell: Vector2i) -> bool:
	#if cell.x < 0 or cell.x >= GRID_WIDTH:
		#return false
#
	#if cell.y < 0 or cell.y >= GRID_HEIGHT:
		#return false
#
	#return get_stage_grid()[cell.y][cell.x] != TileType.WALL



func get_player_spawn_pos() -> Vector2:
	return player_spawn_point.position

func get_enemy_spawn_pos() -> Vector2:
	return enemy_spawn_point.position
