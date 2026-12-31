extends Node3D
## The apartment building's reception.
## The office stays hidden until its door is opened. While the player is in the office,
## the wall between the two rooms is cut down so we can see inside.

@onready var door: Node3D = $BackWallParts/Door
@onready var office: Node3D = $Office
@onready var wall_parts := $BackWallParts.find_children("*", "VisualInstance3D", true, false)
@onready var player: Node3D = get_tree().get_first_node_in_group("player")

var wall_is_cut := false


func _process(_delta: float) -> void:
	if not player:
		return  # This scene was started by itself. Run "apartment f1.tscn" instead.
	var in_office := player.global_position.z < door.global_position.z
	office.visible = door.is_open or in_office
	if in_office != wall_is_cut:
		cut_wall(in_office)


func cut_wall(cut: bool) -> void:
	wall_is_cut = cut
	$BackEdge.visible = cut
	for part: VisualInstance3D in wall_parts:
		if part is MeshInstance3D:
			# Hidden from us, but it still casts shadows.
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if cut \
					else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		else:
			part.visible = not cut
	# Clicks go straight through walls in the "cutaway" group.
	if cut:
		$BackWallBody.add_to_group("cutaway")
	else:
		$BackWallBody.remove_from_group("cutaway")
