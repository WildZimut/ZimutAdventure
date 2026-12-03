extends SceneTree
## Comptoir : vente, achat, commandes du jour, selle réservée, sauvegarde, présence et panneau.

var _failures: int = 0

func _check(ok: bool, label: String) -> void:
	if ok:
		print("  ok - ", label)
	else:
		_failures += 1
		print("  FAIL - ", label)

func _initialize() -> void:
	await process_frame
	var inventory := root.get_node("Inventory")
	var progression := root.get_node("Progression")
	var trading := root.get_node("Trading")
	var world := (load("res://scenes/world/canyon_playground.tscn") as PackedScene).instantiate()
	root.add_child(world)
	for i in 10:
		await process_frame
	paused = false
	world.get_node("Structures").call("disable_saving_for_test")
	inventory.call("clear_for_test")
	progression.call("clear_for_test", true)
	trading.call("clear_for_test")

	var posts := get_nodes_in_group("trading_post")
	_check(posts.size() == 1, "un comptoir dans le monde")
	var post: Node3D = posts[0]
	var start := (world.get_node("Player") as Node3D).global_position
	_check(Vector2(post.global_position.x - start.x, post.global_position.z - start.z).length() < 40.0, "près du départ")
	_check(post.call("get_prompt") == "ACTION_TRADE", "invite « Commercer »")

	inventory.call("add_item", "item_pelt", 3)
	_check(int(trading.call("sell", "item_pelt", 1)) == 8, "vente d'une peau")
	_check(int(trading.call("sell", "item_pelt", 99)) == 16, "tout vendre se limite au sac")
	_check(int(trading.call("get_money")) == 24, "bourse créditée")
	_check(int(trading.call("sell", "item_pelt", 1)) == 0, "rien à vendre")
	_check(int(trading.call("sell", "item_seeds", 1)) == 0, "objet non repris")
	_check(trading.call("buy", "item_seeds") == "" and int(trading.call("get_money")) == 21, "achat de graines")
	_check(trading.call("buy", "tool_rifle") == "TOAST_TRADE_UNAVAILABLE", "pas de fusil en vente")
	for item_id in trading.get("BUY_PRICES"):
		_check(not (trading.get("SELL_PRICES") as Dictionary).has(item_id), "pas d'aller-retour : %s" % item_id)

	var orders: Array = trading.call("get_orders")
	_check(orders.size() == 3, "trois commandes")
	_check(str(trading.call("plan_orders", 5, 1)) == str(trading.call("plan_orders", 5, 1)), "tirage stable dans la journée")
	for order in trading.call("plan_orders", 2, 1):
		_check(String(order["item"]) != "item_iron_ingot", "pas de lingot au niveau 1")
	_check(trading.call("deliver", 0) == "TOAST_TRADE_MISSING", "livraison sans les objets refusée")
	_check(trading.call("buy", "item_fine_saddle") == "TOAST_TRADE_LOCKED", "selle verrouillée")
	var before := int(trading.call("get_money"))
	var expected := 0
	for i in orders.size():
		inventory.call("add_item", String(orders[i]["item"]), int(orders[i]["count"]))
		expected += int(orders[i]["reward"])
		_check(trading.call("deliver", i) == "", "commande %d livrée" % i)
	_check(int(trading.call("get_money")) == before + expected, "commandes payées")
	_check(trading.call("deliver", 0) == "TOAST_TRADE_UNAVAILABLE", "pas deux fois la même")
	var clock := root.get_node("DayNightCycle")
	clock.set("day", int(clock.get("day")) + 1)
	_check(not bool(trading.call("get_orders")[0]["done"]), "nouvelles commandes le lendemain")
	for i in 20:
		inventory.call("add_item", "item_pelt", 1)
		trading.call("sell", "item_pelt", 1)
	_check(trading.call("buy", "item_fine_saddle") == "", "selle achetée après trois commandes")
	_check(trading.call("buy", "item_fine_saddle") == "TOAST_TRADE_OWNED", "une seule selle")
	_check(root.get_node("QuestManager").QUESTS.has("quest_trade"), "quête « Premiers dollars »")

	# Sauvegarde par partie.
	var money := int(trading.call("get_money"))
	trading.set("_autosave", true)
	trading.call("_save")
	trading.call("reload_from_disk")
	_check(int(trading.call("get_money")) == money and int(trading.call("orders_done")) == 3, "bourse rechargée")
	DirAccess.remove_absolute(load("res://scripts/player/save_slots.gd").file("trading.cfg"))
	trading.call("clear_for_test")

	# Interaction -> panneau.
	inventory.call("add_item", "item_berries", 4)
	var hud := get_first_node_in_group("hud")
	post.call("interact", world.get_node("Player"))
	await process_frame
	var panel: Control = hud.get("trade_panel")
	_check(panel != null and panel.visible, "le panneau s'ouvre")
	for tab in ["orders", "sell", "buy"]:
		panel.call("show_tab", tab)
		await process_frame
	panel.call("close")
	_check(not panel.visible, "le panneau se ferme")

	print("TEST_TRADING: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(1 if _failures > 0 else 0)
