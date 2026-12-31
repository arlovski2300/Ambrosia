extends Node
## Makes every character's animations stiff and choppy, like old game sprites.
## This is an autoload, so it's always running. Whenever a character with a skeleton and
## an AnimationPlayer appears in a level, its animations play at a low frame rate.
## Nothing needs to be added to the characters or the levels.
##
## Bishop and Leonard do this in character_animator.gd, together with their turning.

## Poses per second, for every character. Lower = choppier.
const FRAMES_PER_SECOND := 12.0
## Characters in this group move their own animations along, so we leave them alone.
const MOVES_ITSELF := "moves_own_animation"

var players: Array[AnimationPlayer] = []
var clock := 0.0


func _ready() -> void:
	get_tree().node_added.connect(look_at_node)
	for player in get_tree().root.find_children("*", "AnimationPlayer", true, false):
		look_at_node(player)


func look_at_node(node: Node) -> void:
	if node is AnimationPlayer:
		make_stiff.call_deferred(node)  # Wait until the character has finished loading.


func make_stiff(player: Variant) -> void:  # Variant, as it may be gone by now.
	if not is_instance_valid(player) or not player.is_inside_tree():
		return
	if player in players or player.is_in_group(MOVES_ITSELF):
		return
	# Only characters. Doors, menus and so on stay smooth.
	if player.get_parent().find_children("*", "Skeleton3D", true, false).is_empty():
		return
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	players.append(player)
	player.tree_exiting.connect(players.erase.bind(player), CONNECT_ONE_SHOT)


func _physics_process(delta: float) -> void:
	# Only change the poses a few times per second.
	clock += delta
	var frame := 1.0 / FRAMES_PER_SECOND
	while clock >= frame:
		clock -= frame
		for player in players:
			if player.can_process() and not player.is_in_group(MOVES_ITSELF):
				player.advance(frame)
