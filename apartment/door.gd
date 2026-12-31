extends Node3D
## A door that swings open when the player clicks it. It's solid until then.

@export var walk_spot := Vector3(0, 0, 0.7)  ## Where to stand to open it.
@export var open_angle := 100.0
@export var open_time := 0.6  ## Seconds.

var is_open := false


func _ready() -> void:
	if Inventory.recall(self):  # Still open from last time.
		is_open = true
		remove_from_group("clickable")
		$Hinge.rotation_degrees.y = open_angle
		$Body.free()


## Called when the player has walked over to it.
func use() -> void:
	is_open = true
	Inventory.remember(self, true)
	remove_from_group("clickable")  # It stays open.
	create_tween().tween_property($Hinge, "rotation_degrees:y", open_angle, open_time)
	$Body.free()  # Nothing in the way now, so people can walk through.
	get_tree().call_group("walkable_area", "update")
