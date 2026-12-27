extends SceneTree
## Panoramas par région, végétation esthétique indépendante, budget et qualité.
var _failures := 0

func _check(ok: bool, label: String) -> void:
	print("  ", "ok" if ok else "FAIL", " - ", label)
	if not ok:
		_failures += 1

func _init() -> void:
	await process_frame
	var rm := root.get_node("RegionManager")
	rm.call("clear_for_test")
	var guard := root.get_node("PerformanceGuard")
	var clock := root.get_node("DayNightCycle")
	clock.set("enabled", false)
	var previous_signature: Array = []
	var reference_props: Array = []
	for profile: String in ["western", "outback", "canada"]:
		rm.set("current_region", profile)
		var world := (load(rm.call("scene_for", profile)) as PackedScene).instantiate()
		root.add_child(world)
		await process_frame
		await process_frame
		var land := world.get_node("Landscape")
		_check(land.scenic_profile == profile, profile + " : profil propre à la scène")
		var horizon := land.get_node("Horizon/Mesas") as MeshInstance3D
		var bounds := horizon.mesh.get_aabb()
		var hm := horizon.mesh.surface_get_material(0) as ShaderMaterial
		var vertices: PackedVector3Array = horizon.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = horizon.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray = horizon.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var tops := 0
		var correct_orientation := true
		for i in range(0, vertices.size(), 3):
			if vertices[i].y > land.HORIZON_GROUND_Y + 1.0 and maxf(absf(vertices[i].x), absf(vertices[i].z)) < land.terrain_size * 0.5 + 40.0:
				correct_orientation = false
			if colors[i].g > 0.99 and colors[i+1].g > 0.99 and colors[i+2].g > 0.99:
				tops += 1
				if normals[i].y < 0.5:
					correct_orientation = false
		_check(tops > 0 and correct_orientation, profile + " : sommets visibles et relief hors de la carte")
		var signature := [bounds, vertices.size(), hm.get_shader_parameter("rock_red")]
		_check(signature != previous_signature, profile + " : relief et teinte distincts")
		_check(vertices.size() <= 15000 and horizon.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			profile + " : panorama en un maillage léger sans ombres")
		if profile == "canada":
			_check(bounds.end.y > 260.0 and is_equal_approx(float(hm.get_shader_parameter("alpine")), 1.0), "Canada : sommets alpins enneigés")
		previous_signature = signature
		var cover := land.get_node("ScenicGroundCover")
		var positions: Array = cover.placements
		_check(positions.size() > 900 and positions.size() <= cover.MAX_TUFTS, profile + " : touffes plafonnées (%d)" % positions.size())
		var valid := true
		var grounded := true
		for p: Vector3 in positions:
			if absf(p.y - land.visual_terrain_height_at(p.x, p.z) + 0.06) > 0.005:
				grounded = false
			if land.is_water(p.x, p.z, 2.2) or Vector2(p.x, p.z).distance_to(Vector2(40, -30)) < 22.0:
				valid = false
				break
		_check(valid, profile + " : camp et eau libres")
		_check(grounded, profile + " : touffes ancrées au triangle rendu")
		var historical: Array = land.prop_placements.duplicate()
		if reference_props.is_empty():
			reference_props = historical
		else:
			_check(reference_props == historical, profile + " : placement de gameplay inchangé entre régions")
		guard.call("set_level", 2)
		var reduced := 0
		for mm: MultiMeshInstance3D in cover.get_children():
			reduced += mm.multimesh.visible_instance_count
			_check_chunk(mm)
		_check(reduced > 0 and reduced < positions.size() * 0.45, profile + " : densité réduite en qualité basse")
		var environment: Environment = world.get_node("WorldEnvironment").environment
		clock.call("set_hour", 18.0)
		_check(not environment.glow_enabled, profile + " : le cycle jour/nuit respecte le mode bas")
		guard.call("set_level", 0)
		var restored := 0
		for mm: MultiMeshInstance3D in cover.get_children():
			restored += mm.multimesh.visible_instance_count
		_check(restored == positions.size() and environment.glow_enabled, profile + " : qualité haute restaurée")
		world.queue_free()
		await process_frame
		await process_frame
	rm.call("clear_for_test")
	print("TEST_SCENIC_IMMERSION: ", "PASS" if _failures == 0 else "FAIL")
	quit(0 if _failures == 0 else 1)

func _check_chunk(chunk: MultiMeshInstance3D) -> void:
	if chunk.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or chunk.visibility_range_end > 100.0:
		_failures += 1
