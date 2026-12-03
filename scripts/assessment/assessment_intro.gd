# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/assessment_intro.gd
# Description: Controller for the Assessment Introduction & Briefing Screen (Step 3)
# ==============================================================================
extends Control

@onready var home_btn: Button = %HomeBtn
@onready var exit_btn: Button = %ExitBtn
@onready var back_btn: Button = %BackBtn
@onready var start_assessment_btn: Button = %StartAssessmentBtn

var _is_navigating: bool = false


func _ready() -> void:
	_connect_signals()
	# Verify that the 25-minute timer is NOT running on the intro screen
	if AssessmentManager.is_timer_active():
		AssessmentManager.pause_assessment_timer()

	start_assessment_btn.grab_focus()


func _connect_signals() -> void:
	if home_btn:
		home_btn.pressed.connect(_on_back_pressed)
	if exit_btn:
		exit_btn.pressed.connect(_on_back_pressed)
	if back_btn:
		back_btn.pressed.connect(_on_back_pressed)
	if start_assessment_btn:
		start_assessment_btn.pressed.connect(_on_start_assessment_pressed)


func _on_back_pressed() -> void:
	if _is_navigating:
		return

	_is_navigating = true
	if back_btn:
		back_btn.disabled = true
	# Return to Welcome Screen while strictly preserving session authentication
	SceneManager.goto_welcome()


func _on_start_assessment_pressed() -> void:
	if _is_navigating:
		return

	_is_navigating = true
	start_assessment_btn.disabled = true
	start_assessment_btn.text = "PREPARING MODULE 1..."

	# Note: As per Rule 8, do NOT start the 25-minute timer here.
	# The persistent timer starts only when the participant actually initiates gameplay in Module 1.
	SceneManager.goto_module_1_instruction()
