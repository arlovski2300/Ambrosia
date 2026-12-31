extends SkeletonModifier3D
## Poses a character in cover, on top of whatever animation is playing. The animations
## themselves aren't changed.
##
## - Low cover: down on one knee. Shuffles sideways in a crouch when moving.
## - Tall cover: back against the wall. Sidesteps when moving.
##
## "influence" is how much of the pose is used: 0 = none, 1 = all of it.
## Places are in metres from the character's feet: x is their left, y is up, z is forward.

# ---- Settings you can play with ----
var stride := 0.6  ## Metres covered by one step of each foot.
var step_height := 0.07
var low_lean := 40.0  ## Degrees the back leans forward behind low cover, to keep the head down.
var wall_lean := -4.0  ## Against a wall they lean back a little.

var is_tall := false
var moving := 0.0  # 0 = holding still, 1 = moving along the cover.
var travelled := 0.0  # Metres moved to their left, which drives the feet.


func _process_modification_with_delta(_delta: float) -> void:
	if not get_skeleton():
		return
	# Walking swings the whole body, so calm it down while sidestepping.
	for part in ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head"]:
		settle(part)
	if is_tall:
		stand_against_wall()
	else:
		crouch()


func stand_against_wall() -> void:
	set_hips(Vector3(0, 0.96, -0.2))
	turn("Spine", wall_lean)
	turn("Neck", -wall_lean)
	for side: float in [1.0, -1.0]:
		var word := "Left" if side > 0.0 else "Right"
		var foot := Vector3(0.15 * side, 0.12, -0.02) + step(side) * moving
		bend(word + "UpLeg", word + "Leg", word + "Foot", foot, Vector3(0.15 * side, 0, 1))
		aim_foot(word, 0.0)
		# Hands low, feeling along the wall.
		var hand := Vector3(0.36 * side, 0.92, -0.22)
		bend(word + "Arm", word + "ForeArm", word + "Hand", hand, Vector3(side, 0, -0.2))


func crouch() -> void:
	set_hips(Vector3(0, 0.44, -0.13).lerp(Vector3(0, 0.46, -0.2), moving))
	turn("Spine", low_lean)
	turn("Neck", -low_lean * 0.7)
	for side: float in [1.0, -1.0]:
		var word := "Left" if side > 0.0 else "Right"
		# Kneeling: left foot flat in front, right foot behind with that knee down.
		var foot := Vector3(0.13, 0.12, 0.05) if side > 0.0 else Vector3(-0.13, 0.13, -0.61)
		var knee := Vector3(0.1, 1, 1) if side > 0.0 else Vector3(-0.1, -1, 1)
		var pitch := 0.0 if side > 0.0 else 65.0
		# Moving: both feet flat, stepping sideways.
		foot = foot.lerp(Vector3(0.18 * side, 0.12, -0.08) + step(side), moving)
		knee = knee.lerp(Vector3(0.35 * side, 0.6, 1), moving)
		bend(word + "UpLeg", word + "Leg", word + "Foot", foot, knee)
		aim_foot(word, lerpf(pitch, 0.0, moving))
		if side > 0.0 or moving > 0.0:
			var still := Vector3(0.14, 0.56, 0.13) if side > 0.0 else Vector3(-0.28, 0.4, 0.0)
			var hand := still.lerp(Vector3(0.2 * side, 0.55, 0.2), moving)
			bend(word + "Arm", word + "ForeArm", word + "Hand", hand, Vector3(side, -0.6, -0.3))


## Where a foot is in its sidestep. Half the time it stays put on the floor, half it swings.
func step(side: float) -> Vector3:
	var phase := fposmod(travelled / stride + (0.0 if side > 0.0 else 0.5), 1.0)
	if phase < 0.5:
		return Vector3(stride * (0.25 - phase), 0, 0)
	return Vector3(stride * (phase - 0.75), sin((phase - 0.5) * TAU) * step_height, 0)


# ---- Posing helpers ----

func bone(part: String) -> int:
	return get_skeleton().find_bone("mixamorig_" + part)


func place(part: String) -> Vector3:
	return get_skeleton().get_bone_global_pose(bone(part)).origin


## Take the animation's movement out of a bone.
func settle(part: String) -> void:
	var i := bone(part)
	var still := get_skeleton().get_bone_rest(i).basis.get_rotation_quaternion()
	get_skeleton().set_bone_pose_rotation(i, get_skeleton().get_bone_pose_rotation(i).slerp(still, moving))


func set_hips(spot: Vector3) -> void:
	var pose := get_skeleton().get_bone_global_pose(bone("Hips"))
	pose.origin = spot
	get_skeleton().set_bone_global_pose(bone("Hips"), pose)


## Tilt a bone forward.
func turn(part: String, degrees: float) -> void:
	rotate_bone(part, Quaternion(Vector3.RIGHT, deg_to_rad(degrees)))


func rotate_bone(part: String, by: Quaternion) -> void:
	var pose := get_skeleton().get_bone_global_pose(bone(part))
	pose.basis = Basis(by) * pose.basis
	get_skeleton().set_bone_global_pose(bone(part), pose)


## Bend an arm or leg so its end reaches a spot. "pole" is where the elbow or knee points.
func bend(upper: String, lower: String, end: String, goal: Vector3, pole: Vector3) -> void:
	var start := place(upper)
	var a := start.distance_to(place(lower))
	var b := place(lower).distance_to(place(end))
	var way := (goal - start).normalized()
	var reach := clampf(start.distance_to(goal), absf(a - b) + 0.01, (a + b) * 0.998)
	var along := (a * a + reach * reach - b * b) / (2.0 * reach)
	var out := sqrt(maxf(a * a - along * along, 0.0))
	var joint := start + way * along + (pole - way * pole.dot(way)).normalized() * out
	rotate_bone(upper, Quaternion((place(lower) - start).normalized(), (joint - start).normalized()))
	var tip := start + way * reach
	rotate_bone(lower, Quaternion((place(end) - place(lower)).normalized(), (tip - joint).normalized()))


## Point a foot straight ahead, pitched down by some degrees.
func aim_foot(side: String, pitch: float) -> void:
	var i := bone(side + "Foot")
	var pose := get_skeleton().get_bone_global_pose(i)
	pose.basis = Basis(Vector3.RIGHT, deg_to_rad(pitch)) * get_skeleton().get_bone_global_rest(i).basis
	get_skeleton().set_bone_global_pose(i, pose)
