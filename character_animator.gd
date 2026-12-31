extends RefCounted
## Moves a character's body in a stiff, retro way. Bishop and Leonard both use this.
##
## - Animations play at a low frame rate, like old game sprites.
## - Characters snap between a fixed set of directions.
## - They start and stop at once.

const RetroAnimation := preload("res://retro_animation.gd")

# ---- Settings you can play with ----
var frames_per_second := RetroAnimation.FRAMES_PER_SECOND  ## The same for everyone. Change it there.
var directions := 16  ## How many ways they can face. Old games used 8 or 16.
var turn_speed := 720.0  ## Degrees per second.
var blend_time := 0.1  ## Seconds to switch between standing and walking.

# ---- Facts measured from the animations ----
const WALK_STRIDE := 1.64  # Metres covered by one loop of Walking.
const RUN_STRIDE := 3.2  # Metres covered by one loop of Running.
const RUN_FROM := 2.5  # Faster than this is running.

var model: Node3D
var player: AnimationPlayer
var facing := 0.0  # The direction we're turning to.
var clock := 0.0


func _init(character_model: Node3D) -> void:
	model = character_model
	facing = model.rotation.y
	player = model.get_node("AnimationPlayer")
	player.add_to_group(RetroAnimation.MOVES_ITSELF)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip in ["Idle_4", "Walking", "Running"]:
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	player.play("Idle_4")
	player.advance(0.0)


## Call every physics frame. Returns how the character should move.
## "wish" is the direction and speed we'd like; "look" is where to face when standing.
func update(wish: Vector3, look: Vector3, delta: float) -> Vector3:
	var speed := wish.length()
	var target := wish if speed > 0.01 else look
	if target.length() > 0.01:
		var slice := TAU / directions
		var angle := atan2(target.x, target.z)
		# Only change direction when clearly past halfway, so they don't flicker.
		if absf(angle_difference(facing, angle)) > slice * 0.6:
			facing = roundf(angle / slice) * slice

	if speed < 0.05:
		player.play("Idle_4", blend_time)
		player.speed_scale = 1.0
	elif speed < RUN_FROM:
		player.play("Walking", blend_time)
		player.speed_scale = speed / WALK_STRIDE * player.get_animation("Walking").length
	else:
		player.play("Running", blend_time)
		player.speed_scale = speed / RUN_STRIDE * player.get_animation("Running").length

	# Only change the pose a few times per second.
	clock += delta
	var frame := 1.0 / frames_per_second
	while clock >= frame:
		clock -= frame
		model.rotation.y = rotate_toward(model.rotation.y, facing, deg_to_rad(turn_speed) * frame)
		player.advance(frame)
	return wish
