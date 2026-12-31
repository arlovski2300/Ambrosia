extends CanvasLayer
## Gives the whole game its crunchy 90s look. The dialogue box stays sharp.
## Click this node and play with the settings on the right.

@export_range(120, 720) var picture_height := 360  ## Fewer = chunkier pixels.
@export_range(3, 32) var color_levels := 11  ## Fewer = more deep fried.
@export_range(0.0, 1.0) var speckle := 1.0  ## The dots that mix colors together.
@export_range(0.5, 2.0) var brightness := 1.2  ## Lifts the shadows.
@export_range(0.5, 2.0) var contrast := 1.15
@export_range(0.0, 2.0) var saturation := 1.2
@export_range(0.0, 2.0) var crunch := 0.6  ## Sharpens edges.
@export_range(0.0, 1.0) var model_detail := 0.1  ## Lower = blockier models.

@onready var picture: ShaderMaterial = $Picture.material


func _ready() -> void:
	simplify(get_parent())


func _process(_delta: float) -> void:
	picture.set_shader_parameter("pixel_size", pixel_size())
	for setting in ["color_levels", "speckle", "brightness", "contrast", "saturation", "crunch"]:
		picture.set_shader_parameter(setting, float(get(setting)))


## How many real screen pixels make one retro pixel.
func pixel_size() -> float:
	return maxf(roundf(get_window().size.y / float(picture_height)), 1.0)


## How many retro pixels fit on screen, top to bottom.
func pixel_rows() -> float:
	return maxf(get_window().size.y, 1.0) / pixel_size()


## Keeps the speckles stuck to the room while the camera moves.
func set_scroll(cells: Vector2) -> void:
	$Picture.material.set_shader_parameter("scroll", cells)


## Old games had blocky models, sharp-edged textures and no shine.
func simplify(node: Node) -> void:
	if node is MeshInstance3D and node.mesh:
		node.lod_bias = maxf(model_detail, 0.001)
		for i in node.mesh.get_surface_count():
			var material: Material = node.get_active_material(i)
			if material is BaseMaterial3D:
				material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
				material.metallic_specular = 0.15
	for child in node.get_children():
		simplify(child)
