extends Camera3D
## Looks down at the player from a fixed angle. Zoom with the mouse wheel.

@export var angle_down := 40.0  ## Degrees. Higher = looks more from above.
@export var angle_around := 45.0
@export_group("Zoom")
@export var zoom_default := 5.5  ## Metres of the room that fit on screen, top to bottom.
@export var zoom_closest := 2.8
@export var zoom_farthest := 7.5
@export var zoom_step := 0.6

@onready var player: Node3D = get_tree().get_first_node_in_group("player")
@onready var retro_look: CanvasLayer = get_tree().get_first_node_in_group("retro_look")
@onready var focus := player.global_position + Vector3.UP * 0.9
@onready var zoom := zoom_default


func _ready() -> void:
	projection = PROJECTION_ORTHOGONAL
	rotation_degrees = Vector3(-angle_down, angle_around, 0)
	size = zoom_default
	follow(1.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = maxf(zoom - zoom_step, zoom_closest)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = minf(zoom + zoom_step, zoom_farthest)


func _process(delta: float) -> void:
	size = lerpf(size, zoom, 1.0 - exp(-10.0 * delta))
	if absf(size - zoom) < 0.005:
		size = zoom
	follow(1.0 - exp(-6.0 * delta))


func follow(amount: float) -> void:
	var goal := player.global_position + Vector3.UP * 0.9
	if player.talking_to:
		# Show both people, a bit higher up so the dialogue box doesn't cover them.
		goal = goal.lerp(player.talking_to.global_position + Vector3.UP * 0.9, 0.5) - basis.y * size * 0.2
	focus = focus.lerp(goal, amount)

	# Move in whole retro pixels, so the picture doesn't shimmer.
	var pixel: float = size / retro_look.pixel_rows()
	var across := roundf(focus.dot(basis.x) / pixel)
	var up := roundf(focus.dot(basis.y) / pixel)
	position = basis.x * across * pixel + basis.y * up * pixel + basis.z * (focus.dot(basis.z) + 20.0)
	retro_look.set_scroll(Vector2(across, -up))
