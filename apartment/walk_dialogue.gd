extends Node3D
## Starts a conversation with Leonard when the player walks onto this spot. Only once.

@export_file("*.txt") var conversation := ""  ## Edit the words in this file.
@export var radius := 1.0  ## How close counts as on the spot (metres).

@onready var player: Node3D = get_tree().get_first_node_in_group("player")
@onready var friend: Node3D = player.get_parent().get_node("Leonard")


func _ready() -> void:
	if Inventory.recall(self):
		set_physics_process(false)


func _physics_process(_delta: float) -> void:
	if player.talking_to or player.flat(player.global_position - global_position).length() > radius:
		return
	set_physics_process(false)
	Inventory.remember(self, true)
	var usual: String = friend.dialogue_file
	friend.dialogue_file = conversation
	player.talk_to(friend)
	friend.dialogue_file = usual  # Clicking on him later starts his usual talk.
