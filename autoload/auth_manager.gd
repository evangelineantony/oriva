# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: autoload/auth_manager.gd
# Description: Centralized Authentication Manager (Offline Demo & Future Backend)
# ==============================================================================
extends Node

signal login_started()
signal login_succeeded(user_data: Dictionary)
signal login_failed(error_message: String)
signal logged_out()
signal auth_state_changed(is_logged_in: bool)

const DEMO_CREDENTIALS_PATH := "res://data/demo_credentials.json"
const MIN_SIMULATED_DELAY := 0.45
const MAX_SIMULATED_DELAY := 0.70

var current_user: Dictionary = {}
var is_authenticated: bool = false
var is_authenticating: bool = false

var _demo_accounts: Array = []
var _security_policy: Dictionary = {}


func _ready() -> void:
	_load_credentials()


func _load_credentials() -> void:
	if not FileAccess.file_exists(DEMO_CREDENTIALS_PATH):
		push_warning("[AuthManager] Credentials file not found at '%s'. Using built-in fallbacks." % DEMO_CREDENTIALS_PATH)
		_setup_fallback_credentials()
		return

	var file := FileAccess.open(DEMO_CREDENTIALS_PATH, FileAccess.READ)
	if not file:
		push_error("[AuthManager] Failed to open credentials file: %s" % error_string(FileAccess.get_open_error()))
		_setup_fallback_credentials()
		return

	var content := file.get_as_text()
	file.close()

	var json := JSON.new()
	var parse_result := json.parse(content)
	if parse_result != OK:
		push_error("[AuthManager] JSON parse error in credentials file: %s" % json.get_error_message())
		_setup_fallback_credentials()
		return

	var data = json.data
	if typeof(data) == TYPE_DICTIONARY:
		_demo_accounts = data.get("accounts", [])
		_security_policy = data.get("security_policy", {})
		print("[AuthManager] Successfully loaded %d demo accounts from %s" % [_demo_accounts.size(), DEMO_CREDENTIALS_PATH])
	else:
		_setup_fallback_credentials()


func _setup_fallback_credentials() -> void:
	_demo_accounts = [
		{
			"username": "admin",
			"password": "oryva2026",
			"full_name": "Dr. Sarah Vance",
			"role": "Lead Administrator",
			"facility": "Oryva Human Performance Lab"
		},
		{
			"username": "clinician",
			"password": "vision123",
			"full_name": "Marcus Reid, MS, CSCS",
			"role": "Visual Performance Specialist",
			"facility": "Elite Athletics Vision Clinic"
		},
		{
			"username": "athlete",
			"password": "train4win",
			"full_name": "Jordan Cole",
			"role": "Assessment Candidate",
			"facility": "Olympic Training Center"
		},
		{
			"username": "demo",
			"password": "demo",
			"full_name": "Demo Evaluation User",
			"role": "Guest Evaluator",
			"facility": "Demonstration Station 01"
		}
	]
	_security_policy = {
		"min_password_length": 4,
		"offline_mode_allowed": true
	}


## Performs authentication asynchronously with tactile latency simulation.
func login_async(raw_username: String, raw_password: String) -> void:
	if is_authenticating:
		return

	is_authenticating = true
	login_started.emit()

	var username := raw_username.strip_edges()
	var password := raw_password.strip_edges()

	# Empty field validation
	if username.is_empty():
		await _simulate_network_delay(0.15)
		_fail_login("Please enter your operator ID or username.")
		return

	if password.is_empty():
		await _simulate_network_delay(0.15)
		_fail_login("Please enter your security passcode.")
		return

	# Simulate verification latency for touchscreen responsiveness & feedback
	var delay: float = randf_range(MIN_SIMULATED_DELAY, MAX_SIMULATED_DELAY)
	await _simulate_network_delay(delay)

	# Verify against loaded accounts (demo accounts only permitted in development/demo mode)
	var matching_user: Dictionary = {}
	for acc in _demo_accounts:
		if typeof(acc) == TYPE_DICTIONARY:
			var is_demo_acc := bool(acc.get("is_demo_account", false))
			if is_demo_acc and not is_demo_mode_enabled():
				continue
			var acc_user: String = str(acc.get("username", "")).strip_edges()
			var acc_email: String = str(acc.get("email", "")).strip_edges()
			var acc_pass: String = str(acc.get("password", ""))
			var acc_code: String = str(acc.get("login_code", "")).strip_edges()
			var id_match := (acc_user.nocasecmp_to(username) == 0) or (not acc_email.is_empty() and acc_email.nocasecmp_to(username) == 0)
			var secret_match := (not acc_pass.is_empty() and acc_pass == password) or (not acc_code.is_empty() and acc_code == password)
			if id_match and secret_match:
				matching_user = acc.duplicate()
				break

	if matching_user.is_empty():
		_fail_login("Invalid credentials. Please verify ID and passcode.")
		return

	# Success
	is_authenticating = false
	is_authenticated = true
	current_user = matching_user
	current_user["login_timestamp"] = Time.get_datetime_string_from_system()

	print("[AuthManager] Authentication successful for '%s' (%s)" % [current_user.get("username"), current_user.get("role")])
	login_succeeded.emit(current_user)
	auth_state_changed.emit(true)


