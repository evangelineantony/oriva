# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/modules/module_05_span_demo.gd
# Description: Phase 1 - Animated Demonstration for Module 5: Perception Span
#              Illustrates both standard (3x3) and expanded (5x5) grids scaling
#              up to 9x9 (81 positions) with Present -> Retention -> Recall.
# ==============================================================================
extends Control

const BUDGET_DEMO_SEC := 20.0

enum DemoSubStage {
	PRESENT,
	RETENTION,
	RECALL_PREVIEW,
	SUBMIT_PREVIEW
}

@onready var header_hbox: HBoxContainer = $HeaderPanel/HeaderHBox
@onready var back_btn: Button = %BackBtn
@onready var demo_budget_label: Label = %DemoBudgetLabel
@onready var timer_label: Label = %TimerLabel
@onready var bluetooth_btn: Button = get_node_or_null("%BluetoothBtn")
@onready var help_btn: Button = get_node_or_null("%HelpBtn")
@onready var demo_grid: GridContainer = %DemoMatrixGrid
@onready var demo_submit_preview: Label = %DemoSubmitPreview
@onready var demo_caption: Label = %DemoCaption
@onready var continue_btn: Button = %ContinueBtn

var _cells: Array[PanelContainer] = []
var _cell_dots: Array[ColorRect] = []
var _demo_budget: float = BUDGET_DEMO_SEC
var _elapsed: float = 0.0
var _current_demo_dim: int = 3
var _demo_targets: Array[int] = [1, 3, 8]
var _is_navigating: bool = false
var _utility: ModuleUtilityControls

var _style_empty: StyleBoxFlat
var _style_flash: StyleBoxFlat
var _style_recalled: StyleBoxFlat


func _ready() -> void:
	AssessmentManager.set_current_module(4)
	if header_hbox and not AppConstants.ENABLE_MODULE_TEST_MODE:
		header_hbox.offset_right = -40.0

	_build_styles()
	_rebuild_demo_grid(3)
	_connect_signals()
	_update_timer_display()
	_render_stage(DemoSubStage.PRESENT)

	_utility = ModuleUtilityControls.new()
	_utility.setup(
		self,
		bluetooth_btn,
		help_btn,
		"PERCEPTION SPAN HELP",
		"As your recall accuracy improves, the spatial grid expands progressively from 3x3 (9 positions) up to 9x9 (81 positions). Press Continue for 3 unscored practice trials."
	)
	if continue_btn:
		continue_btn.grab_focus()


func _build_styles() -> void:
	_style_empty = StyleBoxFlat.new()
	_style_empty.bg_color = Color(0.152941, 0.215686, 0.180392, 1)
	_style_empty.border_width_left = 1
	_style_empty.border_width_top = 1
	_style_empty.border_width_right = 1
	_style_empty.border_width_bottom = 1
	_style_empty.border_color = Color(0.945098, 0.898039, 0.807843, 0.24)
	_style_empty.set_corner_radius_all(3)

	_style_flash = StyleBoxFlat.new()
	_style_flash.bg_color = Color(0.945098, 0.898039, 0.807843, 1)
	_style_flash.border_width_left = 2
	_style_flash.border_width_top = 2
	_style_flash.border_width_right = 2
	_style_flash.border_width_bottom = 2
	_style_flash.border_color = Color(0.85098, 0.294118, 0.207843, 1)
	_style_flash.set_corner_radius_all(3)

	_style_recalled = StyleBoxFlat.new()
	_style_recalled.bg_color = Color(0.85098, 0.294118, 0.207843, 1)
	_style_recalled.border_width_left = 2
	_style_recalled.border_width_top = 2
	_style_recalled.border_width_right = 2
	_style_recalled.border_width_bottom = 2
	_style_recalled.border_color = Color(0.945098, 0.898039, 0.807843, 1)
	_style_recalled.set_corner_radius_all(3)


