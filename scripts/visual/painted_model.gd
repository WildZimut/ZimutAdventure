extends RefCounted
## Finition illustrée des maillages importés. La couleur et les UV sont calculés dans la
## pose de repos, donc les motifs suivent les os. Aucune modification du rig ou des animations.
## Une seule copie par maille importée, partagée entre instances ; zéro traitement par frame.

static var _meshes: Dictionary = {}
static var _textures: Dictionary = {}

static func material_kind(name: String, animal: bool = false) -> String:
	var key := name.to_lower()
	if key.contains("eye") or key == "mouth" or key == "pupil" or key == "catchlight":
		return "eye" if key != "mouth" else "skin"
	if animal:
		if key.contains("hoof") or key.contains("horn") or key in ["nose", "muzzle", "material.001", "material.010", "grey"]:
			return "leather"
		return "fur"
	if key == "skin":
		return "skin"
	if key in ["hair", "fur", "eyebrow"]:
		return "fur"
	if key in ["leather", "boots", "gloves"]:
		return "leather"
	if key == "straw":
		return "straw"
	return "cloth"

## Les matériaux existants restent StandardMaterial3D : compatibles GL mobile, ombres et
## couleurs de personnalisation. Le grain très discret est échantillonné dans les UV fixes.
static func finish_material(mat: BaseMaterial3D, kind: String, use_uv: bool = true) -> void:
	mat.metallic = 0.0
	mat.roughness = {"skin": 0.78, "fur": 0.87, "cloth": 0.94, "leather": 0.68, "straw": 0.94, "eye": 0.32}.get(kind, 0.92)
	mat.metallic_specular = 0.38 if kind == "eye" else (0.25 if kind == "leather" else 0.16)
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = false
	if use_uv and mat.albedo_texture == null and kind in ["cloth", "leather", "straw", "fur"]:
		mat.albedo_texture = _grain_texture(kind)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

static func _grain_texture(kind: String) -> ImageTexture:
	if _textures.has(kind):
		return _textures[kind]
	# Texture neutre, continue aux bords, générée une fois. Les mipmaps effacent le tissage au loin.
	var image := Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var u := TAU * float(x) / 128.0
			var v := TAU * float(y) / 128.0
			var brush := sin(3.0 * u + 2.0 * sin(2.0 * v)) * cos(4.0 * v - sin(u))
			var fleck := sin(u * 23.0 + v * 17.0) * sin(v * 29.0 - u * 11.0)
			var value := 0.97
			match kind:
				"cloth":
					value = 0.94 + 0.035 * sin(u * 24.0) * sin(v * 24.0) + 0.025 * brush
				"leather":
					value = 0.96 + 0.035 * brush + 0.018 * fleck
				"straw":
					value = 0.94 + 0.045 * sin(v * 19.0 + sin(u * 3.0)) + 0.015 * brush
				"fur":
					value = 0.95 + 0.033 * sin(u * 18.0 + sin(v * 4.0) * 2.0) + 0.022 * brush
			image.set_pixel(x, y, Color(value, value, value, 1.0))
	image.generate_mipmaps()
	var tex := ImageTexture.create_from_image(image)
	_textures[kind] = tex
	return tex

