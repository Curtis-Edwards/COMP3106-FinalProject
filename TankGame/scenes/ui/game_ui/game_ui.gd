extends Control
class_name GameUI
"""
game_ui.gd

The script for the GameUI scene, the ui for in-between rounds
"""

@onready var main_label: Label = $MainLabel

@onready var score_label: Label = $ScoreLabel



@onready var begin_round_btn: Button = $BeginRoundBtn
@onready var next_round_btn: Button = $NextRoundBtn
@onready var game_results_ui_btn: Button = $GameResultsBtn

func _ready() -> void:
	hide()

func game_ui_start_round() -> void:
	main_label.text = "First to " + str(GameManager.game_world.points_to_win_game) + " points wins!"
	main_label.add_theme_color_override(
		"font_color", Color(1.0, 1.0, 1.0, 1.0)
	)
	
	update_begin_round_btn(
		GameManager.game_world.current_round
	)
	
	update_score_label()
	
	begin_round_btn.show()
	game_results_ui_btn.hide()
	next_round_btn.hide()
	show()

func game_ui_end_round(destroyed_tank: Tank) -> void:
	if destroyed_tank == GameManager.game_world.enemy_tank:
		main_label.text = "Player wins round " + str(
			GameManager.game_world.current_round
		) + "!"
		main_label.add_theme_color_override(
			"font_color", Color("80b2ff")
		)
	else:
		main_label.text = "Enemy wins round " + str(
			GameManager.game_world.current_round
		) + "!"
		main_label.add_theme_color_override(
			"font_color", Color("ff8080")
		)
	
	update_score_label()
	
	if GameManager.game_world.is_game_over():
		game_results_ui_btn.show()
		next_round_btn.hide()
	else:
		game_results_ui_btn.hide()
		next_round_btn.show()
		
	begin_round_btn.hide()
	show()


func update_begin_round_btn(round_num: int) -> void:
	begin_round_btn.text = "Begin Round\n" + str(round_num)

func update_score_label() -> void:
	score_label.text = (
		str(GameManager.game_world.player_score) +
		" - " +
		str(GameManager.game_world.enemy_score)
	)
	
	if GameManager.game_world.player_score == GameManager.game_world.enemy_score:
		score_label.add_theme_color_override(
			"font_color", Color(1.0, 1.0, 1.0, 1.0)
		)
	elif GameManager.game_world.player_score > GameManager.game_world.enemy_score:
		score_label.add_theme_color_override(
			"font_color", Color("80b2ff")
		)
	else:
		score_label.add_theme_color_override(
			"font_color", Color("ff8080")
		)

func _on_begin_round_btn_pressed() -> void:
	GameManager.game_world.start_round()
	hide()

func _on_next_round_btn_pressed() -> void:
	GameManager.game_world.setup_new_round()
	game_ui_start_round()

func _on_game_results_btn_pressed() -> void:
	hide()
	GameManager.ui.game_results_ui.display_results()
