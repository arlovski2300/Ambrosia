extends "res://area_01/level_door.gd"
## The door between the maintenance room and the alley. It's locked from the alley side
## until the player has come out through it once.

@export var is_outside := false
@export var wall: NodePath  ## Hidden together with this wall, when it's cut.


func _process(_delta: float) -> void:
	if wall:
		$Model.visible = not get_node(wall).is_cut


func use() -> void:
	if is_outside and not Inventory.memory.has("back door"):
		get_tree().get_first_node_in_group("player").read(self, "Locked from the inside.")
		return
	Inventory.memory["back door"] = true
	super()
