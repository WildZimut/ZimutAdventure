class_name JournalPanel
extends PanelContainer
## Journal à onglets : Quêtes (avec progression), Fabrication (par catégorie, avec
## les ingrédients manquants), Sac, Carnet d'observation et Réglages. Se met à jour en direct quand l'inventaire ou
## une quête change, et s'adapte à la taille de l'écran (défilement tactile).

const ACCENT := Color(0.88, 0.64, 0.36, 1.0)
const GOOD := Color(0.62, 0.85, 0.5, 1.0)
const BAD := Color(0.95, 0.5, 0.4, 1.0)
const DIM := Color(1, 1, 1, 0.6)
const BUTTON_HEIGHT := 56.0

var _tabs: TabContainer
var _quests_list: VBoxContainer
var _craft_list: VBoxContainer
var _inventory_list: VBoxContainer
var _notebook_list: VBoxContainer
var _animals_list: VBoxContainer
var _buildings_list: VBoxContainer
var _travel_list: VBoxContainer
var _notebook: Node
var _close_button: Button
var _quest_manager: Node
var _craft_manager: Node
var _inventory: Node

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var tree := get_tree()
	if tree != null and tree.root != null:
		_quest_manager = tree.root.get_node_or_null("QuestManager")
		_craft_manager = tree.root.get_node_or_null("CraftManager")
		_notebook = tree.root.get_node_or_null("Notebook")
	_inventory = InteractionManager.get_inventory()
	_build()
	_connect_live_updates()
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	visible = false

func toggle() -> void:
	if visible:
		close()
	else:
		open()

func open() -> void:
	visible = true
	_fit_to_viewport()
	_refresh()

func close() -> void:
	visible = false

## Numéro de l'onglet affiché (0 quêtes, 1 fabrication, 2 sac, 3 carnet, 4 réglages).
func show_tab(index: int) -> void:
	if _tabs != null:
		_tabs.current_tab = clampi(index, 0, _tabs.get_tab_count() - 1)

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()

# --- Construction ----------------------------------------------------------------

func _build() -> void:
	add_theme_stylebox_override("panel", _box(Color(0.1, 0.065, 0.04, 0.94), ACCENT, 3, 18, 14))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.add_theme_font_size_override("font_size", 22)
	box.add_child(_tabs)

	_quests_list = _add_tab(tr("JOURNAL_QUESTS"))
	_craft_list = _add_tab(tr("JOURNAL_CRAFT"))
	_inventory_list = _add_tab(tr("JOURNAL_INVENTORY_TITLE"))
	_notebook_list = _add_tab(tr("JOURNAL_NOTEBOOK"))
	_animals_list = _add_tab(tr("JOURNAL_ANIMALS"))
	_buildings_list = _add_tab(tr("JOURNAL_BUILDINGS"))
	_travel_list = _add_tab(tr("JOURNAL_TRAVEL"))
	_build_settings(_add_tab(tr("JOURNAL_SETTINGS")))

	_close_button = Button.new()
	_close_button.text = tr("ACTION_CLOSE")
	_close_button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.pressed.connect(close)
	box.add_child(_close_button)
	add_child(box)

