class_name PassiveAnimal
extends CharacterBody3D
## Animal inoffensif : erre autour de son point d'apparition, broute par moments,
## et fuit si le joueur s'approche trop. Le modèle (cerf ou lièvre) est construit en
## code et animé (trot, balancement de la tête, broutage).

const RegionalVisuals := preload("res://scripts/world/regional_fauna_visuals.gd")

const FLEE_SPEED := 5.0
const WANDER_SPEED := 1.3
## Couche des volumes interdits aux animaux (intérieur des abris).
const ANIMAL_BLOCK_LAYER := 128
const FLEE_DISTANCE := 5.0
const TURN_SPEED := 6.0
const GRAVITY := 18.0
const STUCK_SECONDS := 1.2
const HUNT_FLEE_SECONDS := 6.0
## Le gibier abattu réapparaît sur son territoire après ce délai.
const CarcassScript := preload("res://scripts/world/carcass.gd")
const RESPAWN_SECONDS := 150.0
## Durée pendant laquelle la dépouille reste sur place avant de s'effacer.
const CORPSE_SECONDS := 120.0
## Un joueur qui court s'entend de plus loin.
const SPRINT_ALERT_FACTOR := 1.7

enum Mode { WALK, GRAZE }

## Paramètres par espèce : échelle, couleurs, oreilles, démarche.
const SPECIES := {
	"deer": {
		"scale": 1.0, "fur": Color(0.5, 0.31, 0.18), "belly": Color(0.86, 0.74, 0.56),
		"ear": 0.2, "neck": 0.38, "hop": 0.0, "speed": 1.0, "spots": true,
	},
	"rabbit": {
		"scale": 0.36, "fur": Color(0.58, 0.5, 0.4), "belly": Color(0.9, 0.86, 0.78),
		"ear": 0.42, "neck": 0.18, "hop": 0.22, "speed": 1.4, "spots": false,
	},
	# Outback australien : kangourou roux qui se déplace en bonds.
	"kangaroo": {
		"scale": 0.95, "fur": Color(0.62, 0.32, 0.16), "belly": Color(0.85, 0.68, 0.5),
		"ear": 0.4, "neck": 0.3, "hop": 0.55, "speed": 1.7, "spots": false,
	},
	# Grand Nord canadien : orignal, grand cervidé sombre.
	"moose": {
		"scale": 1.9, "fur": Color(0.22, 0.15, 0.1), "belly": Color(0.45, 0.36, 0.26),
		"ear": 0.3, "neck": 0.55, "hop": 0.0, "speed": 0.9, "spots": false,
	},
}

@export var wander_radius: float = 20.0
@export var species: String = "deer"

var _center: Vector3
var _target: Vector3
var _mode: Mode = Mode.WALK
var _mode_left: float = 0.0
var _stuck_time: float = 0.0
var _player: Node3D
var _gait: float = 0.0
var _fleeing: bool = false
var _dead: bool = false
var _corpse_tween: Tween
var _hp: int = 2
var _home: Vector3
var _base_layer: int = 1
var _base_mask: int = 1
var _down: bool = false
var _legs: Array[Node3D] = []
var _neck: Node3D
var _head: Node3D
var _model: Node3D
## Modèle animé (espèces disposant d'un vrai modèle) ; null pour les modèles construits en code.
var _rig: AnimalRig
const LimbRig := preload("res://scripts/world/fauna_limbs.gd")
var _limbs: LimbRig
var _tail: Node3D
var _anim_time: float = 0.0
var _scenic_neck_rest := 32.0
var _scenic_head_rest := -22.0
## Mouvement de queue : vitesse et amplitude (le chien apprivoisé remue vite).
var _tail_speed: float = 1.6
var _tail_amp: float = 0.1
var _config: Dictionary
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	_config = _species_config()
	if species in ["deer", "kangaroo"] and get_script() == load("res://scripts/world/passive_animal.gd"):
		add_to_group("herd_" + species)
	_anim_time = _rng.randf_range(0, TAU)
	_center = global_position
	_home = global_position
	# Les animaux ne pénètrent pas dans les abris (couche 8, que le joueur ignore).
	collision_mask |= ANIMAL_BLOCK_LAYER
	_base_layer = collision_layer
	_base_mask = collision_mask
	_player = get_tree().get_first_node_in_group("player") as Node3D
	if is_huntable():
		add_to_group("huntable")
	_build_model()
	_resize_collision()
	_start_walk()
	# Après que les sous-classes ont ajouté leurs détails : fusion des petits maillages.
	_bake_model.call_deferred()

