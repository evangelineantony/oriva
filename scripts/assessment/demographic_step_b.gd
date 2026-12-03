# ==============================================================================
# ORIVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/demographic_step_b.gd
# Description: Step B (2 of 4) – Physical Information
# ==============================================================================
extends DemographicStepBase

@onready var height_input: LineEdit = %HeightInput
@onready var hand_right_btn: Button = %HandRightBtn
@onready var hand_left_btn: Button = %HandLeftBtn
@onready var hand_ambi_btn: Button = %HandAmbiBtn
@onready var foot_right_btn: Button = %FootRightBtn
@onready var foot_left_btn: Button = %FootLeftBtn
@onready var foot_both_btn: Button = %FootBothBtn

var _selected_handedness: String = ""
var _selected_footedness: String = ""
var _is_sanitizing: bool = false


func _ready() -> void:
	_init_step_ui(2)
	_restore_step()
	_connect_step_signals()
	_refresh_selection_buttons()
	height_input.grab_focus()


func _connect_step_signals() -> void:
	back_btn.pressed.connect(_on_back_pressed)
	continue_btn.pressed.connect(_on_continue_pressed)
	height_input.text_changed.connect(_on_height_text_changed)

	hand_right_btn.pressed.connect(func(): _set_handedness("Right"))
	hand_left_btn.pressed.connect(func(): _set_handedness("Left"))
	hand_ambi_btn.pressed.connect(func(): _set_handedness("Ambidextrous"))

	foot_right_btn.pressed.connect(func(): _set_footedness("Right"))
	foot_left_btn.pressed.connect(func(): _set_footedness("Left"))
	foot_both_btn.pressed.connect(func(): _set_footedness("Both"))


func _on_height_text_changed(new_text: String) -> void:
	_clear_error()
	if _is_sanitizing:
		return
	var filtered := ""
	var seen_dot := false
	for i in range(new_text.length()):
		var ch := new_text[i]
		if ch >= "0" and ch <= "9":
			filtered += ch
		elif ch == "." and not seen_dot and filtered.length() > 0:
			filtered += ch
			seen_dot = true
	filtered = filtered.substr(0, 6)
	if filtered != new_text:
		_is_sanitizing = true
		var prev := height_input.caret_column
		height_input.text = filtered
		height_input.caret_column = mini(prev, filtered.length())
		_is_sanitizing = false


func _set_handedness(val: String) -> void:
	_selected_handedness = val
	_clear_error()
	_refresh_selection_buttons()


func _set_footedness(val: String) -> void:
	_selected_footedness = val
	_clear_error()
	_refresh_selection_buttons()


func _refresh_selection_buttons() -> void:
	_apply_toggle_style(hand_right_btn, _selected_handedness == "Right")
	_apply_toggle_style(hand_left_btn, _selected_handedness == "Left")
	_apply_toggle_style(hand_ambi_btn, _selected_handedness == "Ambidextrous")
	_apply_toggle_style(foot_right_btn, _selected_footedness == "Right")
	_apply_toggle_style(foot_left_btn, _selected_footedness == "Left")
	_apply_toggle_style(foot_both_btn, _selected_footedness == "Both")


func _collect_step() -> Dictionary:
	return {
		"height_cm": height_input.text.strip_edges(),
		"handedness": _selected_handedness,
		"footedness": _selected_footedness
	}


func _restore_step() -> void:
	var draft := _get_draft()
	if draft.is_empty():
		return
	height_input.text = str(draft.get("height_cm", ""))
	_selected_handedness = str(draft.get("handedness", ""))
	_selected_footedness = str(draft.get("footedness", ""))


func _on_back_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	back_btn.disabled = true
	_merge_draft(_collect_step())
	SceneManager.goto_demographic_step_a()


func _on_continue_pressed() -> void:
	if _is_navigating:
		return
	var data := _collect_step()
	var h_str: String = data["height_cm"]
	if h_str.is_empty() or not h_str.is_valid_float():
		_show_error("Please enter a valid height in centimetres (cm).", height_input)
		return
	var h_num := h_str.to_float()
	if h_num < 80.0 or h_num > 250.0:
		_show_error("Height must be between 80 and 250 cm.", height_input)
		return

	if str(data["handedness"]).is_empty():
		_show_error("Please select Handedness.", hand_right_btn)
		return

	if str(data["footedness"]).is_empty():
		_show_error("Please select Footedness.", foot_right_btn)
		return

	_is_navigating = true
	continue_btn.disabled = true
	_merge_draft(data)
	SceneManager.goto_demographic_step_c()