## Onglet Réglages : musique, volume, qualité graphique, compteur d'images.
func _build_settings(list: VBoxContainer) -> void:
	var settings := get_tree().root.get_node_or_null("GameSettings")
	if settings == null:
		return
	var music := CheckButton.new()
	music.text = tr("SETTING_MUSIC")
	music.button_pressed = bool(settings.get("music"))
	music.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	music.focus_mode = Control.FOCUS_NONE
	music.add_theme_font_size_override("font_size", 20)
	music.toggled.connect(func(on): settings.call("set_music", on))
	list.add_child(music)

	_add_label(list, tr("SETTING_VOLUME"), 20, ACCENT)
	var volume := HSlider.new()
	volume.min_value = 0.0
	volume.max_value = 1.0
	volume.step = 0.05
	volume.value = float(settings.get("volume"))
	volume.custom_minimum_size = Vector2(0, 44)
	volume.focus_mode = Control.FOCUS_NONE
	volume.value_changed.connect(func(v): settings.call("set_volume", v))
	list.add_child(volume)

	_add_label(list, tr("SETTING_LOOK"), 20, ACCENT)
	var look := HSlider.new()
	look.min_value = float(settings.get("LOOK_SENSITIVITY_MIN"))
	look.max_value = float(settings.get("LOOK_SENSITIVITY_MAX"))
	look.step = 0.1
	look.value = float(settings.get("look_sensitivity"))
	look.custom_minimum_size = Vector2(0, 44)
	look.focus_mode = Control.FOCUS_NONE
	look.value_changed.connect(func(v): settings.call("set_look_sensitivity", v))
	list.add_child(look)

	var appearance := Button.new()
	appearance.text = tr("SETTING_APPEARANCE")
	appearance.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	appearance.focus_mode = Control.FOCUS_NONE
	appearance.add_theme_font_size_override("font_size", 20)
	appearance.pressed.connect(func():
		var hud := get_tree().get_first_node_in_group("hud")
		if hud != null and hud.has_method("open_character_creator"):
			close()
			hud.call("open_character_creator"))
	list.add_child(appearance)

	var menu_button := Button.new()
	menu_button.name = "MainMenuButton"
	menu_button.text = tr("SETTING_MAIN_MENU")
	menu_button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	menu_button.focus_mode = Control.FOCUS_NONE
	menu_button.add_theme_font_size_override("font_size", 20)
	menu_button.pressed.connect(func(): SaveSlots.return_to_menu(get_tree()))
	list.add_child(menu_button)

	_add_label(list, tr("SETTING_QUALITY"), 20, ACCENT)
	var quality := OptionButton.new()
	quality.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	quality.focus_mode = Control.FOCUS_NONE
	quality.add_theme_font_size_override("font_size", 20)
	var options: Array = settings.get("QUALITIES")
	for i in options.size():
		quality.add_item(tr("SETTING_QUALITY_" + String(options[i]).to_upper()), i)
	quality.selected = maxi(options.find(String(settings.get("quality"))), 0)
	quality.item_selected.connect(func(index): settings.call("set_quality", String(options[index])))
	list.add_child(quality)

	var fps := CheckButton.new()
	fps.text = tr("SETTING_FPS")
	fps.button_pressed = bool(settings.get("show_fps"))
	fps.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	fps.focus_mode = Control.FOCUS_NONE
	fps.add_theme_font_size_override("font_size", 20)
	fps.toggled.connect(func(on): settings.call("set_show_fps", on))
	list.add_child(fps)

	var minimap := CheckButton.new()
	minimap.text = tr("SETTING_MINIMAP")
	minimap.button_pressed = bool(settings.get("minimap"))
	minimap.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	minimap.focus_mode = Control.FOCUS_NONE
	minimap.add_theme_font_size_override("font_size", 20)
	minimap.toggled.connect(func(on): settings.call("set_minimap", on))
	list.add_child(minimap)

	var scenic := CheckButton.new()
	scenic.text = tr("SETTING_SCENIC_HUD")
	scenic.button_pressed = bool(settings.get("scenic_hud"))
	scenic.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	scenic.focus_mode = Control.FOCUS_NONE
	scenic.add_theme_font_size_override("font_size", 20)
	scenic.toggled.connect(func(on): settings.call("set_scenic_hud", on))
	list.add_child(scenic)

	var comfort := CheckButton.new()
	comfort.text = tr("SETTING_REDUCED_MOTION")
	comfort.button_pressed = bool(settings.get("reduced_motion"))
	comfort.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	comfort.focus_mode = Control.FOCUS_NONE
	comfort.add_theme_font_size_override("font_size", 20)
	comfort.toggled.connect(func(on): settings.call("set_reduced_motion", on))
	list.add_child(comfort)

	# Orientation de l'écran sur mobile : automatique (capteur) ou verrouillée.
	_add_label(list, tr("SETTING_ORIENTATION"), 20, ACCENT)
	var orient := OptionButton.new()
	orient.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	orient.focus_mode = Control.FOCUS_NONE
	orient.add_theme_font_size_override("font_size", 20)
	var orientations: Array = settings.get("ORIENTATIONS")
	for i in orientations.size():
		orient.add_item(tr("SETTING_ORIENTATION_" + String(orientations[i]).to_upper()), i)
	orient.selected = maxi(orientations.find(String(settings.get("orientation"))), 0)
	orient.item_selected.connect(func(index): settings.call("set_orientation", String(orientations[index])))
	list.add_child(orient)

	var replay := Button.new()
	replay.text = tr("SETTING_TUTORIAL")
	replay.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	replay.focus_mode = Control.FOCUS_NONE
	replay.add_theme_font_size_override("font_size", 20)
	replay.pressed.connect(func():
		close()
		get_tree().call_group("tutorial", "restart"))
	list.add_child(replay)

func _add_tab(title: String) -> VBoxContainer:
	var scroll := KineticScroll.new()
	scroll.name = title
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	_tabs.add_child(scroll)
	return list

## Taille du journal : confortable sur tablette, tient sur un téléphone en paysage.
func _fit_to_viewport() -> void:
	var viewport_size := get_viewport_rect().size
	custom_minimum_size = Vector2(
		clampf(viewport_size.x - 160.0, 360.0, 780.0),
		clampf(viewport_size.y - 150.0, 240.0, 520.0))

