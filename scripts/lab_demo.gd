extends Node2D

# Demo controller for the laboratory:
# collisions, sweeping camera, suspicion meter, objectives, popups,
# keycard door and the win / lose screens.

## Suspicion gained per second while inside the camera's cone
@export var parasite_suspicion_rate: float = 35.0
@export var host_suspicion_rate: float = 0.0   # a host doing his job looks normal
## Suspicion lost per second while unseen
@export var cooldown_rate: float = 12.0
## The camera swings this many degrees to each side
@export var sweep_degrees: float = 28.0
## How fast the camera swings (bigger = faster)
@export var sweep_speed: float = 0.6
## Draws the collision boxes in red so you can check them
@export var show_collisions: bool = false

const DOOR_ZONE := Rect2(285, 88, 70, 30)
const NO_CONE_MAP := "res://assets/bg for scenes/lab_room1_nocone.png"
const FONT_SIZE := 8

const STEPS := [
	"Get close to the scientist",
	"Press E to take him over",
	"Use his keycard: reach the top door"
]

var suspicion: float = 0.0
var finished: bool = false
var sweep_time: float = 0.0
var was_possessed: bool = false
var told_cone: bool = false
var told_normal: bool = false

var step_done: Array[bool] = [false, false, false]
var step_labels: Array[Label] = []

var transient_text: String = ""
var transient_time: float = 0.0
var transient_target: Node2D = null

@onready var parasite = $parasite
@onready var camera_cone: Area2D = $CameraCone

var bar_fill: ColorRect
var bar_label: Label
var popup: Label

func _ready() -> void:
	_use_clean_map_if_present()
	_add_collisions()
	_setup_cone_visual()
	_add_hud()
	_add_popup()

func _physics_process(delta: float) -> void:
	if finished:
		if Input.is_physical_key_pressed(KEY_R):
			get_tree().reload_current_scene()
		return
	
	_sweep_camera(delta)
	_track_possession()
	_update_suspicion(delta)
	_update_door()
	_update_objectives()
	_update_popup(delta)

# ---------- moving camera ----------

func _sweep_camera(delta: float) -> void:
	sweep_time += delta
	camera_cone.rotation = sin(sweep_time * sweep_speed) * deg_to_rad(sweep_degrees)

func _setup_cone_visual() -> void:
	var points: PackedVector2Array = $CameraCone/CollisionPolygon2D.polygon
	
	var fill := Polygon2D.new()
	fill.polygon = points
	fill.color = Color(1.0, 0.9, 0.2, 0.22)
	camera_cone.add_child(fill)
	
	var edge := Line2D.new()
	var closed := points.duplicate()
	closed.append(points[0])
	edge.points = closed
	edge.width = 1.0
	edge.default_color = Color(1.0, 0.9, 0.3, 0.7)
	camera_cone.add_child(edge)

# The map picture has a yellow cone painted in. If a copy without it
# is in the folder, use that one so only the moving cone shows.
func _use_clean_map_if_present() -> void:
	var texture: Texture2D = null
	if ResourceLoader.exists(NO_CONE_MAP):
		texture = load(NO_CONE_MAP)
	elif FileAccess.file_exists(NO_CONE_MAP):
		texture = ImageTexture.create_from_image(Image.load_from_file(NO_CONE_MAP))
	if texture != null:
		$LabRoom/LabRoom1.texture = texture

# ---------- suspicion ----------

func _update_suspicion(delta: float) -> void:
	var body: Node2D = parasite.get_player_body()
	var seen := camera_cone.overlaps_body(body)
	var as_parasite: bool = parasite.host == null
	
	if seen:
		if as_parasite:
			suspicion += parasite_suspicion_rate * delta
			if not told_cone:
				told_cone = true
				_show_popup("The camera sees you!\nGet out of the cone", body, 3.0)
		else:
			suspicion += host_suspicion_rate * delta
			if host_suspicion_rate == 0.0:
				suspicion -= cooldown_rate * delta
			if not told_normal:
				told_normal = true
				_show_popup("Nobody minds a scientist.\nThe camera ignores him", body, 3.0)
	else:
		suspicion -= cooldown_rate * delta
	
	suspicion = clamp(suspicion, 0.0, 100.0)
	bar_fill.size.x = 128.0 * suspicion / 100.0
	bar_fill.color = Color(0.3, 0.9, 0.3).lerp(Color(0.95, 0.15, 0.1), suspicion / 100.0)
	bar_label.text = "SUSPICION  %d%%" % int(suspicion)
	
	if suspicion >= 100.0:
		_end_game("CAUGHT!", "The camera spotted the parasite.\n\nPress R to try again")

# ---------- keycard door ----------

func _player_at_door() -> bool:
	return DOOR_ZONE.has_point(parasite.get_player_body().global_position)

func _update_door() -> void:
	if not _player_at_door():
		return
	var host = parasite.host
	if host != null and host.has_keycard:
		step_done[2] = true
		_end_game("YOU ESCAPED!", "The scientist's keycard opened the door.\n\nPress R to play again")
	elif host == null:
		_show_popup("Locked: keycard required", parasite, 0.25)

# ---------- objectives ----------

func _track_possession() -> void:
	var now: bool = parasite.host != null
	if now and not was_possessed:
		_show_popup("%s's keycard acquired!\n[E] to leave host" % parasite.host.role_name, parasite.host, 3.0)
	was_possessed = now

