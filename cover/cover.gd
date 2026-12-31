extends RefCounted
## One side of a wall or a piece of furniture, as something to hide against.
## This is only the measuring and the rules. It never moves or draws anything.

# ---- Settings you can play with ----
const LOW_PENALTY := 20  ## Taken off an attacker's accuracy by low cover, in percent.
const TALL_PENALTY := 40  ## The same for walls and tall furniture.
const FULL_COVER_ANGLE := 45.0  ## Up to this many degrees off straight across, cover works fully...
const NO_COVER_ANGLE := 90.0  ## ...then it fades away evenly, to nothing at this angle.
const TALL_FROM := 1.6  ## Anything this high is stood against. Anything lower is crouched behind.

# ---- Measured to fit the characters ----
const LOWEST := 0.75  # Lower things than this can't hide anyone.
const SHORTEST := 0.8  # Nor can shorter sides.
const LOW_GAP := 0.5  # How far from the furniture you crouch.
const TALL_GAP := 0.4  # How far from the wall you stand.
const END_GAP := 0.3  # How far from the end of the side you stay.

var is_tall := false
var length := 0.0
var start := Vector2.ZERO  # Where the side begins, on the floor (x and z).
var along := Vector2.ZERO  # The direction it runs in.
var out := Vector2.ZERO  # The direction straight out from it.


## Every side of a box standing on the floor that's big enough to hide against.
static func sides_of(shape: CollisionShape3D) -> Array:
	var sides := []
	var box := shape.shape as BoxShape3D
	if not box:
		return sides
	var height := box.size.y * shape.global_basis.get_scale().y
	var top := shape.global_position.y + height * 0.5
	if top < LOWEST or top - height > 0.3:
		return sides  # Too low, or hanging on a wall.
	var corners: Array[Vector2] = []
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var place := shape.global_transform * Vector3(corner.x * box.size.x * 0.5, 0, corner.y * box.size.z * 0.5)
		corners.append(Vector2(place.x, place.z))
	for i in 4:
		var side := new()
		side.is_tall = top >= TALL_FROM
		side.start = corners[i]
		side.length = corners[i].distance_to(corners[(i + 1) % 4])
		side.along = (corners[(i + 1) % 4] - corners[i]).normalized()
		side.out = (corners[(i + 1) % 4] - corners[(i + 2) % 4]).normalized()
		if side.length >= SHORTEST:
			sides.append(side)
	return sides


## How far along the side a place is, in metres. Places past an end count as that end.
func measure(place: Vector3) -> float:
	return clampf((Vector2(place.x, place.z) - start).dot(along), END_GAP, length - END_GAP)


## Where to stand to hide that far along the side.
func spot_at(distance: float) -> Vector3:
	var spot := start + along * distance + out * (TALL_GAP if is_tall else LOW_GAP)
	return Vector3(spot.x, 0, spot.y)


## Which way to look: at low furniture, but with your back against a wall.
func facing() -> Vector3:
	return Vector3(out.x, 0, out.y) * (1.0 if is_tall else -1.0)


## How well this protects someone hiding at a spot from an attacker: 0 is not at all, 1 is fully.
func get_protection(attacker: Vector3, spot: Vector3) -> float:
	var from := Vector2(attacker.x, attacker.z)
	if (from - start).dot(out) >= 0.0:
		return 0.0  # The attacker is on the same side as us.
	var angle := rad_to_deg(absf((from - Vector2(spot.x, spot.z)).angle_to(-out)))
	return clampf(inverse_lerp(NO_COVER_ANGLE, FULL_COVER_ANGLE, angle), 0.0, 1.0)


## What to take off an attacker's accuracy, in percent.
func get_penalty(attacker: Vector3, spot: Vector3) -> int:
	return roundi((TALL_PENALTY if is_tall else LOW_PENALTY) * get_protection(attacker, spot))