func _connect_live_updates() -> void:
	if _quest_manager != null:
		_quest_manager.connect("quest_state_changed", _on_data_changed)
		_quest_manager.connect("quest_progress_changed", _on_data_changed)
	if _inventory != null:
		_inventory.connect("item_added", _on_data_changed)
		_inventory.connect("item_removed", _on_data_changed)
	var progression := InteractionManager.get_progression()
	if progression != null:
		progression.connect("xp_changed", _on_data_changed)
		progression.connect("stat_changed", _on_data_changed)
		progression.connect("skill_changed", _on_data_changed)
	if _notebook != null and _notebook.has_signal("entry_observed"):
		_notebook.connect("entry_observed", _on_data_changed)

func _on_data_changed(_a = null, _b = null, _c = null) -> void:
	if visible:
		_refresh.call_deferred()

func _refresh() -> void:
	_refresh_quests()
	_refresh_craft()
	_refresh_inventory()
	_refresh_notebook()
	_refresh_animals()
	_refresh_buildings()
	_refresh_travel()

# --- Voyage entre régions -----------------------------------------------------------------

func _refresh_travel() -> void:
	if _travel_list == null or not is_inside_tree():
		return
	_clear(_travel_list)
	var rm := get_tree().root.get_node_or_null("RegionManager")
	if rm == null:
		return
	var progression := InteractionManager.get_progression()
	var player_level := int(progression.call("get_level")) if progression != null else 1
	_add_label(_travel_list, tr("TRAVEL_INTRO") % player_level, 16, Color(1, 0.95, 0.85))
	for region_id in rm.call("region_ids"):
		_add_region_card(rm, region_id, player_level)

func _add_region_card(rm: Node, region_id: String, player_level: int) -> void:
	var d: Dictionary = rm.call("def", region_id)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(Color(0.18, 0.12, 0.07, 0.9), Color(ACCENT, 0.5), 2, 12, 10))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	var title := RichTextLabel.new()
	title.bbcode_enabled = true
	title.fit_content = true
	title.scroll_active = false
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override("normal_font_size", 18)
	title.add_theme_font_size_override("bold_font_size", 19)
	title.text = "[b][color=#e8c690]%s[/color][/b]" % tr(String(d.get("name_key", "")))
	column.add_child(title)
	_add_label(column, tr(String(d.get("desc_key", ""))), 15, Color(1, 1, 1, 0.75))
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT * 0.9)
	var required := int(rm.call("unlock_level", region_id))
	if region_id == String(rm.get("current_region")):
		button.text = tr("TRAVEL_CURRENT")
		button.disabled = true
	elif player_level < required:
		button.text = tr("TRAVEL_LOCKED_LEVEL") % required
		button.disabled = true
	else:
		button.text = tr("TRAVEL_GO")
		button.pressed.connect(func(): rm.call("travel_to", region_id))
	column.add_child(button)
	_travel_list.add_child(card)

# --- Bâtiments améliorables ------------------------------------------------------------

## Distance max (m) entre le joueur et le bâtiment pour l'améliorer depuis le journal.
const UPGRADE_DISTANCE := 8.0

## Bâtiments qui s'améliorent (abri, enclos) : niveau, coût du suivant (vert = suffisant,
## rouge = manquant), niveau de joueur requis ; le bouton n'agit que tout près du bâtiment.
func _refresh_buildings() -> void:
	if _buildings_list == null or not is_inside_tree():
		return
	_clear(_buildings_list)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var progression := InteractionManager.get_progression()
	var player_level := int(progression.call("get_level")) if progression != null else 1
	var buildings: Array = []
	for node in get_tree().get_nodes_in_group("structures"):
		if not is_instance_valid(node) or not node.has_method("upgrade_required_level"):
			continue
		if node is Pen or PlacedStructure.UPGRADE_COSTS.has(String(node.get("kind"))):
			buildings.append(node)
	if buildings.is_empty():
		_add_label(_buildings_list, tr("BUILDINGS_NONE"), 18, Color(1, 1, 1, 0.75))
		return
	_add_label(_buildings_list, tr("BUILDINGS_INTRO") % [player_level, int(UPGRADE_DISTANCE)], 16, Color(1, 0.95, 0.85))
	if player != null:
		buildings.sort_custom(func(a, b): return a.global_position.distance_to(player.global_position) < b.global_position.distance_to(player.global_position))
	for i in buildings.size():
		_add_building_card(buildings[i], i, player, player_level)

