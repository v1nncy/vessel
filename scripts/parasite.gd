extends CharacterBody2D

@export var speed: float = 100.0
@export var contact_range: float = 26.0
@export var release_distance: float = 24.0

# The host we are currently controlling (null = we are the parasite)
var host: CharacterBody2D = null

@onready var body_shape: CollisionShape2D = $CollisionShape2D
@onready var camera: Camera2D = $Camera2D

func _ready() -> void:
	# Creates the "possess" action on the E key
	if not InputMap.has_action("possess"):
		InputMap.add_action("possess")
		var key := InputEventKey.new()
		key.physical_keycode = KEY_E
		InputMap.action_add_event("possess", key)

func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("possess"):
		if host == null:
			_enter_host(get_nearby_host())
		else:
			_leave_host()
	
	# While inside a host, the host does the moving
	if host != null:
		return
	
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * speed
	move_and_slide()

# The closest host we are touching, or null
func get_nearby_host() -> CharacterBody2D:
	if host != null:
		return null
	var nearest: CharacterBody2D = null
	var nearest_distance := contact_range
	for candidate in get_tree().get_nodes_in_group("hosts"):
		var distance := global_position.distance_to(candidate.get_body_center())
		if distance <= nearest_distance:
			nearest = candidate
			nearest_distance = distance
	return nearest

# The body the player is currently "inside" (the parasite or its host)
func get_player_body() -> Node2D:
	return host if host != null else self

func _enter_host(target: CharacterBody2D) -> void:
	if target == null:
		return
	host = target
	host.possess()
	hide()
	body_shape.set_deferred("disabled", true)
	camera.reparent(host, false)
	camera.position = Vector2.ZERO

func _leave_host() -> void:
	var center: Vector2 = host.get_body_center()
	
	# Try each side until there is a spot that isn't inside a wall
	for offset in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN, Vector2.UP]:
		var spot: Vector2 = center + offset * release_distance
		if _is_free(spot):
			global_position = spot
			host.release()
			host = null
			show()
			body_shape.set_deferred("disabled", false)
			camera.reparent(self, false)
			camera.position = Vector2.ZERO
			return

func _is_free(spot: Vector2) -> bool:
	# Never pop out on the far side of a wall
	var ray := PhysicsRayQueryParameters2D.create(
		host.get_body_center(), spot, collision_mask, [get_rid(), host.get_rid()])
	if not get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
		return false
	
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = body_shape.shape
	query.transform = Transform2D(0.0, spot)
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()
