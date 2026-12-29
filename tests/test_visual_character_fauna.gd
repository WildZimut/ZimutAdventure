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
	var trapper = load("res://scripts/interaction/npc.gd").create("npc_trapper")
	root.add_child(trapper)
	check(trapper.find_child("Body_Head", true, false) != null, "Trappeur GLB")
	check(trapper.get_quest() == "quest_trapper", "Quête du trappeur")
	trapper.free()
	var hen = load("res://scenes/world/domestic_animal.tscn").instantiate()
	hen.species = "chicken"
	root.add_child(hen)
	for frame in 30:
		hen._animate(0.1)
	check(absf(hen._model.scale.y / hen._model.scale.x - 1.0) < 0.02, "Respiration poule")
	hen.free()
	for gender in ["male", "female"]:
		var hero := make_hero(gender)
		var other := make_hero(gender)
		var original := (load("res://assets/characters/zimut_%s.glb" % gender) as PackedScene).instantiate()
		var base := original.find_child("Body_Head", true, false) as MeshInstance3D
		var head := hero.find_child("Body_Head", true, false) as MeshInstance3D
		var before := base.mesh.surface_get_arrays(0)
		var after := head.mesh.surface_get_arrays(0)
		check(before[Mesh.ARRAY_VERTEX].size() == after[Mesh.ARRAY_VERTEX].size() and before[Mesh.ARRAY_BONES] == after[Mesh.ARRAY_BONES] and before[Mesh.ARRAY_WEIGHTS] == after[Mesh.ARRAY_WEIGHTS], gender + " : nombre de sommets et poids de la peau conservés")
		check(after[Mesh.ARRAY_COLOR].size() == after[Mesh.ARRAY_VERTEX].size() and before[Mesh.ARRAY_NORMAL] != after[Mesh.ARRAY_NORMAL], gender + " : couleurs peintes et normales retravaillées")
		check(head.mesh == other.find_child("Body_Head", true, false).mesh, gender + " : cache partagé")
		var stable := true
		var changed := false
		for i in before[Mesh.ARRAY_VERTEX].size():
			var v: Vector3 = before[Mesh.ARRAY_VERTEX][i]
			var refined: Vector3 = after[Mesh.ARRAY_VERTEX][i]
			var h := (v.y - base.mesh.get_aabb().position.y) / base.mesh.get_aabb().size.y
			if h > 0.42:
				stable = stable and v == refined
			else:
				changed = changed or absf(refined.x) < absf(v.x)
		check(stable and changed, gender + " : menton affiné, contour des yeux préservé")
		var neck := hero.find_child("Body_Neck", true, false) as MeshInstance3D
		var src_neck := original.find_child("Body_Neck", true, false) as MeshInstance3D
		var original_neck: PackedVector3Array = src_neck.mesh.surface_get_arrays(0)[0]
		var refined_neck: PackedVector3Array = neck.mesh.surface_get_arrays(0)[0]
		var seam := {}
		for i in original_neck.size():
			seam[original_neck[i]] = refined_neck[i]
		var shared := 0
		var joined := true
		for i in before[Mesh.ARRAY_VERTEX].size():
			var v: Vector3 = before[Mesh.ARRAY_VERTEX][i]
			if seam.has(v):
				shared += 1
				joined = joined and seam[v] == after[Mesh.ARRAY_VERTEX][i]
		check(shared > 0 and joined, gender + " : couture du cou fermée")
		var hands := hero.find_child("Body_Hands", true, false) as MeshInstance3D
		var palms := hands.mesh.surface_get_arrays(0)
		var aligned: bool = palms[Mesh.ARRAY_VERTEX].size() == 600
		for i in palms[Mesh.ARRAY_VERTEX].size():
			var side := "LeftHand" if palms[Mesh.ARRAY_VERTEX][i].x < 0 else "RightHand"
			var joint := String(hands.skin.get_bind_name(palms[Mesh.ARRAY_BONES][i*4]))
			aligned = aligned and joint.ends_with(side) and palms[Mesh.ARRAY_WEIGHTS][i*4] == 1.0
		check(aligned, gender + " : doigts attachés à la bonne main")
		var shoes := hero.find_child("Shoes", true, false) as MeshInstance3D
		var shoe := shoes.mesh.surface_get_arrays(0)
		var fits: bool = shoe[Mesh.ARRAY_VERTEX].size() == 772
		for i in shoe[Mesh.ARRAY_VERTEX].size():
			var side := "Left" if shoe[Mesh.ARRAY_VERTEX][i].x < 0 else "Right"
			var bind := String(shoes.skin.get_bind_name(shoe[Mesh.ARRAY_BONES][i*4]))
			fits = fits and bind.ends_with(side + "Foot")
			fits = fits and absf(shoe[Mesh.ARRAY_WEIGHTS][i*4] + shoe[Mesh.ARRAY_WEIGHTS][i*4+1] - 1.0) < 0.0001
		check(fits, gender + " : pieds distincts et transition des orteils")
		var cap := "Hair_Short" if gender == "male" else "Female_Hair_Long_Cap"
		var locks := hero.find_child(cap, true, false) as MeshInstance3D
		var previous := original.find_child(cap, true, false) as MeshInstance3D
		check(locks.mesh.get_surface_count() == 1 and locks.mesh.surface_get_arrays(0)[0].size() > previous.mesh.surface_get_arrays(0)[0].size(), gender + " : mèches intégrées")
		var eyes := hero.find_child("Eyes_Brown", true, false) as MeshInstance3D
		check(eyes.mesh.get_surface_count() == 5 and eyes.skin != null, gender + " : cinq couches du regard skinné")
		hero.set("_blink_offset", 0.0)
		hero.set("_time", 3.2)
		hero.call("_animate_details")
		check(eyes.get_blend_shape_count() == 1 and eyes.get_blend_shape_value(0) > 0.99, gender + " : fermeture")
		hero.set("_time", 3.5)
		hero.call("set_gear", ["armor_fur_cloak"])
		hero.set("_walk_w", 1.0)
		hero.set("_run_w", 1.0)
		hero.call("_animate_details")
		var cape := hero.find_child("Fur_Cape", true, false) as MeshInstance3D
		check(cape.visible and cape.get_blend_shape_value(0) > 0.4, gender + " : cape en course")
		check(eyes.get_blend_shape_value(0) < 0.01, gender + " : réouverture")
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
		var rig := model.get_node("LimbSkeleton") as Skeleton3D
		var limbs := rig.get_node("Limbs") as MeshInstance3D
		check(rig.get_bone_count() == 8 and limbs.skin.get_bind_count() == 8, species + " : squelette et peau")
		var limb_data := limbs.mesh.surface_get_arrays(0)
		var normalized := true
		var blend := false
		var weights: PackedFloat32Array = limb_data[Mesh.ARRAY_WEIGHTS]
		for k in range(0, weights.size(), 4):
			normalized = normalized and absf(weights[k] + weights[k+1] - 1.0) < 0.0001
			blend = blend or (weights[k] > 0.0 and weights[k+1] > 0.0)
		check(normalized and blend, species + " : transition de poids progressive")
		rig.call("pose", 0.0, 0.5, 0.1)
		check(rig.get_bone_pose_rotation(5).angle_to(Quaternion.IDENTITY) > 0.05 or rig.get_bone_pose_rotation(1).angle_to(Quaternion.IDENTITY) > 0.05, species + " : articulation active")
		var cfg: Dictionary = animal.get("_config")
		var shape := animal.get_node("CollisionShape3D").shape as CapsuleShape3D
		check(is_equal_approx(shape.radius, maxf(0.16, float(cfg["scale"]) * 0.35)), species + " : collision identique")
		animal.velocity = Vector3(3.0, 0, 0)
		animal.call("_animate", 0.1)
		if species in ["rabbit", "kangaroo"]:
			check(is_equal_approx(legs[2].rotation.x, legs[3].rotation.x), species + " : appuis arrière synchronisés")
		animal.queue_free()
	var scene := load("res://scenes/world/passive_animal.tscn") as PackedScene
	var deer := scene.instantiate() as Node3D
	var peer := scene.instantiate() as Node3D
	peer.position.x = 6.0
	root.add_child(deer)
	root.add_child(peer)
	var solo := Vector3(-8,0,0)
	check(deer.call("_herd_target", solo).x > solo.x, "cohésion locale")
	peer.set("_fleeing", true)
	check(deer.call("_herd_target", solo) == solo, "exclusion des animaux en fuite")
	deer.queue_free()
	peer.queue_free()
	print("TEST_VISUAL_CHARACTER_FAUNA: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
