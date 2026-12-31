extends NavigationRegion3D
## Works out where people can walk, from the walls and furniture, when the game starts.
## Move the furniture around and this updates by itself.

@export var elbow_room := 0.35  ## How far to stay from walls and furniture (metres).


func _ready() -> void:
	add_to_group("walkable_area")
	update()


## Work it out again. Doors call this when they open.
func update() -> void:
	var area := NavigationMesh.new()
	area.cell_size = 0.05
	area.cell_height = 0.05
	area.agent_radius = elbow_room
	area.agent_height = 1.8
	area.agent_max_climb = 0.1
	area.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, area.cell_size)
	NavigationServer3D.map_set_cell_height(map, area.cell_height)

	var shapes := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(area, shapes, get_parent())
	NavigationServer3D.bake_from_source_geometry_data(area, shapes)
	navigation_mesh = area
