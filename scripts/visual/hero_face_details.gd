extends RefCounted
## Petites formes dessinées sur le visage en pose de repos. Les triangles suivent la
## surface du crâne, avec ses poids de skin interpolés ; les deux genres et tous les
## portraits utilisent la même méthode, sans nouveau rig ni accessoire flottant.

static var _cache: Dictionary = {}
const SEGMENTS := 20
const RINGS := 3

static func create(original_eyes: Mesh, head: Mesh) -> Mesh:
	if original_eyes == null or head == null or head.get_surface_count() == 0:
		return original_eyes
	var eye_key := original_eyes.resource_path if not original_eyes.resource_path.is_empty() else str(original_eyes.get_instance_id())
	var head_key := head.resource_path if not head.resource_path.is_empty() else str(head.get_instance_id())
	var key := eye_key + ":" + head_key
	if _cache.has(key):
		return _cache[key]
	var arr := head.surface_get_arrays(0)
	if arr[Mesh.ARRAY_BONES] == null or arr[Mesh.ARRAY_BONES].size() != arr[Mesh.ARRAY_VERTEX].size() * 4:
		return original_eyes
	var eyes := original_eyes.get_aabb()
	var head_bounds := head.get_aabb()
	var ratio := head_bounds.size.y / 0.246555
	var center_y := eyes.get_center().y
	var center_x := eyes.size.x * 0.335
	var result := ArrayMesh.new()
	result.add_blend_shape("Blink")
	result.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	# Les deux yeux partagent chaque surface pour limiter les appels de dessin.
	var palette := [
		["eye_ivory", Color(0.72, 0.68, 0.59)],
		["eyes_brown", Color(0.1, 0.055, 0.025)],
		["eye_pupil", Color(0.025, 0.018, 0.016)],
		["eye_catchlight", Color(0.98, 0.95, 0.88)],
		["eyebrow", Color(0.12, 0.065, 0.035)],
	]
	for layer in palette.size():
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side in [-1.0, 1.0]:
			var center := Vector2(side * center_x, center_y)
			match layer:
				0:
					_patch(tool, arr, center, center, Vector2(0.019, 0.0095) * ratio, ratio, 0.0016, true)
				1:
					_patch(tool, arr, center, center + Vector2(0.0, 0.0007) * ratio, Vector2(0.0080, 0.0085) * ratio, ratio, 0.0026)
				2:
					_patch(tool, arr, center, center + Vector2(0.0, 0.0007) * ratio, Vector2(0.0044, 0.0058) * ratio, ratio, 0.0035)
				3:
					_patch(tool, arr, center, center + Vector2(-0.0027, 0.0032) * ratio, Vector2(0.0016, 0.0016) * ratio, ratio, 0.0044)
				4:
					_patch(tool, arr, center, center + Vector2(side * 0.001, 0.019) * ratio, Vector2(0.018, 0.0031) * ratio, ratio, 0.0015, false, side)
		var mat := StandardMaterial3D.new()
		mat.resource_name = palette[layer][0]
		mat.albedo_color = palette[layer][1]
		mat.roughness = 0.9 if layer == 4 else 0.38
		tool.set_material(mat)
		var arrays := tool.commit_to_arrays()
		var closed := []
		closed.resize(Mesh.ARRAY_MAX)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX].duplicate()
		for i in vertices.size():
			var v := vertices[i]
			if layer < 4:
				# L'iris devient un trait arqué, les autres couches se replient derrière lui.
				var u := (absf(v.x) - center_x) / (0.019 * ratio)
				var y := center_y + ratio * (0.003 * u * u - 0.002)
				v.y = y + (v.y - center_y) * (0.14 if layer == 0 else 0.045)
				if layer == 1:
					v.x = signf(v.x) * (center_x + (absf(v.x) - center_x) * 2.25)
					v.y = center_y + ratio * (0.003 * pow(u * 2.25, 2) - 0.002) + (vertices[i].y - center_y) * 0.15
				v.z = _project(arr, Vector2(v.x, v.y))["p"].z + ratio * (0.002 if layer == 1 else -0.003)
			else:
				v.y -= 0.0015 * ratio
			vertices[i] = v
		closed[Mesh.ARRAY_VERTEX] = vertices
		closed[Mesh.ARRAY_NORMAL] = arrays[Mesh.ARRAY_NORMAL]
		closed[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT]
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [closed])
		result.surface_set_material(layer, mat)
	_cache[key] = result
	return result

