extends SceneTree
## Le bandage de fortune (GDD §4.3 : soins) se fabrique (2 laines + 1 baies) et se
## consomme depuis le Sac : santé rendue, objet dépensé ; refus sans bandage.

func _init() -> void:
	await process_frame
	var errors: Array[String] = []
	var inventory: Node = root.get_node("Inventory")
	inventory.call("clear_for_test")
	var craft: Node = root.get_node("CraftManager")
	inventory.call("add_item", "item_wool", 2)
	inventory.call("add_item", "item_berries", 1)
	if not bool(craft.call("craft", "item_bandage")):
		errors.append("fabriquer un bandage (2 laines + 1 baies) devrait réussir")
	if int(inventory.call("count_of", "item_bandage")) != 1:
		errors.append("le bandage fabriqué doit être dans le sac")
	if int(inventory.call("count_of", "item_wool")) != 0:
		errors.append("les ingrédients doivent être dépensés")
	var survival: Node = root.get_node("SurvivalManager")
	survival.call("clear_for_test")
	survival.set("_health", 0.3)
	if not bool(survival.call("treat", "item_bandage")):
		errors.append("soigner avec un bandage devrait réussir")
	var health: float = float(survival.call("get_health"))
	if absf(health - 0.65) > 0.0001:
		errors.append("le bandage rend 0.35 de santé (santé=%f)" % health)
	if int(inventory.call("count_of", "item_bandage")) != 0:
		errors.append("le bandage doit être consommé")
	if bool(survival.call("treat", "item_bandage")):
		errors.append("soigner sans bandage doit échouer")
	if errors.is_empty():
		print("TEST_MEDICINE: PASS")
		quit(0)
	else:
		for e in errors: printerr("TEST_MEDICINE FAIL: " + e)
		quit(1)
