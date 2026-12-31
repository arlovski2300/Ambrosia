extends Node3D
## Makes a ceiling light flicker like a dying tube.

@export_range(0.0, 1.0) var flicker_chance := 0.12  ## Higher = flickers more often.

@onready var light: OmniLight3D = $Light
@onready var tube_material: StandardMaterial3D = $Tube.material_override
@onready var full_light := light.light_energy
@onready var full_glow := tube_material.emission_energy_multiplier

var wait := 0.0


func _process(delta: float) -> void:
	wait -= delta
	if wait > 0.0:
		return

	var brightness := randf_range(0.92, 1.0)
	wait = randf_range(0.08, 0.6)
	if randf() < flicker_chance:
		brightness = randf_range(0.1, 0.45)
		wait = randf_range(0.03, 0.1)

	light.light_energy = full_light * brightness
	tube_material.emission_energy_multiplier = full_glow * brightness
