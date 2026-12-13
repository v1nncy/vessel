extends Control

var time = 0.0

func _process(delta):
	time += delta
	$LoadingBar.value = time * 33
	$LoadingText.texture.region.position.y = 675 + int(time * 3) % 4 * 155

	if time >= 3:
		get_tree().change_scene_to_file("res://scenes/laboratory.tscn")