## Polissage sans subdivision : limite angulaire, conserve les plis et arêtes franches.
## Les sommets, index, os et poids sont conservés (sauf retouche volontaire nez/bouche).
static func polish(source: Mesh, part: String, animal: bool = false, skin: Skin = null) -> Mesh:
	if source == null:
		return null
	var identity := source.resource_path if not source.resource_path.is_empty() else str(source.get_instance_id())
	var cache_key := identity + ":" + ("animal:" + part if animal else part)
	if _meshes.has(cache_key):
		return _meshes[cache_key]
	var out := ArrayMesh.new()
	var bounds := source.get_aabb()
	var flowing := not animal and part in ["Hair_Long_Male", "Hair_Tied", "Female_Hair_Long_Back", "Female_Hair_Long_Mass", "Female_Hair_Braid", "Fur_Cape", "Fur_Cape_Sides"]
	if flowing:
		out.add_blend_shape("Drape")
		out.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for s in source.get_surface_count():
		var arr := source.surface_get_arrays(s)
		var points: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		if points.is_empty() or normals.size() != points.size():
			return source
		var material := source.surface_get_material(s)
		var mat_name := String(material.resource_name) if material != null else ""
		var kind := material_kind(mat_name, animal)
		# Réduire les volumes « boutons » du visage sans modifier les attaches du rig.
		if not animal and part in ["Face_Nose", "Face_Mouth"]:
			points = _refine_face(points, bounds, part)
			normals = _rebuild_normals(points, normals, arr[Mesh.ARRAY_INDEX])
		# La V6 contient directement la coupe et les plis de la tenue.
		if part == "Fur_Cape_Collar":
			for i in points.size():
				points[i].z = points[i].z * 1.32 - 0.006
				points[i].x *= 1.12
			normals = _rebuild_normals(points, normals, arr[Mesh.ARRAY_INDEX])
		if not animal and part in ["Fur_Cape", "Fur_Cape_Sides"]:
			for i in points.size():
				var v := points[i]
				var h := (v.y - bounds.position.y) / maxf(bounds.size.y, 0.001)
				var radial := Vector3(v.x, 0, v.z - bounds.get_center().z)
				var az := atan2(radial.x, radial.z)
				var fold := sin(az * 9.0 + 1.6 * h + sin(az * 3.0))
				var hem := (1.0 - smoothstep(0.0, 0.72, h))
				points[i] += radial.normalized() * hem * (0.008 + 0.007 * fold)
				points[i].y += hem * (0.005 * sin(az * 3.0) + 0.003 * fold)
			normals = _rebuild_normals(points, normals, arr[Mesh.ARRAY_INDEX])
		# La découpe tête/cou suit les triangles du GLB. Les sommets de couture
		# doivent subir exactement la même déformation des deux côtés.
		if part in ["Body_Neck", "Body_Head"]:
			var height := 1.0 if bounds.end.y > (1.7 if part == "Body_Head" else 1.51) else 0.94285714
			for i in points.size():
				var y := points[i].y / height
				var jaw := (1.0 - smoothstep(1.504323,1.6077,y)) * smoothstep(1.455,1.504,y)
				points[i].x *= 1.0 - 0.21 * jaw
			normals = _rebuild_normals(points, normals, arr[Mesh.ARRAY_INDEX])
		if part == "Pants" or part == "High_Boots":
			for i in points.size():
				var v := points[i]
				var axis := signf(v.x) * (0.126 if part == "High_Boots" and bounds.size.x > 0.45 else 0.105)
				var taper := 1.0 - smoothstep(0.23,0.75,v.y)
				var factor := 1.0 - taper * (0.29 if part == "Pants" else 0.13)
				points[i].x = axis + (v.x - axis) * factor
				points[i].z *= factor
				if part == "Pants":
					# Rentrer la ceinture sous la tunique sans toucher aux genoux.
					var inset := smoothstep(0.79, 0.88, v.y)
					points[i].x *= 1.0 - 0.14 * inset
					points[i].z *= 1.0 - 0.26 * inset
			normals = _rebuild_normals(points, normals, arr[Mesh.ARRAY_INDEX])
		var angle := 0.34 if kind == "skin" or animal else 0.56
		normals = _soft_normals(points, normals, angle)
		var colors := PackedColorArray()
		var original = arr[Mesh.ARRAY_COLOR]
		var uvs := PackedVector2Array()
		var size := maxf(bounds.size.y, maxf(bounds.size.x, bounds.size.z))
		var uv_scale := (2.4 / maxf(size, 0.15)) if animal else 5.0
		for i in points.size():
			var p := points[i]
			var n := normals[i]
			var q := (p - bounds.position) / bounds.size.max(Vector3.ONE * 0.001)
			var color := _paint(q, p, n, kind, part, animal)
			if original != null and original.size() == points.size():
				color *= original[i]
			colors.append(color)
			uvs.append(Vector2((p.x + p.z * 0.78) * uv_scale, (p.y + p.z * 0.19) * uv_scale))
		arr[Mesh.ARRAY_VERTEX] = points
		arr[Mesh.ARRAY_NORMAL] = normals
		arr[Mesh.ARRAY_COLOR] = colors
		if arr[Mesh.ARRAY_TEX_UV] == null or arr[Mesh.ARRAY_TEX_UV].is_empty():
			arr[Mesh.ARRAY_TEX_UV] = uvs
		arr[Mesh.ARRAY_TANGENT] = null
		if not animal and skin != null:
			preload("res://scripts/visual/trail_details.gd").sculpt(arr, part, skin)
			points = arr[Mesh.ARRAY_VERTEX]
			normals = arr[Mesh.ARRAY_NORMAL]
		var flags: int = (source as ArrayMesh).surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if source is ArrayMesh else 0
		var shapes := []
		if flowing:
			var shape := []
			shape.resize(Mesh.ARRAY_MAX)
			var displaced := points.duplicate()
			for i in points.size():
				var drop := clampf((bounds.end.y - points[i].y) / maxf(bounds.size.y, 0.001), 0.0, 1.0)
				var bend := drop * drop * (0.16 if part.begins_with("Fur") else 0.052)
				displaced[i] += Vector3(0.16, 0.22, -1.0) * bend
			shape[Mesh.ARRAY_VERTEX] = displaced
			shape[Mesh.ARRAY_NORMAL] = _rebuild_normals(displaced, normals, arr[Mesh.ARRAY_INDEX])
			shapes.append(shape)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, shapes, {}, flags)
		out.surface_set_material(s, material)
	_meshes[cache_key] = out
	return out

