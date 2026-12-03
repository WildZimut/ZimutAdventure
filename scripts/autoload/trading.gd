extends Node
## Commerce du comptoir : bourse en dollars, vente et achat, commandes du jour.
## Sauvegardé dans user://trading.cfg (un fichier par partie).

signal changed

const SAVE_NAME := "trading.cfg"
const ORDERS_PER_DAY := 3
## Une commande paie mieux que la vente directe.
const ORDER_BONUS := 1.6
const ORDER_XP := 15
const SADDLE := "item_fine_saddle"
const SADDLE_ORDERS := 3

## Prix de reprise par le marchand (dollars à l'unité).
const SELL_PRICES := {
	"item_berries": 1, "item_vegetables": 3, "item_wheat": 2, "item_egg": 3, "item_milk": 4,
	"item_wool": 5, "item_pelt": 8, "item_raw_meat": 3, "item_cooked_meat": 5,
	"item_fish": 4, "item_fish_big": 9, "item_iron_ingot": 12,
}
## Prix d'achat. Rien d'achetable n'est revendable : pas d'argent en boucle.
## Ni fusil ni cartouches : ils restent à fabriquer à haut niveau.
const BUY_PRICES := {
	"item_seeds": 3, "item_grain_seeds": 3, "item_wood": 3, "item_stone": 3, "arrow": 2,
	SADDLE: 120,
}
## Objets demandés en commande : quantité et niveau du joueur à partir duquel ils apparaissent.
const ORDER_POOL := {
	"item_berries": {"count": 8, "level": 1},
	"item_fish": {"count": 3, "level": 1},
	"item_raw_meat": {"count": 3, "level": 1},
	"item_pelt": {"count": 2, "level": 1},
	"item_egg": {"count": 5, "level": 3},
	"item_vegetables": {"count": 4, "level": 3},
	"item_wheat": {"count": 5, "level": 3},
	"item_milk": {"count": 3, "level": 4},
	"item_wool": {"count": 3, "level": 4},
	"item_iron_ingot": {"count": 2, "level": 6},
}

var _money: int = 0
var _orders: Array = []
var _orders_day: int = -1
var _orders_done: int = 0
var _autosave: bool = true

func _ready() -> void:
	_load()

func reload_from_disk() -> void:
	_reset()
	_load()

func get_money() -> int:
	return _money

func orders_done() -> int:
	return _orders_done

## Vend jusqu'à `amount` exemplaires. Retourne les dollars gagnés.
func sell(item_id: String, amount: int = 1) -> int:
	var inventory := InteractionManager.get_inventory()
	if inventory == null or not SELL_PRICES.has(item_id):
		return 0
	var count := mini(amount, int(inventory.call("count_of", item_id)))
	if count <= 0 or not bool(inventory.call("remove_item", item_id, count)):
		return 0
	var gain := count * int(SELL_PRICES[item_id])
	_earn(gain)
	return gain

## Retourne "" si l'achat est fait, sinon la clé de traduction du refus.
func buy(item_id: String) -> String:
	var inventory := InteractionManager.get_inventory()
	if inventory == null or not BUY_PRICES.has(item_id):
		return "TOAST_TRADE_UNAVAILABLE"
	if item_id == SADDLE:
		if int(inventory.call("count_of", SADDLE)) > 0:
			return "TOAST_TRADE_OWNED"
		if _orders_done < SADDLE_ORDERS:
			return "TOAST_TRADE_LOCKED"
	var price := int(BUY_PRICES[item_id])
	if _money < price:
		return "TOAST_TRADE_NO_MONEY"
	_money -= price
	inventory.call("add_item", item_id, 1)
	_save()
	changed.emit()
	return ""

## Commandes du jour : [{item, count, reward, done}]. Renouvelées à chaque nouveau jour.
func get_orders() -> Array:
	var day := _today()
	if day != _orders_day:
		_orders_day = day
		_orders = plan_orders(day, _player_level())
		_save()
	return _orders

## Tirage déterministe pour un jour et un niveau donnés.
func plan_orders(day: int, level: int) -> Array:
	var pool: Array = []
	for item_id in ORDER_POOL:
		if level >= int(ORDER_POOL[item_id]["level"]):
			pool.append(item_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("orders_%d" % day)
	var result: Array = []
	while result.size() < ORDERS_PER_DAY and not pool.is_empty():
		var item_id: String = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		var count := int(ORDER_POOL[item_id]["count"])
		var reward := int(ceil(count * int(SELL_PRICES[item_id]) * ORDER_BONUS))
		result.append({"item": item_id, "count": count, "reward": reward, "done": false})
	return result

## Livre la commande `index`. Retourne "" ou la clé de traduction du refus.
func deliver(index: int) -> String:
	var orders := get_orders()
	var inventory := InteractionManager.get_inventory()
	if inventory == null or index < 0 or index >= orders.size() or bool(orders[index]["done"]):
		return "TOAST_TRADE_UNAVAILABLE"
	var order: Dictionary = orders[index]
	if not bool(inventory.call("remove_item", String(order["item"]), int(order["count"]))):
		return "TOAST_TRADE_MISSING"
	order["done"] = true
	_orders_done += 1
	var progression := InteractionManager.get_progression()
	if progression != null:
		progression.call("add_xp", ORDER_XP)
	_earn(int(order["reward"]))
	return ""

func _earn(amount: int) -> void:
	_money += amount
	var progression := InteractionManager.get_progression()
	if progression != null:
		progression.call("add_stat", "stat_sales", 1)
	var sfx := InteractionManager.get_sfx()
	if sfx != null and sfx.has_method("play_event"):
		sfx.call("play_event", "chime")
	_save()
	changed.emit()

func _today() -> int:
	var clock := get_node_or_null("/root/DayNightCycle")
	return int(clock.get("day")) if clock != null else 0

func _player_level() -> int:
	var progression := InteractionManager.get_progression()
	return int(progression.call("get_level")) if progression != null else 1

func _reset() -> void:
	_money = 0
	_orders = []
	_orders_day = -1
	_orders_done = 0

func _load() -> void:
	var config := ConfigFile.new()
	if config.load(SaveSlots.file(SAVE_NAME)) != OK:
		return
	_money = int(config.get_value("trade", "money", 0))
	_orders_done = int(config.get_value("trade", "orders_done", 0))
	_orders_day = int(config.get_value("trade", "day", -1))
	_orders = config.get_value("trade", "orders", [])

func _save() -> void:
	if not _autosave:
		return
	var config := ConfigFile.new()
	config.set_value("trade", "money", _money)
	config.set_value("trade", "orders_done", _orders_done)
	config.set_value("trade", "day", _orders_day)
	config.set_value("trade", "orders", _orders)
	config.save(SaveSlots.file(SAVE_NAME))

func clear_for_test() -> void:
	_autosave = false
	_reset()
