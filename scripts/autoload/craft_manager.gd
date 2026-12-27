extends Node
## Fabrication et construction : recettes d'outils, meubles, armes et habitations.

signal crafted(recipe_id: String)
signal built(recipe_id: String, position: Vector3)

## Recettes : id -> {nom, ingrédients {id: qté}, catégorie, optionnel scène}
const RECIPES := {
	"tool_stone_axe": {
		"name": "CRAFT_STONE_AXE",
		"category": "tools",
		"ingredients": {"item_stone": 2, "item_wood": 1},
		"level": 1,
	},
	"tool_knife": {
		"name": "CRAFT_KNIFE",
		"category": "tools",
		"ingredients": {"item_stone": 2, "item_wood": 1},
		"level": 1,
	},
	"tool_pickaxe": {
		"name": "CRAFT_PICKAXE",
		"category": "tools",
		"ingredients": {"item_wood": 3, "item_stone": 5},
		"level": 3,
	},
	"tool_rifle": {
		"name": "CRAFT_RIFLE",
		"category": "weapons",
		"ingredients": {"item_iron_ingot": 5, "item_wood": 3, "item_pelt": 1},
		"level": 10,
	},
	"tool_sickle": {
		"name": "CRAFT_SICKLE",
		"category": "tools",
		"ingredients": {"item_wood": 2, "item_stone": 1},
		"level": 2,
	},
	"tool_hoe": {
		"name": "CRAFT_HOE",
		"category": "tools",
		"ingredients": {"item_wood": 3, "item_stone": 2},
		"level": 3,
	},
	"tool_watering_can": {
		"name": "CRAFT_WATERING_CAN",
		"category": "tools",
		"ingredients": {"item_wood": 2, "item_stone": 3},
		"level": 4,
	},
	"tool_fishing_rod": {
		"name": "CRAFT_FISHING_ROD",
		"category": "tools",
		"ingredients": {"item_wood": 3, "item_stone": 1},
		"level": 2,
	},
	"tool_hunting_bow": {
		"name": "CRAFT_HUNTING_BOW",
		"category": "weapons",
		"ingredients": {"item_wood": 3},
		"level": 2,
	},
	"armor_fur_cloak": {
		"name": "CRAFT_FUR_CLOAK",
		"category": "clothes",
		"ingredients": {"item_pelt": 3, "item_wool": 1},
		"level": 3,
	},
	"arrow": {
		"name": "CRAFT_ARROWS",
		"category": "weapons",
		"ingredients": {"item_wood": 1, "item_stone": 1},
		"batch": 4,
		"level": 2,
	},
	"arrow_iron": {
		"name": "CRAFT_IRON_ARROWS",
		"category": "weapons",
		"ingredients": {"item_wood": 2, "item_iron_ingot": 1},
		"batch": 8,
		"level": 6,
	},
	"item_cartridge": {
		"name": "CRAFT_CARTRIDGES",
		"category": "weapons",
		"ingredients": {"item_iron_ingot": 1, "item_stone": 1},
		"batch": 6,
		"level": 10,
	},
	"gear_straw_hat": {
		"name": "CRAFT_STRAW_HAT",
		"category": "clothes",
		"ingredients": {"item_wheat": 4},
		"level": 2,
	},
	"gear_hide_boots": {
		"name": "CRAFT_HIDE_BOOTS",
		"category": "clothes",
		"ingredients": {"item_pelt": 2, "item_wool": 1},
		"level": 3,
	},
	"gear_backpack": {
		"name": "CRAFT_BACKPACK",
		"category": "clothes",
		"ingredients": {"item_pelt": 2, "item_wood": 2},
		"level": 3,
	},
	"gear_wool_shirt": {
		"name": "CRAFT_WOOL_SHIRT",
		"category": "clothes",
		"ingredients": {"item_wool": 3},
		"level": 3,
	},
	"gear_wool_trousers": {
		"name": "CRAFT_WOOL_TROUSERS",
		"category": "clothes",
		"ingredients": {"item_wool": 2, "item_pelt": 1},
		"level": 3,
	},
	"gear_leather_gloves": {
		"name": "CRAFT_LEATHER_GLOVES",
		"category": "clothes",
		"ingredients": {"item_pelt": 2},
		"level": 2,
	},
	"furniture_camp_bed": {
		"name": "CRAFT_CAMP_BED",
		"category": "furniture",
		"ingredients": {"item_wood": 4},
		"level": 3,
	},
	"furniture_wool_bed": {
		"name": "CRAFT_WOOL_BED",
		"category": "furniture",
		"ingredients": {"item_wood": 3, "item_wool": 4},
		"level": 4,
	},
	"building_pen": {
		"name": "CRAFT_PEN",
		"category": "buildings",
		"ingredients": {"item_wood": 12, "item_stone": 2},
		"level": 4,
	},
	"building_furnace": {
		"name": "CRAFT_FURNACE",
		"category": "buildings",
		"ingredients": {"item_stone": 14, "item_wood": 4},
		"level": 4,
	},
	"building_campfire": {
		"name": "CRAFT_CAMPFIRE",
		"category": "buildings",
		"ingredients": {"item_wood": 5, "item_stone": 3},
		"level": 2,
	},
	"furniture_chest": {
		"name": "CRAFT_CHEST",
		"category": "furniture",
		"ingredients": {"item_wood": 6, "item_stone": 1},
		"level": 3,
	},
	"building_palisade": {
		"name": "CRAFT_PALISADE",
		"category": "buildings",
		"ingredients": {"item_wood": 6},
		"level": 4,
	},
	"building_farm_plot": {
		"name": "CRAFT_FARM_PLOT",
		"category": "buildings",
		"ingredients": {"item_wood": 5, "item_stone": 2},
		"level": 3,
	},
	"building_shelter": {
		"name": "CRAFT_SHELTER",
		"category": "buildings",
		"ingredients": {"item_wood": 8, "item_stone": 4},
		"level": 4,
	},
	"item_bandage": {
		"name": "CRAFT_BANDAGE",
		"category": "care",
		"ingredients": {"item_wool": 2, "item_berries": 1},
		"level": 1,
	},
}

