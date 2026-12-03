class_name TradePanel
extends PanelContainer
## Panneau du comptoir : commandes du jour, vente et achat, en un toucher.

const ACCENT := Color(0.88, 0.64, 0.36, 1.0)
const DIM := Color(1, 1, 1, 0.6)
const GOOD := Color(0.6, 0.9, 0.5)
const BUTTON_HEIGHT := 56.0
const TABS := ["orders", "sell", "buy"]

var _tab: String = "orders"
var _money: Label
var _list: VBoxContainer
var _tab_buttons: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Fond plein : les consignes du HUD ne doivent pas se lire à travers.
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.1, 0.07, 0.05, 0.97)
	background.border_color = ACCENT
	background.set_border_width_all(2)
	background.set_corner_radius_all(14)
	background.set_content_margin_all(16)
	add_theme_stylebox_override("panel", background)
	_build()
	var inventory := InteractionManager.get_inventory()
	if inventory != null:
		inventory.connect("item_added", _on_data_changed)
		inventory.connect("item_removed", _on_data_changed)
	var trading := _trading()
	if trading != null:
		trading.connect("changed", _on_data_changed)
	get_viewport().size_changed.connect(_fit_to_viewport)
	_fit_to_viewport()
	visible = false

func open() -> void:
	visible = true
	_fit_to_viewport()
	refresh()

func close() -> void:
	visible = false

func show_tab(tab: String) -> void:
	_tab = tab
	refresh()

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()

func _on_data_changed(_a = null, _b = null) -> void:
	refresh.call_deferred()

func _trading() -> Node:
	return get_node_or_null("/root/Trading")

func _build() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)
	var title := Label.new()
	title.text = tr("POST_SIGN")
	title.add_theme_font_size_override("font_size", 26)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_money = Label.new()
	_money.add_theme_font_size_override("font_size", 26)
	_money.add_theme_color_override("font_color", ACCENT)
	header.add_child(_money)
	header.add_child(_button(tr("ACTION_CLOSE"), close))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	root.add_child(tabs)
	for tab in TABS:
		var button := _button(tr("TRADE_TAB_" + String(tab).to_upper()), show_tab.bind(tab))
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(button)
		_tab_buttons[tab] = button
	var scroll := KineticScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)

func _fit_to_viewport() -> void:
	var viewport_size := get_viewport_rect().size
	custom_minimum_size = Vector2(
		clampf(viewport_size.x - 160.0, 360.0, 880.0),
		clampf(viewport_size.y - 150.0, 300.0, 580.0))

func refresh() -> void:
	var trading := _trading()
	var inventory := InteractionManager.get_inventory()
	if not visible or trading == null or inventory == null:
		return
	_money.text = tr("TRADE_MONEY") % int(trading.call("get_money"))
	for tab in _tab_buttons:
		(_tab_buttons[tab] as Button).set_pressed_no_signal(tab == _tab)
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	match _tab:
		"orders":
			_fill_orders(trading, inventory)
		"sell":
			_fill_sell(trading, inventory)
		"buy":
			_fill_buy(trading, inventory)

func _fill_orders(trading: Node, inventory: Node) -> void:
	_note(tr("TRADE_ORDERS_HINT"))
	var orders: Array = trading.call("get_orders")
	for i in orders.size():
		var order: Dictionary = orders[i]
		var item_id := String(order["item"])
		var need := int(order["count"])
		var have := int(inventory.call("count_of", item_id))
		var text := "%s ×%d  (%d/%d)  →  %s" % [_name(item_id), need, mini(have, need), need, tr("TRADE_MONEY") % int(order["reward"])]
		var done := bool(order["done"])
		var button := _button(tr("TRADE_DONE") if done else tr("ACTION_DELIVER"), _on_deliver.bind(i))
		button.disabled = done or have < need
		_row(item_id, text, [button], GOOD if not done and have >= need else Color.WHITE)

func _fill_sell(trading: Node, inventory: Node) -> void:
	var prices: Dictionary = trading.get("SELL_PRICES")
	var any := false
	for item_id in prices:
		var have := int(inventory.call("count_of", item_id))
		if have <= 0:
			continue
		any = true
		var text := "%s ×%d  ·  %s" % [_name(item_id), have, tr("TRADE_EACH") % int(prices[item_id])]
		_row(item_id, text, [_button(tr("ACTION_SELL_ONE"), _on_sell.bind(item_id, 1)),
				_button(tr("ACTION_SELL_ALL"), _on_sell.bind(item_id, have))])
	if not any:
		_note(tr("TRADE_NOTHING_TO_SELL"))

func _fill_buy(trading: Node, inventory: Node) -> void:
	var prices: Dictionary = trading.get("BUY_PRICES")
	var saddle := String(trading.get("SADDLE"))
	for item_id in prices:
		var text := "%s  ·  %s" % [_name(item_id), tr("TRADE_MONEY") % int(prices[item_id])]
		var button := _button(tr("ACTION_BUY"), _on_buy.bind(item_id))
		button.disabled = int(trading.call("get_money")) < int(prices[item_id])
		if item_id == saddle:
			var needed := int(trading.get("SADDLE_ORDERS"))
			var done := int(trading.call("orders_done"))
			if int(inventory.call("count_of", saddle)) > 0:
				button.text = tr("TRADE_OWNED")
				button.disabled = true
			elif done < needed:
				text += "\n" + tr("TRADE_SADDLE_LOCKED") % [done, needed]
				button.disabled = true
			else:
				text += "\n" + tr("TRADE_SADDLE_HINT")
		_row(item_id, text, [button])

func _on_deliver(index: int) -> void:
	var error := String(_trading().call("deliver", index))
	_notify(tr("TOAST_TRADE_DELIVERED") if error == "" else tr(error))
	refresh()

func _on_sell(item_id: String, amount: int) -> void:
	var gain := int(_trading().call("sell", item_id, amount))
	if gain > 0:
		_notify(tr("TOAST_TRADE_SOLD") % gain)
	refresh()

func _on_buy(item_id: String) -> void:
	var error := String(_trading().call("buy", item_id))
	_notify(tr("TOAST_TRADE_BOUGHT") % _name(item_id) if error == "" else tr(error))
	refresh()

func _name(item_id: String) -> String:
	return tr("ITEM_" + item_id.to_upper())

func _button(text: String, handler: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(120, BUTTON_HEIGHT)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(handler)
	return button

func _row(item_id: String, text: String, buttons: Array, color: Color = Color.WHITE) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var icon := ItemIcon.new()
	icon.set_item(item_id)
	icon.custom_minimum_size = Vector2(48, 48)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 21)
	label.modulate = color
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	for button in buttons:
		row.add_child(button)
	_list.add_child(row)

func _note(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 18)
	label.modulate = DIM
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(label)

func _notify(message: String) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("show_toast"):
		hud.show_toast(message)
