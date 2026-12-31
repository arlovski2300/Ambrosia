extends "res://inventory/thing.gd"
## A gap in a wall that's too narrow to walk through. Click it to squeeze through sideways.
## Leonard follows.

@export var speed := 0.7  ## Metres per second.
@export var near := Vector3(0, 0, -0.35)  ## Just before the gap, on the back side.
@export var far := Vector3(0.18, 0, 0.75)  ## Where you come out, on the front side.

var is_busy := false


func get_walk_spot() -> Vector3:
	return far if to_local(player.global_position).z > 0.0 else near


func use() -> void:
	if is_busy:
		return
	is_busy = true
	var way: Array[Vector3] = [to_global(near), to_global(far)]
	if to_local(player.global_position).z > 0.0:
		way.reverse()
	player.set_process_unhandled_input(false)
	await squeeze(player, way)
	player.set_process_unhandled_input(true)
	var friend: Node3D = player.get_parent().get_node_or_null("Leonard")
	if friend:
		var path: Array[Vector3] = []
		path.assign(NavigationServer3D.map_get_path(get_world_3d().navigation_map, friend.global_position, way[0], true))
		path.append_array(way)
		await squeeze(friend, path)
		friend.trail.clear()
	is_busy = false


func squeeze(who: Node3D, path: Array[Vector3]) -> void:
	who.set_physics_process(false)
	for spot in path:
		spot.y = who.global_position.y
		while who.global_position.distance_to(spot) > 0.03:
			await get_tree().physics_frame
			var delta := get_physics_process_delta_time()
			var way := who.global_position.direction_to(spot)
			who.animator.update(way * speed, Vector3.ZERO, delta)
			who.global_position = who.global_position.move_toward(spot, speed * delta)
	who.animator.update(Vector3.ZERO, Vector3.ZERO, 0.0)
	who.velocity = Vector3.ZERO
	who.set_physics_process(true)
