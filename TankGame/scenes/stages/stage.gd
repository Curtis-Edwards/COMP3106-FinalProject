extends Node2D
class_name Stage
"""
stage.gd

Responsable for stage setup.
"""

@onready var outer_wall: StaticBody2D = $OuterWall
@onready var player_spawn_point: Marker2D = $PlayerSpawnPoint
@onready var enemy_spawn_point: Marker2D = $EnemySpawnPoint

@onready var stage_layout: TileMapLayer = $StageLayout

var stage_grid: StageGrid

func _ready() -> void:
	show()
	stage_grid = StageGrid.new(stage_layout)


func get_player_spawn_pos() -> Vector2:
	return player_spawn_point.position

func get_enemy_spawn_pos() -> Vector2:
	return enemy_spawn_point.position