func _add_building_card(building: Node3D, index: int, player: Node3D, player_level: int) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(Color(0.18, 0.12, 0.07, 0.9), Color(ACCENT, 0.5), 2, 12, 10))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	var name_text: String = building.call("display_name") if building.has_method("display_name") else tr("ITEM_BUILDING_" + String(building.get("kind")).to_upper()).capitalize()
	var distance := building.global_position.distance_to(player.global_position) if player != null else 0.0
	var level := int(building.get("level"))
	var title := RichTextLabel.new()
	title.bbcode_enabled = true
	title.fit_content = true
	title.scroll_active = false
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override("normal_font_size", 18)
	title.add_theme_font_size_override("bold_font_size", 19)
	title.text = "[b][color=#e8c690]%s[/color][/b]  %s  [color=#ffffff99]· %d m[/color]" % [name_text, tr("BUILDINGS_LEVEL") % [level, 3], int(distance)]
	column.add_child(title)
	var button := Button.new()
	button.name = "Upgrade%d" % index
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT * 0.9)
	if not bool(building.call("can_upgrade")):
		_add_label(column, tr("BUILDINGS_MAX"), 16, Color(0.6, 0.9, 0.6))
		_buildings_list.add_child(card)
		return
	var cost: Dictionary = building.call("next_upgrade_cost")
	var parts: PackedStringArray = []
	var enough := true
	for item_id in cost:
		var have: int = int(_inventory.call("count_of", item_id)) if _inventory != null else 0
		var need := int(cost[item_id])
		enough = enough and have >= need
		parts.append("[color=%s]%d/%d %s[/color]" % ["#8fe08f" if have >= need else "#ff8a7a", have, need, tr("ITEM_" + String(item_id).to_upper())])
	var required := int(building.call("upgrade_required_level"))
	var cost_label := RichTextLabel.new()
	cost_label.bbcode_enabled = true
	cost_label.fit_content = true
	cost_label.scroll_active = false
	cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_label.add_theme_font_size_override("normal_font_size", 16)
	cost_label.text = tr("BUILDINGS_NEXT") % [level + 1, ", ".join(parts), "#8fe08f" if player_level >= required else "#ff8a7a", required]
	column.add_child(cost_label)
	var near := distance <= UPGRADE_DISTANCE
	if not near:
		button.text = tr("BUILDINGS_GO_CLOSER") % int(distance)
		button.disabled = true
	elif player_level < required:
		button.text = tr("TOAST_UPGRADE_LEVEL") % required
		button.disabled = true
	elif not enough:
		button.text = tr("BUILDINGS_MISSING")
		button.disabled = true
	else:
		button.text = tr("BUILDINGS_UPGRADE") % (level + 1)
	button.pressed.connect(func():
		var error: String = building.call("upgrade")
		if error == "":
			_notify(tr("TOAST_UPGRADED") % int(building.get("level")))
		elif error == "TOAST_UPGRADE_LEVEL":
			_notify(tr(error) % required)
		elif error != "TOAST_UPGRADE_MISSING":
			_notify(tr(error))
		_refresh_buildings())
	column.add_child(button)
	_buildings_list.add_child(card)

# --- Animaux apprivoisés ----------------------------------------------------------------

const ANIMAL_SPECIES := ["cow", "sheep", "goat", "chicken", "horse", "dog"]
const TAMER_MILESTONES := [3, 8, 15]

## Une ligne par espèce : combien en ont été apprivoisés, combien vivent en enclos ou suivent le joueur.
func _refresh_animals() -> void:
	if _animals_list == null:
		return
	_clear(_animals_list)
	var progression := InteractionManager.get_progression()
	if progression == null:
		return
	var current := {}
	for node in get_tree().get_nodes_in_group("tamed"):
		if is_instance_valid(node):
			var list: Array = current.get(String(node.get("species")), [])
			list.append(node)
			current[String(node.get("species"))] = list
	# Les parties d'avant le compteur par espèce n'ont que le total : on rattrape le compteur
	# à partir des bêtes apprivoisées présentes dans le monde.
	for species in ANIMAL_SPECIES:
		var counted := int(progression.call("get_stat", "stat_tamed_" + species))
		var alive: int = (current.get(species, []) as Array).size()
		if alive > counted:
			progression.call("add_stat", "stat_tamed_" + species, alive - counted)
	var total := int(progression.call("get_stat", "stat_tamed"))
	var species_known := 0
	for species in ANIMAL_SPECIES:
		if int(progression.call("get_stat", "stat_tamed_" + species)) > 0:
			species_known += 1
	_add_label(_animals_list, tr("ANIMALS_INTRO") % [total, species_known, ANIMAL_SPECIES.size()], 18, Color(1, 0.95, 0.85))
	for milestone in TAMER_MILESTONES:
		if total < int(milestone):
			_add_label(_animals_list, tr("ANIMALS_NEXT") % int(milestone), 16, ACCENT)
			break
	for species in ANIMAL_SPECIES:
		var count := int(progression.call("get_stat", "stat_tamed_" + species))
		var line := RichTextLabel.new()
		line.bbcode_enabled = true
		line.fit_content = true
		line.scroll_active = false
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_theme_font_size_override("normal_font_size", 18)
		line.add_theme_font_size_override("bold_font_size", 19)
		if count > 0:
			var details: PackedStringArray = [tr("ANIMALS_COUNT") % count]
			var animals: Array = current.get(species, [])
			var penned := 0
			for animal in animals:
				if bool(animal.get("penned")):
					penned += 1
			if penned > 0:
				details.append(tr("ANIMALS_PENNED") % penned)
			if species == "dog" and not animals.is_empty():
				details.append(tr("ANIMALS_FOLLOWING") if bool(animals[0].get("following")) else (tr("ANIMALS_GUARDING") if bool(animals[0].get("guarding")) else tr("ANIMALS_STAYING")))
			line.text = "[b][color=#e8c690]%s[/color][/b]  [color=#ffffffcc]%s[/color]" % [tr("ANIMAL_" + String(species).to_upper()), ", ".join(details)]
		else:
			line.text = "[b][color=#ffffff80]???[/color][/b]  [color=#ffffff80][i]%s[/i][/color]" % tr("ANIMALS_UNKNOWN_HINT")
		_animals_list.add_child(line)

