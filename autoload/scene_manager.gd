# ==============================================================================
# ORYVA - VISUAL PERFORMANCE SYSTEM
# File: autoload/scene_manager.gd
# Description: Centralized Scene & Transition Manager for Touchscreen Display
# ==============================================================================
extends CanvasLayer

signal transition_started()
signal transition_completed()

const LOGIN_SCENE_PATH := "res://scenes/authentication/login_screen.tscn"
const WELCOME_SCENE_PATH := "res://scenes/dashboard/welcome_screen.tscn"
const DEMOGRAPHIC_STEP_A_PATH := "res://scenes/assessment/demographic_step_a.tscn"
const DEMOGRAPHIC_STEP_B_PATH := "res://scenes/assessment/demographic_step_b.tscn"
const DEMOGRAPHIC_STEP_C_PATH := "res://scenes/assessment/demographic_step_c.tscn"
const DEMOGRAPHIC_STEP_D_PATH := "res://scenes/assessment/demographic_step_d.tscn"
const DEMOGRAPHIC_PROFILE_PATH := DEMOGRAPHIC_STEP_A_PATH
const ASSESSMENT_INTRO_PATH := "res://scenes/assessment/assessment_intro.tscn"
const MODULE_1_INSTRUCTION_PATH := "res://scenes/modules/module_01_contrast_intro.tscn"
const MODULE_1_DEMO_PATH := "res://scenes/modules/module_01_clarity_demo.tscn"
const MODULE_1_GAME_PATH := "res://scenes/modules/module_01_clarity_game.tscn"
const MODULE_1_RESULTS_PATH := "res://scenes/modules/module_01_clarity_results.tscn"
const MODULE_2_INSTRUCTION_PATH := "res://scenes/modules/module_02_contrast_intro.tscn"
const MODULE_2_DEMO_PATH := "res://scenes/modules/module_02_contrast_demo.tscn"
const MODULE_2_GAMEPLAY_PATH := "res://scenes/modules/module_02_contrast_game.tscn"
const MODULE_2_RESULTS_PATH := "res://scenes/modules/module_02_contrast_results.tscn"
const MODULE_3_INSTRUCTION_PATH := "res://scenes/modules/module_03_depth_intro.tscn"
const MODULE_3_DEMO_PATH := "res://scenes/modules/module_03_depth_demo.tscn"
const MODULE_3_GAMEPLAY_PATH := "res://scenes/modules/module_03_depth_game.tscn"
const MODULE_3_RESULTS_PATH := "res://scenes/modules/module_03_depth_results.tscn"
const MODULE_4_INSTRUCTION_PATH := "res://scenes/modules/module_04_depth_intro.tscn"
const MODULE_4_DEMO_PATH := "res://scenes/modules/module_04_depth_demo.tscn"
const MODULE_4_GAMEPLAY_PATH := "res://scenes/modules/module_04_depth_game.tscn"
const MODULE_4_RESULTS_PATH := "res://scenes/modules/module_04_depth_results.tscn"
const MODULE_5_INSTRUCTION_PATH := "res://scenes/modules/module_05_span_intro.tscn"
const MODULE_5_DEMO_PATH := "res://scenes/modules/module_05_span_demo.tscn"
const MODULE_5_GAMEPLAY_PATH := "res://scenes/modules/module_05_span_game.tscn"
const MODULE_5_RESULTS_PATH := "res://scenes/modules/module_05_span_results.tscn"
const MODULE_6_INSTRUCTION_PATH := "res://scenes/modules/module_06_mot_intro.tscn"
const MODULE_6_DEMO_PATH := "res://scenes/modules/module_06_mot_demo.tscn"
const MODULE_6_GAMEPLAY_PATH := "res://scenes/modules/module_06_mot_game.tscn"
const MODULE_6_RESULTS_PATH := "res://scenes/modules/module_06_mot_results.tscn"
const MODULE_7_INSTRUCTION_PATH := "res://scenes/modules/module_07_rt_intro.tscn"
const MODULE_7_DEMO_PATH := "res://scenes/modules/module_07_rt_demo.tscn"
const MODULE_7_GAMEPLAY_PATH := "res://scenes/modules/module_07_rt_game.tscn"
const MODULE_7_RESULTS_PATH := "res://scenes/modules/module_07_rt_results.tscn"
const MODULE_8_INSTRUCTION_PATH := "res://scenes/assessment/modules/module_08/instruction_screen.tscn"
const MODULE_8_GAMEPLAY_PATH := "res://scenes/assessment/modules/module_08/gameplay.tscn"
const MODULE_9_INSTRUCTION_PATH := "res://scenes/assessment/modules/module_09/instruction_screen.tscn"
const MODULE_9_GAMEPLAY_PATH := "res://scenes/assessment/modules/module_09/gameplay.tscn"
const MODULE_9_PATH := "res://scenes/assessment/modules/module_09/instruction_screen.tscn"
const MODULE_10_INSTRUCTION_PATH := "res://scenes/assessment/modules/module_10/instruction_screen.tscn"
const MODULE_10_GAMEPLAY_PATH := "res://scenes/assessment/modules/module_10/gameplay.tscn"
const MODULE_10_PATH := "res://scenes/assessment/modules/module_10/instruction_screen.tscn"
const ASSESSMENT_RESULTS_PATH := "res://scenes/assessment/assessment_results.tscn"
const TRANSITION_DURATION := 0.25