func _bake_model() -> void:
	# Un modèle animé (squelette) ne se fusionne pas.
	if _rig == null and _model != null and is_instance_valid(_model):
		MeshBaker.bake(_model)
		if RegionalVisuals.supports(species) and _limbs == null:
			_limbs = LimbRig.new()
			_limbs.bind_limbs(_model, _legs, species)

## Cible valable pour l'arc (les animaux domestiques ne se chassent pas).
func is_huntable() -> bool:
	return not _dead

## Point visé par l'arc : le milieu du corps.
func get_aim_point() -> Vector3:
	return global_position + Vector3(0.0, 0.75 * float(_config.get("scale", 1.0)), 0.0)

## Nom affiché près du viseur.
func get_display_name() -> String:
	return tr("ANIMAL_" + species.to_upper())

## Paramètres de l'espèce (surchargé par les animaux domestiques).
func _species_config() -> Dictionary:
	return SPECIES.get(species, SPECIES["deer"])

func _physics_process(delta: float) -> void:
	_update_behavior(delta)
	if not is_on_floor():
		velocity.y = maxf(velocity.y - GRAVITY * delta, -30.0)
	else:
		velocity.y = 0.0
	move_and_slide()
	if global_position.y < -80.0:
		global_position = _center + Vector3(0.0, 2.0, 0.0)
		velocity = Vector3.ZERO
	if not _down:
		_animate(delta)

# --- Comportement ----------------------------------------------------------------

func _update_behavior(delta: float) -> void:
	if _down:
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var flat_velocity := Vector3.ZERO
	var scare := _scare_direction()
	_fleeing = scare != Vector3.ZERO
	var speed_scale: float = _config["speed"]
	if _fleeing:
		# Fuite : s'écarte du joueur, sans quitter trop loin de son territoire.
		var away := scare
		var home := _center - global_position
		home.y = 0.0
		if home.length() > wander_radius * 1.6:
			away = (away + home.normalized() * 1.2).normalized()
		flat_velocity = away * FLEE_SPEED * speed_scale
		_mode = Mode.WALK
		_mode_left = 1.0
	else:
		_mode_left -= delta
		if _mode == Mode.GRAZE:
			if _mode_left <= 0.0:
				_start_walk()
		else:
			var to_target := _target - global_position
			to_target.y = 0.0
			if to_target.length() < 1.0 or _mode_left <= 0.0 or _stuck_time > STUCK_SECONDS:
				_start_graze()
			else:
				flat_velocity = to_target.normalized() * WANDER_SPEED * speed_scale
	_track_stuck(flat_velocity, delta)
	velocity.x = move_toward(velocity.x, flat_velocity.x, 30.0 * delta)
	velocity.z = move_toward(velocity.z, flat_velocity.z, 30.0 * delta)
	if flat_velocity.length_squared() > 0.01:
		_face_direction(flat_velocity.normalized(), delta)

## Direction opposée au joueur s'il est trop proche (vecteur nul sinon).
func _scare_direction() -> Vector3:
	if _player == null or not is_instance_valid(_player):
		return Vector3.ZERO
	var away := global_position - _player.global_position
	away.y = 0.0
	var distance := away.length()
	var limit := FLEE_DISTANCE * float(_config["scale"] + 0.4)
	if _player.has_method("is_sprinting") and bool(_player.call("is_sprinting")):
		limit *= SPRINT_ALERT_FACTOR
	if distance >= limit or distance < 0.001:
		return Vector3.ZERO
	return away / distance

## Bloqué (rocher, falaise) : on abandonne la cible et on en choisit une autre.
func _track_stuck(wanted: Vector3, delta: float) -> void:
	var real := get_real_velocity()
	real.y = 0.0
	if wanted.length() > 0.5 and real.length() < wanted.length() * 0.2:
		_stuck_time += delta
	else:
		_stuck_time = 0.0

## Touché par une flèche de chasse : l'animal s'effondre. Sa dépouille reste sur place
## le temps de la dépecer (viande, peau) ; elle s'efface ensuite et un autre animal
## revient sur ce territoire plus tard.
func take_arrow_hit(_from_position: Vector3) -> void:
	if _dead:
		return
	_dead = true
	_hp -= 1
	remove_from_group("huntable")
	var loot := _roll_hunt_loot()
	var carcass := CarcassScript.attach(self, species, loot)
	carcass.harvested.connect(_on_carcass_harvested)
	_toast_hunt_down()
	_collapse()

