extends Node3D
## A rat that runs by now and then, along one of its routes.

@export var routes: Array[PackedVector3Array] = []
@export var speed := 3.2
@export var shortest_wait := 3.0  ## Seconds between runs.
@export var longest_wait := 10.0

var route := PackedVector3Array()
var wait := 0.0


func _ready() -> void:
	hide()
	wait = randf_range(1.0, longest_wait)


func _process(delta: float) -> void:
	if route.is_empty():
		wait -= delta
		if wait < 0.0 and routes:
			route = routes.pick_random().duplicate()
			if randf() < 0.5:
				route.reverse()
			position = route[0]
			show()
		return
	var way := route[0] - position
	if way.length() < 0.05:
		route.remove_at(0)
		if route.is_empty():
			hide()
			wait = randf_range(shortest_wait, longest_wait)
		return
	rotation.y = atan2(way.x, way.z)
	position = position.move_toward(route[0], speed * delta)
	$Body.position.y = 0.05 + absf(sin(Time.get_ticks_msec() * 0.03)) * 0.02
