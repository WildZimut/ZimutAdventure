extends Node
## Sauvegarde des parties sur Google Drive (même principe que Zimut) : connexion par code
## (google.com/device, aucun module Android), portée drive.file, un seul fichier.
## Identifiants : res://cloud_oauth.json, écrit par la CI depuis les secrets GitHub.
##
## Envoi automatique : au retour au menu, toutes les 5 minutes en jeu et à la mise en
## arrière-plan. Il n'écrase jamais une version du Drive que cet appareil ne connaît pas.

signal status(key: String)
signal user_code(code: String, url: String)

const SCOPE := "https://www.googleapis.com/auth/drive.file"
const DEVICE_URL := "https://oauth2.googleapis.com/device/code"
const TOKEN_URL := "https://oauth2.googleapis.com/token"
const FILES_URL := "https://www.googleapis.com/drive/v3/files"
const UPLOAD_URL := "https://www.googleapis.com/upload/drive/v3/files"
const BACKUP_NAME := "zimutadventure_backup.json"
const AUTO_PERIOD := 300.0

var token_path := "user://cloud_token.json"
## Dernière version du Drive connue de cet appareil, option automatique, dernier envoi.
var state_path := "user://cloud_state.json"
var config_paths := PackedStringArray(["user://cloud_oauth.json", "res://cloud_oauth.json"])
var busy := false

var _cancel := false
var _elapsed := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(delta: float) -> void:
	if SaveSlots.active_slot <= 0:
		_elapsed = 0.0
		return
	_elapsed += delta
	if _elapsed >= AUTO_PERIOD:
		_elapsed = 0.0
		auto_backup()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		auto_backup()

# --- État -------------------------------------------------------------------------------------

static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}

static func _write_json(path: String, data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data))

func oauth_config() -> Dictionary:
	for path in config_paths:
		var data := _read_json(path)
		if String(data.get("client_id", "")).strip_edges() != "":
			return {"client_id": String(data["client_id"]).strip_edges(),
					"client_secret": String(data.get("client_secret", "")).strip_edges()}
	return {}

func is_configured() -> bool:
	return not oauth_config().is_empty()

func is_linked() -> bool:
	return String(_read_json(token_path).get("refresh_token", "")) != ""

func state() -> Dictionary:
	return _read_json(state_path)

func _set_state(key: String, value: Variant) -> void:
	var data := state()
	data[key] = value
	_write_json(state_path, data)

func is_auto() -> bool:
	return bool(state().get("auto", true))

func set_auto(on: bool) -> void:
	_set_state("auto", on)

