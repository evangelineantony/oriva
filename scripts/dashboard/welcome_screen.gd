# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/dashboard/welcome_screen.gd
# Description: Controller for the Redesigned Senaptec-Style Welcome Screen (Step 2)
# ==============================================================================
extends Control

@onready var participant_name_label: Label = %ParticipantNameLabel
@onready var participant_detail_label: Label = %ParticipantDetailLabel
@onready var header_participant_label: Label = get_node_or_null("%HeaderParticipantLabel")
@onready var begin_assessment_btn: Button = %BeginAssessmentBtn
@onready var exit_btn: Button = %ExitBtn
@onready var user_btn: Button = %UserBtn

var _is_navigating: bool = false


func _ready() -> void:
	_populate_participant_info()
	_connect_signals()
	begin_assessment_btn.grab_focus()


func _connect_signals() -> void:
	begin_assessment_btn.pressed.connect(_on_begin_assessment_pressed)
	if exit_btn:
		exit_btn.pressed.connect(_on_exit_pressed)
	if user_btn:
		user_btn.pressed.connect(_on_exit_pressed)


func _populate_participant_info() -> void:
	var user: Dictionary = AuthManager.get_current_user()
	if user.is_empty():
		participant_name_label.text = "Candidate Unassigned"
		participant_detail_label.text = "Station 01 • Offline Local Evaluation Mode"
		if header_participant_label:
			header_participant_label.text = "Guest Candidate"
		return

	var full_name: String = str(user.get("full_name", user.get("username", "Participant")))
	var role: String = str(user.get("role", "Assessment Candidate"))
	var facility: String = str(user.get("facility", "Oryva Performance Center"))

	participant_name_label.text = full_name
	participant_detail_label.text = "%s  •  %s" % [role, facility]
	if header_participant_label:
		header_participant_label.text = full_name


func _on_begin_assessment_pressed() -> void:
	if _is_navigating:
		return

	_is_navigating = true
	begin_assessment_btn.disabled = true
	begin_assessment_btn.text = "LOADING PROFILE..."

	# Navigate to Section A of the step-by-step Athlete Demographic Profile
	SceneManager.goto_demographic_step_a()


func _on_exit_pressed() -> void:
	if _is_navigating:
		return

	_is_navigating = true
	if exit_btn:
		exit_btn.disabled = true

	AuthManager.logout()
	SceneManager.goto_login()
