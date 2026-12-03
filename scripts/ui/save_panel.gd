class_name SavePanel
extends Control
## Fenêtre « Sauvegarde » du menu de démarrage : fichier (export / import) et Google Drive.

## Les parties de l'appareil viennent d'être remplacées.
signal restored

var _cloud: Node
var _status: Label
var _info: Label
var _actions: VBoxContainer
var _confirm: VBoxContainer
var _confirm_label: Label
var _code_box: VBoxContainer
var _code: Label
var _url: String = ""
var _pending: Callable
var _dialog: FileDialog
var _cloud_buttons: Array[Button] = []
var _auto: Button
var _unlink: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cloud = get_tree().root.get_node("CloudSync")
	_build()
	_cloud.connect("status", _on_status)
	_cloud.connect("user_code", _on_user_code)
	visible = false

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.05, 0.03, 0.96)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	scroll.add_child(column)
	column.add_child(_label(tr("SAVE_TITLE"), 34))
	_status = _label("", 20)
	column.add_child(_status)

	_confirm = VBoxContainer.new()
	column.add_child(_confirm)
	_confirm_label = _label("", 20)
	_confirm.add_child(_confirm_label)
	_confirm.add_child(_button("SAVE_CONFIRM", _on_confirm))
	_confirm.add_child(_button("MENU_CANCEL", _show_actions))

	_code_box = VBoxContainer.new()
	column.add_child(_code_box)
	_code_box.add_child(_label(tr("CLOUD_CODE_HINT"), 20))
	_code = _label("", 44)
	_code_box.add_child(_code)
	_code_box.add_child(_button("CLOUD_OPEN_PAGE", func():
		DisplayServer.clipboard_set(_code.text)
		OS.shell_open(_url)))
	_code_box.add_child(_button("MENU_CANCEL", func():
		_cloud.call("cancel")
		_show_actions()))

	_actions = VBoxContainer.new()
	_actions.add_theme_constant_override("separation", 10)
	column.add_child(_actions)
	_actions.add_child(_label(tr("SAVE_FILE_SECTION"), 22))
	_actions.add_child(_button("SAVE_EXPORT", _export))
	_actions.add_child(_button("SAVE_IMPORT", _import))
	_actions.add_child(_label(tr("SAVE_CLOUD_SECTION"), 22))
	_info = _label("", 16)
	_actions.add_child(_info)
	_cloud_buttons = [_button("CLOUD_SAVE_NOW", func(): _send(false)), _button("CLOUD_RESTORE", _fetch)]
	for button in _cloud_buttons:
		_actions.add_child(button)
	_auto = _button("", func():
		_cloud.call("set_auto", not bool(_cloud.call("is_auto")))
		_refresh())
	_actions.add_child(_auto)
	_unlink = _button("CLOUD_UNLINK", func():
		_cloud.call("unlink")
		_refresh())
	_actions.add_child(_unlink)
	column.add_child(_button("SAVE_CLOSE", close))

func _label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	return label

func _button(key: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = tr(key) if key != "" else ""
	button.custom_minimum_size = Vector2(0, 56)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 20)
	button.pressed.connect(action)
	return button

func open() -> void:
	visible = true
	_status.text = ""
	_show_actions()

func close() -> void:
	if _code_box.visible:
		_cloud.call("cancel")
	visible = false

func _show_actions() -> void:
	_actions.visible = true
	_confirm.visible = false
	_code_box.visible = false
	_refresh()

func _ask(text: String, action: Callable) -> void:
	_pending = action
	_confirm_label.text = text
	_confirm.visible = true
	_actions.visible = false
	_code_box.visible = false

func _on_confirm() -> void:
	var action := _pending
	_show_actions()
	action.call()

func _refresh() -> void:
	var configured := bool(_cloud.call("is_configured"))
	var linked := bool(_cloud.call("is_linked"))
	for button in _cloud_buttons:
		button.disabled = not configured
	_auto.visible = configured and linked
	_unlink.visible = linked
	_auto.text = tr("CLOUD_AUTO_ON" if bool(_cloud.call("is_auto")) else "CLOUD_AUTO_OFF")
	var data: Dictionary = _cloud.call("state")
	var text := tr("CLOUD_NOT_CONFIGURED")
	if configured:
		text = tr("CLOUD_LINKED" if linked else "CLOUD_NOT_LINKED")
	if linked and data.has("last_ok"):
		text += "\n" + tr("CLOUD_LAST") % _date_text(int(data["last_ok"]))
	if linked and String(data.get("last_result", "ok")) in ["fail", "conflict"]:
		text += "\n" + tr("CLOUD_LAST_FAILED")
	_info.text = text

static func _date_text(unix: int) -> String:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(unix + bias)
	return "%02d/%02d/%04d %02d:%02d" % [d["day"], d["month"], d["year"], d["hour"], d["minute"]]

func _on_status(key: String) -> void:
	_status.text = tr(key)

func _on_user_code(code: String, url: String) -> void:
	_url = url
	_code.text = code
	_code_box.visible = true
	_actions.visible = false

# --- Drive ------------------------------------------------------------------------------------

func _send(force: bool) -> void:
	var result: String = await _cloud.call("backup", force, true)
	_show_actions()
	if result == "conflict" and visible:
		_ask(tr("CLOUD_OVERWRITE_CONFIRM"), func(): _send(true))

func _fetch() -> void:
	var bundle: Dictionary = await _cloud.call("fetch")
	_show_actions()
	if not bundle.is_empty() and visible:
		_ask_restore(bundle, func(): return _cloud.call("restore", bundle))

func _ask_restore(bundle: Dictionary, apply: Callable) -> void:
	var text := tr("SAVE_RESTORE_CONFIRM") % [_date_text(int(bundle.get("unix", 0))),
			", ".join(SaveBundle.hero_names(bundle))]
	_ask(text, func():
		if bool(apply.call()):
			_status.text = tr("SAVE_RESTORED")
			restored.emit()
		else:
			_status.text = tr("SAVE_FILE_ERROR")
		_refresh())

# --- Fichier ----------------------------------------------------------------------------------

func _file_dialog(mode: FileDialog.FileMode, picked: Callable) -> void:
	if _dialog != null:
		_dialog.queue_free()
	_dialog = FileDialog.new()
	_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dialog.use_native_dialog = true
	_dialog.file_mode = mode
	_dialog.filters = PackedStringArray(["*.json ; JSON ; application/json"])
	_dialog.current_file = "zimutadventure_%s.json" % Time.get_date_string_from_system()
	_dialog.file_selected.connect(picked)
	add_child(_dialog)
	_dialog.popup_centered_ratio(0.9)

func _export() -> void:
	if SaveBundle.slot_files().is_empty():
		_status.text = tr("CLOUD_NOTHING")
		return
	_file_dialog(FileDialog.FILE_MODE_SAVE_FILE, export_to)

func export_to(path: String) -> void:
	_status.text = tr("SAVE_EXPORTED" if SaveBundle.write(path, SaveBundle.build()) else "SAVE_FILE_ERROR")

func _import() -> void:
	_file_dialog(FileDialog.FILE_MODE_OPEN_FILE, import_from)

func import_from(path: String) -> void:
	var bundle := SaveBundle.read(path)
	if bundle.is_empty():
		_status.text = tr("SAVE_FILE_ERROR")
		return
	_ask_restore(bundle, func(): return SaveBundle.apply(bundle))