static func _patch(tool: SurfaceTool, arr: Array, eye: Vector2, center: Vector2,
		size: Vector2, ratio: float, lift: float, almond: bool = false, brow: float = 0.0) -> void:
	var rings: Array = []
	for ring in range(RINGS + 1):
		var radius := float(ring) / RINGS
		var samples: Array = []
		for i in SEGMENTS:
			var a := TAU * float(i) / SEGMENTS
			var offset := Vector2(cos(a), sin(a))
			if almond:
				offset.y *= 0.68 + 0.32 * absf(sin(a))
			var xy := center + offset * size * radius
			if brow != 0.0:
				xy.y += (0.0025 * (1.0 - pow(offset.x * radius, 2.0)) - 0.0025 * offset.x * radius * brow) * ratio
			var sample := _project(arr, xy)
			# Dôme commun aux couches de l'œil, pas de décalage entre iris et pupille.
			var relative := (xy - eye) / (Vector2(0.019, 0.0095) * ratio)
			var dome := 0.0033 * maxf(0.0, 1.0 - relative.length_squared()) * ratio if brow == 0.0 else 0.0
			sample["p"] += Vector3(0, 0, lift * ratio + dome)
			samples.append(sample)
		rings.append(samples)
	for ring in range(1, RINGS + 1):
		for i in SEGMENTS:
			var next := (i + 1) % SEGMENTS
			_emit(tool, rings[ring - 1][i])
			_emit(tool, rings[ring][next])
			_emit(tool, rings[ring][i])
			if ring > 1:
				_emit(tool, rings[ring - 1][i])
				_emit(tool, rings[ring - 1][next])
				_emit(tool, rings[ring][next])

static func _emit(tool: SurfaceTool, sample: Dictionary) -> void:
	tool.set_normal(sample["n"])
	tool.set_bones(sample["bones"])
	tool.set_weights(sample["weights"])
	tool.set_color(Color.WHITE)
	tool.add_vertex(sample["p"])

## Intersection XY avec le triangle le plus en avant, même interpolation des poids que la
## peau du héros. Les triangles qui ne recouvrent pas la face sont ignorés.
static func _project(arr: Array, xy: Vector2) -> Dictionary:
	var vertices: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var indices = arr[Mesh.ARRAY_INDEX]
	var count: int = indices.size() if indices != null and not indices.is_empty() else vertices.size()
	var ids := Vector3i.ZERO
	var bary := Vector3(1, 0, 0)
	var best_z := -INF
	for i in range(0, count, 3):
		var a: int = indices[i] if indices != null and not indices.is_empty() else i
		var b: int = indices[i+1] if indices != null and not indices.is_empty() else i+1
		var c: int = indices[i+2] if indices != null and not indices.is_empty() else i+2
		var va := vertices[a]
		var vb := vertices[b]
		var vc := vertices[c]
		var ab := Vector2(vb.x - va.x, vb.y - va.y)
		var ac := Vector2(vc.x - va.x, vc.y - va.y)
		var ap := xy - Vector2(va.x, va.y)
		var det := ab.cross(ac)
		if absf(det) < 0.000000001:
			continue
		var w1 := ap.cross(ac) / det
		var w2 := ab.cross(ap) / det
		var w0 := 1.0 - w1 - w2
		if minf(w0, minf(w1, w2)) < -0.0001:
			continue
		var z := va.z * w0 + vb.z * w1 + vc.z * w2
		if z > best_z:
			best_z = z
			ids = Vector3i(a, b, c)
			bary = Vector3(w0, w1, w2)
	if best_z == -INF:
		var near := INF
		for i in vertices.size():
			var v := vertices[i]
			if v.z < 0.0:
				continue
			var distance := xy.distance_squared_to(Vector2(v.x, v.y))
			if distance < near:
				near = distance
				ids = Vector3i(i, i, i)
				best_z = v.z
	var totals := {}
	for j in 3:
		for k in 4:
			var bone: int = arr[Mesh.ARRAY_BONES][ids[j] * 4 + k]
			var weight: float = arr[Mesh.ARRAY_WEIGHTS][ids[j] * 4 + k] * bary[j]
			totals[bone] = float(totals.get(bone, 0.0)) + weight
	var keys := totals.keys()
	keys.sort_custom(func(a, b): return totals[a] > totals[b])
	var bones := PackedInt32Array([0, 0, 0, 0])
	var weights := PackedFloat32Array([0, 0, 0, 0])
	var sum := 0.0
	for j in mini(4, keys.size()):
		bones[j] = int(keys[j])
		weights[j] = float(totals[keys[j]])
		sum += weights[j]
	if sum > 0.0001:
		for j in 4:
			weights[j] /= sum
	else:
		weights[0] = 1.0
	var normal := (normals[ids.x] * bary.x + normals[ids.y] * bary.y + normals[ids.z] * bary.z).normalized()
	return {"p": Vector3(xy.x, xy.y, best_z), "n": normal, "bones": bones, "weights": weights}
