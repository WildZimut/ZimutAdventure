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
static func polish(source: Mesh, part: String, animal: bool = false) -> Mesh:
	if source == null:
		return null
	var identity := source.resource_path if not source.resource_path.is_empty() else str(source.get_instance_id())
	var cache_key := identity + ":" + ("animal" if animal else part)
	if _meshes.has(cache_key):
		return _meshes[cache_key]
	var out := ArrayMesh.new()
	var bounds := source.get_aabb()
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
		var flags: int = (source as ArrayMesh).surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if source is ArrayMesh else 0
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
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
			p.y = center.y + (p.y - center.y) * 0.79
		else:
			p.x = center.x + (p.x - center.x) * 0.89
			p.y = center.y + (p.y - center.y) * 0.43
			p.z = bounds.position.z + (p.z - bounds.position.z) * 0.8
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
		return Color(shade, shade * (0.97 + 0.03 * q.y), shade * (0.94 + 0.06 * q.y), 1.0)
	if kind == "skin":
		var color := Color(0.88 + 0.12 * q.y, 0.85 + 0.13 * q.y, 0.84 + 0.14 * q.y)
		if part == "Body_Head":
			var cheek := exp(-pow((absf(q.x - 0.5) - 0.24) / 0.19, 2.0) - pow((q.y - 0.34) / 0.19, 2.0)) * smoothstep(0.6, 0.95, q.z)
			color = color.lerp(Color(1.0, 0.81, 0.78), cheek * 0.65)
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
				shade -= 0.065 * (1.0 - smoothstep(0.0, 0.055, absf(q.x - 0.5)))
	return Color(shade, shade * 0.98, shade * 0.95, 1.0)
