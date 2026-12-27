extends SceneTree

func _init() -> void:
	await process_frame
	var settings := root.get_node("GameSettings")
	var hud := (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate()
	root.add_child(hud)
	await process_frame
	settings.call("set_scenic_hud", true)
	settings.call("set_reduced_motion", true)
	await process_frame
	await process_frame
	var map_button := hud.get_node("SafeArea/VBox/BottomBar/ScenicMapButton") as Button
	var mini := hud.get_node("Overlay/MiniMap") as Control
	var compass := hud.get_node("Overlay/CompassStrip") as Control
	var vitals := hud.get_node("Overlay/Vitals") as Control
	var ok := not mini.visible and not compass.visible and vitals.visible and map_button.visible and bool(settings.get("reduced_motion"))
	map_button.pressed.emit()
	await process_frame
	ok = ok and hud.get_node("MapPanel").visible
	hud.get_node("MapPanel").close()
	settings.call("set_scenic_hud", false)
	settings.call("set_reduced_motion", false)
	await process_frame
	await process_frame
	ok = ok and mini.visible and compass.visible and not map_button.visible
	print("TEST_SCENIC_HUD: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
