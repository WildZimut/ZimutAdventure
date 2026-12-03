class_name SaveBundle
extends RefCounted
## Toutes les parties réunies dans un seul texte JSON : sert à l'export / import par fichier
## et à la sauvegarde Google Drive. Les réglages (propres à l'appareil) n'en font pas partie.

const FORMAT := "zimutadventure-save-1"
## Copie des parties de l'appareil, faite avant chaque restauration.
const SAFETY_PATH := "user://before_restore.json"

static func slot_files() -> Dictionary:
	var slots := {}
	for slot in range(1, SaveSlots.MAX_SLOTS + 1):
		if not SaveSlots.slot_exists(slot):
			continue
		var files := {}
		var dir := SaveSlots.slot_dir(slot)
		for file_name in DirAccess.get_files_at(dir):
			if _valid_name(file_name):
				files[file_name] = FileAccess.get_file_as_string("%s/%s" % [dir, file_name])
		slots[str(slot)] = files
	return slots

static func build() -> Dictionary:
	return {
		"format": FORMAT,
		"unix": int(Time.get_unix_time_from_system()),
		"device": OS.get_model_name(),
		"version": String(ProjectSettings.get_setting("application/config/version", "")),
		"slots": slot_files(),
	}

## Empreinte du contenu des parties : évite d'envoyer deux fois la même chose.
static func fingerprint() -> String:
	return JSON.stringify(slot_files(), "", true).sha256_text()

static func _valid_name(file_name: String) -> bool:
	var regex := RegEx.create_from_string("^[a-z0-9_]+\\.cfg$")
	return regex.search(file_name) != null

## Un fichier importé vient de l'extérieur : noms de fichiers stricts (pas de chemin) et
## aucun objet sérialisé (ConfigFile pourrait en instancier et exécuter du code).
static func is_valid(bundle: Variant) -> bool:
	if not bundle is Dictionary or String(bundle.get("format", "")) != FORMAT:
		return false
	var slots: Variant = bundle.get("slots")
	if not slots is Dictionary or (slots as Dictionary).is_empty():
		return false
	var forbidden := RegEx.create_from_string("(Object|Resource|SubResource|ExtResource)\\s*\\(")
	for key in slots:
		if not String(key) in ["1", "2", "3"] or not slots[key] is Dictionary:
			return false
		var files: Dictionary = slots[key]
		if not files.has(SaveSlots.INFO_FILE):
			return false
		for file_name in files:
			if not _valid_name(String(file_name)) or not files[file_name] is String:
				return false
			if forbidden.search(files[file_name]) != null:
				return false
	return true

static func parse(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK or not is_valid(json.data):
		return {}
	return json.data

## Noms des héros d'une sauvegarde, pour la demande de confirmation.
static func hero_names(bundle: Dictionary) -> PackedStringArray:
	var names := PackedStringArray()
	for key in bundle.get("slots", {}):
		var config := ConfigFile.new()
		config.parse(String(bundle["slots"][key].get(SaveSlots.INFO_FILE, "")))
		var hero := String(config.get_value("slot", "name", ""))
		names.append(hero if hero != "" else "#%s" % key)
	return names

## Remplace les parties de l'appareil par celles de la sauvegarde. Faux si elle est invalide
## ou si l'écriture échoue.
static func apply(bundle: Dictionary) -> bool:
	if not is_valid(bundle):
		return false
	if not slot_files().is_empty() and not write(SAFETY_PATH, build()):
		return false
	var ok := true
	for slot in range(1, SaveSlots.MAX_SLOTS + 1):
		SaveSlots.delete(slot)
		var files: Dictionary = bundle["slots"].get(str(slot), {})
		if files.is_empty():
			continue
		var dir := SaveSlots.slot_dir(slot)
		DirAccess.make_dir_recursive_absolute(dir)
		for file_name in files:
			var file := FileAccess.open("%s/%s" % [dir, file_name], FileAccess.WRITE)
			if file == null:
				ok = false
				continue
			file.store_string(files[file_name])
			file.close()
	return ok

## `path` peut être un chemin ou une adresse content:// choisie dans le sélecteur Android.
static func write(path: String, bundle: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var stored := file.store_string(JSON.stringify(bundle))
	file.close()
	return stored

static func read(path: String) -> Dictionary:
	return parse(FileAccess.get_file_as_string(path))
