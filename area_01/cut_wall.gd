extends Node3D
## A wall that is cut down to a low edge while it stands between us and the player,
## like the wall between the lobby and the office.

@export var reach := 5.0  ## Cut when the player is this close behind the wall (metres).
@export var margin := 1.0  ## Also cut when they're this far past either end.

@onready var body: StaticBody3D = $Body
@onready var parts := $Wall.find_children("*", "MeshInstance3D", true, false)
@onready var player: Node3D = get_tree().get_first_node_in_group("player")

var is_cut := false


func _ready() -> void:
	$Edge.hide()


func _process(_delta: float) -> void:
	var hides := hides_player()
	if hides != is_cut:
		cut(hides)


## Would a line from the player toward the camera go through the wall?
func hides_player() -> bool:
	var shape: CollisionShape3D = $Body/Shape
	var size: Vector3 = shape.shape.size
	if size.x > size.z:
		size.x += margin * 2.0
	else:
		size.z += margin * 2.0
	size.y = 10.0  # Any height counts.
	var wall := AABB(shape.global_position - size / 2.0, size)
	var from := player.global_position + Vector3.UP * 0.9
	var way := get_viewport().get_camera_3d().global_basis.z
	way.y = 0.0
	return wall.intersects_segment(from, from + way.normalized() * reach) != null


func cut(on: bool) -> void:
	is_cut = on
	$Edge.visible = on
	for part: MeshInstance3D in parts:
		# Hidden from us, but it still casts shadows.
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Clicks go straight through walls in the "cutaway" group.
	if on:
		body.add_to_group("cutaway")
	else:
		body.remove_from_group("cutaway")