static func _refine_face(points: PackedVector3Array, bounds: AABB, part: String) -> PackedVector3Array:
	var center := bounds.get_center()
	for i in points.size():
		var p := points[i]
		if part == "Face_Nose":
			var height := clampf((p.y - bounds.position.y) / bounds.size.y, 0.0, 1.0)
			p.x = center.x + (p.x - center.x) * lerpf(0.67, 0.47, height)
			p.z = bounds.position.z + (p.z - bounds.position.z) * lerpf(0.68, 0.50, height)
			p.y = center.y + (p.y - center.y) * 0.68
			p.x *= 1.08 - 0.4 * height
			p.z -= 0.006 * smoothstep(0.38,0.92,height)
		else:
			p.x = center.x + (p.x - center.x) * 0.89
			p.y = center.y + (p.y - center.y) * 0.34 + 0.003 * pow((p.x - center.x) / 0.028, 2)
			p.z = bounds.position.z + (p.z - bounds.position.z) * 0.8 + 0.0035
		points[i] = p
	return points

static func _rebuild_normals(points: PackedVector3Array, original: PackedVector3Array, indices: Variant) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(points.size())
	var count: int = indices.size() if indices != null and not indices.is_empty() else points.size()
	for i in range(0, count, 3):
		var a: int = indices[i] if indices != null and not indices.is_empty() else i
		var b: int = indices[i + 1] if indices != null and not indices.is_empty() else i + 1
		var c: int = indices[i + 2] if indices != null and not indices.is_empty() else i + 2
		var n := (points[b] - points[a]).cross(points[c] - points[a])
		if n.dot(original[a] + original[b] + original[c]) < 0:
			n = -n
		out[a] += n
		out[b] += n
		out[c] += n
	for i in out.size():
		out[i] = out[i].normalized() if out[i].length_squared() > 0.00000001 else original[i]
	return out

static func _soft_normals(points: PackedVector3Array, normals: PackedVector3Array, threshold: float) -> PackedVector3Array:
	var groups := {}
	for i in points.size():
		var key := Vector3i(roundi(points[i].x * 10000.0), roundi(points[i].y * 10000.0), roundi(points[i].z * 10000.0))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(i)
	var out := normals.duplicate()
	for group in groups.values():
		for i in group:
			var n := normals[i]
			var total := Vector3.ZERO
			for j in group:
				var other := normals[j]
				if n.dot(other) >= threshold:
					total += other
			if total.length_squared() > 0.000001:
				out[i] = total.normalized()
	return out

static func _paint(q: Vector3, p: Vector3, n: Vector3, kind: String, part: String, animal: bool) -> Color:
	var shade := 0.92 + 0.07 * q.y
	var brush := sin(q.x * 17.0 + q.y * 11.0) * sin(q.z * 13.0 - q.y * 7.0)
	if kind == "eye":
		return Color.WHITE
	if animal:
		# Lavis doux sur le dos et les flancs ; keep contrast for hooves and eye markings.
		shade = 0.86 + 0.12 * q.y + 0.045 * n.y + 0.035 * brush
		if kind == "fur":
			var mantle := smoothstep(0.42, 0.83, q.y + 0.055 * brush)
			match part:
				"wolf", "dog", "coyote", "dingo":
					var depth := 0.22 if part in ["wolf", "coyote"] else 0.11
					shade += 0.08 - depth * mantle
				"deer", "horse":
					var spots := sin(q.z * 62.0 + q.y * 11.0) * sin(q.y * 48.0 + brush)
					shade += 0.15 * smoothstep(0.45, 0.96, spots) * absf(n.x) * mantle
				"cow", "sheep":
					shade += 0.055 * brush + 0.07 * (1.0 - mantle)
		return Color(shade, shade * (0.97 + 0.03 * q.y), shade * (0.94 + 0.06 * q.y), 1.0)
	if kind == "skin":
		var color := Color(0.88 + 0.12 * q.y, 0.85 + 0.13 * q.y, 0.84 + 0.14 * q.y)
		if part == "Body_Head":
			var cheek := exp(-pow((absf(q.x - 0.5) - 0.24) / 0.19, 2.0) - pow((q.y - 0.34) / 0.19, 2.0)) * smoothstep(0.6, 0.95, q.z)
			color = color.lerp(Color(1.0, 0.72, 0.65), cheek * 0.76)
			var temple := smoothstep(0.58,0.78,q.y) * (1.0 - smoothstep(0.78,0.93,q.y))
			color *= Color(1.0,0.97,0.94).lerp(Color(0.88,0.79,0.74),temple)
		return color
	if kind == "fur":
		shade += 0.05 * sin(p.x * 32.0 + p.z * 27.0 + q.y * 6.0)
	elif kind == "cloth":
		shade += 0.035 * brush
		# Bordure tissée au bas des vêtements, discrète même sur les couleurs claires.
		if part == "Tunic" or part.contains("Skirt") or part.contains("Bodice"):
			if q.y < 0.09:
				shade -= 0.13 * (1.0 - smoothstep(0.0, 0.09, q.y))
			# Lavis au niveau de la couture centrale du devant, très léger.
			if q.z > 0.65 and part != "Female_Dress_Skirt":
				var fold := q.x - 0.37 - 0.29 * q.y
				shade -= 0.16 * (1.0 - smoothstep(0.01, 0.09, absf(fold)))
	return Color(shade, shade * 0.98, shade * 0.95, 1.0)