var _fade_overlay: ColorRect
var _is_transitioning: bool = false

# Developer Test Mode Switcher UI
var _test_switcher_layer: CanvasLayer
var _test_mode_pill_btn: Button
var _test_switcher_modal: Control


func _ready() -> void:
	layer = 100 # Always on top of normal scenes
	_setup_fade_overlay()
	_setup_test_mode_ui()


func _setup_fade_overlay() -> void:
	_fade_overlay = ColorRect.new()
	_fade_overlay.name = "FadeOverlay"
	_fade_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_overlay.color = Color(0.141176, 0.196078, 0.164706, 0.0) # Deep Juniper Velvet
	_fade_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade_overlay)


func _unhandled_input(event: InputEvent) -> void:
	# F11 or Alt+Enter toggles fullscreen for convenience on test devices
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		if event.keycode == KEY_F11:
			toggle_fullscreen()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ENTER and event.alt_pressed:
			toggle_fullscreen()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_F10 and AppConstants.ENABLE_MODULE_TEST_MODE:
			toggle_module_switcher()
			get_viewport().set_input_as_handled()


func toggle_fullscreen() -> void:
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func goto_login() -> void:
	change_scene(LOGIN_SCENE_PATH)


func goto_welcome() -> void:
	change_scene(WELCOME_SCENE_PATH)


func goto_demographic_profile() -> void:
	goto_demographic_step_a()


func goto_demographic_step_a() -> void:
	change_scene(DEMOGRAPHIC_STEP_A_PATH)


func goto_demographic_step_b() -> void:
	change_scene(DEMOGRAPHIC_STEP_B_PATH)


func goto_demographic_step_c() -> void:
	change_scene(DEMOGRAPHIC_STEP_C_PATH)


func goto_demographic_step_d() -> void:
	change_scene(DEMOGRAPHIC_STEP_D_PATH)


func goto_assessment_intro() -> void:
	change_scene(ASSESSMENT_INTRO_PATH)


func goto_module_1_instruction() -> void:
	change_scene(MODULE_1_INSTRUCTION_PATH)


func goto_module_1_demo() -> void:
	change_scene(MODULE_1_DEMO_PATH)


func goto_module_1_game() -> void:
	change_scene(MODULE_1_GAME_PATH)


func goto_module_1_results() -> void:
	change_scene(MODULE_1_RESULTS_PATH)


func goto_module_2_instruction() -> void:
	change_scene(MODULE_2_INSTRUCTION_PATH)


func goto_module_2_demo() -> void:
	change_scene(MODULE_2_DEMO_PATH)


func goto_module_2_game() -> void:
	change_scene(MODULE_2_GAMEPLAY_PATH)


func goto_module_2_results() -> void:
	change_scene(MODULE_2_RESULTS_PATH)


func goto_module_3_instruction() -> void:
	change_scene(MODULE_3_INSTRUCTION_PATH)


func goto_module_3_demo() -> void:
	change_scene(MODULE_3_DEMO_PATH)


func goto_module_3_game() -> void:
	change_scene(MODULE_3_GAMEPLAY_PATH)


func goto_module_3_results() -> void:
	change_scene(MODULE_3_RESULTS_PATH)


func goto_module_3() -> void:
	goto_module_3_instruction()


func goto_module_4_instruction() -> void:
	change_scene(MODULE_4_INSTRUCTION_PATH)


func goto_module_4_demo() -> void:
	change_scene(MODULE_4_DEMO_PATH)


func goto_module_4_game() -> void:
	change_scene(MODULE_4_GAMEPLAY_PATH)


