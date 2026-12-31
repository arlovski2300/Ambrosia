extends Node3D
## Press 1, 2, 3 or 4 to change the detective's animation.

const ANIMATIONS := {
	KEY_1: "Idle_9",
	KEY_2: "Walking",
	KEY_3: "Running",
	KEY_4: "run_fast_6",
}

@onready var player: AnimationPlayer = $Detective.find_child("AnimationPlayer", true, false)


func _ready() -> void:
	# Make every animation repeat instead of stopping after one play.
	for anim_name in ANIMATIONS.values():
		player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	player.play("Idle_9")


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.keycode in ANIMATIONS:
		# 0.2 = blend smoothly into the new animation.
		player.play(ANIMATIONS[event.keycode], 0.2)