func _rebuild_demo_grid(dim: int) -> void:
	_current_demo_dim = dim
	var targets_raw: Array = [1, 3, 8] if dim == 3 else [1, 8, 12, 16, 22]
	_demo_targets.assign(targets_raw)

	for c in demo_grid.get_children():
		c.queue_free()
	_cells.clear()
	_cell_dots.clear()

	demo_grid.columns = dim
	var cell_px := 78 if dim == 3 else 48
	var sep := 12 if dim == 3 else 6
	var dot_px := 18 if dim == 3 else 12
	demo_grid.add_theme_constant_override("h_separation", sep)
	demo_grid.add_theme_constant_override("v_separation", sep)

	for i in range(dim * dim):
		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(cell_px, cell_px)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_theme_stylebox_override("panel", _style_empty)
		var center := CenterContainer.new()
		center.set_anchors_preset(Control.PRESET_FULL_RECT)
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(dot_px, dot_px)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.visible = false
		center.add_child(dot)
		cell.add_child(center)
		demo_grid.add_child(cell)
		_cells.append(cell)
		_cell_dots.append(dot)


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
	var cycle_idx := int(_elapsed / 4.2) % 2
	var desired_dim := 3 if cycle_idx == 0 else 5
	if desired_dim != _current_demo_dim:
		_rebuild_demo_grid(desired_dim)

	var cycle_t := fmod(_elapsed, 4.2)
	if cycle_t < 1.3:
		_render_stage(DemoSubStage.PRESENT)
	elif cycle_t < 1.9:
		_render_stage(DemoSubStage.RETENTION)
	elif cycle_t < 3.2:
		_render_stage(DemoSubStage.RECALL_PREVIEW)
	else:
		_render_stage(DemoSubStage.SUBMIT_PREVIEW)


func _render_stage(stage: DemoSubStage) -> void:
	for i in range(_cells.size()):
		var is_target := i in _demo_targets
		match stage:
			DemoSubStage.PRESENT:
				_cells[i].add_theme_stylebox_override("panel", _style_flash if is_target else _style_empty)
				_cell_dots[i].visible = is_target
				_cell_dots[i].color = Color(0.85098, 0.294118, 0.207843, 1)
			DemoSubStage.RETENTION:
				_cells[i].add_theme_stylebox_override("panel", _style_empty)
				_cell_dots[i].visible = false
			DemoSubStage.RECALL_PREVIEW, DemoSubStage.SUBMIT_PREVIEW:
				_cells[i].add_theme_stylebox_override("panel", _style_recalled if is_target else _style_empty)
				_cell_dots[i].visible = is_target
				_cell_dots[i].color = Color(0.945098, 0.898039, 0.807843, 1)

	if demo_submit_preview:
		if stage == DemoSubStage.SUBMIT_PREVIEW:
			demo_submit_preview.text = "SUBMIT  ✓"
			demo_submit_preview.add_theme_color_override("font_color", Color(0.96, 0.49, 0.4, 1))
		else:
			demo_submit_preview.text = "SUBMIT"
			demo_submit_preview.add_theme_color_override("font_color", Color(0.945098, 0.898039, 0.807843, 0.65))

	if demo_caption:
		var grid_lbl := "3x3 (Level 1)" if _current_demo_dim == 3 else "5x5 Expanding Grid (Up to 9x9)"
		match stage:
			DemoSubStage.PRESENT:
				demo_caption.text = "%s — 1. Observe Cream positions" % grid_lbl
			DemoSubStage.RETENTION:
				demo_caption.text = "%s — 2. Hold through 0.4s blank retention" % grid_lbl
			DemoSubStage.RECALL_PREVIEW:
				demo_caption.text = "%s — 3. Tap remembered positions" % grid_lbl
			DemoSubStage.SUBMIT_PREVIEW:
				demo_caption.text = "%s — 4. Submit (accurate trials expand grid)" % grid_lbl


func _update_timer_display() -> void:
	if timer_label:
		timer_label.text = AssessmentManager.get_time_remaining_formatted()


func _on_back_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	SceneManager.goto_module_5_instruction()


func _on_continue_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	if continue_btn:
		continue_btn.disabled = true
	SceneManager.goto_module_5_game()
