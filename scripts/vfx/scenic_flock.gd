extends Node3D
## Oiseaux lointains : silhouettes animées, aucune IA, collision ou ressource de jeu.
## Vol à petite distance du joueur ; aucun déplacement d'animal existant.
const BIRD_COUNT := 5
var _birds: Array[Node3D] = []
var _wings: Array[Array] = []
var _player: Node3D
var _phase := 0.0
var _origin := Vector3.ZERO
var _anchor := Vector3.ZERO
var _initialized := false
var _allowed := BIRD_COUNT
var _weather: Node
var _clock: Node
var _landscape: Node

func _ready() -> void:
	add_to_group("fx_quality")
	_weather = get_node_or_null("/root/Weather")
	_clock = get_node_or_null("/root/DayNightCycle")
	_landscape = get_parent().get_node_or_null("Landscape") if get_parent() != null else null
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.13, 0.14, 0.16)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in BIRD_COUNT:
		var bird := Node3D.new()
		add_child(bird)
		_birds.append(bird)
		var pair: Array = []
		for side in [-1, 1]:
			var wing := MeshInstance3D.new()
			var points := PackedVector3Array([Vector3.ZERO, Vector3(side * 1.15, 0.0, 0.28), Vector3(side * 0.26, 0.0, -0.32)])
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = points
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(0, mat)
			wing.mesh = mesh
			wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bird.add_child(wing)
			pair.append(wing)
		_wings.append(pair)
		bird.hide()

func set_fx_level(level: int) -> void:
	_allowed = BIRD_COUNT if level <= 0 else (3 if level == 1 else 0)

static func is_flight_weather(hour: float, weather: String) -> bool:
	return hour >= 6.5 and hour <= 19.5 and weather in ["clear", "cloudy"]

func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	var hour := float(_clock.get("hour")) if _clock != null else 12.0
	var weather := String(_weather.call("get_weather")) if _weather != null else "clear"
	var active := is_instance_valid(_player) and _allowed > 0 and is_flight_weather(hour, weather)
	if not active:
		for bird in _birds:
			bird.hide()
		_initialized = false
		return
	if not _initialized or _anchor.distance_to(_player.global_position) > 160.0:
		_anchor = _player.global_position
		_origin = _anchor
		if _landscape != null and _landscape.has_method("terrain_height_at"):
			for i in 16:
				var theta_sample := TAU * float(i) / 16.0
				var sample := _anchor + Vector3(cos(theta_sample) * 50.0, 0.0, sin(theta_sample) * 50.0)
				_origin.y = maxf(_origin.y, float(_landscape.call("terrain_height_at", sample.x, sample.z)))
		_initialized = true
	_phase = fmod(_phase + delta * 0.16, TAU)
	for i in _birds.size():
		var bird := _birds[i]
		bird.visible = i < _allowed
		if not bird.visible:
			continue
		var theta := _phase - float(i) * 0.075
		var radius := 47.0 + float(i % 2) * 5.0
		bird.global_position = _origin + Vector3(cos(theta) * radius, 27.0 + sin(theta * 2.0) * 3.0 + float(i) * 0.7, sin(theta) * radius)
		bird.rotation.y = -theta
		var flap := sin(_phase * 28.0 + float(i) * 1.6) * 0.43
		(_wings[i][0] as Node3D).rotation.z = -flap
		(_wings[i][1] as Node3D).rotation.z = flap
