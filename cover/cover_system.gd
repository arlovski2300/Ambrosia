extends Node3D
## Lets the player take cover against any wall or furniture, and move along it.
##
## - Press C near a wall or furniture: take cover there.
## - Press C further away, then click a wall or furniture: go there and take cover.
## - In cover, click (or hold) beside the same wall: move along it, staying in cover.
## - Click anywhere else, or press C again: leave cover.
##
## This only uses the player from the outside (path, holding, find_path and so on), so
## nothing in player.gd knows about cover. cover_loader.gd adds this to every level with a
## player in it. Remove that autoload in the Project Settings and the game is as it was.
##
## Walls and furniture are found by themselves: every StaticBody3D with a box shape that
## stands on the floor and is high enough.
##
## For combat, later: take get_accuracy_penalty(attacker's position) off the chance to hit.

const Cover := preload("res://cover/cover.gd")
const CoverPose := preload("res://cover/cover_pose.gd")

signal cover_taken
signal cover_left

@export var key := KEY_C
@export var key_reach := 2.0  ## C takes cover at once if a wall is this close (metres).
@export var click_reach := 1.5  ## Clicks this close to a wall mean that wall.
@export var along_reach := 1.2  ## In cover, clicks this close to the wall move along it.
@export var sneak_speed := 0.9  ## Metres per second along the wall.
@export var pose_time := 0.25  ## Seconds to get into or out of the pose.

var player: CharacterBody3D  # Set by cover_loader.gd.
var heading_for: Cover = null  # What we're walking to, if anything.
var behind: Cover = null  # What we're in cover against now, if anything.
var goal := Vector3.ZERO  # Where we're going, for cover or along it.
var sneaking := false  # Moving along the cover?
var dragging := false  # Is the mouse held to keep moving along?
var drag_age := 0.0
var normal_speed := 0.0
var last_place := Vector3.ZERO
var pose := CoverPose.new()
var hint := Label.new()


func _ready() -> void:
	pose.influence = 0.0
	pose.active = false
	player.find_child("Skeleton3D", true, false).add_child(pose)

	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(hint)
	hint.text = "Click a wall or furniture to take cover"
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.add_theme_constant_override("outline_size", 6)
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.hide()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == key:
		if not player.talking_to:
			press_key()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = false
		if not event.pressed or player.talking_to:
			return
		var is_choosing := hint.visible
		hint.hide()
		if player.thing_under_mouse():
			return
		var point: Vector3 = player.spot_under_mouse()
		if is_choosing:
			if take_cover_near(point, click_reach, INF):
				get_viewport().set_input_as_handled()  # Or the player would walk there as well.
		elif behind and move_along(point):
			dragging = true
			drag_age = 0.0
			if sneaking:
				player.show_marker()
			get_viewport().set_input_as_handled()


func press_key() -> void:
	if behind:
		player.path.clear()
		leave_cover()
	elif hint.visible:
		hint.hide()
	elif not take_cover_near(player.global_position, key_reach, key_reach * 1.5):
		hint.show()


func _physics_process(delta: float) -> void:
	if player.talking_to:
		hint.hide()

	# Holding the button keeps us moving along. Pointing away from the wall walks off.
	drag_age += delta
	if dragging and behind and drag_age > 0.15:
		drag_age = 0.0
		var point: Vector3 = player.spot_under_mouse()
		if not move_along(point):
			dragging = false
			player.holding = true
			player.find_path(point)

	var sent_away: bool = player.holding or player.going_to != null or player.talking_to != null \
			or (not player.path.is_empty() and player.path.back() != goal)
	if heading_for:
		if sent_away:
			heading_for = null
		elif player.path.is_empty():
			if player.flat(player.global_position - goal).length() < 0.15:
				take_cover()
			heading_for = null
	elif behind:
		var place: Vector3 = behind.spot_at(behind.measure(player.global_position))
		if sent_away or player.flat(player.global_position - place).length() > 0.3:
			leave_cover()
		elif sneaking and player.path.is_empty():
			set_sneaking(false)
	update_pose(delta)


