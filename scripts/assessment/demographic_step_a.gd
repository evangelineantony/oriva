# ==============================================================================
# ORIVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/demographic_step_a.gd
# Description: Step A (1 of 4) – Personal Information
# ==============================================================================
extends DemographicStepBase

@onready var name_input: LineEdit = %NameInput
@onready var age_input: LineEdit = %AgeInput
@onready var gender_male_btn: Button = %GenderMaleBtn
@onready var gender_female_btn: Button = %GenderFemaleBtn

var _selected_gender: String = ""
var _is_sanitizing: bool = false


func _ready() -> void:
	_init_step_ui(1)
	_restore_step()
	_connect_step_signals()
	_refresh_gender_buttons()
	name_input.grab_focus()


func _connect_step_signals() -> void:
	back_btn.pressed.connect(_on_back_pressed)
	continue_btn.pressed.connect(_on_continue_pressed)
	name_input.text_changed.connect(func(_t): _clear_error())
	age_input.text_changed.connect(_on_age_text_changed)
	gender_male_btn.pressed.connect(func(): _set_gender("Male"))
	gender_female_btn.pressed.connect(func(): _set_gender("Female"))


func _on_age_text_changed(new_text: String) -> void:
	_clear_error()
	if _is_sanitizing:
		return
	var digits := ""
	for i in range(new_text.length()):
		var ch := new_text[i]
		if ch >= "0" and ch <= "9":
			digits += ch
	digits = digits.substr(0, 3)
	if digits != new_text:
		_is_sanitizing = true
		var prev := age_input.caret_column
		age_input.text = digits
		age_input.caret_column = mini(prev, digits.length())
		_is_sanitizing = false


func _set_gender(val: String) -> void:
	_selected_gender = val
	_clear_error()
	_refresh_gender_buttons()


func _refresh_gender_buttons() -> void:
	_apply_toggle_style(gender_male_btn, _selected_gender == "Male")
	_apply_toggle_style(gender_female_btn, _selected_gender == "Female")


func _collect_step() -> Dictionary:
	return {
		"name": name_input.text.strip_edges(),
		"age": age_input.text.strip_edges(),
		"gender": _selected_gender
	}


func _restore_step() -> void:
	var draft := _get_draft()
	if draft.is_empty():
		return
	name_input.text = str(draft.get("name", ""))
	age_input.text = str(draft.get("age", ""))
	_selected_gender = str(draft.get("gender", ""))


func _on_back_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	back_btn.disabled = true
	_merge_draft(_collect_step())
	SceneManager.goto_welcome()


func _on_continue_pressed() -> void:
	if _is_navigating:
		return
	var data := _collect_step()
	var n: String = data["name"]
	if n.length() < 2:
		_show_error("Please enter the athlete's full name (at least 2 characters).", name_input)
		return

	var a_str: String = data["age"]
	if a_str.is_empty() or not a_str.is_valid_int():
		_show_error("Please enter a valid numeric age (years).", age_input)
		return
	var a_num := a_str.to_int()
	if a_num < 6 or a_num > 99:
		_show_error("Age must be between 6 and 99 years.", age_input)
		return

	if str(data["gender"]).is_empty():
		_show_error("Please select Gender (Male or Female).", gender_male_btn)
		return

	_is_navigating = true
	continue_btn.disabled = true
	_merge_draft(data)
	SceneManager.goto_demographic_step_b()
