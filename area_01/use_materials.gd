@tool
extends EditorScenePostImport
## Runs when a model is imported: swaps each material for the one with the same name in
## area_01/materials, so changing a material there changes it on every model.


func _post_import(scene: Node) -> Object:
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(i)
			var path := "res://area_01/materials/%s.tres" % (material.resource_name if material else "")
			if ResourceLoader.exists(path):
				mesh.mesh.surface_set_material(i, load(path))
	return scene
