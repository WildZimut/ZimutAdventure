extends Node3D
## Décor non interactif, indépendant du RNG historique du terrain.
## Touffes groupées en clairières/berges, un MultiMesh opaque par secteur.
const CELL_SIZE := 48.0
const PATCH_COUNT := 144
const TUFTS_PER_PATCH := 28
const MAX_TUFTS := PATCH_COUNT * TUFTS_PER_PATCH
const QUALITY_FRACTIONS := [1.0, 0.65, 0.32]
const QUALITY_RANGES := [105.0, 80.0, 55.0]

var placements: Array[Vector3] = []
var _chunks: Array[MultiMeshInstance3D] = []
var _material: ShaderMaterial
var _terrain: Node3D

func _ready() -> void:
	add_to_group("fx_quality")
	var guard := get_node_or_null("/root/PerformanceGuard")
	if guard != null:
		set_fx_level(int(guard.get("level")))

func build(terrain: Node3D, profile: String, seed_value: int) -> void:
	_terrain = terrain
	var random := RandomNumberGenerator.new()
	random.seed = seed_value + 83191
	var buckets: Dictionary = {}
	var half := float(terrain.get("terrain_size")) * 0.5 - 12.0
	for patch in PATCH_COUNT:
		var centre := _patch_center(random, patch, half)
		var radius := random.randf_range(3.0, 9.0)
		for j in TUFTS_PER_PATCH:
			var angle := random.randf_range(0.0, TAU)
			var at := centre + Vector2(cos(angle), sin(angle)) * sqrt(random.randf()) * radius
			if absf(at.x) > half or absf(at.y) > half or not _is_suitable(at):
				continue
			var h: float = terrain.visual_terrain_height_at(at.x, at.y)
			var pos := Vector3(at.x, h - 0.06, at.y)
			var scale_v := random.randf_range(0.65, 1.30)
			var basis := Basis(Vector3.UP, random.randf_range(0.0, TAU)).scaled(Vector3(scale_v, scale_v, scale_v))
			var weights: Array = terrain.zone_weights(at.x, at.y)
			var green := clampf(float(weights[1]) + float(weights[3]), 0.0, 1.0)
			var tint := Color(random.randf_range(0.82, 1.0), green, random.randf_range(0.0, 1.0))
			var cell := Vector2i(floori(at.x / CELL_SIZE), floori(at.y / CELL_SIZE))
			if not buckets.has(cell):
				buckets[cell] = []
			buckets[cell].append([Transform3D(basis, pos), tint])
			placements.append(pos)
	_material = ShaderMaterial.new()
	_material.shader = preload("res://assets/landscapes/shaders/scenic_cover.gdshader")
	match profile:
		"canada":
			_material.set_shader_parameter("dry_color", Color(0.54, 0.51, 0.34))
			_material.set_shader_parameter("meadow_color", Color(0.26, 0.45, 0.32))
		"outback":
			_material.set_shader_parameter("dry_color", Color(0.76, 0.55, 0.25))
			_material.set_shader_parameter("meadow_color", Color(0.43, 0.52, 0.25))
	var mesh := _make_tuft_mesh()
	mesh.surface_set_material(0, _material)
	for cell: Vector2i in buckets:
		var entries: Array = buckets[cell]
		var centre := Vector3((float(cell.x) + 0.5) * CELL_SIZE, 0.0, (float(cell.y) + 0.5) * CELL_SIZE)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = entries.size()
		for i in entries.size():
			var t: Transform3D = entries[i][0]
			t.origin -= centre
			mm.set_instance_transform(i, t)
			mm.set_instance_color(i, entries[i][1])
		var chunk := MultiMeshInstance3D.new()
		chunk.multimesh = mm
		chunk.position = centre
		chunk.extra_cull_margin = 0.7
		chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(chunk)
		_chunks.append(chunk)
	set_fx_level(0)

func _patch_center(random: RandomNumberGenerator, index: int, half: float) -> Vector2:
	# Prairies naturelles au bord de l'eau, clairières de la pinède, camp et steppe.
	if index < 60:
		var x := random.randf_range(-175.0, 175.0)
		var z: float = _terrain.river_center_z(x)
		return Vector2(x, z + random.randf_range(9.0, 28.0) * (-1.0 if index % 2 == 0 else 1.0))
	if index < 104:
		return Vector2(-105.0, -120.0) + Vector2(random.randf_range(-65.0, 65.0), random.randf_range(-60.0, 60.0))
	if index < 116:
		var angle := random.randf_range(0.0, TAU)
		return Vector2(40.0, -30.0) + Vector2(cos(angle), sin(angle)) * random.randf_range(23.0, 42.0)
	return Vector2(random.randf_range(-half, half), random.randf_range(-half, half))

func _is_suitable(at: Vector2) -> bool:
	if at.distance_to(Vector2(40.0, -30.0)) < 22.0 or _terrain.is_water(at.x, at.y, 2.2):
		return false
	var y: float = _terrain.terrain_height_at(at.x, at.y)
	if y < -8.0:
		return false
	var dx: float = _terrain.terrain_height_at(at.x + 0.7, at.y) - _terrain.terrain_height_at(at.x - 0.7, at.y)
	var dz: float = _terrain.terrain_height_at(at.x, at.y + 0.7) - _terrain.terrain_height_at(at.x, at.y - 0.7)
	return Vector2(dx, dz).length() < 0.86

## Six brins fins opaques par touffe ; pas de texture alpha ni de passes d'ombres.
func _make_tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade in 6:
		var a := TAU * float(blade) / 6.0
		var forward := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-forward.z, 0.0, forward.x)
		var h := 0.25 + 0.17 * float(blade % 3) / 2.0
		var base := forward * 0.055
		var mid := base + forward * 0.055 + Vector3.UP * h * 0.56
		var top := base + forward * 0.16 + Vector3.UP * h
		var left := base - side * 0.027
		var right := base + side * 0.027
		var ml := mid - side * 0.020
		var mr := mid + side * 0.020
		for v: Vector3 in [left, ml, right, right, ml, mr, ml, top, mr]:
			st.set_uv(Vector2(0.0, v.y / h))
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	return st.commit()

func set_fx_level(level: int) -> void:
	var quality := clampi(level, 0, 2)
	if _material == null:
		return
	_material.set_shader_parameter("fade_far", QUALITY_RANGES[quality])
	for chunk in _chunks:
		chunk.multimesh.visible_instance_count = maxi(1, roundi(float(chunk.multimesh.instance_count) * QUALITY_FRACTIONS[quality]))
		chunk.visibility_range_end = QUALITY_RANGES[quality] + CELL_SIZE * 0.71
		chunk.visibility_range_end_margin = 6.0
