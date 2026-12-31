extends Node3D
## Part of floor 1 that stays dark until one of its doors is open, or the player is in it.

@export var doors: Array[NodePath] = []
@export var areas: Array[Rect2] = []  ## Where it is on the floor: x, z, width, depth.

@onready var player: Node3D = get_tree().get_first_node_in_group("player")


func _ready() -> void:
	visible = is_found()


func _process(_delta: float) -> void:
	if not visible and is_found():
		show()


func is_found() -> bool:
	for path in doors:
		if get_node(path).is_open:
			return true
	for area in areas:
		if area.has_point(Vector2(player.global_position.x, player.global_position.z)):
			return true
	return false
