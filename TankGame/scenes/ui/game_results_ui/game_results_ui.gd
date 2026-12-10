extends Control
class_name GameResultsUI
"""
game_results_ui.gd

The script for the GameResultsUI scene.
"""

@onready var winner_label: Label = $WinnerLabel
@onready var score_label: Label = $ScoreLabel

func _ready() -> void:
	hide()

func display_results() -> void:
	if GameManager.game_world.player_score == GameManager.game_world.points_to_win_game:
		winner_label.text = "Winner: Player"
		winner_label.add_theme_color_override(
			"font_color", Color("80b2ff")
		)
		score_label.add_theme_color_override(
			"font_color", Color("80b2ff")
		)
	else:
		winner_label.text = "Winner: Enemy"
		winner_label.add_theme_color_override(
			"font_color", Color("ff8080")
		)
		score_label.add_theme_color_override(
			"font_color", Color("ff8080")
		)
	
	score_label.text = (
		str(GameManager.game_world.player_score) +
		" - " +
		str(GameManager.game_world.enemy_score)
	)
	
	show()


func _on_export_round_data_btn_pressed() -> void:
	print(OS.get_user_data_dir())
	var file = FileAccess.open("user://game_data.csv", FileAccess.WRITE)

	if file == null:
		return

	file.store_line(
		"Round Number," +
		"Player Score," +
		"Enemy Score," +
		"Score Difference," +
		"Player Accuracy," +
		"Enemy Accuracy," +
		
		"Player Move Distance," +
		"Enemy Move Distance," +
		"Enemy Direct Attempts," +
		"Enemy Ricochet Attempts," +
		"Enemy Zoning Attempts," +
		"Enemy Direct Hits," +
		"Enemy Ricochet Hits," +
		"Enemy Zoning Hits," +
		
		"Round Time Seconds," +
		"Player Won Round"
	)

	var game_data: Array[RoundData] = GameManager.game_world.rounds_data
	
	for data in game_data:
		var data_dict = data.get_as_dict()
		var row = [
			data_dict["Round Number"],
			data_dict["Player Score"],
			data_dict["Enemy Score"],
			data_dict["Score Difference"],
			data_dict["Player Accuracy"],
			data_dict["Enemy Accuracy"],
			
			data_dict["Player Move Distance"],
			data_dict["Enemy Move Distance"],
			data_dict["Enemy Direct Attempts"],
			data_dict["Enemy Ricochet Attempts"],
			data_dict["Enemy Zoning Attempts"],
			data_dict["Enemy Direct Hits"],
			data_dict["Enemy Ricochet Hits"],
			data_dict["Enemy Zoning Hits"],
			
			data_dict["Round Time Seconds"],
			data_dict["Player Won Round"],
		]

		file.store_line(",".join(row.map(func(value): return str(value))))

	file.close()

func _on_main_menu_btn_pressed() -> void:
	GameManager.ui.main_menu_ui.show()
	hide()
