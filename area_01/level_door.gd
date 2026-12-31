extends Node3D
## A door to another level. Click it to walk over and go through.
## The player appears at the door with the matching name on the other side.

@export_file("*.tscn") var leads_to := ""  ## The level behind this door.
@export var other_door := ""  ## The name of the door to come out of in that level.
@export var walk_spot := Vector3(1.0, 0, 0)  ## Where to stand to use it.
@export var friend_spot := Vector3(1.0, 0, 1.2)  ## Where a companion appears.
@export var fade_time := 0.4  ## Seconds.

static var coming_through := ""  # The door we're about to come out of, if any.

var is_used := false


func _ready() -> void:
	if coming_through == name:
		coming_through = ""
		var player: Node3D = get_tree().get_first_node_in_group("player")
		player.global_position = to_global(walk_spot)
		var friend: Node3D = player.get_parent().get_node_or_null("Leonard")
		if friend:
			friend.global_position = to_global(friend_spot)


## Called when the player has walked over to it.
func use() -> void:
	if is_used:
		return
	is_used = true
	var screen := CanvasLayer.new()
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(black)
	add_child(screen)
	var fade := create_tween()
	fade.tween_property(black, "color:a", 1.0, fade_time)
	await fade.finished
	coming_through = other_door
	get_tree().change_scene_to_file(leads_to)
