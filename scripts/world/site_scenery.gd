extends RefCounted
## Petites traces d'approche érodées, sans collision ni modification des sites.
## Les tronçons trop pentus ou humides restent naturellement interrompus.

static func create(site: Node3D, landscape: Node3D, kind: String, index: int) -> MeshInstance3D:
	if landscape == null or not landscape.has_method("terrain_height_at"):
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = 1817 + index * 97
	var height_method := "visual_terrain_height_at" if landscape.has_method("visual_terrain_height_at") else "terrain_height_at"
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var start := 17.0 if kind == "ruin" else 3.2
	var base_angle := PI * 0.25 if kind == "ruin" else 0.0
	var count := 0
	# Une série de petites plaques irrégulières plutôt qu'une route géométrique.
	for i in 26:
		var step := float(i) * 0.54
		var length := start + step
		var offset := sin(step * 0.28 + index) * 1.1 + rng.randf_range(-0.3, 0.3)
		var center := Vector3(sin(base_angle) * length + offset, 0.0, cos(base_angle) * length)
		var radius := rng.randf_range(0.35, 0.66)
		var points: Array[Vector3] = []
		var low := INF
		var high := -INF
		var valid := true
		for j in 7:
			var angle := TAU * float(j) / 7.0
			var loc := center + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius * 0.7)
			var world := site.to_global(loc)
			if landscape.has_method("is_water") and landscape.call("is_water", world.x, world.z, 1.0):
				valid = false
				break
			var y := float(landscape.call(height_method, world.x, world.z))
			low = minf(low, y)
			high = maxf(high, y)
			world.y = y + 0.055
			points.append(site.to_local(world))
		if not valid or low < -8.0 or high - low > 0.5:
			continue
		var world_center := site.to_global(center)
		world_center.y = float(landscape.call(height_method, world_center.x, world_center.z)) + 0.055
		center = site.to_local(world_center)
		var tint := Color(0.49, 0.40, 0.30, rng.randf_range(0.15, 0.35))
		for j in points.size():
			surface.set_color(tint)
			surface.add_vertex(center)
			surface.set_color(Color(tint, 0.0))
			surface.add_vertex(points[j])
			surface.set_color(Color(tint, 0.0))
			surface.add_vertex(points[(j + 1) % points.size()])
		count += 1
	if count == 0:
		return null
	surface.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	var mesh := MeshInstance3D.new()
	mesh.name = "WeatheredApproach"
	mesh.mesh = surface.commit()
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.visibility_range_end = 65.0
	return mesh
