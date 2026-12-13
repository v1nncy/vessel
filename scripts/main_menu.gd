extends Control

func _ready():
	$NewGame.pressed.connect(new_game)
	$Settings.pressed.connect(OS.alert.bind("Coming Soon"))
	$Credits.pressed.connect(OS.alert.bind("Voyager"))
	$Quit.pressed.connect(get_tree().quit)

func new_game():
	get_tree().change_scene_to_file("res://scenes/loading.tscn")