func update_pose(delta: float) -> void:
	var moved: Vector3 = player.global_position - last_place
	last_place = player.global_position
	if sneaking:
		# The player turned to face where they're going. Keep them sideways to the wall.
		var way := behind.facing()
		player.animator.facing = atan2(way.x, way.z)
		player.model.rotation.y = player.animator.facing
		pose.travelled += moved.dot(player.model.global_basis.x.normalized())
	pose.moving = move_toward(pose.moving, 1.0 if sneaking else 0.0, delta / 0.15)
	pose.influence = move_toward(pose.influence, 1.0 if behind else 0.0, delta / pose_time)
	pose.active = pose.influence > 0.0


# ---- For combat ----

func is_in_cover() -> bool:
	return behind != null


## What to take off the accuracy of an attack on the player, in percent. 0 when not in cover.
func get_accuracy_penalty(attacker: Vector3) -> int:
	return behind.get_penalty(attacker, player.global_position) if behind else 0


# ---- Finding cover ----

## Go to the nearest cover within reach of a point. Returns false if there is none, or it's
## a longer walk away than this.
func take_cover_near(point: Vector3, reach: float, longest_walk: float) -> bool:
	point = player.flat(point)
	var options := []  # Each is [distance, side, spot].
	for side: Cover in find_sides():
		var middle := side.measure(point)
		# If something's in the way at the nearest place, look a bit to either side.
		for i in 13:
			var shift := ceilf(i / 2.0) * 0.25 * (1.0 if i % 2 else -1.0)
			var spot := side.spot_at(clampf(middle + shift, Cover.END_GAP, side.length - Cover.END_GAP))
			if spot.distance_to(point) <= reach and is_free(spot):
				options.append([spot.distance_to(point), side, spot])
				break
	options.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for option: Array in options:
		if walk_to(option[1], option[2], longest_walk):
			return true
	return false


## Every side of every wall and piece of furniture we can see.
func find_sides() -> Array:
	var sides := []
	for body: StaticBody3D in get_tree().root.find_children("*", "StaticBody3D", true, false):
		if body.is_visible_in_tree() and not body.is_in_group("clickable"):
			for shape: CollisionShape3D in body.find_children("*", "CollisionShape3D", true, false):
				sides.append_array(Cover.sides_of(shape))
	return sides


## Is there room to stand there?
func is_free(spot: Vector3) -> bool:
	var nearest := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, spot)
	return nearest.y < 0.5 and player.flat(nearest - spot).length() < 0.12


func walk_to(side: Cover, spot: Vector3, longest_walk: float) -> bool:
	var map := get_world_3d().navigation_map
	var way := NavigationServer3D.map_get_path(map, player.global_position, spot, true)
	if way.is_empty() or player.flat(way[-1] - spot).length() > 0.15:
		return false  # We can't get there.
	var walk := 0.0
	for i in way.size() - 1:
		walk += way[i].distance_to(way[i + 1])
	if walk > longest_walk:
		return false
	player.going_to = null
	player.holding = false
	player.path.assign(way)
	goal = way[-1]
	heading_for = side
	return true


# ---- In cover ----

func take_cover() -> void:
	behind = heading_for
	pose.is_tall = behind.is_tall
	var way := behind.facing()
	player.animator.facing = atan2(way.x, way.z)
	cover_taken.emit()


## Move along the wall to beside a point, or as far as there's room. Returns false if the
## point isn't beside it.
func move_along(point: Vector3) -> bool:
	var here := behind.measure(player.global_position)
	var wanted := behind.measure(point)
	var reached := here
	while not is_equal_approx(reached, wanted):
		var next := move_toward(reached, wanted, 0.1)
		if not is_free(behind.spot_at(next)):
			break
		reached = next
	var spot := behind.spot_at(reached)
	if spot.distance_to(player.flat(point)) > along_reach:
		return false
	if absf(reached - here) > 0.05:
		goal = spot
		player.path.assign([goal])
		set_sneaking(true)
	return true


func leave_cover() -> void:
	set_sneaking(false)
	dragging = false
	behind = null
	cover_left.emit()


## Slow down along the wall, and back to normal afterwards.
func set_sneaking(on: bool) -> void:
	if on and not sneaking:
		normal_speed = player.walk_speed
		player.walk_speed = sneak_speed
	elif sneaking and not on:
		player.walk_speed = normal_speed
	sneaking = on
