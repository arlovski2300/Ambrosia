extends Node
## Gives every level cover by itself. This is an autoload, so it's always running.
## Whenever a player appears in a level, it adds the cover system next to them.
## Nothing needs to be added to the levels.

const CoverSystem := preload("res://cover/cover_system.gd")


func _ready() -> void:
	get_tree().node_added.connect(look_at_node)
	for player in get_tree().get_nodes_in_group("player"):
		look_at_node(player)


func look_at_node(node: Node) -> void:
	if node is CharacterBody3D and node.is_in_group("player"):
		add_cover.call_deferred(node)  # Wait until the level has finished loading.


func add_cover(player: Node) -> void:
	# It needs our kind of player: one that walks along paths.
	if not is_instance_valid(player) or not player.is_inside_tree() or not player.has_method("find_path"):
		return
	for other in player.get_parent().get_children():
		if other is CoverSystem:
			return  # Already there.
	var cover := CoverSystem.new()
	cover.name = "Cover"
	cover.player = player
	player.get_parent().add_child(cover)  # Below the player, so it sees clicks along a wall first.
