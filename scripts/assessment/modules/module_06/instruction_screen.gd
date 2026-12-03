# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/modules/module_06/instruction_screen.gd
# Description: Instruction Screen Controller for Module 06: Multiple Object Tracking
# ==============================================================================
extends Control

@onready var home_btn: Button = %HomeBtn
@onready var exit_btn: Button = %ExitBtn
@onready var back_btn: Button = %BackBtn
@onready var start_btn: Button = %StartBtn

var _is_navigating: bool = false


func _ready() -> void:
	# Set active module index in AssessmentManager without resetting timer or results
	AssessmentManager.set_current_module(5) # Module 6 (0-indexed: 5)
	_connect_signals()
	if start_btn:
		start_btn.grab_focus()


func _connect_signals() -> void:
	if home_btn:
		home_btn.pressed.connect(_on_home_pressed)
	if exit_btn:
		exit_btn.pressed.connect(_on_exit_pressed)
	if back_btn:
		back_btn.pressed.connect(_on_back_pressed)
	if start_btn:
		start_btn.pressed.connect(_on_start_pressed)


func _on_home_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	SceneManager.goto_assessment_intro()


func _on_exit_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	SceneManager.goto_welcome()


func _on_back_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	if back_btn:
		back_btn.disabled = true
	# Return to Module 5 gameplay screen while preserving session data
	SceneManager.goto_module_5_game()


func _on_start_pressed() -> void:
	if _is_navigating:
		return

	_is_navigating = true
	start_btn.disabled = true
	start_btn.text = "STARTING..."

	# Ensure timer is active without resetting
	if not AssessmentManager.is_timer_active():
		AssessmentManager.start_assessment_timer()

	# Transition to Module 6 gameplay
	SceneManager.goto_module_6_game()

