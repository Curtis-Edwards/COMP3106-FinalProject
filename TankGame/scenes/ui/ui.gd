extends CanvasLayer
class_name UI

@onready var main_menu_ui: MainMenuUI = $MainMenuUI
@onready var game_ui: GameUI = $GameUI
@onready var game_results_ui: GameResultsUI = $GameResultsUI

func _ready() -> void:
	GameManager.ui = self