## Catégories affichées dans le menu de fabrication.
const CATEGORIES := ["tools", "weapons", "care", "clothes", "furniture", "buildings"]

func get_recipe_name(recipe_id: String) -> String:
	if RECIPES.has(recipe_id):
		return RECIPES[recipe_id].get("name", recipe_id)
	return recipe_id

## Niveau de personnage requis (1 = aucun).
func get_required_level(recipe_id: String) -> int:
	if RECIPES.has(recipe_id):
		return int(RECIPES[recipe_id].get("level", 1))
	return 1

## Le niveau actuel du personnage suffit-il ? (toujours vrai sans système de niveaux).
func meets_level(recipe_id: String) -> bool:
	var progression := InteractionManager.get_progression()
	if progression == null:
		return true
	return bool(progression.call("meets_level", get_required_level(recipe_id)))

func get_ingredients(recipe_id: String) -> Dictionary:
	if RECIPES.has(recipe_id):
		return (RECIPES[recipe_id].get("ingredients", {}) as Dictionary).duplicate()
	return {}

func get_recipe_ids() -> Array:
	return RECIPES.keys()

func get_category(recipe_id: String) -> String:
	if RECIPES.has(recipe_id):
		return String(RECIPES[recipe_id].get("category", ""))
	return ""

## Recettes d'une catégorie, dans l'ordre de déclaration.
func get_recipes_in_category(category: String) -> Array:
	var ids: Array = []
	for recipe_id in RECIPES:
		if RECIPES[recipe_id].get("category", "") == category:
			ids.append(recipe_id)
	return ids

## Quantité manquante pour chaque ingrédient (0 = disponible).
func get_missing(recipe_id: String) -> Dictionary:
	var missing := {}
	var inventory := InteractionManager.get_inventory()
	for item_id in get_ingredients(recipe_id):
		var need := int(get_ingredients(recipe_id)[item_id])
		var have := int(inventory.call("count_of", item_id)) if inventory != null else 0
		missing[item_id] = maxi(0, need - have)
	return missing

func can_craft(recipe_id: String) -> bool:
	if not RECIPES.has(recipe_id):
		return false
	var inventory := InteractionManager.get_inventory()
	if inventory == null or not meets_level(recipe_id):
		return false
	for item_id in RECIPES[recipe_id]["ingredients"]:
		if not inventory.has_item(item_id, int(RECIPES[recipe_id]["ingredients"][item_id])):
			return false
	return true

## Fabrique l'objet : consomme les ingrédients, ajoute l'objet fini à l'inventaire.
func craft(recipe_id: String) -> bool:
	if not can_craft(recipe_id):
		return false
	var inventory := InteractionManager.get_inventory()
	for item_id in RECIPES[recipe_id]["ingredients"]:
		inventory.remove_item(item_id, int(RECIPES[recipe_id]["ingredients"][item_id]))
	var batch := int(RECIPES[recipe_id].get("batch", 1))
	inventory.add_item(recipe_id, batch)
	crafted.emit(recipe_id)
	return true

## Liste des recettes fabriquables en ce moment.
func get_craftable() -> Array:
	var craftable: Array = []
	for recipe_id in RECIPES:
		if can_craft(recipe_id):
			craftable.append(recipe_id)
	return craftable

func _get_inventory() -> Node:
	return InteractionManager.get_inventory()