## Calcule le butin et enregistre la chasse (statistique, expérience).
func _roll_hunt_loot() -> Dictionary:
	var drops: int = {"deer": 2, "rabbit": 1}.get(species, 1)
	var progression := InteractionManager.get_progression()
	if progression != null:
		drops = int(progression.call("roll_loot", drops))
		progression.call("add_stat", "stat_hunts", 1)
		# Un chien apprivoisé rabat le gibier : une portion de viande en plus.
		for companion in get_tree().get_nodes_in_group("tamed"):
			if companion.get("species") == "dog":
				drops += 1
				break
		progression.call("add_xp_for", "hunt")
		progression.call("add_skill_xp", "chasse", 2)
	var loot := {"item_raw_meat": drops}
	if species == "deer":
		loot["item_pelt"] = 1
	return loot

func _toast_hunt_down() -> void:
	var hud := get_tree().get_first_node_in_group("hud") as Node if is_inside_tree() else null
	if hud != null and hud.has_method("show_toast"):
		hud.show_toast(tr("TOAST_HUNT_DOWN"))

## Dépouille dépecée : elle s'efface sans attendre.
func _on_carcass_harvested() -> void:
	if _corpse_tween != null and _corpse_tween.is_valid():
		_corpse_tween.kill()
	if _model == null or not is_inside_tree():
		_vanish()
		return
	_corpse_tween = create_tween()
	_corpse_tween.tween_property(_model, "scale", Vector3.ONE * 0.01, 0.5)
	_corpse_tween.tween_callback(_vanish)

## L'animal bascule sur le flanc et reste là (dépouille), puis finit par s'effacer.
func _collapse() -> void:
	_down = true
	_fleeing = false
	velocity = Vector3.ZERO
	collision_layer = 0
	if _model == null or not is_inside_tree():
		return
	if DisplayServer.get_name() != "headless" and get_parent() is Node3D:
		VfxParticles.dust_puff(get_parent() as Node3D, global_position + Vector3(0.0, 0.2, 0.0), Color(0.74, 0.6, 0.42, 0.5), 12)
	_corpse_tween = create_tween()
	if _rig != null:
		# Le modèle animé joue sa propre chute.
		_corpse_tween.tween_interval(maxf(_rig.play_death(), 0.4) + CORPSE_SECONDS)
	else:
		_corpse_tween.tween_property(_model, "rotation:z", PI * 0.5, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_corpse_tween.tween_interval(CORPSE_SECONDS)
	_corpse_tween.tween_property(_model, "scale", Vector3.ONE * 0.01, 0.4)
	_corpse_tween.tween_callback(_vanish)

func _vanish() -> void:
	var carcass := get_node_or_null("Carcass")
	if carcass != null:
		carcass.queue_free()
	visible = false
	collision_mask = 0
	set_physics_process(false)
	if is_inside_tree():
		get_tree().create_timer(RESPAWN_SECONDS).timeout.connect(_respawn)

## Un nouvel animal de la même espèce revient sur le territoire d'origine.
func _respawn() -> void:
	if not is_inside_tree():
		return
	global_position = _home + Vector3(0.0, 1.0, 0.0)
	_center = _home
	velocity = Vector3.ZERO
	_dead = false
	_down = false
	_hp = 2
	if _model != null:
		_model.rotation.z = 0.0
		_model.scale = Vector3.ONE * float(_config.get("scale", 1.0))
	if _rig != null:
		_rig.revive()
	collision_layer = _base_layer
	collision_mask = _base_mask
	visible = true
	set_physics_process(true)
	add_to_group("huntable")
	_start_walk()

func _start_walk() -> void:
	_mode = Mode.WALK
	_mode_left = _rng.randf_range(5.0, 11.0)
	_stuck_time = 0.0
	var angle := _rng.randf_range(0.0, TAU)
	var distance := _rng.randf_range(wander_radius * 0.2, wander_radius)
	_target = _center + Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)

	# Recherche uniquement au départ d'une promenade. La fuite reste prioritaire.
	if is_inside_tree() and is_in_group("herd_" + species):
		_target = _herd_target(_target)

