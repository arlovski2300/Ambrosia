extends StaticBody3D
## Someone who stays where they are and plays their idle animation.


func _ready() -> void:
	var animations: AnimationPlayer = find_children("*", "AnimationPlayer", true, false)[0]
	animations.play(animations.get_animation_list()[0])
