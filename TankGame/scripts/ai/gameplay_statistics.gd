extends Node
class_name GameplayStatistics
"""
gameplay_statistics.gd

Responsable for round data collection.
"""

const SAMPLE_INTERVAL: float = 0.2

var player_tank: PlayerTank
var enemy_tank: EnemyTank

var current_round_data: RoundData

var sample_timer: float = 0.0
var round_elapsed: float = 0.0


func initialize(game_world: GameWorld) -> void:
	player_tank = game_world.player_tank
	enemy_tank = game_world.enemy_tank

	# Connect to player events.
	player_tank.shot_fired.connect(_on_shot_fired)
	player_tank.successful_hit.connect(_on_successful_hit)
	player_tank.movement_recorded.connect(_on_movement_recorded)

	# Connect to enemy events.
	enemy_tank.shot_fired.connect(_on_shot_fired)
	enemy_tank.successful_hit.connect(_on_successful_hit)
	enemy_tank.movement_recorded.connect(_on_movement_recorded)


func start_round(round_number: int) -> void:
	current_round_data = RoundData.new()
	current_round_data.round_number = round_number

	sample_timer = 0.0
	round_elapsed = 0.0


func _process(delta: float) -> void:
	if current_round_data == null:
		return

	round_elapsed += delta
	sample_timer += delta

	while sample_timer >= SAMPLE_INTERVAL:
		sample_timer -= SAMPLE_INTERVAL

		record_player_movement()
		record_enemy_movement()


func record_player_movement() -> void:
	var velocity: Vector2 = player_tank.velocity

	var movement_state: String = get_movement_state(velocity)

	current_round_data.player_movement_samples.append({
		"time": round_elapsed,
		"position": player_tank.global_position,
		"enemy_position": enemy_tank.global_position,
		"velocity": velocity,
		"state": movement_state
	})

func record_enemy_movement() -> void:

	var enemy_position: Vector2 = enemy_tank.global_position
	var enemy_velocity: Vector2 = enemy_tank.velocity

	var player_position: Vector2 = player_tank.global_position
	var player_velocity: Vector2 = player_tank.velocity

	# Use the existing player prediction system.
	var predicted_player_position: Vector2 = (
		enemy_tank.predict_player_position(player_tank)
	)

	# Capture incoming player missiles.
	var player_data: Dictionary = player_tank.get_tank_data()

	var player_missiles: Array = player_data.get(
		"missiles",
		[]
	)

	# Store only the missile information needed for evaluation.
	var missile_samples: Array[Dictionary] = []

	for missile in player_missiles:

		if not missile is Dictionary:
			continue

		if (
			not missile.has("position")
			or not missile.has("velocity")
		):
			continue

		missile_samples.append({
			"position": missile["position"],
			"velocity": missile["velocity"]
		})

	current_round_data.enemy_movement_samples.append({
		"time": round_elapsed,

		"position": enemy_position,
		"velocity": enemy_velocity,

		"player_position": player_position,
		"player_velocity": player_velocity,

		"predicted_player_position": predicted_player_position,

		"state": get_movement_state(enemy_velocity),

		"missiles": missile_samples
	})

func get_movement_state(velocity: Vector2) -> String:
	if velocity.length() < 10.0:
		return "STATIONARY"

	var angle := wrapf(velocity.angle(), 0.0, TAU)
	var direction := int(round(angle / (PI / 4.0))) % 8

	var directions: Array[String] = [
		"RIGHT",
		"DOWN_RIGHT",
		"DOWN",
		"DOWN_LEFT",
		"LEFT",
		"UP_LEFT",
		"UP",
        "UP_RIGHT"
	]

	return directions[direction]


func _on_shot_fired(tank: Tank, strategy: String) -> void:
	if current_round_data == null:
		return

	if tank == player_tank:
		current_round_data.player_shots_fired += 1

	elif tank == enemy_tank:
		current_round_data.enemy_shots_fired += 1

		if current_round_data.enemy_strategy_attempts.has(strategy):
			current_round_data.enemy_strategy_attempts[strategy] += 1


func _on_successful_hit(tank: Tank, strategy: String) -> void:
	if current_round_data == null:
		return

	if tank == player_tank:
		current_round_data.player_successful_hits += 1

	elif tank == enemy_tank:
		current_round_data.enemy_successful_hits += 1

		if current_round_data.enemy_strategy_hits.has(strategy):
			current_round_data.enemy_strategy_hits[strategy] += 1


func _on_movement_recorded(tank: Tank, distance: float) -> void:
	if current_round_data == null:
		return

	if tank == player_tank:
		current_round_data.player_movement_distance += distance
	elif tank == enemy_tank:
		current_round_data.enemy_movement_distance += distance


func finish_round(
	player_won: bool,
	round_duration: float
) -> RoundData:

	current_round_data.player_won_round = player_won
	current_round_data.round_time_seconds = round_duration
	current_round_data.player_score = GameManager.game_world.player_score
	current_round_data.enemy_score = GameManager.game_world.enemy_score

	var completed_data := current_round_data
	current_round_data = null

	return completed_data


func get_prediction_steps(time_horizon: float) -> int:
	return int(ceil(time_horizon / SAMPLE_INTERVAL))