func goto_module_4_results() -> void:
	change_scene(MODULE_4_RESULTS_PATH)


func goto_module_4() -> void:
	goto_module_4_instruction()


func goto_module_5_instruction() -> void:
	change_scene(MODULE_5_INSTRUCTION_PATH)


func goto_module_5_demo() -> void:
	change_scene(MODULE_5_DEMO_PATH)


func goto_module_5_game() -> void:
	change_scene(MODULE_5_GAMEPLAY_PATH)


func goto_module_5_results() -> void:
	change_scene(MODULE_5_RESULTS_PATH)


func goto_module_5() -> void:
	goto_module_5_instruction()


func goto_module_6_instruction() -> void:
	change_scene(MODULE_6_INSTRUCTION_PATH)


func goto_module_6_demo() -> void:
	change_scene(MODULE_6_DEMO_PATH)


func goto_module_6_game() -> void:
	change_scene(MODULE_6_GAMEPLAY_PATH)


func goto_module_6_results() -> void:
	change_scene(MODULE_6_RESULTS_PATH)


func goto_module_6() -> void:
	goto_module_6_instruction()


func goto_module_7_instruction() -> void:
	change_scene(MODULE_7_INSTRUCTION_PATH)


func goto_module_7_demo() -> void:
	change_scene(MODULE_7_DEMO_PATH)


func goto_module_7_game() -> void:
	change_scene(MODULE_7_GAMEPLAY_PATH)


func goto_module_7_results() -> void:
	change_scene(MODULE_7_RESULTS_PATH)


func goto_module_7() -> void:
	goto_module_7_instruction()


func goto_module_8_instruction() -> void:
	change_scene(MODULE_8_INSTRUCTION_PATH)


func goto_module_8_game() -> void:
	change_scene(MODULE_8_GAMEPLAY_PATH)


func goto_module_8() -> void:
	goto_module_8_instruction()


func goto_module_9_instruction() -> void:
	change_scene(MODULE_9_INSTRUCTION_PATH)


func goto_module_9_game() -> void:
	change_scene(MODULE_9_GAMEPLAY_PATH)


func goto_module_9() -> void:
	goto_module_9_instruction()


func goto_module_10_instruction() -> void:
	change_scene(MODULE_10_INSTRUCTION_PATH)


func goto_module_10_game() -> void:
	change_scene(MODULE_10_GAMEPLAY_PATH)


func goto_module_10() -> void:
	goto_module_10_instruction()


func goto_assessment_results() -> void:
	change_scene(ASSESSMENT_RESULTS_PATH)


func change_scene(target_path: String) -> void:
	if _is_transitioning:
		return

	if not ResourceLoader.exists(target_path):
		push_error("[SceneManager] Target scene does not exist: %s" % target_path)
		return

	_is_transitioning = true
	transition_started.emit()
	_fade_overlay.mouse_filter = Control.MOUSE_FILTER_STOP

	# Fade to dark
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(_fade_overlay, "color:a", 1.0, TRANSITION_DURATION)
	await tween.finished

	# Change scene
	var err := get_tree().change_scene_to_file(target_path)
	if err != OK:
		push_error("[SceneManager] Failed to load scene: %s (Error: %d)" % [target_path, err])
		_is_transitioning = false
		_fade_overlay.color.a = 0.0
		_fade_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return

	# Fade in new scene
	var tween_in := create_tween()
	tween_in.set_trans(Tween.TRANS_QUAD)
	tween_in.set_ease(Tween.EASE_IN)
	tween_in.tween_property(_fade_overlay, "color:a", 0.0, TRANSITION_DURATION)
	await tween_in.finished

	_fade_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_is_transitioning = false
	transition_completed.emit()


# ==============================================================================
# DEVELOPER / TEST MODE SWITCHER IMPLEMENTATION
# ==============================================================================