func _herd_target(solo: Vector3) -> Vector3:
	var center := Vector3.ZERO
	var separation := Vector3.ZERO
	var count := 0
	for peer in get_tree().get_nodes_in_group("herd_" + species):
		if peer == self or peer._dead or peer._down or peer._fleeing or peer.is_queued_for_deletion():
			continue
		var away: Vector3 = global_position - peer.global_position
		if absf(away.y) > 2.5 or away.length_squared() > 144.0:
			continue
		center += peer.global_position
		count += 1
		if away.length_squared() < 9.0:
			separation += away.normalized() * (3.0 - away.length())
	if count == 0:
		return solo
	var destination := solo.lerp(center / count, 0.62) + separation * 1.6
	destination.y = _center.y
	return _center + (destination - _center).limit_length(wander_radius)

func _start_graze() -> void:
	_mode = Mode.GRAZE
	_mode_left = _rng.randf_range(2.0, 5.0)
	_stuck_time = 0.0

## Vrai quand l'animal broute (animation de repas).
func _is_grazing() -> bool:
	return _mode == Mode.GRAZE

func _face_direction(direction: Vector3, delta: float) -> void:
	var yaw := atan2(direction.x, direction.z)
	rotation.y = lerp_angle(rotation.y, yaw, TURN_SPEED * delta)

# --- Modèle ----------------------------------------------------------------------

func _resize_collision() -> void:
	var s: float = _config["scale"]
	var shape_node := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node == null:
		return
	var capsule := CapsuleShape3D.new()
	capsule.radius = maxf(0.16, 0.35 * s)
	capsule.height = maxf(0.4, 1.2 * s)
	shape_node.shape = capsule
	shape_node.position.y = capsule.height * 0.5

## Vrai modèle animé si l'espèce en a un (voir AnimalRig). Retourne true s'il est en place.
func _build_rig() -> bool:
	if not AnimalRig.has_model(species):
		return false
	var s: float = _config["scale"]
	_model = Node3D.new()
	_model.name = "Model"
	_model.scale = Vector3.ONE * s
	add_child(_model)
	_rig = AnimalRig.create(species, s, 0.9 + _rng.randf() * 0.2, _rng.randi())
	if _rig == null:
		_model.queue_free()
		_model = null
		return false
	_model.add_child(_rig)
	_add_ground_shadow(s)
	return true

