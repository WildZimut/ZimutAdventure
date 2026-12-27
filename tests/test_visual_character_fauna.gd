extends SceneTree
## Validation des ressources visibles : peau, poids de skin, matériaux, cache et nouvelles
## anatomies. Ne remplace pas un contrôle du rendu GPU / des poses sur smartphone.
var failures := 0

func check(ok: bool, label: String) -> void:
	print("  ", "ok" if ok else "FAIL", " - ", label)
	if not ok:
		failures += 1

func make_hero(gender: String) -> Node3D:
	var hero := Node3D.new()
	hero.set_script(load("res://scripts/player/glb_hero.gd"))
	hero.set("profile", CharacterProfile.default_for(gender))
	root.add_child(hero)
	hero.call("load_model")
	return hero

func _init() -> void:
	await process_frame
	for gender in ["male", "female"]:
		var hero := make_hero(gender)
		var other := make_hero(gender)
		var original := (load("res://assets/characters/zimut_%s.glb" % gender) as PackedScene).instantiate()
		var base := original.find_child("Body_Head", true, false) as MeshInstance3D
		var head := hero.find_child("Body_Head", true, false) as MeshInstance3D
		var before := base.mesh.surface_get_arrays(0)
		var after := head.mesh.surface_get_arrays(0)
		check(before[Mesh.ARRAY_VERTEX] == after[Mesh.ARRAY_VERTEX] and before[Mesh.ARRAY_BONES] == after[Mesh.ARRAY_BONES] and before[Mesh.ARRAY_WEIGHTS] == after[Mesh.ARRAY_WEIGHTS], gender + " : positions et poids de la peau conservés")
		check(after[Mesh.ARRAY_COLOR].size() == after[Mesh.ARRAY_VERTEX].size() and before[Mesh.ARRAY_NORMAL] != after[Mesh.ARRAY_NORMAL], gender + " : couleurs peintes et normales retravaillées")
		check(head.mesh == other.find_child("Body_Head", true, false).mesh, gender + " : cache partagé")
		var eyes := hero.find_child("Eyes_Brown", true, false) as MeshInstance3D
		check(eyes.mesh.get_surface_count() == 5 and eyes.skin != null, gender + " : cinq couches du regard skinné")
		var valid := true
		var tris := 0
		for s in eyes.mesh.get_surface_count():
			var data := eyes.mesh.surface_get_arrays(s)
			var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
			tris += points.size() / 3
			if weights.size() != points.size() * 4:
				valid = false
				continue
			for i in points.size():
				var sum := weights[i*4] + weights[i*4+1] + weights[i*4+2] + weights[i*4+3]
				valid = valid and absf(sum - 1.0) < 0.001 and points[i].is_finite()
		check(valid and tris <= 1100, gender + " : poids normalisés et budget du regard")
		var nose := hero.find_child("Face_Nose", true, false) as MeshInstance3D
		check(nose.mesh.get_aabb().size.z < original.find_child("Face_Nose", true, false).mesh.get_aabb().size.z, gender + " : volume du nez réduit")
		var cloth := hero.find_child("Tunic" if gender == "male" else "Female_Dress_Bodice", true, false) as MeshInstance3D
		var mat := cloth.get_surface_override_material(0) as StandardMaterial3D
		check(mat != null and mat.albedo_texture != null and mat.vertex_color_use_as_albedo, gender + " : matière textile avec mipmaps")
		hero.call("set_gear", ["gear_backpack", "gear_hide_boots"])
		var pack := hero.find_child("Backpack", true, false) as MeshInstance3D
		check(pack.visible and pack.get_surface_override_material(0).albedo_texture != null, gender + " : sac modulaire conservé")
		original.free()
		hero.queue_free()
		other.queue_free()
	var wolf := AnimalRig.create("wolf", 1.0, 1.0, 42)
	root.add_child(wolf)
	var wolf2 := AnimalRig.create("wolf", 1.0, 1.0, 43)
	root.add_child(wolf2)
	var m := wolf.model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var m2 := wolf2.model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	check(m.mesh == m2.mesh and m.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] != null, "loups : pelage calculé une fois, partagé")
	wolf.update_motion(1.0, false, 0.1)
	var old_speed := wolf.animation_player.speed_scale
	wolf.update_motion(1.5, false, 0.01)
	check(wolf.animation_player.speed_scale > old_speed and wolf.animation_player.speed_scale < old_speed * 1.5, "cadence progressive")
	wolf.set("_far", true)
	wolf.animation_player.pause()
	wolf.update_motion(4.0, false, 0.1)
	check(not wolf.animation_player.is_playing(), "animation éloignée réellement suspendue")
	wolf.queue_free()
	wolf2.queue_free()
	var dingo := AnimalRig.create("dingo", 1.0, 1.0, 12)
	root.add_child(dingo)
	check(dingo.has_role("walk") and dingo.has_role("run"), "dingo : rig animé")
	dingo.queue_free()
	for species in ["rabbit", "kangaroo", "moose", "bear"]:
		var path := "res://scenes/world/predator.tscn" if species == "bear" else "res://scenes/world/passive_animal.tscn"
		var animal := (load(path) as PackedScene).instantiate() as CharacterBody3D
		animal.set("species", species)
		root.add_child(animal)
		animal.set_physics_process(false)
		await process_frame
		var model: Node3D = animal.get("_model")
		var legs: Array = animal.get("_legs")
		check(model != null and legs.size() == 4 and is_instance_valid(animal.get("_head")), species + " : anatomie et pivots")
		var meshes := model.find_children("*", "MeshInstance3D", true, false)
		check(meshes.size() <= 16, species + " : fusion par pivot (%d appels)" % meshes.size())
		var cfg: Dictionary = animal.get("_config")
		var shape := animal.get_node("CollisionShape3D").shape as CapsuleShape3D
		check(is_equal_approx(shape.radius, maxf(0.16, float(cfg["scale"]) * 0.35)), species + " : collision identique")
		animal.velocity = Vector3(3.0, 0, 0)
		animal.call("_animate", 0.1)
		if species in ["rabbit", "kangaroo"]:
			check(is_equal_approx(legs[2].rotation.x, legs[3].rotation.x), species + " : appuis arrière synchronisés")
		animal.queue_free()
	print("TEST_VISUAL_CHARACTER_FAUNA: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