# --- Carnet d'observation ---------------------------------------------------------------

## Une carte par catégorie : progression, puis chaque entrée (nom et description une fois
## observée, sinon « ??? » et un indice pour la trouver).
func _refresh_notebook() -> void:
	if _notebook_list == null:
		return
	_clear(_notebook_list)
	if _notebook == null:
		return
	var total := int(_notebook.call("get_total"))
	var count := int(_notebook.call("get_count"))
	_add_label(_notebook_list, tr("NOTEBOOK_INTRO") % [count, total], 18, Color(1, 0.95, 0.85))
	var next := int(_notebook.call("get_next_milestone"))
	if next > 0:
		var reward: Dictionary = _notebook.call("get_milestone_reward", next)
		var parts: PackedStringArray = []
		for item_id in reward:
			parts.append("%d× %s" % [int(reward[item_id]), tr("ITEM_" + String(item_id).to_upper())])
		_add_label(_notebook_list, tr("NOTEBOOK_NEXT") % [next, ", ".join(parts)], 16, ACCENT)
	for category in _notebook.get("CATEGORIES"):
		var progress: Vector2i = _notebook.call("get_category_progress", category)
		var complete := progress.x >= progress.y
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _box(Color(0.12, 0.2, 0.1, 0.8) if complete else Color(0.18, 0.115, 0.065, 0.85),
				Color(GOOD, 0.7) if complete else Color(ACCENT, 0.6), 2, 12, 12))
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		card.add_child(box)
		_add_label(box, "%s  —  %d / %d" % [tr("NOTEBOOK_" + String(category).to_upper()), progress.x, progress.y], 22,
				GOOD if complete else Color(1, 0.95, 0.85))
		var bar := ProgressBar.new()
		bar.theme_type_variation = &"StaminaBar"
		bar.custom_minimum_size = Vector2(0, 12)
		bar.max_value = maxf(1.0, float(progress.y))
		bar.value = float(progress.x)
		bar.show_percentage = false
		box.add_child(bar)
		for entry_id in _notebook.call("get_entries_in_category", category):
			var seen := bool(_notebook.call("is_observed", entry_id))
			var line := RichTextLabel.new()
			line.bbcode_enabled = true
			line.fit_content = true
			line.scroll_active = false
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_theme_font_size_override("normal_font_size", 17)
			line.add_theme_font_size_override("bold_font_size", 18)
			line.add_theme_font_size_override("italics_font_size", 17)
			if seen:
				line.text = "[b][color=#e8c690]%s[/color][/b]  [color=#ffffffcc]%s[/color]" % [
						tr(_notebook.call("name_key", entry_id)), tr(_notebook.call("description_key", entry_id))]
			else:
				line.text = "[b][color=#ffffff80]???[/color][/b]  [color=#ffffff80][i]%s[/i][/color]" % tr(_notebook.call("hint_key", entry_id))
			box.add_child(line)
		_notebook_list.add_child(card)

# --- Quêtes ------------------------------------------------------------------------

func _refresh_quests() -> void:
	_clear(_quests_list)
	_add_level_card(_quests_list)
	_add_skills_card(_quests_list)
	if _quest_manager == null:
		return
	var active: Array = _quest_manager.call("get_active")
	var completed: Array = _quest_manager.call("get_completed")
	var locked: Array = _quest_manager.call("get_locked")
	if active.is_empty() and completed.is_empty():
		_add_label(_quests_list, tr("QUEST_NONE"), 18, DIM)
		return
	for quest_id in active:
		_quests_list.add_child(_quest_card(quest_id, false))
	if not locked.is_empty():
		_add_label(_quests_list, tr("QUEST_LOCKED_HINT"), 16, DIM)
	if not completed.is_empty():
		_add_label(_quests_list, tr("JOURNAL_DONE"), 18, ACCENT)
		for quest_id in completed:
			_quests_list.add_child(_quest_card(quest_id, true))

