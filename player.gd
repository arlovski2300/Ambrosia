extends CharacterBody3D
## Walks Bishop around by clicking.
## Click the floor: walk there (hold to keep walking). Click a person or door: go and use it.

const CharacterAnimator := preload("res://character_animator.gd")
const HIGHLIGHT := preload("res://highlight.tres")  # The outline when pointing at something.

@export var walk_speed := 1.8  ## Metres per second.
@export var talk_distance := 2.7  ## How close you must be to talk.

@onready var model: Node3D = $Bishop
@onready var animator := CharacterAnimator.new(model)  # Turning and animations.
@onready var dialogue: CanvasLayer = $"../DialogueBox"
@onready var marker: MeshInstance3D = $"../ClickMarker"

var talking_to: Node3D = null  # Who we're in a conversation with, if anyone.
var going_to: Node3D = null  # The person or door we're walking to, if any.
var pointed_at: Node3D = null  # The person or door under the mouse, if any.
var path: Array[Vector3] = []  # The spots left to walk through.
var holding := false  # Is the mouse button held down?
var mouse := Vector2.ZERO  # Where the pointer is on screen.
var path_age := 0.0
var stuck_time := 0.0


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		mouse = event.position


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		holding = false
		if event.pressed and not talking_to:
			going_to = thing_under_mouse()
			if going_to:
				find_path(spot_beside(going_to))
			else:
				holding = true
				find_path(spot_under_mouse())
				show_marker()


func _physics_process(delta: float) -> void:
	# 1. Keep the path fresh while the button is held, or while walking to a person.
	path_age += delta
	if path_age > 0.15 and not talking_to:
		if holding:
			find_path(spot_under_mouse())
		elif going_to:
			find_path(spot_beside(going_to))

	# 2. Which way is the next spot on the path?
	while not path.is_empty() and flat(path[0] - global_position).length() < 0.06:
		path.pop_front()
	var direction := Vector3.ZERO
	if not path.is_empty() and not talking_to:
		direction = flat(path[0] - global_position).normalized()

	# 3. Reached the person or door we clicked? Then talk, or open it.
	if going_to and not talking_to:
		var gap := flat(going_to.global_position - global_position).length()
		if path.is_empty() or (gap < 1.3 and not "walk_spot" in going_to):
			direction = Vector3.ZERO
			if going_to.has_method("use"):
				if gap < 1.2:
					going_to.use()
			elif gap < talk_distance:
				talk_to(going_to)
			going_to = null
			path.clear()

	# 4. The animator turns that into steps. When talking, face the other person.
	var look := Vector3.ZERO
	if talking_to:
		look = talking_to.global_position - global_position
	var movement: Vector3 = animator.update(direction * walk_speed, look, delta)

	# 5. Move, and fall if not on the floor.
	velocity.x = movement.x
	velocity.z = movement.z
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()

	# 6. Give up if something is in the way.
	if direction != Vector3.ZERO and flat(get_real_velocity()).length() < 0.2:
		stuck_time += delta
	else:
		stuck_time = 0.0
	if stuck_time > 0.4:
		path.clear()
		stuck_time = 0.0

	update_highlight()


func find_path(goal: Vector3) -> void:
	path_age = 0.0
	path.assign(NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, goal, true))


## The floor spot the mouse points at. Clicking furniture gives the floor in front of it.
func spot_under_mouse() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	var from := camera.project_ray_origin(mouse)
	var way := camera.project_ray_normal(mouse)
	# The walls nearest the camera are invisible, so click straight through them.
	var see_through: Array[RID] = []
	for wall: CollisionObject3D in get_tree().get_nodes_in_group("cutaway"):
		see_through.append(wall.get_rid())
	var ray := PhysicsRayQueryParameters3D.create(from, from + way * 60.0, 1, see_through)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit and hit.position.y > 0.05:
		return flat(hit.position) + flat(camera.global_basis.z).normalized() * 0.5
	return flat(from + way * (from.y / -way.y))


func spot_beside(thing: Node3D) -> Vector3:
	return thing.to_global(thing.walk_spot) if "walk_spot" in thing else thing.global_position


## The person or door the mouse is pointing at. (Everything in the "clickable" group.)
func thing_under_mouse() -> Node3D:
	var camera := get_viewport().get_camera_3d()
	var best: Node3D = null
	var best_miss := 1.0  # 0 is right in the middle of it, 1 is on its edge.
	for thing: Node3D in get_tree().get_nodes_in_group("clickable"):
		if not thing.is_visible_in_tree():
			continue
		var low: float = thing.click_low if "click_low" in thing else 0.2
		var high: float = thing.click_high if "click_high" in thing else 1.7
		var feet := camera.unproject_position(thing.global_position + Vector3.UP * low)
		var head := camera.unproject_position(thing.global_position + Vector3.UP * high)
		var reach := feet.distance_to(head) * 0.22
		if "click_radius" in thing:
			var beside := thing.global_position + Vector3.UP * low + camera.global_basis.x
			reach = feet.distance_to(camera.unproject_position(beside)) * thing.click_radius
		var closest := Geometry2D.get_closest_point_to_segment(mouse, feet, head)
		var miss := mouse.distance_to(closest) / reach
		if miss < best_miss and (not thing.has_method("can_click") or thing.can_click()):
			best = thing
			best_miss = miss
	return best


## Outline whatever the mouse is pointing at.
func update_highlight() -> void:
	var thing := null if talking_to else thing_under_mouse()
	if thing == pointed_at:
		return
	set_outline(pointed_at, null)
	set_outline(thing, HIGHLIGHT)
	pointed_at = thing
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if thing else Input.CURSOR_ARROW)


func set_outline(thing: Node3D, outline: Material) -> void:
	if thing:
		var meshes: Array = thing.get_outlined() if thing.has_method("get_outlined") \
				else thing.find_children("*", "MeshInstance3D", true, false)
		for mesh: MeshInstance3D in meshes:
			mesh.material_overlay = outline


## A ring on the floor that shrinks away where you clicked.
func show_marker() -> void:
	if path.is_empty():
		return
	marker.global_position = flat(path.back()) + Vector3.UP * 0.03
	marker.scale = Vector3.ONE
	marker.show()
	var tween := marker.create_tween()
	tween.tween_property(marker, "scale", Vector3.ONE * 0.1, 0.35)
	tween.tween_callback(marker.hide)


func talk_to(person: Node3D) -> void:
	path.clear()
	going_to = null
	holding = false
	talking_to = person
	person.talking_to = self
	dialogue.start(person.dialogue_file)
	await dialogue.finished
	person.talking_to = null
	talking_to = null


## Look at something and show some words about it.
func read(thing: Node3D, words: String) -> void:
	path.clear()
	going_to = null
	holding = false
	talking_to = thing
	dialogue.say(words)
	await dialogue.finished
	talking_to = null


func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