func _update_objectives() -> void:
	if parasite.host != null:
		step_done[0] = true
		step_done[1] = true
	elif parasite.get_nearby_host() != null:
		step_done[0] = true
	
	var current := step_done.find(false)
	for i in STEPS.size():
		var label := step_labels[i]
		if step_done[i]:
			label.text = "[x] " + STEPS[i]
			label.add_theme_color_override("font_color", Color(0.5, 0.9, 0.5))
		elif i == current:
			label.text = "[ ] " + STEPS[i]
			label.add_theme_color_override("font_color", Color(1, 1, 1))
		else:
			label.text = "[ ] " + STEPS[i]
			label.add_theme_color_override("font_color", Color(0.55, 0.55, 0.62))

# ---------- popup above a character's head ----------

func _show_popup(text: String, target: Node2D, seconds: float) -> void:
	transient_text = text
	transient_target = target
	transient_time = seconds

func _update_popup(delta: float) -> void:
	transient_time -= delta
	var target: Node2D = null
	var text := ""
	
	if transient_time > 0.0:
		target = transient_target
		text = transient_text
	elif parasite.host == null:
		var nearby = parasite.get_nearby_host()
		if nearby != null:
			target = nearby
			text = "Press [E] to take over"
	
	if target == null or not is_instance_valid(target):
		popup.hide()
		return
	
	popup.text = text
	popup.reset_size()
	popup.position = target.global_position + Vector2(-popup.size.x / 2.0, -22.0 - popup.size.y)
	popup.show()

func _add_popup() -> void:
	popup = Label.new()
	popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup.z_index = 50
	popup.add_theme_font_size_override("font_size", FONT_SIZE)
	popup.add_theme_color_override("font_outline_color", Color.BLACK)
	popup.add_theme_constant_override("outline_size", 2)
	popup.add_theme_stylebox_override("normal", _box(Color(0.05, 0.05, 0.1, 0.8), 3))
	popup.hide()
	add_child(popup)

# ---------- win / lose ----------

func _end_game(title: String, text: String) -> void:
	finished = true
	# Freeze the characters
	parasite.set_physics_process(false)
	for host in get_tree().get_nodes_in_group("hosts"):
		host.set_physics_process(false)
	popup.hide()
	
	var layer := CanvasLayer.new()
	add_child(layer)
	
	var background := ColorRect.new()
	background.color = Color(0, 0, 0, 0.8)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(background)
	
	var label := Label.new()
	label.text = title + "\n\n" + text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.add_theme_font_size_override("font_size", 16)
	layer.add_child(label)

# ---------- HUD (left column) ----------
# Everything is stacked in one column, so a health bar can be
# added between the suspicion meter and the objectives later.

func _add_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	
	var column := VBoxContainer.new()
	column.position = Vector2(6, 6)
	column.add_theme_constant_override("separation", 3)
	layer.add_child(column)
	
	# Suspicion meter
	bar_label = _small_label("SUSPICION  0%", Color(1, 1, 1))
	column.add_child(bar_label)
	var bar_back := ColorRect.new()
	bar_back.custom_minimum_size = Vector2(130, 7)
	bar_back.color = Color(0, 0, 0, 0.7)
	column.add_child(bar_back)
	bar_fill = ColorRect.new()
	bar_fill.position = Vector2(1, 1)
	bar_fill.size = Vector2(0, 5)
	bar_back.add_child(bar_fill)
	
	# (health bar goes here later)
	
	# Objectives
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 4)
	column.add_child(spacer)
	
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(150, 0)
	panel.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0.55), 4))
	column.add_child(panel)
	
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	panel.add_child(list)
	
	list.add_child(_small_label("OBJECTIVES", Color(0.9, 0.8, 0.4)))
	for step in STEPS:
		var label := _small_label(step, Color(1, 1, 1))
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(142, 0)
		list.add_child(label)
		step_labels.append(label)
	
	var warning := _small_label("! Stay out of the camera's view", Color(1.0, 0.6, 0.25))
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warning.custom_minimum_size = Vector2(142, 0)
	list.add_child(warning)

func _small_label(text: String, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	return label

func _box(colour: Color, margin: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = colour
	box.set_corner_radius_all(2)
	box.set_content_margin_all(margin)
	return box

# ---------- collisions for the furniture in the map picture ----------

func _add_collisions() -> void:
	for rect in [
		Rect2(79, 90, 63, 40),    # crates
		Rect2(92, 114, 20, 34),   # blue barrel
		Rect2(144, 90, 36, 31),   # purple barrels
		Rect2(185, 90, 43, 26),   # lockers
		Rect2(102, 222, 77, 48),  # desk and computer
		Rect2(124, 262, 22, 20),  # chair
		Rect2(190, 212, 44, 58),  # server racks
		Rect2(397, 170, 67, 38),  # table
		Rect2(542, 125, 26, 63),  # top green tank
		Rect2(542, 210, 26, 60)   # bottom green tank
	]:
		_add_block(rect)

func _add_block(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	body.position = rect.get_center()
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	body.add_child(shape)
	
	if show_collisions:
		var half := rect.size / 2.0
		var visual := Polygon2D.new()
		visual.polygon = PackedVector2Array([
			-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)
		])
		visual.color = Color(1, 0, 0, 0.35)
		body.add_child(visual)
	
	add_child(body)
