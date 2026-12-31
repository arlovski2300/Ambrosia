@tool
extends StaticBody3D
## The motel desk lady. Sits with her feet up, reading, and looks up when bothered.
## (@tool means she also sits down in the editor, not only in the game.)

@export var display_name := "Desk Lady"
@export_file("*.txt") var dialogue_file := "res://dialogue/desk_lady.txt"  ## What she says.

@export var talk_spot := Vector3(0, 0, 1.55)  ## Where to stand when talking to her.

@export_group("Pose")
@export var frames_per_second := 12.0  ## Lower = choppier, like an old game.
@export var hip_height := 1.0
@export var lean_back := 20.0  ## Degrees.
@export var feet_spot := Vector3(0.17, 1.19, 0.6)  ## Where her crossed ankles rest.
@export var book_spot := Vector3(-0.02, 1.4, 0.31)  ## Where she holds the book while reading.
@export var notice_distance := 2.2  ## Glances up when the player comes this close.

@onready var model: Node3D = $Model
@onready var book: Node3D = $Book
@onready var page: Node3D = $Book/TurningPage
@onready var skeleton: Skeleton3D = model.find_child("Skeleton3D", true, false)

var talking_to: Node3D = null
var time := 0.0
var clock := 0.0
var attention := 0.0  # 0 = reading, 1 = glaring at someone.
var look_yaw := 0.0
var glance_left := 0.0
var was_near := false
var turns := {}  # How far each bone is rotated from its rest pose.
var places := {}  # Where each bone ends up.


func _ready() -> void:
	sit()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	# Only change the pose a few times per second.
	clock += delta
	if clock < 1.0 / frames_per_second:
		return
	delta = clock
	clock = 0.0
	time += delta

	# Glance up when the player walks over, then go back to reading.
	var player: Node3D = get_tree().get_first_node_in_group("player")
	var to_player := to_local(player.global_position) if player else Vector3.BACK * 9.0
	var near := to_player.length() < notice_distance and to_player.z > 0.0
	if near and not was_near:
		glance_left = 1.8
	was_near = near
	glance_left -= delta

	var wanted := 1.0 if talking_to else (0.55 if glance_left > 0.0 else 0.0)
	attention = lerpf(attention, wanted, 1.0 - exp(-4.5 * delta))
	var wanted_yaw := clampf(atan2(to_player.x, to_player.z), -0.9, 0.9) if wanted > 0.0 else 0.0
	look_yaw = lerp_angle(look_yaw, wanted_yaw, 1.0 - exp(-4.5 * delta))
	sit()


func sit() -> void:
	turns.clear()
	places.clear()
	var size := model.scale.x
	var breath := sin(time * 1.5)
	var hips := bone("Hips")
	places[hips] = Vector3(0, hip_height, 0) / size
	turns[hips] = tilt(-lean_back)

	# Back, neck and head. Reading looks down; attention lifts the eyes to the player.
	turns[bone("Spine")] = tilt(-lean_back + 11.0)
	turns[bone("Spine1")] = tilt(-lean_back + 20.0 + breath * 0.4)
	turns[bone("Spine2")] = tilt(-lean_back + 28.0 + breath * 0.8)
	var nod := lerpf(26.0 + sin(time * 0.35) * 1.5, 2.0, attention)
	var scan := sin(time * 1.1) * 0.035 * (1.0 - attention)  # Eyes moving along the lines.
	turns[bone("Neck")] = Quaternion(Vector3.UP, look_yaw * 0.4 + scan) * tilt(nod * 0.4 - 2.0)
	turns[bone("Head")] = Quaternion(Vector3.UP, look_yaw * 0.85 + scan) * tilt(nod)

	place("LeftUpLeg")
	place("RightUpLeg")
	# Right ankle crossed over the left, with an impatient little foot waggle.
	var waggle := sin(time * 2.3) * (0.5 + 0.5 * sin(time * 0.31)) * 7.0
	bend("LeftUpLeg", "LeftLeg", "LeftFoot", (feet_spot + Vector3(-0.02, 0, 0)) / size, Vector3(0.25, 1, 0))
	bend("RightUpLeg", "RightLeg", "RightFoot", (feet_spot + Vector3(0.05, 0.1, -0.02)) / size, Vector3(-0.25, 1, 0))
	turns[bone("LeftFoot")] = Quaternion(Vector3.UP, 0.3) * tilt(-62.0)
	turns[bone("RightFoot")] = Quaternion(Vector3.UP, -0.15) * tilt(-60.0 + waggle)

	# The book, lowered when she's glaring at you.
	var turning := page_turn()
	var spot := book_spot + Vector3(0, -0.12 * attention + breath * 0.003, -0.05 * attention)
	var book_tilt := lerpf(-28.0, -58.0, attention)
	book.transform = Transform3D(Basis(tilt(book_tilt)), spot)
	page.visible = turning > 0.0 and turning < 1.0
	page.rotation.y = lerpf(0.25, PI - 0.25, smoothstep(0.0, 1.0, turning))

	# Hands hold the lower outside corners. Her left hand is on +X.
	for side in [1.0, -1.0]:
		var word := "Left" if side > 0.0 else "Right"
		place(word + "Shoulder")
		place(word + "Arm")
		var grip := Vector3(0.155 * side, -0.135, 0.035)
		if side < 0.0 and turning > 0.0 and turning < 1.0:
			var reach := sin(turning * PI)
			grip += Vector3(0.1, 0.06, -0.1) * reach  # Reach over to turn the page.
		var wrist: Vector3 = book.transform * grip
		bend(word + "Arm", word + "ForeArm", word + "Hand", wrist / size, Vector3(0.3 * side, -1, -0.1))
		# Fingers go up behind the cover, palm towards the book.
		var fingers := (book.basis * Vector3(-0.4 * side, 0.9, 0.03)).normalized()
		var palm := (book.basis * Vector3(-0.25 * side, 0.0, -0.95)).normalized()
		turns[bone(word + "Hand")] = aim_hand(side, fingers, palm)
		curl_fingers(word, side)

	apply_pose()


