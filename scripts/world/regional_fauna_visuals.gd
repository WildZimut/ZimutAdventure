extends RefCounted
## Anatomies originales en primitives sculptées (fusionnées par MeshBaker, par pivot).
## Les tailles, collisions, sauvegardes et IA restent celles de PassiveAnimal.
## L'axe avant est +Z et les pieds sont à Y=0 au repos.

static func supports(species: String) -> bool:
	return species in ["rabbit", "kangaroo", "moose", "bear"]

static func build(a: Node3D, species: String, config: Dictionary) -> void:
	var model := Node3D.new()
	model.name = "Model"
	model.scale = Vector3.ONE * float(config["scale"])
	a.add_child(model)
	a._model = model
	var shade: float = 0.92 + a._rng.randf() * 0.15
	var fur: Color = config["fur"] * Color(shade, shade, shade)
	var belly: Color = config["belly"] * Color(shade, shade, shade)
	var coat: Material = a._material(fur)
	var light: Material = a._material(belly)
	var dark: Material = a._material(Color(0.11, 0.085, 0.065))
	var ear: Material = a._material(fur.lerp(Color(0.79, 0.48, 0.42), 0.45))
	match species:
		"rabbit":
			_rabbit(a, model, coat, light, dark, ear)
		"kangaroo":
			_kangaroo(a, model, coat, light, dark, ear)
		"moose":
			_moose(a, model, coat, light, dark, ear)
		"bear":
			_bear(a, model, coat, light, dark, ear)
	# Pas de doubles ombres : l'animal reste léger même lorsqu'une harde est présente.
	for n in model.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	a._add_ground_shadow(float(config["scale"]))

static func _pivot(parent: Node3D, name: String, pos: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = name
	pivot.position = pos
	parent.add_child(pivot)
	return pivot

static func _oval(a: Node3D, parent: Node3D, material: Material, pos: Vector3,
		size: Vector3, tilt: Vector3 = Vector3.ZERO) -> void:
	a._add_mesh(parent, a._sphere(0.5), material, pos, tilt, size)

static func _segment(a: Node3D, parent: Node3D, material: Material, start: Vector3, end: Vector3,
		radius_start: float, radius_end: float) -> void:
	var direction := end - start
	var mesh: CylinderMesh = a._cylinder(radius_end, radius_start, direction.length())
	a._add_mesh(parent, mesh, material, (start + end) * 0.5, Vector3.ZERO)
	var instance := parent.get_child(parent.get_child_count() - 1) as Node3D
	var axis := direction.normalized()
	var x := Vector3.RIGHT if absf(axis.dot(Vector3.RIGHT)) < 0.98 else Vector3.FORWARD
	x = (x - axis * x.dot(axis)).normalized()
	instance.basis = Basis(x, axis, x.cross(axis).normalized())

## Enveloppe sculptée continue : sections elliptiques le long de la colonne vertébrale
## (ou de la patte), interpolées par Catmull-Rom. Les variations de couleur du ventre
## sont intégrées à la surface, pas des sphères superposées.
static func _sweep(parent: Node3D, name: String, sections: Array, coat: Material, light: Material,
		along_body: bool = true) -> void:
	var shape := ArrayMesh.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	var sides := 16
	var steps := (sections.size() - 1) * 3
	var base: Color = coat.albedo_color
	var underside: Color = light.albedo_color
	for j in range(steps + 1):
		var span := mini(j / 3, sections.size() - 2)
		var t := float(j - span * 3) / 3.0
		var p0: Array = sections[maxi(span - 1, 0)]
		var p1: Array = sections[span]
		var p2: Array = sections[span + 1]
		var p3: Array = sections[mini(span + 2, sections.size() - 1)]
		var c: Vector3 = (p1[0] as Vector3).cubic_interpolate(p2[0], p0[0], p3[0], t)
		var radii: Vector2 = (p1[1] as Vector2).cubic_interpolate(p2[1], p0[1], p3[1], t)
		var direction: Vector3 = (p2[0] as Vector3) - (p1[0] as Vector3)
		var axis := direction.normalized()
		var right := (Vector3.RIGHT - axis * axis.x).normalized()
		var cross := axis.cross(right).normalized()
		var ring: Array = []
		for i in sides:
			var theta := TAU * float(i) / float(sides)
			var radial := right * cos(theta) + cross * sin(theta)
			var pt := c + right * maxf(0.001, radii.x) * cos(theta) + cross * maxf(0.001, radii.y) * sin(theta)
			var color := base
			if along_body:
				var belly := smoothstep(0.12, 0.94, -radial.y) * 0.78
				color = base.lerp(underside, belly)
			else:
				color = base.lerp(underside, 0.20 * float(j) / float(steps))
			color *= Color(0.94 + 0.06 * maxf(0.0, radial.y), 0.94 + 0.06 * maxf(0.0, radial.y), 0.94 + 0.06 * maxf(0.0, radial.y))
			var streak := sin(pt.x * 39.0 + pt.z * 23.0 + pt.y * 14.0)
			color *= Color(1.0, 0.97, 0.92).lerp(Color.WHITE, 0.5 + radial.y * 0.5)
			color *= 0.96 + 0.04 * streak
			color.a = 1.0
			ring.append({"p": pt, "color": color, "radial": radial})
		rings.append(ring)
	for j in range(steps + 1):
		for i in sides:
			var item: Dictionary = rings[j][i]
			var angular: Vector3 = rings[j][(i + 1) % sides]["p"] - rings[j][(i + sides - 1) % sides]["p"]
			var longitudinal: Vector3 = rings[mini(j + 1, steps)][i]["p"] - rings[maxi(j - 1, 0)][i]["p"]
			var normal := angular.cross(longitudinal).normalized()
			if normal.dot(item["radial"]) < 0:
				normal = -normal
			item["normal"] = normal if normal.length_squared() > 0.001 else item["radial"]
	for j in steps:
		for i in sides:
			var next := (i + 1) % sides
			for item: Dictionary in [rings[j][i], rings[j+1][i], rings[j+1][next], rings[j][i], rings[j+1][next], rings[j][next]]:
				tool.set_normal(item["normal"])
				tool.set_uv(Vector2(item["p"].z + item["p"].x * 0.62, item["p"].y) * 2.7)
				tool.set_color(item["color"])
				tool.add_vertex(item["p"])
	tool.index()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	preload("res://scripts/visual/painted_model.gd").finish_material(mat, "fur")
	tool.set_material(mat)
	tool.commit(shape)
	var instance := MeshInstance3D.new()
	instance.name = name
	instance.mesh = shape
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)

