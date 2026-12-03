# ==============================================================================
# ORIVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/authentication/login_screen.gd
# Description: Controller for the Touchscreen Email + 4-Digit Login Code Interface
# ==============================================================================
extends Control

@onready var email_input: LineEdit = %EmailInput
@onready var login_code_input: LineEdit = %LoginCodeInput
@onready var toggle_code_btn: Button = %ToggleCodeBtn
@onready var login_btn: Button = %LoginBtn
@onready var error_panel: PanelContainer = %ErrorPanel
@onready var error_label: Label = %ErrorLabel
@onready var demo_panel: PanelContainer = get_node_or_null("%DemoPanel")
@onready var demo_toggle_btn: Button = get_node_or_null("%DemoToggleBtn")
@onready var demo_email_value: Label = get_node_or_null("%DemoEmailValue")
@onready var demo_code_value: Label = get_node_or_null("%DemoCodeValue")
@onready var copy_demo_email_btn: Button = get_node_or_null("%CopyDemoEmailBtn")
@onready var copy_demo_code_btn: Button = get_node_or_null("%CopyDemoCodeBtn")

var _eye_icon: Texture2D
var _eye_off_icon: Texture2D
var _is_code_visible: bool = false
var _is_sanitizing_code: bool = false
var _featured_demo: Dictionary = {}


func _ready() -> void:
	_load_icons()
	_setup_signals()
	_reset_ui_state()
	_populate_demo_credentials()
	email_input.grab_focus()


func _load_icons() -> void:
	if ResourceLoader.exists("res://assets/icons/eye_cream.svg"):
		_eye_icon = load("res://assets/icons/eye_cream.svg")
	elif ResourceLoader.exists("res://assets/icons/eye.svg"):
		_eye_icon = load("res://assets/icons/eye.svg")

	if ResourceLoader.exists("res://assets/icons/eye_off_cream.svg"):
		_eye_off_icon = load("res://assets/icons/eye_off_cream.svg")
	elif ResourceLoader.exists("res://assets/icons/eye_off.svg"):
		_eye_off_icon = load("res://assets/icons/eye_off.svg")

	_update_code_visibility_ui()


func _setup_signals() -> void:
	AuthManager.login_started.connect(_on_auth_login_started)
	AuthManager.login_succeeded.connect(_on_auth_login_succeeded)
	AuthManager.login_failed.connect(_on_auth_login_failed)

	login_btn.pressed.connect(_on_login_pressed)
	toggle_code_btn.pressed.connect(_on_toggle_code_pressed)
	if demo_toggle_btn:
		demo_toggle_btn.pressed.connect(_on_toggle_demo_panel_pressed)
	if copy_demo_email_btn:
		copy_demo_email_btn.pressed.connect(_on_copy_demo_email_pressed)
	if copy_demo_code_btn:
		copy_demo_code_btn.pressed.connect(_on_copy_demo_code_pressed)

	email_input.text_submitted.connect(_on_email_submitted)
	login_code_input.text_submitted.connect(_on_code_submitted)

	email_input.text_changed.connect(_on_email_text_changed)
	login_code_input.text_changed.connect(_on_login_code_text_changed)


func _reset_ui_state() -> void:
	error_panel.visible = false
	error_label.text = ""
	login_btn.disabled = false
	login_btn.text = "LOG IN"
	email_input.editable = true
	login_code_input.editable = true
	toggle_code_btn.disabled = false
	_is_code_visible = false
	login_code_input.secret = true
	login_code_input.max_length = 4
	_update_code_visibility_ui()


func _on_toggle_code_pressed() -> void:
	_is_code_visible = not _is_code_visible
	login_code_input.secret = not _is_code_visible
	_update_code_visibility_ui()


func _update_code_visibility_ui() -> void:
	if _is_code_visible:
		toggle_code_btn.icon = _eye_off_icon
		toggle_code_btn.tooltip_text = "Hide Login Code"
	else:
		toggle_code_btn.icon = _eye_icon
		toggle_code_btn.tooltip_text = "Show Login Code"


func _on_email_submitted(_text: String) -> void:
	login_code_input.grab_focus()


func _on_code_submitted(_text: String) -> void:
	_on_login_pressed()


