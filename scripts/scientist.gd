extends CharacterBody2D

@export var speed: float = 40.0
@export var patrol_distance: float = 80.0

var starting_position: Vector2
var moving_right: bool = true

func _ready() -> void:
	starting_position = position

func _physics_process(delta: float) -> void:
	if moving_right:
		velocity = Vector2.RIGHT * speed
	else:
		velocity = Vector2.LEFT * speed
	
	move_and_slide()
	
	if position.x >= starting_position.x + patrol_distance:
		moving_right = false
	
	if position.x <= starting_position.x:
		moving_right = true
