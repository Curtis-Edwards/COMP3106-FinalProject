extends Node2D
class_name GameWorld
"""
game_world.gd

Responsable for the core game logic:
setting up and starting  rounds,
ending rounds and recording round data,
"""

@onready var current_stage: Node2D = $CurrentStage

@onready var player_tank: PlayerTank = $PlayerTank
@onready var enemy_tank: EnemyTank = $EnemyTank
@onready var round_stop_watch: StopWatch = $StopWatch

@onready var gameplay_statistics: GameplayStatistics = $GameplayStatistics

var player_behaviour_analyzer: PlayerBehaviourAnalyzer = (
	PlayerBehaviourAnalyzer.new()
)


var stage_list: Array[PackedScene] = [
	preload("res://scenes/stages/stage_01.tscn"),
	preload("res://scenes/stages/stage_02.tscn"),
	preload("res://scenes/stages/stage_03.tscn"),
	preload("res://scenes/stages/stage_04.tscn"),
	preload("res://scenes/stages/stage_05.tscn"),
	preload("res://scenes/stages/stage_06.tscn"),
	preload("res://scenes/stages/stage_07.tscn"),
	preload("res://scenes/stages/stage_08.tscn"),
	preload("res://scenes/stages/stage_09.tscn"),
	preload("res://scenes/stages/stage_10.tscn"),
	preload("res://scenes/stages/stage_11.tscn"),
	preload("res://scenes/stages/stage_12.tscn"),
]

var ENABLE_ADAPTIVE_LEARNING: bool = false

var points_to_win_game: int = 1
var rounds_data: Array[RoundData] = []

var current_round: int = 0
var player_score: int = 0
var enemy_score: int = 0


func _ready() -> void:
	GameManager.game_world = self
	gameplay_statistics.initialize(self)

# Game Functions
func start_new_game(set_points_to_win: int, adaptive_toggle: bool) -> void:
	ENABLE_ADAPTIVE_LEARNING = adaptive_toggle
	enemy_tank.adaptive_decision_maker.reset()
	round_stop_watch.reset()
	player_behaviour_analyzer.reset()
	enemy_tank.movement_model.reset_model()
	rounds_data = []
	
	points_to_win_game = set_points_to_win
	current_round = 0
	player_score = 0
	enemy_score = 0


# Stage Functions
func get_cur_stage() -> Stage:
	return current_stage.get_child(0) as Stage

func change_cur_stage(stage_scene: PackedScene) -> void:
	for i in range(current_stage.get_child_count() - 1, -1, -1):
		current_stage.get_child(i).free()
	
	var stage: Stage = stage_scene.instantiate()
	current_stage.add_child(stage)

# Round Functions
func setup_new_round() -> void:
	round_stop_watch.reset()
	current_round += 1
	
	
	change_cur_stage(
		stage_list[randi_range(0, stage_list.size() - 1)]
	)
	
	player_tank.setup_tank(
		get_cur_stage().get_player_spawn_pos()
	)
	enemy_tank.setup_tank(
		get_cur_stage().get_enemy_spawn_pos()
	)

func start_round() -> void:
	gameplay_statistics.start_round(current_round)
	
	round_stop_watch.start()
	player_tank.start_tank()
	enemy_tank.start_tank()

func end_round(destroyed_tank: Tank) -> void:
	round_stop_watch.stop()
	
	player_tank.destroy_all_missiles()
	player_tank.cur_tank_state = Tank.TankState.INACTIVE
	enemy_tank.destroy_all_missiles()
	enemy_tank.cur_tank_state = Tank.TankState.INACTIVE
	
	if destroyed_tank == enemy_tank:
		player_score += 1
	else:
		enemy_score += 1
	
	var round_data: RoundData = gameplay_statistics.finish_round(
		destroyed_tank == enemy_tank,
		round_stop_watch.get_seconds()
	)

	rounds_data.append(round_data)
	
	if ENABLE_ADAPTIVE_LEARNING:
	
		# Analyze the player's behaviour.
		@warning_ignore("unused_variable")
		var behaviour_profile: Dictionary = (
			player_behaviour_analyzer.analyze_round(round_data)
		)
		
		# Update the effectiveness estimates of shooting strategies.
		var strategy_attempts: Dictionary = round_data.enemy_strategy_attempts
		var strategy_hits: Dictionary = round_data.enemy_strategy_hits

		for strategy in strategy_attempts:

			var attempts: int = strategy_attempts[strategy]

			# Do not learn from strategies that were never attempted.
			if attempts == 0:
				continue

			var hits: int = strategy_hits[strategy]

			var reward: float = float(hits) / float(attempts)

			enemy_tank.adaptive_decision_maker.record_shooting_outcome(
				enemy_tank.current_player_context,
				strategy,
				reward
			)
		
		enemy_tank.learn_movement_behaviours(round_data)

	enemy_tank.movement_model.train_from_samples(
		round_data.player_movement_samples
	)
	
	GameManager.ui.game_ui.game_ui_end_round(destroyed_tank)


func is_game_over() -> bool:
	return max(player_score, enemy_score) >= points_to_win_game
