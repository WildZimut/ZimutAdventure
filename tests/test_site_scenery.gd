extends SceneTree

class FlatGround extends Node3D:
	func terrain_height_at(_x: float, _z: float) -> float:
		return 0.0
	func is_water(_x: float, _z: float, _margin: float) -> bool:
		return false

class WetGround extends FlatGround:
	func is_water(_x: float, _z: float, _margin: float) -> bool:
		return true

func _init() -> void:
	await process_frame
	var script = load("res://scripts/world/site_scenery.gd")
	var land := FlatGround.new()
	var wet := WetGround.new()
	var site := Node3D.new()
	root.add_child(land)
	root.add_child(wet)
	root.add_child(site)
	site.rotation.y = 1.4
	site.position = Vector3(15, 0, 32)
	var path := script.create(site, land, "cave", 2) as MeshInstance3D
	var ok := path != null and script.create(site, wet, "cave", 2) == null
	if path != null:
		site.add_child(path)
		var vertices: PackedVector3Array = path.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		ok = ok and vertices.size() == 26 * 7 * 3 and path.get_child_count() == 0
		for v in vertices:
			ok = ok and absf(site.to_global(v).y - 0.055) < 0.001
	print("TEST_SITE_SCENERY: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
