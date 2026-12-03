# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_07_rt_demo.gd
# Description: Phase 1 - Animated Demonstration for Module 7: Reaction Time
# ==============================================================================
extends Control

const BUDGET_DEMO_SEC := 20.0

@onready var header_hbox: HBoxContainer = $HeaderPanel/HeaderHBox
@onready var back_btn: Button = %BackBtn
@onready var demo_budget_label: Label = %DemoBudgetLabel
@onready var timer_label: Label = %TimerLabel
@onready var bluetooth_btn: Button = get_node_or_null("%BluetoothBtn")
@onready var help_btn: Button = get_node_or_null("%HelpBtn")
@onready var left_ring: OrivaRtRing = %DemoLeftRing
@onready var right_ring: OrivaRtRing = %DemoRightRing
@onready var demo_caption: Label = %DemoCaption
@onready var continue_btn: Button = %ContinueBtn

var _demo_budget: float = BUDGET_DEMO_SEC
var _elapsed: float = 0.0
var _is_navigating: bool = false
var _utility: ModuleUtilityControls


func _ready() -> void:
	AssessmentManager.set_current_module(6)
	if header_hbox and not AppConstants.ENABLE_MODULE_TEST_MODE:
		header_hbox.offset_right = -40.0

	left_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_connect_signals()
	_update_timer_display()

	_utility = ModuleUtilityControls.new()
	_utility.setup(
		self,
		bluetooth_btn,
		help_btn,
		"REACTION TIME HELP",
		"1) Touch and hold one ring until armed. 2) Wait steadily until the other ring flashes RED. 3) Lift your finger and tap the red ring as quickly as possible."
	)
	if continue_btn:
		continue_btn.grab_focus()


func _connect_signals() -> void:
	AssessmentManager.timer_tick.connect(func(_s): _update_timer_display())
	if back_btn:
		back_btn.pressed.connect(_on_back_pressed)
	if continue_btn:
		continue_btn.pressed.connect(_on_continue_pressed)


func _process(delta: float) -> void:
	if _is_navigating:
		return
	_demo_budget = maxf(0.0, _demo_budget - delta)
	if demo_budget_label:
		demo_budget_label.text = "0:%02d" % int(ceilf(_demo_budget))

	_elapsed += delta
	var t := fmod(_elapsed, 4.6)
	if t < 1.2:
		left_ring.set_ring_state(OrivaRtRing.RingState.HOLDING, "HOLD RING")
		right_ring.set_ring_state(OrivaRtRing.RingState.IDLE, "TARGET RING")
		if demo_caption:
			demo_caption.text = "1. HOLD — Touch & hold one response ring to arm trial"
	elif t < 2.3:
		left_ring.set_ring_state(OrivaRtRing.RingState.HOLDING, "HOLD RING")
		right_ring.set_ring_state(OrivaRtRing.RingState.STIMULUS_RED, "TARGET RING")
		if demo_caption:
			demo_caption.text = "2. STIMULUS — Opposite ring flashes Sriracha Red after random wait"
	elif t < 3.6:
		left_ring.set_ring_state(OrivaRtRing.RingState.IDLE, "HOLD RING")
		right_ring.set_ring_state(OrivaRtRing.RingState.FEEDBACK_HIT, "TARGET RING")
		if demo_caption:
			demo_caption.text = "3. LIFT & REPLACE — Lift finger and tap the red ring immediately"
	else:
		left_ring.set_ring_state(OrivaRtRing.RingState.IDLE, "LEFT RING")
		right_ring.set_ring_state(OrivaRtRing.RingState.IDLE, "RIGHT RING")
		if demo_caption:
			demo_caption.text = "4. READY — 3 unscored practice trials, then 3 formal timed trials"


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _on_back_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	SceneManager.goto_module_7_instruction()


func _on_continue_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	if continue_btn:
		continue_btn.disabled = true
	SceneManager.goto_module_7_game()