func _build_model() -> void:
	if _build_rig():
		return
	if RegionalVisuals.supports(species):
		RegionalVisuals.build(self, species, _config)
		return
	var s: float = _config["scale"]
	var fur := _material(_config["fur"])
	var belly := _material(_config["belly"])
	var dark := _material(Color(0.14, 0.1, 0.08))
	_model = Node3D.new()
	_model.name = "Model"
	_model.scale = Vector3.ONE * s
	add_child(_model)

	# Teinte individuelle : chaque animal est légèrement différent.
	var tint := 0.88 + _rng.randf() * 0.24
	fur.albedo_color = fur.albedo_color * Color(tint, tint, tint)
	belly.albedo_color = belly.albedo_color * Color(tint, tint, tint)
	# Taches du cerf sur le dos (petites sphères aplaties sombres).
	if bool(_config.get("spots", false)):
		var spot := _material(_config["fur"] * Color(0.5, 0.45, 0.4))
		for i in range(9):
			var a := _rng.randf() * TAU
			_add_mesh(_model, _sphere(0.028 + _rng.randf() * 0.02), spot,
				Vector3(cos(a) * 0.17, 1.06 + _rng.randf_range(-0.03, 0.03), _rng.randf_range(-0.42, 0.42)),
				Vector3.ZERO, Vector3(1.0, 0.45, 1.0))

	# Corps : capsule couchée le long de l'axe Z (l'avant de l'animal est +Z).
	_add_mesh(_model, _capsule(0.29, 1.1), fur, Vector3(0.0, 0.86, 0.0), Vector3(90.0, 0.0, 0.0))
	_add_mesh(_model, _capsule(0.2, 0.8), belly, Vector3(0.0, 0.76, 0.02), Vector3(90.0, 0.0, 0.0))
	# Hanches et épaules : donnent du volume au corps plutôt qu'une simple capsule.
	for side in [-1.0, 1.0]:
		_add_mesh(_model, _sphere(0.17), fur, Vector3(0.19 * side, 0.88, -0.3), Vector3.ZERO, Vector3(0.85, 1.1, 1.25))
		_add_mesh(_model, _sphere(0.16), fur, Vector3(0.18 * side, 0.9, 0.3), Vector3.ZERO, Vector3(0.85, 1.1, 1.15))
	# Queue : un pivot qui balance ; claire par défaut, plus longue selon l'espèce.
	_tail = Node3D.new()
	_tail.name = "Tail"
	_tail.position = Vector3(0.0, 0.98, -0.52)
	_model.add_child(_tail)
	_add_mesh(_tail, _sphere(0.08), belly, Vector3.ZERO, Vector3.ZERO)
	var tail_len: float = float(_config.get("tail_len", 0.0))
	if tail_len > 0.0:
		var tail_color: Color = _config.get("tail_color", _config["fur"])
		_add_mesh(_tail, _capsule(0.05, tail_len), _material(tail_color), Vector3(0.0, -tail_len * 0.4, -tail_len * 0.25), Vector3(-25.0, 0.0, 0.0))

	# Cou et tête (pivots : le broutage et le trot les font bouger).
	_neck = Node3D.new()
	_neck.name = "Neck"
	_neck.position = Vector3(0.0, 0.98, 0.4)
	_neck.rotation_degrees = Vector3(32.0, 0.0, 0.0)
	_model.add_child(_neck)
	var neck_len: float = _config["neck"]
	_add_mesh(_neck, _capsule(0.115, neck_len + 0.25), fur, Vector3(0.0, neck_len * 0.5, 0.0), Vector3.ZERO)
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0.0, neck_len, 0.0)
	_head.rotation_degrees = Vector3(-22.0, 0.0, 0.0)
	_neck.add_child(_head)
	_add_mesh(_head, _sphere(0.12), fur, Vector3(0.0, 0.03, 0.06), Vector3.ZERO, Vector3(0.95, 0.95, 1.25))
	_add_mesh(_head, _sphere(0.06), belly, Vector3(0.0, -0.02, 0.2), Vector3.ZERO, Vector3(0.9, 0.8, 1.1))
	_add_mesh(_head, _sphere(0.03), dark, Vector3(0.0, 0.0, 0.27), Vector3.ZERO)
	var inner_ear := _material(Color(0.86, 0.62, 0.58))
	var shine := StandardMaterial3D.new()
	shine.albedo_color = Color(1, 1, 1)
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for side in [-1.0, 1.0]:
		var ear_len: float = _config["ear"]
		var ear := _cone(0.045, ear_len)
		_add_mesh(_head, ear, fur, Vector3(0.07 * side, 0.15 + ear_len * 0.25, -0.02), Vector3(-10.0, 0.0, -18.0 * side))
		if ear_len > 0.05:
			_add_mesh(_head, _cone(0.028, ear_len * 0.8), inner_ear, Vector3(0.07 * side, 0.15 + ear_len * 0.22, 0.0), Vector3(-10.0, 0.0, -18.0 * side))
		# Œil : pupille sombre et petit reflet, plus lisible que le simple point d'avant.
		_add_mesh(_head, _sphere(0.026), dark, Vector3(0.088 * side, 0.06, 0.11), Vector3.ZERO)
		_add_mesh(_head, _sphere(0.008), shine, Vector3(0.098 * side, 0.07, 0.125), Vector3.ZERO)

	# Pattes : un pivot à la hanche par patte pour pouvoir les balancer.
	for z in [0.32, -0.32]:
		for x in [-0.13, 0.13]:
			var hip := Node3D.new()
			hip.position = Vector3(x, 0.8, z)
			_model.add_child(hip)
			_add_mesh(hip, _cylinder(0.03, 0.045, 0.78), fur, Vector3(0.0, -0.39, 0.0), Vector3.ZERO)
			_add_mesh(hip, _cylinder(0.04, 0.04, 0.06), dark, Vector3(0.0, -0.76, 0.0), Vector3.ZERO)
			_legs.append(hip)
	_add_ground_shadow(s)

## Ombre portée simplifiée (disque sombre sous l'animal) : lisible même avec le rendu léger du mobile.
func _add_ground_shadow(model_scale: float) -> void:
	var disc := MeshInstance3D.new()
	disc.name = "GroundShadow"
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.62 * model_scale
	mesh.bottom_radius = 0.62 * model_scale
	mesh.height = 0.01
	mesh.radial_segments = 14
	mesh.rings = 1
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.0, 0.0, 0.0, 0.28)
	mesh.material = material
	disc.mesh = mesh
	disc.scale = Vector3(1.0, 1.0, 1.7)
	disc.position = Vector3(0.0, 0.04, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)