func _fail_login(reason: String) -> void:
	is_authenticating = false
	is_authenticated = false
	current_user = {}
	push_warning("[AuthManager] Authentication failed: %s" % reason)
	login_failed.emit(reason)


func logout() -> void:
	if not is_authenticated:
		return

	var user_name := str(current_user.get("username", "Unknown"))
	is_authenticated = false
	is_authenticating = false
	current_user = {}

	print("[AuthManager] User '%s' logged out." % user_name)
	logged_out.emit()
	auth_state_changed.emit(false)


func get_current_user() -> Dictionary:
	return current_user.duplicate()


func get_current_session_id() -> String:
	return str(current_user.get("username", "offline_session"))


func is_logged_in() -> bool:
	return is_authenticated


## Validates standard email format for UI & authentication checks.
func validate_email_address(raw_email: String) -> String:
	var email := raw_email.strip_edges()
	if email.is_empty():
		return "Please enter your email address."
	var email_regex := RegEx.new()
	email_regex.compile("^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$")
	if email_regex.search(email) == null:
		return "Please enter a valid email address (e.g., name@domain.com)."
	return ""


## Validates that the login code consists of exactly 4 numeric digits.
func validate_login_code(raw_code: String) -> String:
	var code := raw_code.strip_edges()
	if code.is_empty():
		return "Please enter your 4-digit login code."
	var code_regex := RegEx.new()
	code_regex.compile("^\\d{4}$")
	if code_regex.search(code) == null:
		return "Login code must be exactly 4 numeric digits (0-9)."
	return ""


## Authenticates via Email Address + 4-Digit Login Code through the active provider.
func login_with_email_code_async(raw_email: String, raw_code: String) -> void:
	if is_authenticating:
		return

	is_authenticating = true
	login_started.emit()

	var email := raw_email.strip_edges()
	var code := raw_code.strip_edges()

	var email_err := validate_email_address(email)
	if not email_err.is_empty():
		await _simulate_network_delay(0.15)
		_fail_login(email_err)
		return

	var code_err := validate_login_code(code)
	if not code_err.is_empty():
		await _simulate_network_delay(0.15)
		_fail_login(code_err)
		return

	var delay: float = randf_range(MIN_SIMULATED_DELAY, MAX_SIMULATED_DELAY)
	await _simulate_network_delay(delay)

	var matching_user: Dictionary = {}
	for acc in _demo_accounts:
		if typeof(acc) == TYPE_DICTIONARY:
			var is_demo_acc := bool(acc.get("is_demo_account", false))
			if is_demo_acc and not is_demo_mode_enabled():
				continue
			var acc_email: String = str(acc.get("email", "")).strip_edges()
			var acc_code: String = str(acc.get("login_code", "")).strip_edges()
			if not acc_email.is_empty() and acc_email.nocasecmp_to(email) == 0 and acc_code == code:
				matching_user = acc.duplicate()
				break

	if matching_user.is_empty():
		_fail_login("Invalid email address or 4-digit login code.")
		return

	is_authenticating = false
	is_authenticated = true
	current_user = matching_user
	current_user["login_timestamp"] = Time.get_datetime_string_from_system()

	print("[AuthManager] Authentication successful for '%s' (%s)" % [current_user.get("email", current_user.get("username")), current_user.get("role")])
	login_succeeded.emit(current_user)
	auth_state_changed.emit(true)


func is_demo_mode_enabled() -> bool:
	return (OS.is_debug_build() or AppConstants.ENABLE_MODULE_TEST_MODE) and bool(_security_policy.get("demo_mode_enabled", false))


func get_featured_demo_account() -> Dictionary:
	if not is_demo_mode_enabled():
		return {}
	for acc in _demo_accounts:
		if typeof(acc) == TYPE_DICTIONARY and bool(acc.get("is_demo_account", false)):
			return {
				"email": str(acc.get("email", "")),
				"login_code": str(acc.get("login_code", ""))
			}
	return {}


func get_demo_accounts() -> Array:
	return _demo_accounts.duplicate()


func _simulate_network_delay(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