## 0 to 1 while a page is being turned, which happens every 11 seconds.
func page_turn() -> float:
	if attention > 0.15:
		return 0.0
	return clampf((fposmod(time, 11.0) - 9.5) / 1.1, 0.0, 1.0)


# ---- Posing helpers ----

func tilt(degrees: float) -> Quaternion:
	return Quaternion(Vector3.RIGHT, deg_to_rad(degrees))


func bone(part: String) -> int:
	return skeleton.find_bone("mixamorig_" + part)


func rest(part: String) -> Vector3:
	return skeleton.get_bone_global_rest(bone(part)).origin


## Work out where a bone is, from the bones it's attached to.
func place(part: String) -> Vector3:
	return place_bone(bone(part))


func place_bone(i: int) -> Vector3:
	if not places.has(i):
		var parent := skeleton.get_bone_parent(i)
		var from_parent := skeleton.get_bone_global_rest(i).origin - skeleton.get_bone_global_rest(parent).origin
		places[i] = place_bone(parent) + turn_of(parent) * from_parent
	return places[i]


func turn_of(i: int) -> Quaternion:
	if i < 0:
		return Quaternion.IDENTITY
	if not turns.has(i):
		return turn_of(skeleton.get_bone_parent(i))
	return turns[i]


## Bend an arm or leg so its end reaches a spot. "pole" is where the elbow or knee points.
func bend(upper: String, lower: String, end: String, goal: Vector3, pole: Vector3) -> void:
	var start := place(upper)
	var a := rest(upper).distance_to(rest(lower))
	var b := rest(lower).distance_to(rest(end))
	var way := (goal - start).normalized()
	var reach := clampf(start.distance_to(goal), 0.05, (a + b) * 0.998)
	var along := (a * a + reach * reach - b * b) / (2.0 * reach)
	var out := sqrt(maxf(a * a - along * along, 0.0))
	var side := (pole - way * pole.dot(way)).normalized()
	var joint := start + way * along + side * out
	turns[bone(upper)] = Quaternion((rest(lower) - rest(upper)).normalized(), (joint - start).normalized())
	turns[bone(lower)] = Quaternion((rest(end) - rest(lower)).normalized(), (start + way * reach - joint).normalized())
	places[bone(lower)] = joint
	places[bone(end)] = start + way * reach


func aim_hand(side: float, fingers: Vector3, palm: Vector3) -> Quaternion:
	var now := Basis(Vector3.RIGHT * side, Vector3.DOWN, (Vector3.RIGHT * side).cross(Vector3.DOWN))
	palm = (palm - fingers * palm.dot(fingers)).normalized()
	var wanted := Basis(fingers, palm, fingers.cross(palm))
	return (wanted * now.inverse()).get_rotation_quaternion()


func curl_fingers(word: String, side: float) -> void:
	var hand: Quaternion = turns[bone(word + "Hand")]
	var axis := (Vector3.RIGHT * side).cross(Vector3.DOWN)
	for finger in ["Index", "Middle", "Ring", "Pinky"]:
		for joint in 3:
			turns[bone("%sHand%s%d" % [word, finger, joint + 1])] = hand * Quaternion(axis, deg_to_rad([2.0, 8.0, 10.0][joint]))
	for joint in 3:
		turns[bone("%sHandThumb%d" % [word, joint + 1])] = hand * Quaternion(axis, deg_to_rad([30.0, 20.0, 15.0][joint]))


func apply_pose() -> void:
	for i in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(i)
		if turns.has(i):
			var here := turn_of(i) * skeleton.get_bone_global_rest(i).basis.get_rotation_quaternion()
			var above := Quaternion.IDENTITY
			if parent >= 0:
				above = turn_of(parent) * skeleton.get_bone_global_rest(parent).basis.get_rotation_quaternion()
			skeleton.set_bone_pose_rotation(i, (above.inverse() * here).normalized())
		else:
			skeleton.set_bone_pose_rotation(i, skeleton.get_bone_rest(i).basis.get_rotation_quaternion())
		skeleton.set_bone_pose_position(i, places[i] if parent < 0 else skeleton.get_bone_rest(i).origin)