## Niveau du personnage et progression vers le suivant, en tête du journal.
func _add_level_card(parent: Container) -> void:
	var progression := InteractionManager.get_progression()
	if progression == null:
		return
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(Color(0.16, 0.12, 0.05, 0.9), ACCENT, 2, 12, 10))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	var level: int = int(progression.call("get_level"))
	var title := Label.new()
	title.text = tr("LEVEL_TITLE") % level
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", ACCENT)
	box.add_child(title)
	var bar := ProgressBar.new()
	bar.theme_type_variation = &"StaminaBar"
	bar.custom_minimum_size = Vector2(0, 14)
	bar.max_value = 1.0
	bar.value = float(progression.call("get_xp_fraction"))
	bar.show_percentage = false
	box.add_child(bar)
	var detail := "%d / %d XP" % [int(progression.call("get_xp")), int(progression.call("get_xp_needed"))]
	if level >= int(progression.get("MAX_LEVEL")):
		detail = tr("LEVEL_MAX")
	_add_label(box, detail, 15, DIM)
	parent.add_child(card)

## Carte « Compétences » (GDD §4.7) : les 4 compétences, leur niveau (pastilles) et
## la progression vers le suivant, sous la carte de niveau.
func _add_skills_card(parent: Container) -> void:
	var progression := InteractionManager.get_progression()
	if progression == null:
		return
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(Color(0.16, 0.12, 0.05, 0.9), ACCENT, 2, 12, 10))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	var title := Label.new()
	title.text = tr("SKILLS_TITLE")
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", ACCENT)
	box.add_child(title)
	var skills: Array = progression.get("SKILLS")
	for skill in skills:
		var sid := String(skill)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		box.add_child(row)
		var name_label := Label.new()
		name_label.text = tr("SKILL_" + sid.to_upper())
		name_label.add_theme_font_size_override("font_size", 20)
		name_label.custom_minimum_size = Vector2(150, 0)
		row.add_child(name_label)
		var level := int(progression.call("get_skill_level", sid))
		var max_level := int(progression.get("SKILL_MAX"))
		var pips := Label.new()
		pips.text = "●".repeat(level) + "○".repeat(maxi(0, max_level - level))
		pips.add_theme_font_size_override("font_size", 18)
		pips.add_theme_color_override("font_color", GOOD)
		row.add_child(pips)
		var bar := ProgressBar.new()
		bar.theme_type_variation = &"StaminaBar"
		bar.custom_minimum_size = Vector2(120, 12)
		bar.max_value = 1.0
		bar.value = float(progression.call("skill_fraction", sid))
		bar.show_percentage = false
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(bar)
		_add_label(box, tr("SKILL_DESC_" + sid.to_upper()), 14, DIM)
	parent.add_child(card)

func _quest_card(quest_id: String, done: bool) -> Control:
	var card := PanelContainer.new()
	var fill := Color(0.12, 0.2, 0.1, 0.8) if done else Color(0.18, 0.115, 0.065, 0.85)
	var border := Color(GOOD, 0.7) if done else Color(ACCENT, 0.6)
	card.add_theme_stylebox_override("panel", _box(fill, border, 2, 12, 12))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)

	var title := Label.new()
	title.text = ("✓  " if done else "◆  ") + tr(_quest_manager.call("get_title", quest_id))
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", GOOD if done else Color(1, 0.95, 0.85))
	box.add_child(title)

	var desc := Label.new()
	desc.text = tr(_quest_manager.call("get_description", quest_id))
	desc.add_theme_font_size_override("font_size", 17)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.modulate = Color(1, 1, 1, 0.8)
	box.add_child(desc)

	var progress: Vector2i = _quest_manager.call("get_progress", quest_id)
	var bar := ProgressBar.new()
	bar.theme_type_variation = &"StaminaBar"
	bar.custom_minimum_size = Vector2(0, 14)
	bar.max_value = maxf(1.0, float(progress.y))
	bar.value = float(progress.x)
	bar.show_percentage = false
	box.add_child(bar)

	if not done:
		_add_label(box, tr("QUEST_XP") % int(_quest_manager.call("get_xp_reward", quest_id)), 15, ACCENT)
	var reward: Dictionary = _quest_manager.call("get_reward", quest_id)
	if not reward.is_empty() and not done:
		var parts: PackedStringArray = []
		for item_id in reward:
			parts.append("%d× %s" % [int(reward[item_id]), tr("ITEM_" + String(item_id).to_upper())])
		_add_label(box, tr("QUEST_REWARD") % ", ".join(parts), 15, ACCENT)

	var count := Label.new()
	count.text = "%d / %d" % [progress.x, progress.y]
	count.add_theme_font_size_override("font_size", 15)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.modulate = DIM
	box.add_child(count)
	return card

# --- Fabrication --------------------------------------------------------------------

