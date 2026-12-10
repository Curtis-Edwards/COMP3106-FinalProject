extends RefCounted
class_name RoundData
"""
round_data.gd

Responsable for round data storage.
"""

var round_number: int
var player_score: int
var enemy_score: int
var player_won_round: bool
var round_time_seconds: float

var player_shots_fired: int = 0
var player_successful_hits: int = 0

var enemy_shots_fired: int = 0
var enemy_successful_hits: int = 0

var player_movement_distance: float = 0.0
var enemy_movement_distance: float = 0.0

var enemy_strategy_attempts: Dictionary[String, int] = {
	"DIRECT": 0,
	"RICOCHET": 0,
	"ZONING": 0
}

var enemy_strategy_hits: Dictionary = {
	"DIRECT": 0,
	"RICOCHET": 0,
	"ZONING": 0
}

# Player movement history for the Markov model.
var player_movement_samples: Array[Dictionary] = []

# Enemy movement history for adaptive movement learning.
var enemy_movement_samples: Array[Dictionary] = []


func get_player_accuracy() -> float:
	if player_shots_fired == 0:
		return 0.0

	return float(player_successful_hits) / player_shots_fired


func get_enemy_accuracy() -> float:
	if enemy_shots_fired == 0:
		return 0.0

	return float(enemy_successful_hits) / enemy_shots_fired

func get_score_difference() -> int:
	return player_score - enemy_score

func get_as_dict() -> Dictionary:
	return {
		"Round Number": round_number,
		"Player Score": player_score,
		"Enemy Score": enemy_score,
		"Score Difference": get_score_difference(),
		"Player Accuracy": get_player_accuracy(),
		"Enemy Accuracy": get_enemy_accuracy(),
		
		"Player Move Distance": player_movement_distance,
		"Enemy Move Distance": enemy_movement_distance,
		"Enemy Direct Attempts": enemy_strategy_attempts["DIRECT"],
		"Enemy Ricochet Attempts": enemy_strategy_attempts["RICOCHET"],
		"Enemy Zoning Attempts": enemy_strategy_attempts["ZONING"],
		"Enemy Direct Hits": enemy_strategy_hits["DIRECT"],
		"Enemy Ricochet Hits": enemy_strategy_hits["RICOCHET"],
		"Enemy Zoning Hits": enemy_strategy_hits["ZONING"],
		
		"Round Time Seconds": round_time_seconds,
		"Player Won Round": player_won_round,
	}