static func _face(a: Node3D, model: Node3D, neck_pos: Vector3, head_pos: Vector3,
		neck_angle: float, head_angle: float) -> void:
	a._neck = _pivot(model, "Neck", neck_pos)
	a._head = _pivot(a._neck, "Head", head_pos)
	a._neck.rotation_degrees.x = neck_angle
	a._head.rotation_degrees.x = head_angle
	a._scenic_neck_rest = neck_angle
	a._scenic_head_rest = head_angle

static func _eyes(a: Node3D, head: Node3D, pos: Vector3, radius: float, dark: Material) -> void:
	var shine: Material = a._material(Color(0.86, 0.79, 0.64))
	for side: float in [-1.0, 1.0]:
		var center := Vector3(side * pos.x, pos.y, pos.z)
		_oval(a, head, dark, center, Vector3.ONE * radius * 2.0)
		_oval(a, head, shine, center + Vector3(side * radius * 0.55, radius * 0.35, radius * 0.48), Vector3.ONE * radius * 0.52)

static func _rabbit(a: Node3D, m: Node3D, coat: Material, light: Material, dark: Material, ear: Material) -> void:
	_sweep(m, "SculptedBody", [[Vector3(0,0.44,-0.58),Vector2(0.005,0.005)],
		[Vector3(0,0.47,-0.43),Vector2(0.25,0.27)], [Vector3(0,0.50,-0.17),Vector2(0.30,0.32)],
		[Vector3(0,0.53,0.12),Vector2(0.245,0.24)], [Vector3(0,0.57,0.38),Vector2(0.15,0.17)],
		[Vector3(0,0.59,0.48),Vector2(0.004,0.004)]], coat, light)
	a._tail = _pivot(m, "Tail", Vector3(0, 0.48, -0.53))
	_oval(a, a._tail, light, Vector3(0, 0.04, -0.06), Vector3(0.23, 0.23, 0.24))
	_face(a, m, Vector3(0, 0.54, 0.28), Vector3(0, 0.14, 0.06), 12, -8)
	_oval(a, a._neck, coat, Vector3(0, 0.05, 0.03), Vector3(0.35, 0.35, 0.38))
	_oval(a, a._head, coat, Vector3(0, 0.03, 0.05), Vector3(0.36, 0.35, 0.43))
	_oval(a, a._head, light, Vector3(0, -0.045, 0.22), Vector3(0.25, 0.18, 0.19))
	_oval(a, a._head, dark, Vector3(0, -0.017, 0.315), Vector3(0.075, 0.05, 0.045))
	_eyes(a, a._head, Vector3(0.154, 0.07, 0.14), 0.034, dark)
	for side: float in [-1.0, 1.0]:
		var tilt := Vector3(-12, 0, -side * 14)
		_oval(a, a._head, coat, Vector3(side * 0.115, 0.32, 0), Vector3(0.13, 0.48, 0.115), tilt)
		_oval(a, a._head, ear, Vector3(side * 0.118, 0.32, 0.049), Vector3(0.078, 0.36, 0.025), tilt)
	# Fines pattes antérieures, longues pattes arrière et cuisses repliées.
	for z: float in [0.28, -0.28]:
		for side: float in [-1.0, 1.0]:
			var hind := z < 0.0
			var hip := _pivot(m, "HindLeg" if hind else "ForeLeg", Vector3(side * (0.18 if hind else 0.12), 0.36, z))
			_oval(a, hip, coat, Vector3(0, -0.08, 0.03), Vector3(0.26, 0.43, 0.38) if hind else Vector3(0.12, 0.31, 0.15))
			_oval(a, hip, light, Vector3(0, -0.30, 0.13 if hind else 0.035), Vector3(0.16, 0.12, 0.37) if hind else Vector3(0.115, 0.12, 0.18))
			a._legs.append(hip)