func _refresh_craft() -> void:
	_clear(_craft_list)
	if _craft_manager == null:
		return
	for category in _craft_manager.get("CATEGORIES"):
		var recipes: Array = _craft_manager.call("get_recipes_in_category", category)
		if recipes.is_empty():
			continue
		_add_label(_craft_list, tr("CAT_" + String(category).to_upper()), 18, ACCENT)
		for recipe_id in recipes:
			_craft_list.add_child(_recipe_row(recipe_id))

func _recipe_row(recipe_id: String) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(Color(0.18, 0.115, 0.065, 0.85), Color(ACCENT, 0.4), 2, 12, 10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)

	var name_label := Label.new()
	var recipe_name: String = _craft_manager.call("get_recipe_name", recipe_id)
	name_label.text = tr(recipe_name)
	name_label.add_theme_font_size_override("font_size", 21)
	info.add_child(name_label)

	var ingredients: Dictionary = _craft_manager.call("get_ingredients", recipe_id)
	var missing: Dictionary = _craft_manager.call("get_missing", recipe_id)
	var cost := RichTextLabel.new()
	cost.bbcode_enabled = true
	cost.fit_content = true
	cost.scroll_active = false
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost.add_theme_font_size_override("normal_font_size", 16)
	var parts: PackedStringArray = []
	for item_id in ingredients:
		var enough := int(missing.get(item_id, 0)) == 0
		var have := int(ingredients[item_id]) - int(missing.get(item_id, 0))
		parts.append("[color=#%s]%d/%d %s[/color]" % [
			(GOOD if enough else BAD).to_html(false), have, int(ingredients[item_id]),
			tr("ITEM_" + String(item_id).to_upper())])
	cost.text = "   ".join(parts)
	info.add_child(cost)

	var required_level: int = int(_craft_manager.call("get_required_level", recipe_id))
	var level_ok: bool = bool(_craft_manager.call("meets_level", recipe_id))
	if required_level > 1:
		_add_label(info, tr("CRAFT_LEVEL_REQUIRED") % required_level, 15, GOOD if level_ok else BAD)

	var owned := _owned_count(recipe_id)
	if owned > 0:
		_add_label(info, tr("CRAFT_OWNED") % owned, 14, DIM)

	var button := Button.new()
	button.text = tr("ACTION_CRAFT")
	button.custom_minimum_size = Vector2(150, BUTTON_HEIGHT)
	button.focus_mode = Control.FOCUS_NONE
	button.disabled = not bool(_craft_manager.call("can_craft", recipe_id))
	button.pressed.connect(_on_craft_pressed.bind(recipe_id))
	row.add_child(button)
	return card

func _owned_count(item_id: String) -> int:
	return int(_inventory.call("count_of", item_id)) if _inventory != null else 0

func _on_craft_pressed(recipe_id: String) -> void:
	if _craft_manager != null and _craft_manager.call("craft", recipe_id):
		var recipe_name: String = _craft_manager.call("get_recipe_name", recipe_id)
		_notify(tr("TOAST_CRAFTED") % tr(recipe_name))
		_refresh()

# --- Sac ---------------------------------------------------------------------------

func _refresh_inventory() -> void:
	_clear(_inventory_list)
	if _inventory == null:
		return
	var all: Dictionary = _inventory.get_all()
	if all.is_empty():
		_add_label(_inventory_list, tr("INVENTORY_EMPTY"), 18, DIM)
		return
	var ids := all.keys()
	ids.sort()
	var spawner := get_tree().get_first_node_in_group("structure_spawner")
	var survival := get_tree().root.get_node_or_null("SurvivalManager")
	for item_id in ids:
		var label := Label.new()
		label.text = "%s  ×%d" % [tr("ITEM_" + String(item_id).to_upper()), int(all[item_id])]
		label.add_theme_font_size_override("font_size", 22)
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var placeable: bool = spawner != null and bool(spawner.call("is_placeable", String(item_id)))
		var edible: bool = survival != null and EDIBLE.has(String(item_id))
		var medical: bool = survival != null and MEDICAL.has(String(item_id))
		if not placeable and not edible and not medical:
			var plain := HBoxContainer.new()
			plain.add_child(_item_icon(String(item_id)))
			plain.add_child(label)
			_inventory_list.add_child(plain)
			continue
		var row := HBoxContainer.new()
		row.add_child(_item_icon(String(item_id)))
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		if medical:
			var heal_button := Button.new()
			heal_button.text = tr("ACTION_HEAL")
			heal_button.custom_minimum_size = Vector2(150, BUTTON_HEIGHT)
			heal_button.focus_mode = Control.FOCUS_NONE
			heal_button.pressed.connect(_on_heal_pressed.bind(String(item_id)))
			row.add_child(heal_button)
		if edible:
			var eat_button := Button.new()
			eat_button.text = tr("ACTION_EAT")
			eat_button.custom_minimum_size = Vector2(150, BUTTON_HEIGHT)
			eat_button.focus_mode = Control.FOCUS_NONE
			eat_button.pressed.connect(_on_eat_pressed.bind(String(item_id)))
			row.add_child(eat_button)
		if placeable:
			var button := Button.new()
			button.text = tr("ACTION_PLACE")
			button.custom_minimum_size = Vector2(150, BUTTON_HEIGHT)
			button.focus_mode = Control.FOCUS_NONE
			button.pressed.connect(_on_place_pressed.bind(String(item_id)))
			row.add_child(button)
		_inventory_list.add_child(row)

