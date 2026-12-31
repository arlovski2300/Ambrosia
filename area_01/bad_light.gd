extends Light3D
## A light that stutters like a dying lamp. For a flame, raise the chance and lower the depth.

@export_range(0.0, 1.0) var flicker_chance := 0.1  ## Higher = flickers more often.
@export_range(0.0, 1.0) var depth := 0.7  ## How dark it gets when it flickers.

@onready var full_light := light_energy

var wait := 0.0


func _process(delta: float) -> void:
	wait -= delta
	if wait > 0.0:
		return
	light_energy = full_light * randf_range(0.93, 1.0)
	wait = randf_range(0.08, 0.6)
	if randf() < flicker_chance:
		light_energy = full_light * (1.0 - depth * randf_range(0.4, 1.0))
		wait = randf_range(0.03, 0.12)
