# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_01_clarity_demo.gd
# Description: Phase A – Animated Demonstration for Module 1: Visual Clarity
#              Shows Landolt C appearing -> gap direction -> direction selected ->
#              smaller target size to illustrate increasing difficulty.
# ==============================================================================
extends Control

const DEMO_SEQUENCE := [
	{"orientation": "RIGHT", "diameter": 140.0, "label": "Gap faces RIGHT"},
	{"orientation": "UP", "diameter": 60.0, "label": "Smaller target  •  Gap faces UP"},
	{"orientation": "LEFT", "diameter": 19.0, "label": "Fine resolution  •  Gap faces LEFT"}
]

@onready var header_hbox: HBoxContainer = $HeaderPanel/HeaderHBox
@onready var back_btn: Button = %BackBtn
@onready var exit_btn: Button = %ExitBtn
@onready var timer_label: Label = %TimerLabel
@onready var demo_budget_label: Label = %DemoBudgetLabel
@onready var demo_landolt: LandoltSymbol = %DemoLandolt
@onready var demo_caption: Label = %DemoCaption
@onready var demo_btn_up: Button = %DemoBtnUp
@onready var demo_btn_left: Button = %DemoBtnLeft
@onready var demo_btn_right: Button = %DemoBtnRight
@onready var demo_btn_down: Button = %DemoBtnDown
@onready var continue_btn: Button = %ContinueBtn
@onready var bluetooth_btn: Button = get_node_or_null("%BluetoothBtn")
@onready var help_btn: Button = get_node_or_null("%HelpBtn")

var _demo_budget_remaining: float = Module1ClarityConfig.BUDGET_DEMO_SEC
var _step_index: int = 0
var _phase_elapsed: float = 0.0
var _is_navigating: bool = false
var _utility: ModuleUtilityControls

var _idle_btn_style: StyleBoxFlat
var _active_btn_style: StyleBoxFlat


func _ready() -> void:
	AssessmentManager.set_current_module(0)
	if header_hbox and not AppConstants.ENABLE_MODULE_TEST_MODE:
		header_hbox.offset_right = -40.0

	_build_pad_styles()
	_connect_signals()
	_utility = ModuleUtilityControls.new()
	_utility.setup(self, bluetooth_btn, help_btn, "VISUAL CLARITY HELP", "Watch which direction the gap faces, then select Continue to start practice.")
	_update_timer_display()
	_apply_demo_frame(0, false)
	continue_btn.grab_focus()


func _build_pad_styles() -> void:
	_idle_btn_style = StyleBoxFlat.new()
	_idle_btn_style.bg_color = Color(0.152941, 0.215686, 0.180392, 1)
	_idle_btn_style.border_color = Color(0.945098, 0.898039, 0.807843, 0.45)
	_idle_btn_style.set_border_width_all(1)
	_idle_btn_style.set_corner_radius_all(2)

	_active_btn_style = StyleBoxFlat.new()
	_active_btn_style.bg_color = Color(0.85098, 0.294118, 0.207843, 1) # Sriracha Red highlight
	_active_btn_style.border_color = Color(0.713725, 0.223529, 0.14902, 1)
	_active_btn_style.set_border_width_all(2)
	_active_btn_style.set_corner_radius_all(2)


func _connect_signals() -> void:
	AssessmentManager.timer_tick.connect(func(_s): _update_timer_display())
	if back_btn:
		back_btn.pressed.connect(_on_back_pressed)
	if exit_btn:
		exit_btn.pressed.connect(_on_exit_pressed)
	if continue_btn:
		continue_btn.pressed.connect(_on_continue_pressed)


func _process(delta: float) -> void:
	if _is_navigating:
		return

	_demo_budget_remaining = maxf(0.0, _demo_budget_remaining - delta)
	if demo_budget_label:
		demo_budget_label.text = "DEMO  0:%02d" % int(ceilf(_demo_budget_remaining))

	# Cycle 2.4s per demo stage (0.0-1.0s observe ring, 1.0-2.4s highlight selected button)
	_phase_elapsed += delta
	if _phase_elapsed >= 2.4:
		_phase_elapsed = 0.0
		_step_index = (_step_index + 1) % DEMO_SEQUENCE.size()
		_apply_demo_frame(_step_index, false)
	elif _phase_elapsed >= 0.95:
		_apply_demo_frame(_step_index, true)


func _apply_demo_frame(idx: int, highlight_selection: bool) -> void:
	var cfg: Dictionary = DEMO_SEQUENCE[idx]
	var orient: String = cfg["orientation"]
	var diam: float = float(cfg["diameter"])

	if demo_landolt:
		demo_landolt.symbol_diameter = diam
		demo_landolt.stroke_width = diam / 5.0
		demo_landolt.gap_size = diam / 5.0
		demo_landolt.orientation = orient
		demo_landolt.symbol_color = Color(0.945098, 0.898039, 0.807843, 1)
		demo_landolt.queue_redraw()

	if demo_caption:
		demo_caption.text = str(cfg["label"]) + ("  •  Selected!" if highlight_selection else "")

	_style_demo_btn(demo_btn_up, highlight_selection and orient == "UP")
	_style_demo_btn(demo_btn_right, highlight_selection and orient == "RIGHT")
	_style_demo_btn(demo_btn_down, highlight_selection and orient == "DOWN")
	_style_demo_btn(demo_btn_left, highlight_selection and orient == "LEFT")


func _style_demo_btn(btn: Button, active: bool) -> void:
	if not btn:
		return
	var sb := _active_btn_style if active else _idle_btn_style
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("disabled", sb)
	var col := Color(0.980392, 0.956863, 0.909804, 1) if active else Color(0.945098, 0.898039, 0.807843, 1)
	btn.add_theme_color_override("font_color", col)
	btn.add_theme_color_override("font_disabled_color", col)


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _on_back_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	SceneManager.goto_module_1_instruction()


func _on_exit_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	SceneManager.goto_welcome()


func _on_continue_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	continue_btn.disabled = true
	continue_btn.text = "LOADING PRACTICE..."
	SceneManager.goto_module_1_game()
