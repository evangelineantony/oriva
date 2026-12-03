# ==============================================================================
# ORIVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/ui/module_utility_controls.gd
# Description: Reusable top-right Bluetooth & Help icon overlay controller for
#              Module 1 & Module 2. Reports real Bluetooth availability honestly
#              without simulating connections, and renders compact help popovers.
# ==============================================================================
class_name ModuleUtilityControls
extends Control

signal overlay_opened()
signal overlay_closed()

var _help_title: String = "HELP"
var _help_body: String = ""

var _scrim: ColorRect
var _card: PanelContainer
var _title_lbl: Label
var _status_lbl: Label
var _body_lbl: Label
var _close_btn: Button
var _bluetooth_btn: Button
var _help_btn: Button


func setup(parent_ctrl: Control, bt_btn: Button, help_btn: Button, help_title: String, help_body: String) -> void:
	_bluetooth_btn = bt_btn
	_help_btn = help_btn
	_help_title = help_title
	_help_body = help_body

	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	parent_ctrl.add_child(self)
	_build_overlay()

	if _bluetooth_btn:
		_bluetooth_btn.tooltip_text = "Bluetooth Remote Device"
		_bluetooth_btn.pressed.connect(open_bluetooth)
	if _help_btn:
		_help_btn.tooltip_text = "Help"
		_help_btn.pressed.connect(open_help)


func _build_overlay() -> void:
	_scrim = ColorRect.new()
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.14, 0.19, 0.16, 0.25)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_scrim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_card = PanelContainer.new()
	_card.name = "UtilityCard"
	_card.custom_minimum_size = Vector2(520, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.207843, 0.282353, 0.239216, 1) # Juniper Velvet #35483D
	sb.border_color = Color(0.85098, 0.294118, 0.207843, 1) # Sriracha Red #D94B35
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 36
	sb.content_margin_right = 36
	sb.content_margin_top = 30
	sb.content_margin_bottom = 30
	_card.add_theme_stylebox_override("panel", sb)
	center.add_child(_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	_card.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.name = "UtilityTitleLabel"
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 26)
	_title_lbl.add_theme_color_override("font_color", Color(0.945098, 0.898039, 0.807843, 1))
	vbox.add_child(_title_lbl)

	_status_lbl = Label.new()
	_status_lbl.name = "UtilityStatusLabel"
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 16)
	_status_lbl.add_theme_color_override("font_color", Color(0.945098, 0.898039, 0.807843, 0.92))
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_status_lbl)

	_body_lbl = Label.new()
	_body_lbl.name = "UtilityBodyLabel"
	_body_lbl.custom_minimum_size = Vector2(440, 0)
	_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body_lbl.add_theme_font_size_override("font_size", 18)
	_body_lbl.add_theme_color_override("font_color", Color(0.945098, 0.898039, 0.807843, 0.82))
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_body_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	_close_btn = Button.new()
	_close_btn.name = "UtilityCloseBtn"
	_close_btn.text = "CLOSE"
	_close_btn.custom_minimum_size = Vector2(200, 54)
	var btn_sb := StyleBoxFlat.new()
	btn_sb.bg_color = Color(0.85098, 0.294118, 0.207843, 1)
	btn_sb.set_corner_radius_all(2)
	var btn_hover := btn_sb.duplicate()
	btn_hover.bg_color = Color(0.894118, 0.356863, 0.27451, 1)
	_close_btn.add_theme_stylebox_override("normal", btn_sb)
	_close_btn.add_theme_stylebox_override("hover", btn_hover)
	_close_btn.add_theme_stylebox_override("pressed", btn_hover)
	_close_btn.add_theme_stylebox_override("focus", btn_hover)
	_close_btn.add_theme_color_override("font_color", Color(0.980392, 0.956863, 0.909804, 1))
	_close_btn.add_theme_color_override("font_hover_color", Color(1, 0.99, 0.96, 1))
	_close_btn.add_theme_color_override("font_pressed_color", Color(0.980392, 0.956863, 0.909804, 1))
	_close_btn.add_theme_color_override("font_focus_color", Color(1, 0.99, 0.96, 1))
	_close_btn.add_theme_font_size_override("font_size", 18)
	_close_btn.pressed.connect(close_overlay)
	btn_row.add_child(_close_btn)


func _query_bluetooth_status() -> Dictionary:
	# Check if any genuine native Bluetooth plugin singleton exists (never fabricate connected state)
	for candidate in ["Bluetooth", "BluetoothManager", "AndroidBluetooth", "OryvaBluetooth"]:
		if Engine.has_singleton(candidate):
			return {
				"available": true,
				"connected": false,
				"status": "Bluetooth interface detected (%s) — Not Connected" % candidate,
				"detail": "Pair your supported remote controller using the system Bluetooth pairing dialog."
			}
	return {
		"available": false,
		"connected": false,
		"status": "Disconnected  •  No Bluetooth Pairing Service Found",
		"detail": "Native remote pairing is unavailable in this build. Connect supported remotes via OS / TV Bluetooth settings or use touchscreen controls directly."
	}


func open_bluetooth() -> void:
	var st := _query_bluetooth_status()
	_title_lbl.text = "BLUETOOTH REMOTE"
	_status_lbl.text = str(st["status"])
	_status_lbl.visible = true
	_body_lbl.text = str(st["detail"])
	visible = true
	overlay_opened.emit()
	_close_btn.grab_focus()


func open_help() -> void:
	_title_lbl.text = _help_title
	_status_lbl.visible = false
	_body_lbl.text = _help_body
	visible = true
	overlay_opened.emit()
	_close_btn.grab_focus()


func close_overlay() -> void:
	if not visible:
		return
	visible = false
	overlay_closed.emit()
