extends CharacterBody3D
## A friend who follows the player and can be talked to.

const CharacterAnimator := preload("res://character_animator.gd")

@export var display_name := "Leonard"
@export_file("*.txt") var dialogue_file := "res://dialogue/leonard.txt"  ## What this person says.

@export_group("Following")
@export var start_distance := 2.7  ## Stands still until the player is this far away (metres).
@export var stop_distance := 1.9  ## Stops this far from the player. Keep it below Start Distance.
@export var run_distance := 5.0  ## Runs when left further behind than this.
@export var run_speed := 3.2

@onready var model: Node3D = $Model
@onready var animator := CharacterAnimator.new(model)
@onready var player: CharacterBody3D = get_tree().get_first_node_in_group("player")

var talking_to: Node3D = null
var following := false
var trail: Array[Vector3] = []  # Where the player has walked, oldest first.


func _physics_process(delta: float) -> void:
	var to_player := flat(player.global_position - global_position)
	var gap := to_player.length()
	remember_path()

	# Wait until the player has moved off, then follow until close enough again.
	if gap > start_distance:
		following = true
	elif gap < stop_distance:
		following = false

	var direction := Vector3.ZERO
	var speed := 0.0
	if talking_to:
		pass  # Stand still and listen.
	elif following:
		direction = flat(next_spot() - global_position).normalized()
		# Slower when near, faster when far, which keeps a steady gap.
		speed = remap(clampf(gap, stop_distance, start_distance), stop_distance, start_distance, 1.4, 2.0)
		if gap > run_distance:
			speed = run_speed
	elif gap < 0.6:
		# The player is walking into us, so step aside.
		direction = -to_player.normalized() if gap > 0.01 else Vector3.RIGHT
		speed = 1.5

	# The animator turns that into natural steps. When talking, face the other person.
	var movement: Vector3 = animator.update(direction * speed, to_player if talking_to else Vector3.ZERO, delta)
	velocity.x = movement.x
	velocity.z = movement.z
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()


## Remember the player's path while they're out of reach, to follow it around furniture.
func remember_path() -> void:
	if is_clear(player.global_position):
		trail.clear()
	if trail.is_empty() or trail.back().distance_to(player.global_position) > 0.3:
		trail.append(player.global_position)


## Straight to the player if possible, else the newest spot on their path we can reach.
func next_spot() -> Vector3:
	for i in range(trail.size() - 1, 0, -1):
		if is_clear(trail[i]):
			trail = trail.slice(i)
			break
	while trail.size() > 1 and flat(trail[0] - global_position).length() < 0.2:
		trail.pop_front()
	return trail[0]


## Could we walk straight there without hitting anything?
func is_clear(spot: Vector3) -> bool:
	var from := Transform3D(Basis.IDENTITY, global_position + Vector3.UP * 0.05)
	return not test_move(from, flat(spot - global_position))


func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
