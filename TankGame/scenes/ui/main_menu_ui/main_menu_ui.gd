extends Control
class_name MainMenuUI
"""
main_menu_ui.gd

The script for the MainMenuUI scene.
"""

func _ready() -> void:
	show()

func _on_start_game_easy_btn_pressed() -> void:
	GameManager.game_world.start_new_game(
		GameManager.main_scene.points_to_win,
		false
	)
	GameManager.game_world.setup_new_round()
	GameManager.ui.game_ui.game_ui_start_round()
	hide()


func _on_start_game_hard_btn_pressed() -> void:
	GameManager.game_world.start_new_game(
		GameManager.main_scene.points_to_win,
		true
	)
	GameManager.game_world.setup_new_round()
	GameManager.ui.game_ui.game_ui_start_round()
	hide()



func _on_quit_btn_pressed() -> void:
	get_tree().quit()
