extends SceneTree
## Dégâts de chute (GDD §4.3) : indemne sous le seuil d'impact, dégâts proportionnels
## au-delà et plafonnés ; en jeu, une chute dure retire de la santé au joueur.

func _init() -> void:
	await process_frame
	var errors: Array[String] = []
	var player_script: Script = load("res://scripts/player/player.gd")
	var soft: float = float(player_script.call("fall_damage", 10.0))
	var medium: float = float(player_script.call("fall_damage", 20.0))
	var huge: float = float(player_script.call("fall_damage", 200.0))
	if absf(soft) > 0.0001:
		errors.append("une chute douce ne doit pas blesser (reçu %f)" % soft)
	if not (medium > soft and medium < 0.5):
		errors.append("une chute moyenne doit blesser proportionnellement (%f)" % medium)
	if absf(huge - 0.5) > 0.0001:
		errors.append("les dégâts sont plafonnés à 0.5 (reçu %f)" % huge)
	var survival: Node = root.get_node("SurvivalManager")
	survival.call("clear_for_test")
	var host := Node3D.new()
	root.add_child(host)
	var player: Node3D = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	host.add_child(player)
	await process_frame
	player.set("_was_on_floor", false)
	player.set("_prev_vy", -20.0)
	player.call("_track_landing", true)
	var health: float = float(survival.call("get_health"))
	if health >= 1.0:
		errors.append("une chute dure doit retirer de la santé (santé=%f)" % health)
	if health < 0.5:
		errors.append("une chute de 20 m/s ne doit pas tuer (santé=%f)" % health)
	if errors.is_empty():
		print("TEST_FALL_DAMAGE: PASS")
		quit(0)
	else:
		for e in errors: printerr("TEST_FALL_DAMAGE FAIL: " + e)
		quit(1)
