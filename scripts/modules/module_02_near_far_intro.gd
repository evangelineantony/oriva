# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_02_near_far_intro.gd
# Description: Instruction Screen Controller for Module 02: Near-Far Quickness
# ==============================================================================
extends Control

@onready var home_btn: Button = %HomeBtn
@onready var exit_btn: Button = %ExitBtn
@onready var back_btn: Button = %BackBtn
@onready var start_btn: Button = %StartBtn

var _is_navigating: bool = false


func _ready() -> void:
	# Set module index to Module 2 (0-indexed: 1) without resetting the timer or existing results
	AssessmentManager.set_current_module(1)
	_connect_signals()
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
	# Returns to the previous completed module scene while preserving all session results
	SceneManager.change_scene("res://scenes/modules/module_01_contrast_game.tscn")


func _on_start_pressed() -> void:
	if _is_navigating:
		return

	_is_navigating = true
	start_btn.disabled = true
	start_btn.text = "STARTING..."

	# Ensure timer is running for active assessment session without resetting existing time
	if not AssessmentManager.is_timer_active():
		AssessmentManager.start_assessment_timer()

	# Transition to Module 2 gameplay scene
	SceneManager.goto_module_2_game()

