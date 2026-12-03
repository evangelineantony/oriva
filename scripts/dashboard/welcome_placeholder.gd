# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/dashboard/welcome_placeholder.gd
# Description: Controller for the Post-Login Welcome Dashboard Placeholder
# ==============================================================================
extends Control

@onready var welcome_title: Label = %WelcomeTitle
@onready var welcome_subtitle: Label = %WelcomeSubtitle
@onready var user_info_label: Label = %UserInfoLabel
@onready var facility_label: Label = %FacilityLabel
@onready var logout_btn: Button = %LogoutBtn


func _ready() -> void:
	_display_session_info()
	logout_btn.pressed.connect(_on_logout_pressed)


func _display_session_info() -> void:
	var user: Dictionary = AuthManager.get_current_user()
	if user.is_empty():
		user_info_label.text = "Session: Anonymous Candidate"
		facility_label.text = "Facility: Default Offline Terminal"
		return

	var full_name: String = user.get("full_name", user.get("username", "Operator"))
	var role: String = user.get("role", "Authorized User")
	var facility: String = user.get("facility", "Oryva Performance Station")

	user_info_label.text = "%s  •  %s" % [full_name, role]
	facility_label.text = "%s  •  Station 01 (Online)" % facility


func _on_logout_pressed() -> void:
	logout_btn.disabled = true
	logout_btn.text = "LOGGING OUT..."
	AuthManager.logout()
	SceneManager.goto_login()

