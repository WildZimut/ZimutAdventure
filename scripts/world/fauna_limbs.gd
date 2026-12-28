extends Skeleton3D
## Les pivots de locomotion restent les commandes des épaules et des hanches.
## Les quatre membres partagent une peau, avec flexion progressive au coude ou au genou.
const Paint := preload("res://scripts/visual/painted_model.gd")
var joints: Array[Node3D] = []
var jumping := false

func bind_limbs(model: Node3D, legs: Array, species: String) -> void:
	model.add_child(self)
	name = "LimbSkeleton"
	jumping = species in ["rabbit", "kangaroo"]
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	var sources: Array[MeshInstance3D] = []
	for i in legs.size():
		var joint := legs[i] as Node3D
		joints.append(joint)
		var upper := add_bone("Upper%d" % i)
		var lower := add_bone("Lower%d" % i)
		set_bone_parent(lower, upper)
		var bend := joint.position.y * 0.49
		var forward := 0.0
		if species == "kangaroo":
			bend = 0.22 if i < 2 else 0.28
			forward = 0.09 if i < 2 else 0.22
		set_bone_rest(upper, Transform3D(Basis.IDENTITY, joint.position))
		set_bone_rest(lower, Transform3D(Basis.IDENTITY, Vector3(0, -bend, forward)))
		for child in joint.get_children():
			var part := child as MeshInstance3D
			if part == null:
				continue
			sources.append(part)
			var transform_local := part.transform
			var normal_basis := transform_local.basis.inverse().transposed()
			var mat := part.material_override as StandardMaterial3D
			var tint := mat.albedo_color if mat != null else Color.WHITE
			for surface in part.mesh.get_surface_count():
				var arr := part.mesh.surface_get_arrays(surface)
				var offset := vertices.size()
				for k in arr[Mesh.ARRAY_VERTEX].size():
					var p: Vector3 = transform_local * arr[Mesh.ARRAY_VERTEX][k]
					var n: Vector3 = (normal_basis * arr[Mesh.ARRAY_NORMAL][k]).normalized()
					var mix_weight := smoothstep(bend * 0.67, bend * 1.33, -p.y)
					vertices.append(joint.position + p)
					normals.append(n)
					colors.append(arr[Mesh.ARRAY_COLOR][k] if arr[Mesh.ARRAY_COLOR] != null else tint)
					uv.append(Vector2(p.x + p.z * 0.7, p.y) * 2.4)
					bones.append_array(PackedInt32Array([upper, lower, 0, 0]))
					weights.append_array(PackedFloat32Array([1.0 - mix_weight, mix_weight, 0, 0]))
				if arr[Mesh.ARRAY_INDEX] == null:
					for k in arr[Mesh.ARRAY_VERTEX].size():
						indices.append(offset + k)
				else:
					for k in arr[Mesh.ARRAY_INDEX]:
						indices.append(offset + k)
	reset_bone_poses()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	Paint.finish_material(material, "fur")
	mesh.surface_set_material(0, material)
	var instance := MeshInstance3D.new()
	instance.name = "Limbs"
	instance.mesh = mesh
	instance.skin = create_skin_from_rest_transforms()
	instance.skeleton = NodePath("..")
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	for part in sources:
		part.get_parent().remove_child(part)
		part.queue_free()

func pose(phase: float, amplitude: float, delta: float) -> void:
	for i in joints.size():
		var opposite := i < 2 if jumping else i == 1 or i == 2
		var swing := maxf(0.0, cos(phase) * (-1.0 if opposite else 1.0))
		var flex := amplitude * swing * (0.78 if i < 2 else -0.85)
		var lower := i * 2 + 1
		var rotation_target := Quaternion(Vector3.RIGHT, flex)
		var bend := get_bone_pose_rotation(lower).slerp(rotation_target, 1.0 - exp(-18.0 * delta))
		set_bone_pose_rotation(lower, bend)
		set_bone_pose_rotation(i * 2, joints[i].quaternion * bend.inverse().slerp(Quaternion.IDENTITY, 0.55))