## Icône PNG de l'item (48 px) ; repli sur un point coloré si la texture manque.
func _item_icon(item_id: String) -> Control:
	var icon := ItemIcon.new()
	icon.set_item(item_id)
	icon.custom_minimum_size = Vector2(48, 48)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if icon.texture == null:
		var dot := ColorRect.new()
		dot.color = Color(0.88, 0.64, 0.36, 0.9)
		dot.custom_minimum_size = Vector2(48, 48)
		return dot
	return icon

## Aliments consommables depuis le Sac : id -> valeur nutritive (faim restaurée).
const EDIBLE := {
	"item_cooked_meat": 0.45,
	"item_raw_meat": 0.15,
	"item_berries": 0.08,
	"item_vegetables": 0.2,
	"item_milk": 0.12,
	"item_egg": 0.1,
	"item_boiled_egg": 0.22,
	"item_roast_vegetables": 0.38,
	"item_bread": 0.42,
	"item_soup": 0.55,
	"item_fish": 0.12,
	"item_fish_big": 0.2,
	"item_grilled_fish": 0.4,
	"item_grilled_fish_big": 0.6,
}
## Soins apportés par un aliment (part de la santé rendue).
const HEAL_BONUS := {
	"item_cooked_meat": 0.12,
	"item_boiled_egg": 0.06,
	"item_roast_vegetables": 0.1,
	"item_bread": 0.08,
	"item_soup": 0.25,
	"item_grilled_fish": 0.1,
	"item_grilled_fish_big": 0.16,
	"item_berries": 0.02,
}
## Aliments juteux : ils étanchent aussi un peu la soif.
const THIRST_BONUS := {
	"item_berries": 0.05,
	"item_vegetables": 0.04,
	"item_milk": 0.25,
	"item_soup": 0.3,
}
## Objets de soin utilisables depuis le Sac (SurvivalManager.treat).
const MEDICAL := ["item_bandage"]

## Mange un aliment : restaure la faim (la viande crue restaure peu).
func _on_eat_pressed(item_id: String) -> void:
	var tree := get_tree()
	var survival := tree.root.get_node_or_null("SurvivalManager")
	if survival == null or _inventory == null:
		return
	if not _inventory.remove_item(item_id, 1):
		return
	survival.call("eat", EDIBLE.get(item_id, 0.1))
	if HEAL_BONUS.has(item_id) and survival.has_method("heal"):
		survival.call("heal", HEAL_BONUS[item_id])
	if THIRST_BONUS.has(item_id):
		survival.call("drink", THIRST_BONUS[item_id])
	_notify(tr("TOAST_ATE") % tr("ITEM_" + item_id.to_upper()))
	_refresh()

## Soigne avec un objet médicinal du sac (bandage).
func _on_heal_pressed(item_id: String) -> void:
	var survival := get_tree().root.get_node_or_null("SurvivalManager")
	if survival == null or not bool(survival.call("treat", item_id)):
		return
	_notify(tr("TOAST_TREATED") % tr("ITEM_" + item_id.to_upper()))
	_refresh()

## Pose la construction 3 m devant le joueur, face à lui, si le terrain s'y prête.
func _on_place_pressed(item_id: String) -> void:
	var tree := get_tree()
	var spawner := tree.get_first_node_in_group("structure_spawner")
	var player := tree.get_first_node_in_group("player") as Node3D
	if spawner == null or player == null or _inventory == null:
		return
	var forward := -player.global_transform.basis.z
	forward.y = 0.0
	var origin := player.global_position + forward.normalized() * 3.2
	var error: String = spawner.call("place", item_id, origin, player.rotation.y)
	if error != "":
		_notify(tr(error))
		return
	_inventory.call("remove_item", item_id, 1)
	_notify(tr("TOAST_PLACED") % tr("ITEM_" + item_id.to_upper()))
	close()

# --- Utilitaires ---------------------------------------------------------------------

func _clear(container: Container) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()

func _add_label(parent: Container, text: String, size: int, color: Color = Color.WHITE) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate = color
	parent.add_child(label)

func _box(fill: Color, border: Color, border_width: int, radius: int, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(margin)
	return style

func _notify(message: String) -> void:
	var hud := get_tree().get_first_node_in_group("hud") as Node
	if hud != null and hud.has_method("show_toast"):
		hud.show_toast(message)
