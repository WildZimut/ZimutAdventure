extends Node3D
## Place des animaux inoffensifs sur le terrain du canyon.

@export var animal_scene: PackedScene
@export var count: int = 6
@export var spawn_radius: float = 150.0
@export var min_terrain_height: float = -5.0
@export var seed_offset: int = 999

var _landscape: Node3D

func _ready() -> void:
	_landscape = get_node_or_null("../Landscape") as Node3D
	_spawn_all()

func _spawn_all() -> void:
	if animal_scene == null:
		push_warning("AnimalSpawner: no animal_scene set")
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_offset
	var spawned := 0
	var anchors := {}
	var rm := get_node_or_null("/root/RegionManager")
	var species_list: Array = rm.call("animals", "passive") if rm != null else []
	if species_list.is_empty():
		species_list = ["deer"]
	var retries := 0
	for attempt in range(count * 30):
		if spawned >= count:
			break
		var x := rng.randf_range(-spawn_radius, spawn_radius)
		var z := rng.randf_range(-spawn_radius, spawn_radius)
		var kind := String(species_list[spawned % species_list.size()])
		# Une paire proche par espèce grégaire, avec repli sur le placement ordinaire.
		var pairing := anchors.has(kind) and retries < 6
		if pairing:
			var anchor: Vector3 = anchors[kind]
			var offset := Vector2.from_angle(rng.randf_range(0, TAU)) * rng.randf_range(4.0, 8.0)
			x = anchor.x + offset.x
			z = anchor.z + offset.y
			retries += 1
			if maxf(absf(x), absf(z)) > spawn_radius:
				continue
		var y := _ground_height(x, z)
		if pairing and absf(y - anchors[kind].y) > 2.0:
			continue
		if y < min_terrain_height or _in_water(x, z):
			continue
		var animal := animal_scene.instantiate() as Node3D
		animal.set("species", kind)
		if anchors.has(kind):
			anchors.erase(kind)
		elif kind in ["deer", "kangaroo"]:
			anchors[kind] = Vector3(x, y, z)
		retries = 0
		# Position AVANT add_child : l'animal prend son point d'apparition comme territoire.
		animal.position = Vector3(x, y + 1.0, z)
		add_child(animal)
		spawned += 1
	print("AnimalSpawner: placed %d animals" % spawned)

func _ground_height(x: float, z: float) -> float:
	if _landscape != null and _landscape.has_method("terrain_height_at"):
		return _landscape.call("terrain_height_at", x, z)
	return 0.0

## Vrai si le point tombe dans la rivière ou un lac (avec une marge en mètres).
func _in_water(x: float, z: float, margin: float = 3.0) -> bool:
	return _landscape != null and _landscape.has_method("is_water") and bool(_landscape.call("is_water", x, z, margin))