func _setup_test_mode_ui() -> void:
	if not AppConstants.ENABLE_MODULE_TEST_MODE:
		return

	_test_switcher_layer = CanvasLayer.new()
	_test_switcher_layer.layer = 150 # Above normal fade overlays
	add_child(_test_switcher_layer)

	# Floating Pill Button
	_test_mode_pill_btn = Button.new()
	_test_mode_pill_btn.name = "TestModePillBtn"
	_test_mode_pill_btn.text = "🧪 SWITCH MODULE"
	_test_mode_pill_btn.focus_mode = Control.FOCUS_NONE
	_test_mode_pill_btn.anchors_preset = Control.PRESET_TOP_RIGHT
	_test_mode_pill_btn.anchor_left = 1.0
	_test_mode_pill_btn.anchor_right = 1.0
	_test_mode_pill_btn.offset_left = -220.0
	_test_mode_pill_btn.offset_top = 14.0
	_test_mode_pill_btn.offset_right = -40.0
	_test_mode_pill_btn.offset_bottom = 50.0

	var pill_style := StyleBoxFlat.new()
	pill_style.bg_color = Color(0.152941, 0.215686, 0.180392, 0.96) # Juniper Velvet well
	pill_style.border_color = Color(0.945098, 0.898039, 0.807843, 0.45) # Cream 45%
	pill_style.set_border_width_all(1)
	pill_style.set_corner_radius_all(2)
	pill_style.content_margin_left = 14
	pill_style.content_margin_right = 14
	pill_style.content_margin_top = 6
	pill_style.content_margin_bottom = 6

	var pill_hover := StyleBoxFlat.new()
	pill_hover.bg_color = Color(0.247059, 0.333333, 0.286275, 1.0)
	pill_hover.border_color = Color(0.85098, 0.294118, 0.207843, 1.0) # Sriracha Red #D94B35
	pill_hover.set_border_width_all(1)
	pill_hover.set_corner_radius_all(2)
	pill_hover.content_margin_left = 14
	pill_hover.content_margin_right = 14
	pill_hover.content_margin_top = 6
	pill_hover.content_margin_bottom = 6

	_test_mode_pill_btn.add_theme_stylebox_override("normal", pill_style)
	_test_mode_pill_btn.add_theme_stylebox_override("hover", pill_hover)
	_test_mode_pill_btn.add_theme_stylebox_override("pressed", pill_hover)
	_test_mode_pill_btn.add_theme_color_override("font_color", Color(0.945098, 0.898039, 0.807843, 1.0)) # Cream #F1E5CE
	_test_mode_pill_btn.add_theme_font_size_override("font_size", 13)
	_test_mode_pill_btn.pressed.connect(toggle_module_switcher)
	_test_switcher_layer.add_child(_test_mode_pill_btn)

	_build_switcher_modal()