static func _kangaroo(a: Node3D, m: Node3D, coat: Material, light: Material, dark: Material, ear: Material) -> void:
	# Buste relevé et croupe puissante ; longue queue conique en contrepoids.
	_sweep(m, "SculptedBody", [[Vector3(0,0.29,-0.18),Vector2(0.004,0.004)],
		[Vector3(0,0.46,-0.16),Vector2(0.27,0.27)], [Vector3(0,0.68,-0.10),Vector2(0.32,0.34)],
		[Vector3(0,0.92,0.02),Vector2(0.24,0.31)], [Vector3(0,1.14,0.12),Vector2(0.19,0.21)],
		[Vector3(0,1.30,0.14),Vector2(0.12,0.13)], [Vector3(0,1.40,0.15),Vector2(0.004,0.004)]], coat, light, false)
	a._tail = _pivot(m, "Tail", Vector3(0, 0.57, -0.38))
	_sweep(a._tail, "TailCoat", [[Vector3(0,0.07,0.14), Vector2(0.13,0.15)],
		[Vector3.ZERO, Vector2(0.17,0.18)], [Vector3(0,-0.24,-0.43), Vector2(0.115,0.12)],
		[Vector3(0,-0.45,-0.91), Vector2(0.055,0.055)],
		[Vector3(0,-0.47,-1.20), Vector2(0.004,0.004)]], coat, light)
	_face(a, m, Vector3(0, 1.22, 0.13), Vector3(0, 0.23, 0.04), 10, -5)
	_oval(a, a._neck, coat, Vector3(0, 0.11, 0), Vector3(0.27, 0.39, 0.31))
	_oval(a, a._head, coat, Vector3(0, 0.02, 0.05), Vector3(0.30, 0.31, 0.41))
	_oval(a, a._head, light, Vector3(0, -0.04, 0.22), Vector3(0.23, 0.20, 0.27))
	_oval(a, a._head, dark, Vector3(0, -0.015, 0.34), Vector3(0.13, 0.085, 0.06))
	_eyes(a, a._head, Vector3(0.125, 0.065, 0.145), 0.031, dark)
	for side: float in [-1.0, 1.0]:
		var tilt := Vector3(-14, 0, -side * 15)
		_oval(a, a._head, coat, Vector3(side * 0.10, 0.28, -0.025), Vector3(0.12, 0.33, 0.10), tilt)
		_oval(a, a._head, ear, Vector3(side * 0.105, 0.28, 0.018), Vector3(0.076, 0.26, 0.022), tilt)
		var arm := _pivot(m, "ForeArm", Vector3(side * 0.22, 1.02, 0.10))
		_segment(a, arm, coat, Vector3.ZERO, Vector3(side * 0.035, -0.22, 0.09), 0.075, 0.05)
		_segment(a, arm, coat, Vector3(side * 0.035, -0.22, 0.09), Vector3(side * 0.02, -0.31, 0.25), 0.049, 0.035)
		_oval(a, arm, dark, Vector3(side * 0.02, -0.30, 0.25), Vector3(0.075, 0.065, 0.12))
		a._legs.append(arm)
	for side: float in [-1.0, 1.0]:
		var leg := _pivot(m, "HindLeg", Vector3(side * 0.22, 0.58, -0.12))
		_oval(a, leg, coat, Vector3(side * 0.03, -0.13, 0.10), Vector3(0.31, 0.45, 0.47), Vector3(-28, 0, 0))
		_segment(a, leg, coat, Vector3(0, -0.28, 0.22), Vector3(0, -0.50, -0.04), 0.095, 0.048)
		_oval(a, leg, dark, Vector3(0, -0.52, 0.15), Vector3(0.15, 0.12, 0.48))
		a._legs.append(leg)

