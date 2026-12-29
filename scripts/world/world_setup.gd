extends Node

var _fireflies: GPUParticles3D
var _dust: GPUParticles3D
var _fx_level: int = 0

func _ready() -> void:
	add_to_group("fx_quality")
	var root := get_parent()
	if root == null:
		return
	var sun := root.get_node_or_null("Sun") as DirectionalLight3D
	var env_node := root.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if sun != null and env_node != null and env_node.environment != null:
		DayNightCycle.bind_world(sun, env_node.environment)
	# Région courante (météo, teintes du terrain, annonce) — lookup par nœud, pas par identifiant d'autoload.
	var rm := get_node_or_null("/root/RegionManager")
	if rm != null:
		rm.call("apply_to_world", root)
	_place_player_on_ground(root)
	_place_interaction_props(root)
	_add_ambient_dust(root)
	_add_fireflies(root)
	# Le mode choisi dans le menu (ou la baisse automatique) s'applique également
	# lors du chargement d'une région suivante.
	var guard := get_node_or_null("/root/PerformanceGuard")
	if guard != null:
		guard.call_deferred("set_level", int(guard.get("level")))

## Lucioles la nuit : petites particules additives jaune-vert qui dérivent autour du joueur.
func _add_fireflies(root: Node) -> void:
	var player := root.get_node_or_null("Player") as Node3D
	if player == null or DisplayServer.get_name() == "headless":
		return
	var p := GPUParticles3D.new()
	p.name = "Fireflies"
	p.amount = 26
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-22, -6, -22), Vector3(44, 12, 44))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(18.0, 2.5, 18.0)
	process.direction = Vector3(0.0, 0.12, 0.0)
	process.spread = 180.0
	process.initial_velocity_min = 0.15
	process.initial_velocity_max = 0.5
	process.gravity = Vector3(0.0, 0.05, 0.0)
	process.scale_min = 0.05
	process.scale_max = 0.11
	p.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(0.16, 0.16)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(0.75, 1.0, 0.35, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(0.7, 1.0, 0.3)
	mat.emission_energy_multiplier = 2.0
	quad.material = mat
	p.draw_pass_1 = quad
	p.emitting = false
	player.add_child(p)
	_fireflies = p

func _process(_delta: float) -> void:
	if _fireflies == null:
		return
	var clock := get_node_or_null("/root/DayNightCycle")
	if clock == null:
		return
	_fireflies.emitting = _fx_level < 2 and String(clock.call("get_phase")) == "night"

## Pose le feu de camp et la pancarte sur le sol, à quelques mètres du départ.
func _place_interaction_props(root: Node) -> void:
	var landscape := root.get_node_or_null("Landscape")
	if landscape == null or not landscape.has_method("terrain_height_at"):
		return
	var player := root.get_node_or_null("Player") as Node3D
	if player == null:
		return
	var base: Vector3 = player.global_position
	var props := {
		"Campfire": Vector3(6.0, 0.0, 2.0),
		"Signpost": Vector3(-5.0, 0.0, 4.0),
		"WaterSource": Vector3(12.0, 0.0, -8.0),
	}
	for node_name in props:
		var node := root.get_node_or_null(node_name) as Node3D
		if node == null:
			continue
		var pos: Vector3 = base + (props[node_name] as Vector3)
		var ground: float = landscape.terrain_height_at(pos.x, pos.z)
		node.global_position = Vector3(pos.x, ground, pos.z)
		if node_name == "Signpost":
			node.look_at(node.global_position + Vector3(0, 0, 1), Vector3.UP)
	# PNJ au départ : le trappeur (dialogue + quête), tourné vers le joueur.
	# En différé : le parent est encore en cours de setup dans _ready.
	_place_npc.call_deferred(root, landscape, base)
	_place_trading_post.call_deferred(root, landscape, base)

## Pose le PNJ du départ sur le sol, face au joueur.
func _place_npc(root: Node, landscape: Node3D, base: Vector3) -> void:
	var npc := Npc.create("npc_trapper")
	root.add_child(npc)
	var npc_pos := base + Vector3(-3.0, 0.0, 6.0)
	npc.global_position = Vector3(npc_pos.x, landscape.visual_terrain_height_at(npc_pos.x, npc_pos.z), npc_pos.z)
	npc.look_at(Vector3(base.x, npc.global_position.y, base.z), Vector3.UP)

## Distances autour du départ essayées pour le comptoir.
const POST_RADII := [16.0, 20.0, 24.0, 30.0]
const POST_CLEARANCE := 8.0
## Éléments fixes autour du départ que le comptoir ne doit pas recouvrir.
const POST_NEIGHBOURS := ["Campfire", "Signpost", "WaterSource"]

func _crowded(root: Node, at: Vector2, clearance: float) -> bool:
	for node_name in POST_NEIGHBOURS:
		var node := root.get_node_or_null(node_name) as Node3D
		if node != null and Vector2(node.global_position.x, node.global_position.z).distance_to(at) < clearance:
			return true
	return false

## Pose le comptoir près du départ, à l'endroit le plus plat et au sec, façade vers le départ.
func _place_trading_post(root: Node, landscape: Node3D, base: Vector3) -> void:
	var best := Vector2(base.x - 16.0, base.z - 6.0)
	var best_spread := INF
	for radius in POST_RADII:
		for i in 16:
			var angle := float(i) / 16.0 * TAU
			var at := Vector2(base.x + cos(angle) * radius, base.z + sin(angle) * radius)
			if landscape.has_method("is_water") and bool(landscape.call("is_water", at.x, at.y, 6.0)):
				continue
			if _crowded(root, at, POST_CLEARANCE):
				continue
			var low := INF
			var high := -INF
			for offset in [Vector2.ZERO, Vector2(2.5, 2.5), Vector2(-2.5, 2.5), Vector2(2.5, -2.5), Vector2(-2.5, -2.5)]:
				var h: float = landscape.terrain_height_at(at.x + offset.x, at.y + offset.y)
				low = minf(low, h)
				high = maxf(high, h)
			# À planéité égale, le plus proche du départ gagne.
			var spread: float = high - low + float(radius) * 0.02
			if spread < best_spread:
				best_spread = spread
				best = at
	var post := TradingPost.create()
	root.add_child(post)
	post.global_position = Vector3(best.x, landscape.terrain_height_at(best.x, best.y), best.y)
	post.rotation.y = atan2(base.x - best.x, base.z - best.y)

## Pose le joueur au sol à son point de départ (la scène le place en hauteur).
func _place_player_on_ground(root: Node) -> void:
	var player := root.get_node_or_null("Player") as Node3D
	var landscape := root.get_node_or_null("Landscape")
	if player == null or landscape == null or not landscape.has_method("terrain_height_at"):
		return
	var p := player.global_position
	var h: float = landscape.terrain_height_at(p.x, p.z)
	if h > -50.0:
		player.global_position = Vector3(p.x, h + 1.2, p.z)

## Poussière et pollen portés par le vent autour du joueur : donne de la profondeur à
## l'air et fait « vivre » la lumière rasante. Peu coûteux (quelques dizaines de quads).
func _add_ambient_dust(root: Node) -> void:
	var player := root.get_node_or_null("Player") as Node3D
	if player == null or DisplayServer.get_name() == "headless":
		return
	var particles := GPUParticles3D.new()
	particles.name = "AmbientDust"
	particles.amount = 90
	particles.lifetime = 9.0
	particles.preprocess = 9.0
	particles.local_coords = false
	particles.visibility_aabb = AABB(Vector3(-30, -10, -30), Vector3(60, 25, 60))
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(24.0, 5.0, 24.0)
	process.direction = Vector3(1.0, 0.1, 0.35)
	process.spread = 25.0
	process.initial_velocity_min = 0.6
	process.initial_velocity_max = 1.6
	process.gravity = Vector3(0.0, 0.02, 0.0)
	process.scale_min = 0.5
	process.scale_max = 1.3
	particles.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.09)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.albedo_color = Color(1.0, 0.88, 0.62, 0.35)
	quad.material = material
	particles.draw_pass_1 = quad
	player.add_child(particles)
	_dust = particles

func set_fx_level(level: int) -> void:
	_fx_level = clampi(level, 0, 2)
	if _dust != null:
		_dust.amount_ratio = 1.0 if _fx_level == 0 else 0.45
		_dust.emitting = _fx_level < 2
	if _fireflies != null:
		_fireflies.amount_ratio = 1.0 if _fx_level == 0 else 0.45
		if _fx_level >= 2:
			_fireflies.emitting = false