func _build_switcher_modal() -> void:
	_test_switcher_modal = Control.new()
	_test_switcher_modal.name = "TestSwitcherModal"
	_test_switcher_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_test_switcher_modal.visible = false

	# Dim background
	var dim_bg := ColorRect.new()
	dim_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim_bg.color = Color(0.10, 0.14, 0.12, 0.72)
	_test_switcher_modal.add_child(dim_bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_test_switcher_modal.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(860, 580)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.207843, 0.282353, 0.239216, 1.0) # Juniper Velvet #35483D
	panel_style.border_color = Color(0.141176, 0.196078, 0.164706, 1.0)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(2)
	panel_style.content_margin_left = 36
	panel_style.content_margin_right = 36
	panel_style.content_margin_top = 32
	panel_style.content_margin_bottom = 32
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	panel.add_child(vbox)

	# Title & Subtitle
	var title_lbl := Label.new()
	title_lbl.text = "ORYVA MODULE SWITCHER"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_color_override("font_color", Color(0.945098, 0.898039, 0.807843, 1))
	title_lbl.add_theme_font_size_override("font_size", 24)
	vbox.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "Developer / Testing Mode • Direct Module Access • Candidate Data Safeguarded"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_color_override("font_color", Color(0.945098, 0.898039, 0.807843, 0.78))
	sub_lbl.add_theme_font_size_override("font_size", 14)
	vbox.add_child(sub_lbl)

	# Grid of 10 Modules
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(grid)

	var modules_data := [
		{"id": 1, "name": "01 • Visual Clarity"},
		{"id": 2, "name": "02 • Contrast Sensitivity"},
		{"id": 3, "name": "03 • Depth Perception"},
		{"id": 4, "name": "04 • Near-Far Quickness"},
		{"id": 5, "name": "05 • Perception Span"},
		{"id": 6, "name": "06 • Multiple Object Tracking"},
		{"id": 7, "name": "07 • Reaction Time"},
		{"id": 8, "name": "08 • Peripheral Reaction"},
		{"id": 9, "name": "09 • Go / No-Go"},
		{"id": 10, "name": "10 • Visual Clarity"}
	]

	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.152941, 0.215686, 0.180392, 1.0)
	btn_style.border_color = Color(0.945098, 0.898039, 0.807843, 0.40)
	btn_style.set_border_width_all(1)
	btn_style.set_corner_radius_all(2)
	btn_style.content_margin_left = 16
	btn_style.content_margin_right = 16
	btn_style.content_margin_top = 10
	btn_style.content_margin_bottom = 10

	var btn_hover := StyleBoxFlat.new()
	btn_hover.bg_color = Color(0.247059, 0.333333, 0.286275, 1.0)
	btn_hover.border_color = Color(0.85098, 0.294118, 0.207843, 1.0)
	btn_hover.set_border_width_all(2)
	btn_hover.set_corner_radius_all(2)
	btn_hover.content_margin_left = 16
	btn_hover.content_margin_right = 16
	btn_hover.content_margin_top = 10
	btn_hover.content_margin_bottom = 10

	for m in modules_data:
		var m_btn := Button.new()
		m_btn.text = m["name"]
		m_btn.custom_minimum_size = Vector2(380, 48)
		m_btn.add_theme_stylebox_override("normal", btn_style)
		m_btn.add_theme_stylebox_override("hover", btn_hover)
		m_btn.add_theme_stylebox_override("pressed", btn_hover)
		m_btn.add_theme_color_override("font_color", Color(0.945098, 0.898039, 0.807843, 1))
		m_btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1))
		m_btn.add_theme_font_size_override("font_size", 15)
		m_btn.pressed.connect(jump_to_module.bind(m["id"]))
		grid.add_child(m_btn)

	# Action Buttons (Exit Test Mode / Close)
	var actions_hbox := HBoxContainer.new()
	actions_hbox.add_theme_constant_override("separation", 20)
	actions_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(actions_hbox)

	var exit_test_btn := Button.new()
	exit_test_btn.text = "EXIT TEST MODE & RETURN TO WELCOME"
	exit_test_btn.custom_minimum_size = Vector2(340, 48)
	var exit_style := StyleBoxFlat.new()
	exit_style.bg_color = Color(0.152941, 0.215686, 0.180392, 1.0)
	exit_style.border_color = Color(0.945098, 0.898039, 0.807843, 0.55)
	exit_style.set_border_width_all(1)
	exit_style.set_corner_radius_all(2)
	exit_style.content_margin_left = 20
	exit_style.content_margin_right = 20
	exit_test_btn.add_theme_stylebox_override("normal", exit_style)
	exit_test_btn.add_theme_stylebox_override("hover", btn_hover)
	exit_test_btn.add_theme_color_override("font_color", Color(0.945098, 0.898039, 0.807843, 1))
	exit_test_btn.add_theme_font_size_override("font_size", 14)
	exit_test_btn.pressed.connect(_on_exit_test_mode_pressed)
	actions_hbox.add_child(exit_test_btn)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size = Vector2(180, 48)
	var close_style := StyleBoxFlat.new()
	close_style.bg_color = Color(0.85098, 0.294118, 0.207843, 1.0) # Sriracha Red #D94B35
	close_style.set_corner_radius_all(2)
	close_btn.add_theme_stylebox_override("normal", close_style)
	close_btn.add_theme_stylebox_override("hover", close_style)
	close_btn.add_theme_color_override("font_color", Color(0.980392, 0.956863, 0.909804, 1))
	close_btn.add_theme_font_size_override("font_size", 15)
	close_btn.pressed.connect(toggle_module_switcher)
	actions_hbox.add_child(close_btn)

	_test_switcher_layer.add_child(_test_switcher_modal)


func toggle_module_switcher() -> void:
	if not _test_switcher_modal:
		return
	_test_switcher_modal.visible = not _test_switcher_modal.visible


func jump_to_module(module_id: int) -> void:
	if _test_switcher_modal:
		_test_switcher_modal.visible = false

	# Isolate candidate session in AssessmentManager
	AssessmentManager.enter_test_mode()

	match module_id:
		1:
			goto_module_1_instruction()
		2:
			goto_module_2_instruction()
		3:
			goto_module_3_instruction()
		4:
			goto_module_4_instruction()
		5:
			goto_module_5_instruction()
		6:
			goto_module_6_instruction()
		7:
			goto_module_7_instruction()
		8:
			goto_module_8_instruction()
		9:
			goto_module_9_instruction()
		10:
			goto_module_10_instruction()
		_:
			goto_welcome()


func _on_exit_test_mode_pressed() -> void:
	if _test_switcher_modal:
		_test_switcher_modal.visible = false
	AssessmentManager.exit_test_mode()
	goto_welcome()
