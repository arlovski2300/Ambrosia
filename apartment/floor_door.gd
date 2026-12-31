extends "res://inventory/thing.gd"
## A door on floor 1. It can need a key, open from one side only, or stay locked.

enum Lock { OPEN, LOCKED, NEEDS_KEY, FROM_WITHIN }

@export var lock := Lock.OPEN
@export var key: Resource  ## The item that opens it, for Needs Key.
@export_enum("Front:1", "Back:-1") var within := 1  ## The side it opens from, for From Within.
@export var wall: NodePath  ## The wall it's in. The door is cut down together with it.
@export var open_time := 0.6  ## Seconds.

var is_open := false
var is_cut := false


func _ready() -> void:
	if Inventory.recall(self):
		swing(Inventory.recall(self), 0.0)


func _process(_delta: float) -> void:
	var cut: bool = get_node(wall).is_cut
	if cut != is_cut:
		is_cut = cut
		$Hinge/Stub.visible = cut
		$Hinge/Knob.visible = not cut
		if has_node("Hinge/Number"):
			$Hinge/Number.visible = not cut
		$Hinge/Leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if cut \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if not is_open:  # Clicks go straight through it, like through the wall.
			if cut:
				$Body.add_to_group("cutaway")
			else:
				$Body.remove_from_group("cutaway")


## Which side of the door the player is on: 1 is the front, -1 the back.
func side() -> int:
	return 1 if to_local(player.global_position).z > 0.0 else -1


## In front of the door, on the side the player can get to.
func get_walk_spot() -> Vector3:
	var near := Vector3(0, 0, 0.7 * side())
	return near if can_reach(near) or not can_reach(-near) else -near


func can_reach(spot: Vector3) -> bool:
	var goal := to_global(spot)
	var way := NavigationServer3D.map_get_path(get_world_3d().navigation_map, player.global_position, goal, true)
	return not way.is_empty() and player.flat(way[-1] - goal).length() < 0.4


func use() -> void:
	if lock == Lock.LOCKED:
		player.read(self, words if words else "It's locked.")
	elif lock == Lock.NEEDS_KEY and not Inventory.has(key):
		player.read(self, words)
	elif lock == Lock.FROM_WITHIN and side() != within:
		player.read(self, words)
	else:
		if lock == Lock.NEEDS_KEY:
			Inventory.say("Used: %s" % key.name)
		Inventory.remember(self, side())
		swing(side(), open_time)
		get_tree().call_group("walkable_area", "update")


## Open away from the side we're on. It stays open.
func swing(from_side: int, time: float) -> void:
	is_open = true
	remove_from_group("clickable")
	$Body.free()
	if time > 0.0:
		create_tween().tween_property($Hinge, "rotation_degrees:y", 100.0 * from_side, time)
	else:
		$Hinge.rotation_degrees.y = 100.0 * from_side