func _on_email_text_changed(_new_text: String) -> void:
	_clear_error_panel()


## Enforces numeric digits only (0-9) and a hard limit of 4 digits at runtime.
func _on_login_code_text_changed(new_text: String) -> void:
	_clear_error_panel()
	if _is_sanitizing_code:
		return

	var sanitized := _extract_digits(new_text).substr(0, 4)
	if sanitized != new_text:
		_is_sanitizing_code = true
		var prev_caret := login_code_input.caret_column
		login_code_input.text = sanitized
		login_code_input.caret_column = mini(prev_caret, sanitized.length())
		_is_sanitizing_code = false


func _extract_digits(raw: String) -> String:
	var out := ""
	for i in range(raw.length()):
		var ch := raw[i]
		if ch >= "0" and ch <= "9":
			out += ch
	return out


func _clear_error_panel() -> void:
	if error_panel.visible:
		error_panel.visible = false
		error_label.text = ""


func _show_validation_error(message: String, target_field: LineEdit) -> void:
	error_label.text = message
	error_panel.visible = true
	if target_field and is_instance_valid(target_field):
		target_field.grab_focus()


func _on_login_pressed() -> void:
	if AuthManager.is_authenticating:
		return

	var email := email_input.text.strip_edges()
	var code := login_code_input.text.strip_edges()

	var email_err := AuthManager.validate_email_address(email)
	if not email_err.is_empty():
		_show_validation_error(email_err, email_input)
		return

	var code_err := AuthManager.validate_login_code(code)
	if not code_err.is_empty():
		_show_validation_error(code_err, login_code_input)
		return

	AuthManager.login_with_email_code_async(email, code)


func _on_auth_login_started() -> void:
	_clear_error_panel()
	login_btn.disabled = true
	login_btn.text = "AUTHENTICATING..."
	email_input.editable = false
	login_code_input.editable = false
	toggle_code_btn.disabled = true


func _on_auth_login_succeeded(_user_data: Dictionary) -> void:
	login_btn.text = "SUCCESS"
	SceneManager.goto_welcome()


func _on_auth_login_failed(reason: String) -> void:
	login_btn.disabled = false
	login_btn.text = "LOG IN"
	email_input.editable = true
	login_code_input.editable = true
	toggle_code_btn.disabled = false

	error_label.text = reason
	error_panel.visible = true

	if email_input.text.strip_edges().is_empty():
		email_input.grab_focus()
	else:
		login_code_input.grab_focus()


func _on_toggle_demo_panel_pressed() -> void:
	if not demo_panel or not demo_toggle_btn:
		return
	demo_panel.visible = not demo_panel.visible
	demo_toggle_btn.text = "HIDE DEMO LOGIN" if demo_panel.visible else "SHOW DEMO LOGIN"


func _populate_demo_credentials() -> void:
	_featured_demo = AuthManager.get_featured_demo_account()
	var has_demo := not _featured_demo.is_empty()

	if demo_toggle_btn:
		demo_toggle_btn.visible = has_demo
		demo_toggle_btn.text = "SHOW DEMO LOGIN"
	if demo_panel:
		demo_panel.visible = false
	if demo_email_value:
		demo_email_value.text = str(_featured_demo.get("email", ""))
	if demo_code_value:
		demo_code_value.text = str(_featured_demo.get("login_code", ""))
	if copy_demo_email_btn:
		copy_demo_email_btn.text = "COPY"
	if copy_demo_code_btn:
		copy_demo_code_btn.text = "COPY"


func _on_copy_demo_email_pressed() -> void:
	var val := str(_featured_demo.get("email", ""))
	if val.is_empty():
		return
	_copy_to_clipboard(val, copy_demo_email_btn)


func _on_copy_demo_code_pressed() -> void:
	var val := str(_featured_demo.get("login_code", ""))
	if val.is_empty():
		return
	_copy_to_clipboard(val, copy_demo_code_btn)


func _copy_to_clipboard(value: String, btn: Button) -> void:
	DisplayServer.clipboard_set(value)
	if not btn:
		return
	btn.text = "COPIED"
	await get_tree().create_timer(1.4).timeout
	if is_instance_valid(btn):
		btn.text = "COPY"