func _animate(delta: float) -> void:
	if _model == null:
		return
	if _rig != null:
		var horizontal_speed := Vector2(velocity.x, velocity.z).length()
		_rig.update_motion(horizontal_speed, _is_grazing() and horizontal_speed < 0.15, delta)
		return
	_anim_time += delta
	if _tail != null:
		_tail.rotation.y = sin(_anim_time * _tail_speed) * _tail_amp
		_tail.rotation.x = lerpf(_tail.rotation.x, -0.5 if _fleeing else 0.0, minf(1.0, 6.0 * delta))
	# Respiration : le torse se soulève très légèrement à l'arrêt.
	_model.scale.y = lerpf(_model.scale.y, float(_config["scale"]) * (1.0 + 0.015 * sin(_anim_time * 2.2)), minf(1.0, 8.0 * delta))
	var horizontal := Vector2(velocity.x, velocity.z).length()
	var moving := horizontal > 0.15
	var rate := horizontal * (2.4 if _fleeing else 3.2) / maxf(0.5, float(_config["scale"]) + 0.3)
	_gait += delta * rate
	var amplitude := 0.0
	if moving:
		amplitude = (0.75 if _fleeing else 0.45)
	var hop: float = _config["hop"]
	# Diagonales synchronisées : avant-gauche + arrière-droit, puis l'inverse.
	var phases := [0.0, PI, PI, 0.0]
	var jumper := species in ["rabbit", "kangaroo"]
	if jumper:
		# Antérieurs puis postérieurs ensemble, plutôt que le trot d'un quadrupède.
		phases = [PI, PI, 0.0, 0.0]
	for i in _legs.size():
		var swing := sin(_gait + phases[i]) * amplitude * (0.55 if jumper and i < 2 else 1.0)
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, swing, minf(1.0, 14.0 * delta))
	if _limbs != null:
		_limbs.pose(_gait, amplitude, delta)
		var scan := sin(_anim_time * 1.25) * smoothstep(0.2, 0.9, sin(_anim_time * 0.84))
		_head.rotation.y = lerpf(_head.rotation.y, 0.0 if moving else scan * 0.38, 1.0 - exp(-5.0 * delta))
	var bob := 0.0
	if moving:
		bob = absf(sin(_gait)) * (hop if hop > 0.0 else 0.04) * (1.4 if _fleeing else 1.0)
		if jumper:
			# Un seul envol par cycle, suivi d'une phase d'appui.
			bob = hop * maxf(0.0, cos(_gait)) * (1.0 if _fleeing else 0.68)
	_model.position.y = lerpf(_model.position.y, bob, minf(1.0, 12.0 * delta))
	var grazing := _mode == Mode.GRAZE and not moving
	var neck_target := _scenic_neck_rest + (sin(_gait) * 4.0 if moving else 0.0)
	var head_target := _scenic_head_rest
	if grazing:
		neck_target = 105.0 if _config["neck"] > 0.3 else 70.0
		head_target = -50.0
		if species in ["kangaroo", "rabbit"]:
			neck_target = 42.0
			head_target = 14.0
	elif _fleeing:
		neck_target = _scenic_neck_rest - 14.0
	_neck.rotation_degrees.x = lerpf(_neck.rotation_degrees.x, neck_target, minf(1.0, 4.0 * delta))
	_head.rotation_degrees.x = lerpf(_head.rotation_degrees.x, head_target, minf(1.0, 4.0 * delta))

# --- Fabrique de maillages ------------------------------------------------------------

func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	return material

func _capsule(radius: float, height: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = maxf(height, radius * 2.0)
	mesh.radial_segments = 10
	mesh.rings = 4
	return mesh

func _sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	return mesh

func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 1
	return mesh

## Pointe (oreille) : CylinderMesh à sommet quasi nul — pas de ConeMesh en Godot 4.7.
func _cone(radius: float, height: float) -> CylinderMesh:
	return _cylinder(0.004, radius, height)

func _add_mesh(parent: Node3D, mesh: Mesh, material: Material, position: Vector3,
		rotation_deg: Vector3, mesh_scale: Vector3 = Vector3.ONE) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation_degrees = rotation_deg
	instance.scale = mesh_scale
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	instance.set_meta(MeshBaker.MARK, true)
	parent.add_child(instance)
