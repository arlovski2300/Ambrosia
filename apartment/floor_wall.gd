extends "res://area_01/cut_wall.gd"
## A wall on floor 1. Like the walls in area 01, but it can have doorways in it.

@export var size := Vector3(1, 2.7, 0.1)  ## The whole wall, doorways included.
@export var cut_in: Array[Rect2] = []  ## Always cut while the player is here: x, z, width, depth.


## Would a line from the player toward the camera go through the wall?
func hides_player() -> bool:
	for place in cut_in:
		if place.has_point(Vector2(player.global_position.x, player.global_position.z)):
			return true
	var area := Vector3(size.x, 10.0, size.z)  # Any height counts.
	if size.x > size.z:
		area.x += margin * 2.0
	else:
		area.z += margin * 2.0
	var wall := AABB(global_position - area / 2.0, area)
	var from := player.global_position + Vector3.UP * 0.9
	var way := get_viewport().get_camera_3d().global_basis.z
	way.y = 0.0
	return wall.intersects_segment(from, from + way.normalized() * reach) != null