func unlink() -> void:
	for path in [token_path, state_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

func cancel() -> void:
	_cancel = true

# --- Réseau -----------------------------------------------------------------------------------

## Remplacé par les tests.
func _http(url: String, headers: PackedStringArray, method: int, body: String = "") -> Dictionary:
	var request := HTTPRequest.new()
	request.timeout = 40.0
	add_child(request)
	if request.request(url, headers, method, body) != OK:
		request.queue_free()
		return {"ok": false, "code": 0, "json": {}}
	var result: Array = await request.request_completed
	request.queue_free()
	var json := JSON.new()
	var parsed: Variant = {}
	if json.parse((result[3] as PackedByteArray).get_string_from_utf8()) == OK:
		parsed = json.data
	var code := int(result[1])
	return {"ok": int(result[0]) == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300,
			"code": code, "json": parsed if parsed is Dictionary else {}}

func _post_form(url: String, fields: Dictionary) -> Dictionary:
	var parts := PackedStringArray()
	for key in fields:
		parts.append("%s=%s" % [String(key).uri_encode(), String(fields[key]).uri_encode()])
	return await _http(url, PackedStringArray(["Content-Type: application/x-www-form-urlencoded"]),
			HTTPClient.METHOD_POST, "&".join(parts))

## Jeton d'accès ("" en cas d'échec). `interactive` autorise la demande de code.
func _access_token(interactive: bool) -> String:
	var config := oauth_config()
	if config.is_empty():
		status.emit("CLOUD_NOT_CONFIGURED")
		return ""
	var token := _read_json(token_path)
	var now := Time.get_unix_time_from_system()
	if String(token.get("access_token", "")) != "" and float(token.get("expires_at", 0.0)) > now + 60.0:
		return String(token["access_token"])
	if String(token.get("refresh_token", "")) != "":
		var fields := config.duplicate()
		fields["refresh_token"] = token["refresh_token"]
		fields["grant_type"] = "refresh_token"
		var reply := await _post_form(TOKEN_URL, fields)
		if reply["ok"]:
			token["access_token"] = String(reply["json"].get("access_token", ""))
			token["expires_at"] = now + float(reply["json"].get("expires_in", 3000))
			_write_json(token_path, token)
			return String(token["access_token"])
		if int(reply["code"]) == 0 or int(reply["code"]) >= 500:
			status.emit("CLOUD_OFFLINE")
			return ""
		# Jeton révoqué ou expiré : on ne débranche rien en silence.
		if not interactive:
			status.emit("CLOUD_EXPIRED")
			return ""
	if not interactive:
		return ""
	return await _device_login(config)

func _device_login(config: Dictionary) -> String:
	_cancel = false
	var reply := await _post_form(DEVICE_URL, {"client_id": config["client_id"], "scope": SCOPE})
	if not reply["ok"]:
		status.emit("CLOUD_OFFLINE" if int(reply["code"]) == 0 else "CLOUD_REFUSED")
		return ""
	var data: Dictionary = reply["json"]
	var interval := maxf(2.0, float(data.get("interval", 5)))
	var deadline := Time.get_unix_time_from_system() + float(data.get("expires_in", 1800))
	user_code.emit(String(data.get("user_code", "")), String(data.get("verification_url", "https://www.google.com/device")))
	status.emit("CLOUD_WAITING")
	while Time.get_unix_time_from_system() < deadline:
		await get_tree().create_timer(interval).timeout
		if _cancel:
			return ""
		var fields := config.duplicate()
		fields["device_code"] = String(data.get("device_code", ""))
		fields["grant_type"] = "urn:ietf:params:oauth:grant-type:device_code"
		var poll := await _post_form(TOKEN_URL, fields)
		if poll["ok"]:
			var token := {"access_token": String(poll["json"].get("access_token", "")),
					"refresh_token": String(poll["json"].get("refresh_token", "")),
					"expires_at": Time.get_unix_time_from_system() + float(poll["json"].get("expires_in", 3000))}
			_write_json(token_path, token)
			return String(token["access_token"])
		var error := String(poll["json"].get("error", ""))
		if error == "slow_down":
			interval += 5.0
		elif error != "authorization_pending" and int(poll["code"]) != 0:
			break
	status.emit("CLOUD_REFUSED")
	return ""

## Fichier du Drive : {} s'il n'existe pas, {"error": code} si le Drive ne répond pas.
func _find_file(token: String) -> Dictionary:
	var query := ("name='%s' and trashed=false" % BACKUP_NAME).uri_encode()
	var reply := await _http("%s?spaces=drive&orderBy=modifiedTime%%20desc&q=%s&fields=files(id,appProperties)" % [FILES_URL, query],
			PackedStringArray(["Authorization: Bearer " + token]), HTTPClient.METHOD_GET)
	if not reply["ok"]:
		return {"error": int(reply["code"])}
	var files: Array = reply["json"].get("files", [])
	return files[0] if not files.is_empty() else {}

static func _version_of(found: Dictionary) -> String:
	return String((found.get("appProperties", {}) as Dictionary).get("unix", ""))

# --- Envoi et récupération --------------------------------------------------------------------

## "ok", "unchanged", "empty", "conflict" ou "fail".
func backup(force: bool = false, interactive: bool = true) -> String:
	if busy:
		return "fail"
	busy = true
	var result := await _backup(force, interactive)
	busy = false
	if result != "unchanged":
		_set_state("last_result", result)
		_set_state("last_try", int(Time.get_unix_time_from_system()))
	return result

func _backup(force: bool, interactive: bool) -> String:
	if SaveBundle.slot_files().is_empty():
		status.emit("CLOUD_NOTHING")
		return "empty"
	var fingerprint := SaveBundle.fingerprint()
	if not interactive and fingerprint == String(state().get("fingerprint", "")):
		return "unchanged"
	var token := await _access_token(interactive)
	if token == "":
		return "fail"
	var found := await _find_file(token)
	if found.has("error"):
		status.emit("CLOUD_FAILED")
		return "fail"
	if not force and found.has("id") and _version_of(found) != String(state().get("version", "")):
		status.emit("CLOUD_CONFLICT")
		return "conflict"
	var bundle := SaveBundle.build()
	var version := str(bundle["unix"])
	var meta := {"name": BACKUP_NAME, "mimeType": "application/json", "appProperties": {"unix": version}}
	var url := "%s?uploadType=multipart" % UPLOAD_URL
	var method := HTTPClient.METHOD_POST
	if found.has("id"):
		url = "%s/%s?uploadType=multipart" % [UPLOAD_URL, String(found["id"])]
		method = HTTPClient.METHOD_PATCH
	var boundary := "zimut_%d" % Time.get_ticks_usec()
	var body := "--%s\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n%s\r\n--%s\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n%s\r\n--%s--\r\n" % [
			boundary, JSON.stringify(meta), boundary, JSON.stringify(bundle), boundary]
	var reply := await _http(url, PackedStringArray(["Authorization: Bearer " + token,
			"Content-Type: multipart/related; boundary=" + boundary]), method, body)
	if not reply["ok"]:
		status.emit("CLOUD_FAILED")
		return "fail"
	_set_state("version", version)
	_set_state("fingerprint", fingerprint)
	_set_state("last_ok", int(bundle["unix"]))
	status.emit("CLOUD_SAVED")
	return "ok"

func auto_backup() -> String:
	if busy or not is_auto() or not is_linked() or not is_configured():
		return ""
	if SaveSlots.active_slot > 0 and is_inside_tree():
		SaveSlots.save_all(get_tree())
	return await backup(false, false)

## Télécharge la sauvegarde du Drive sans l'appliquer ({} si absente ou illisible).
func fetch(interactive: bool = true) -> Dictionary:
	var token := await _access_token(interactive)
	if token == "":
		return {}
	var found := await _find_file(token)
	if not found.has("id"):
		status.emit("CLOUD_FAILED" if found.has("error") else "CLOUD_NO_BACKUP")
		return {}
	var reply := await _http("%s/%s?alt=media" % [FILES_URL, String(found["id"])],
			PackedStringArray(["Authorization: Bearer " + token]), HTTPClient.METHOD_GET)
	if not reply["ok"] or not SaveBundle.is_valid(reply["json"]):
		status.emit("CLOUD_FAILED")
		return {}
	var bundle: Dictionary = reply["json"]
	bundle["drive_version"] = _version_of(found)
	return bundle

## Remplace les parties de l'appareil par une sauvegarde récupérée avec fetch().
func restore(bundle: Dictionary) -> bool:
	if not SaveBundle.apply(bundle):
		return false
	_set_state("version", String(bundle.get("drive_version", "")))
	_set_state("fingerprint", SaveBundle.fingerprint())
	return true

## Au démarrage : le Drive contient-il une version que cet appareil ne connaît pas ?
func has_unknown_version() -> bool:
	if busy or not is_auto() or not is_linked() or not is_configured():
		return false
	var token := await _access_token(false)
	if token == "":
		return false
	var found := await _find_file(token)
	return found.has("id") and _version_of(found) != String(state().get("version", ""))
