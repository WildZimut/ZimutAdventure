class_name TradingPost
extends Interactable
## Comptoir de l'Ouest : échoppe en bois et son marchand. L'interaction ouvre le commerce.

const SOLID_LAYER := 1

static func create() -> Area3D:
	var area := Area3D.new()
	area.set_script(load("res://scripts/world/trading_post.gd"))
	area.collision_layer = 4
	area.collision_mask = 0
	area.name = "TradingPost"
	return area

func _ready() -> void:
	add_to_group("trading_post")
	prompt_text = "ACTION_TRADE"
	_build()

func _on_interact(_interactor: Node3D) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("open_trade_panel"):
		hud.call("open_trade_panel")

# --- Modèle (façade vers +Z) ---------------------------------------------------------------

func _build() -> void:
	var wood := _material(Color(0.45, 0.29, 0.16))
	var dark := _material(Color(0.28, 0.18, 0.1))
	var canvas := _material(Color(0.72, 0.28, 0.18))
	var cream := _material(Color(0.9, 0.82, 0.62))
	# Comptoir, mur du fond et poteaux (solides) ; le soubassement comble la pente.
	_box(Vector3(3.4, 1.0, 0.6), Vector3(0.0, 0.5, 0.5), wood, true)
	_box(Vector3(3.6, 0.1, 0.8), Vector3(0.0, 1.05, 0.5), dark, false)
	_box(Vector3(3.8, 2.6, 0.2), Vector3(0.0, 1.3, -1.4), wood, true)
	_box(Vector3(4.0, 1.2, 2.4), Vector3(0.0, -0.6, -0.4), dark, false)
	for x in [-1.8, 1.8]:
		_box(Vector3(0.18, 2.7, 0.18), Vector3(x, 1.35, 0.7), dark, true)
	# Auvent rayé.
	for i in 8:
		_box(Vector3(0.5, 0.1, 2.5), Vector3(-1.75 + i * 0.5, 2.75, -0.35), canvas if i % 2 == 0 else cream, false)
	# Tonneaux et caisse.
	_barrel(Vector3(-2.4, 0.45, 0.3), wood)
	_barrel(Vector3(-2.5, 0.45, -0.5), wood)
	_box(Vector3(0.7, 0.7, 0.7), Vector3(2.4, 0.35, 0.1), wood, true)
	# Marchand derrière le comptoir.
	var coat := _material(Color(0.18, 0.28, 0.36))
	var skin := _material(Color(0.85, 0.66, 0.5))
	_box(Vector3(0.6, 1.3, 0.35), Vector3(0.0, 0.65, -0.4), coat, false)
	_box(Vector3(0.32, 0.32, 0.3), Vector3(0.0, 1.48, -0.4), skin, false)
	_box(Vector3(0.62, 0.06, 0.55), Vector3(0.0, 1.66, -0.4), dark, false)
	_box(Vector3(0.3, 0.22, 0.3), Vector3(0.0, 1.8, -0.4), dark, false)
	var sign_label := Label3D.new()
	sign_label.text = tr("POST_SIGN")
	sign_label.position = Vector3(0.0, 3.2, 0.6)
	sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_label.font_size = 80
	sign_label.outline_size = 14
	sign_label.modulate = Color(1.0, 0.9, 0.65)
	add_child(sign_label)
	var trigger := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.8, 2.2, 1.8)
	trigger.shape = shape
	trigger.position = Vector3(0.0, 1.0, 0.8)
	add_child(trigger)

func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	return material

func _box(size: Vector3, at: Vector3, material: Material, solid: bool) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	add_child(instance)
	if not solid:
		return
	var body := StaticBody3D.new()
	body.collision_layer = SOLID_LAYER
	body.collision_mask = 0
	body.position = at
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func _barrel(at: Vector3, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.34
	mesh.bottom_radius = 0.34
	mesh.height = 0.9
	mesh.radial_segments = 10
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	add_child(instance)
