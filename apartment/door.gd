extends Node3D
## A door that swings open when the player clicks it. It's solid until then.

@export var walk_spot := Vector3(0, 0, 0.7)  ## Where to stand to open it.
@export var open_angle := 100.0
@export var open_time := 0.6  ## Seconds.

var is_open := false


## Called when the player has walked over to it.
func use() -> void:
	is_open = true
	remove_from_group("clickable")  # It stays open.
	create_tween().tween_property($Hinge, "rotation_degrees:y", open_angle, open_time)
	$Body.free()  # Nothing in the way now, so people can walk through.
	get_tree().call_group("walkable_area", "update")
