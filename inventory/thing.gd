extends Node3D
## Anything in a level the player can click, walk to and use.
## With only some Words filled in, it's something to look at: the words appear on screen.

@export_multiline var words := ""  ## What to say when it's clicked.
@export var connected_to: Array[NodePath] = []  ## What gets the outline. Empty = the parts inside this.
@export var stand_at := Vector3(0, 0, 0.8)  ## Where to stand to use it.
@export var one_side := false  ## Only usable from the side we'd stand on, like a hook on a door.

@export_group("Where to click")
@export var click_low := 0.2  ## Metres above this node.
@export var click_high := 1.2
@export var click_radius := 0.4

@onready var player: Node3D = get_tree().get_first_node_in_group("player")

var walk_spot: Vector3:  # The player walks here.
	get = get_walk_spot


func get_walk_spot() -> Vector3:
	return stand_at


## Called when the player has walked over to it.
func use() -> void:
	player.read(self, words)


## False when there's a wall between it and the camera.
func can_click() -> bool:
	if one_side and to_local(player.global_position).dot(stand_at) < 0.0:
		return false
	var camera := get_viewport().get_camera_3d()
	var middle := global_position + Vector3.UP * (click_low + click_high) * 0.5
	var cut_walls: Array[RID] = []
	for wall: CollisionObject3D in get_tree().get_nodes_in_group("cutaway"):
		cut_walls.append(wall.get_rid())
	var ray := PhysicsRayQueryParameters3D.create(middle + camera.global_basis.z * 15.0, middle, 1, cut_walls)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or hit.position.distance_to(middle) < 0.9


## What lights up when the mouse points at this.
func get_outlined() -> Array:
	var meshes := []
	for path in connected_to:
		var node := get_node_or_null(path)
		if node is MeshInstance3D:
			meshes.append(node)
		if node:
			meshes.append_array(node.find_children("*", "MeshInstance3D", true, false))
	return meshes if connected_to else find_children("*", "MeshInstance3D", true, false)
