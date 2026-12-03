extends SceneTree
## Sauvegarde : fichier (export / import), validation, Google Drive simulé et fenêtre du menu.

var _failures: int = 0

func _check(ok: bool, label: String) -> void:
	if ok:
		print("  ok - ", label)
	else:
		_failures += 1
		print("  FAIL - ", label)

func _initialize() -> void:
	await process_frame
	var slots: GDScript = load("res://scripts/player/save_slots.gd")
	var bundles: GDScript = load("res://scripts/save/save_bundle.gd")
	for slot in [1, 2, 3]:
		slots.delete(slot)
	var cloud := _fake_cloud()
	root.add_child(cloud)

	_check(await cloud.backup() == "empty", "rien à envoyer sans partie")
	_write(slots, 1, "Ada")
	var bundle: Dictionary = bundles.build()
	_check(bundles.is_valid(bundle), "sauvegarde valide")
	var path := "user://test_export.json"
	_check(bundles.write(path, bundle), "export")
	slots.delete(1)
	_check(bundles.apply(bundles.read(path)) and slots.info(1)["name"] == "Ada", "import")
	_check(bundles.hero_names(bundle) == PackedStringArray(["Ada"]), "nom du héros")

	var evil := bundle.duplicate(true)
	evil["slots"]["1"]["../x.cfg"] = ""
	_check(not bundles.is_valid(evil), "chemin refusé")
	evil = bundle.duplicate(true)
	evil["slots"]["1"]["inventory.cfg"] = "[a]\nb=Object(Node,\"script\":null)"
	_check(not bundles.is_valid(evil), "objet sérialisé refusé")
	_check(bundles.parse("pas du json").is_empty(), "fichier illisible refusé")
	_check(not bundles.apply({}) and slots.slot_exists(1), "import invalide : parties intactes")

	_check(await cloud.auto_backup() == "ok", "premier envoi automatique")
	_check(await cloud.auto_backup() == "unchanged", "rien de neuf : pas d'envoi")
	_write(slots, 1, "Bea")
	_check(await cloud.auto_backup() == "ok", "envoi après changement")
	cloud.drive_version = "autre-appareil"
	_write(slots, 1, "Cleo")
	var uploads: int = cloud.uploads
	_check(await cloud.auto_backup() == "conflict" and cloud.uploads == uploads, "version inconnue jamais écrasée")
	_check(await cloud.has_unknown_version(), "signalée au démarrage")
	var remote: Dictionary = await cloud.fetch()
	_check(cloud.restore(remote) and slots.info(1)["name"] == "Bea", "restauration depuis Drive")
	_check(not await cloud.has_unknown_version(), "version désormais connue")
	cloud.set_auto(false)
	_check(await cloud.auto_backup() == "", "option automatique coupée")

	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	var panel: Control = menu.get_node("SavePanel")
	panel.open()
	await process_frame
	_check(panel.visible, "fenêtre ouverte")
	panel.import_from(path)
	_check(slots.info(1)["name"] == "Bea", "import soumis à confirmation")
	panel._on_confirm()
	_check(slots.info(1)["name"] == "Ada", "import confirmé")
	panel.close()

	cloud.unlink()
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(bundles.SAFETY_PATH)
	DirAccess.remove_absolute("user://test_oauth.json")
	slots.delete(1)
	print("TEST_CLOUD_SAVE: ", "PASS" if _failures == 0 else "FAIL (%d)" % _failures)
	quit(1 if _failures > 0 else 0)

func _write(slots: GDScript, slot: int, hero: String) -> void:
	DirAccess.make_dir_recursive_absolute(slots.slot_dir(slot))
	var config := ConfigFile.new()
	config.set_value("slot", "name", hero)
	config.save("%s/slot.cfg" % slots.slot_dir(slot))

## CloudSync dont le réseau est remplacé par un Drive en mémoire.
func _fake_cloud() -> Node:
	var script := GDScript.new()
	script.source_code = """extends "res://scripts/autoload/cloud_sync.gd"
var drive_version := ""
var content := ""
var uploads := 0
func _http(url: String, _headers: PackedStringArray, method: int, body: String = "") -> Dictionary:
	if method == HTTPClient.METHOD_GET and url.contains("alt=media"):
		return {"ok": true, "code": 200, "json": JSON.parse_string(content)}
	if method == HTTPClient.METHOD_GET:
		var files := [] if content == "" else [{"id": "f", "appProperties": {"unix": drive_version}}]
		return {"ok": true, "code": 200, "json": {"files": files}}
	var parts := body.split("\\r\\n\\r\\n")
	drive_version = JSON.parse_string(parts[1].get_slice("\\r\\n", 0))["appProperties"]["unix"]
	content = parts[2].get_slice("\\r\\n", 0)
	uploads += 1
	return {"ok": true, "code": 200, "json": {}}
"""
	script.reload()
	var cloud: Node = script.new()
	cloud.token_path = "user://test_token.json"
	cloud.state_path = "user://test_state.json"
	cloud.config_paths = PackedStringArray(["user://test_oauth.json"])
	for pair in [["user://test_oauth.json", {"client_id": "x"}],
			["user://test_token.json", {"access_token": "t", "refresh_token": "r", "expires_at": 4.0e9}]]:
		var file := FileAccess.open(pair[0], FileAccess.WRITE)
		file.store_string(JSON.stringify(pair[1]))
	return cloud