static func _moose(a: Node3D, m: Node3D, coat: Material, light: Material, dark: Material, ear: Material) -> void:
	_sweep(m, "SculptedBody", [[Vector3(0,0.94,-0.74),Vector2(0.004,0.004)],
		[Vector3(0,0.96,-0.53),Vector2(0.25,0.32)], [Vector3(0,0.97,-0.17),Vector2(0.30,0.36)],
		[Vector3(0,1.04,0.18),Vector2(0.31,0.40)], [Vector3(0,1.13,0.43),Vector2(0.27,0.37)],
		[Vector3(0,1.20,0.61),Vector2(0.18,0.25)], [Vector3(0,1.20,0.69),Vector2(0.004,0.004)]], coat, light)
	a._tail = _pivot(m, "Tail", Vector3(0, 1.05, -0.69))
	_oval(a, a._tail, coat, Vector3(0, -0.07, -0.03), Vector3(0.12, 0.21, 0.13))
	_face(a, m, Vector3(0, 1.12, 0.39), Vector3(0, 0.43, 0.03), 20, -14)
	_oval(a, a._neck, coat, Vector3(0, 0.20, 0.02), Vector3(0.42, 0.62, 0.46))
	_oval(a, a._neck, coat, Vector3(0, 0.0, 0.25), Vector3(0.16, 0.35, 0.18))
	_oval(a, a._head, coat, Vector3(0, 0, 0.13), Vector3(0.35, 0.42, 0.55))
	_oval(a, a._head, light, Vector3(0, -0.10, 0.39), Vector3(0.31, 0.28, 0.37))
	_oval(a, a._head, dark, Vector3(0, -0.045, 0.54), Vector3(0.25, 0.16, 0.12))
	_eyes(a, a._head, Vector3(0.16, 0.07, 0.19), 0.032, dark)
	var antler: Material = a._material(Color(0.66, 0.52, 0.35))
	for side: float in [-1.0, 1.0]:
		_oval(a, a._head, coat, Vector3(side * 0.18, 0.14, -0.075), Vector3(0.32, 0.14, 0.16), Vector3(0, 0, side * 26))
		_oval(a, a._head, ear, Vector3(side * 0.21, 0.14, -0.018), Vector3(0.22, 0.085, 0.035), Vector3(0, 0, side * 26))
		_segment(a, a._head, antler, Vector3(side * 0.11, 0.16, 0.02), Vector3(side * 0.39, 0.32, -0.04), 0.065, 0.048)
		_oval(a, a._head, antler, Vector3(side * 0.43, 0.36, -0.02), Vector3(0.35, 0.25, 0.085), Vector3(0, 0, side * 28))
		for j in 4:
			var start := Vector3(side * (0.29 + j * 0.09), 0.38 + j * 0.025, -0.02)
			_segment(a, a._head, antler, start, start + Vector3(side * 0.035, 0.15 - float(j % 2) * 0.035, 0.025), 0.037, 0.007)
	for z: float in [0.37, -0.43]:
		for side: float in [-1.0, 1.0]:
			var hip := _pivot(m, "Leg", Vector3(side * 0.21, 0.77, z))
			_sweep(hip, "SculptedLeg", [[Vector3(0,0.13,0),Vector2(0.005,0.005)],
				[Vector3(0,0.02,0),Vector2(0.12,0.12)], [Vector3(0,-0.17,0.02),Vector2(0.085,0.09)],
				[Vector3(0,-0.38,-0.025),Vector2(0.052,0.057)], [Vector3(0,-0.57,0.01),Vector2(0.044,0.048)],
				[Vector3(0,-0.70,0.04),Vector2(0.055,0.062)]], coat, light, false)
			_oval(a, hip, dark, Vector3(0, -0.715, 0.045), Vector3(0.14, 0.11, 0.16))
			a._legs.append(hip)

