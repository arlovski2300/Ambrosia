extends GPUParticles3D
## Rain that stays above the player.

@onready var player: Node3D = get_tree().get_first_node_in_group("player")


func _process(_delta: float) -> void:
	global_position = player.global_position + Vector3.UP * 4.5
