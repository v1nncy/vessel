extends CharacterBody2D

@export var speed: float = 40.0
@export var controlled_speed: float = 70.0
@export var patrol_distance: float = 80.0
@export var daze_time: float = 3.0
@export var has_keycard: bool = true
@export var role_name: String = "Scientist"

var direction: float = 1.0
var walked: float = 0.0
var possessed: bool = false
var daze_left: float = 0.0

func _ready() -> void:
	add_to_group("hosts")

func _physics_process(delta: float) -> void:
	if possessed:
		var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		velocity = input * controlled_speed
		move_and_slide()
		return
	
	# Stand still while recovering from the parasite
	if daze_left > 0.0:
		daze_left -= delta
		if daze_left <= 0.0:
			modulate = Color.WHITE
		return
	
	velocity = Vector2(direction * speed, 0.0)
	move_and_slide()
	walked += speed * delta
	
	# Turn around at the end of the patrol or when hitting something
	var blocked := is_on_wall() and get_wall_normal().x * direction < 0.0
	if walked >= patrol_distance or blocked:
		direction = -direction
		walked = 0.0

func possess() -> void:
	possessed = true
	daze_left = 0.0
	modulate = Color(0.6, 1.0, 0.6)

func release() -> void:
	possessed = false
	velocity = Vector2.ZERO
	daze_left = daze_time
	walked = 0.0
	modulate = Color(0.6, 0.6, 0.6)

func get_body_center() -> Vector2:
	return $CollisionShape2D.global_position