static func _bear(a: Node3D, m: Node3D, coat: Material, light: Material, dark: Material, ear: Material) -> void:
	# Silhouette massive, garrot haut, museau et pattes larges, oreilles rondes.
	_sweep(m, "SculptedBody", [[Vector3(0,0.70,-0.80),Vector2(0.004,0.004)],
		[Vector3(0,0.75,-0.58),Vector2(0.32,0.36)], [Vector3(0,0.77,-0.23),Vector2(0.40,0.42)],
		[Vector3(0,0.81,0.12),Vector2(0.42,0.42)], [Vector3(0,0.88,0.40),Vector2(0.39,0.38)],
		[Vector3(0,0.88,0.63),Vector2(0.28,0.27)], [Vector3(0,0.90,0.75),Vector2(0.004,0.004)]], coat, light)
	a._tail = _pivot(m, "Tail", Vector3(0, 0.76, -0.74))
	_oval(a, a._tail, coat, Vector3(0, -0.035, -0.03), Vector3(0.18, 0.15, 0.18))
	_face(a, m, Vector3(0, 0.86, 0.46), Vector3(0, 0.07, 0.28), 8, -8)
	_oval(a, a._neck, coat, Vector3(0, 0.02, 0.12), Vector3(0.67, 0.56, 0.47))
	_sweep(a._head, "BearFace", [[Vector3(0,0,-0.21), Vector2(0.02,0.03)],
		[Vector3(0,0.02,-0.09), Vector2(0.235,0.20)], [Vector3(0,0.02,0.08), Vector2(0.28,0.245)],
		[Vector3(0,0,0.21), Vector2(0.225,0.195)], [Vector3(0,-0.055,0.32), Vector2(0.17,0.135)],
		[Vector3(0,-0.07,0.43), Vector2(0.125,0.11)], [Vector3(0,-0.06,0.50), Vector2(0.035,0.045)]], coat, light)
	_oval(a, a._head, dark, Vector3(0, -0.035, 0.48), Vector3(0.23, 0.15, 0.10))
	_eyes(a, a._head, Vector3(0.19, 0.10, 0.23), 0.035, dark)
	for side: float in [-1.0, 1.0]:
		_oval(a, a._head, coat, Vector3(side * 0.20, 0.24, -0.02), Vector3(0.20, 0.21, 0.14))
		_oval(a, a._head, ear, Vector3(side * 0.20, 0.25, 0.043), Vector3(0.13, 0.14, 0.035))
	for z: float in [0.40, -0.48]:
		for side: float in [-1.0, 1.0]:
			var hip := _pivot(m, "Leg", Vector3(side * 0.27, 0.58, z))
			_sweep(hip, "SculptedLeg", [[Vector3(0,0.15,0),Vector2(0.004,0.004)],
				[Vector3(0,0.04,0.0),Vector2(0.18,0.18)], [Vector3(0,-0.16,0.015),Vector2(0.16,0.16)],
				[Vector3(0,-0.34,0.03),Vector2(0.115,0.12)], [Vector3(0,-0.46,0.07),Vector2(0.105,0.13)],
				[Vector3(0,-0.5,0.11),Vector2(0.11,0.12)]], coat, light, false)
			_oval(a, hip, dark, Vector3(0, -0.50, 0.11), Vector3(0.28, 0.16, 0.35))
			a._legs.append(hip)
