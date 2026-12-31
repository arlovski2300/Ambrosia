extends Node3D
## Hides tall furniture that would stand between us and the player, while they're in some places.

@export var things: Array[NodePath] = []
@export var places: Array[Rect2] = []  ## x, z, width, depth.

@onready var player: Node3D = get_tree().get_first_node_in_group("player")

var is_hiding := false


func _process(_delta: float) -> void:
	var spot := Vector2(player.global_position.x, player.global_position.z)
	var hiding := places.any(func(place: Rect2) -> bool: return place.has_point(spot))
	if hiding == is_hiding:
		return
	is_hiding = hiding
	for path in things:
		var thing: Node3D = get_node(path)
		thing.visible = not hiding
		if thing is StaticBody3D:  # Clicks go straight through these.
			if hiding:
				thing.add_to_group("cutaway")
			else:
				thing.remove_from_group("cutaway")
