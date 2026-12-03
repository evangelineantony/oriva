# ==============================================================================
# ORIVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/demographic_step_d.gd
# Description: Step D (4 of 4) – Vision & Medical History + Profile Save
# ==============================================================================
extends DemographicStepBase

@onready var vision_yes_btn: Button = %VisionYesBtn
@onready var vision_no_btn: Button = %VisionNoBtn
@onready var vision_type_group: VBoxContainer = %VisionTypeGroup
@onready var type_glasses_btn: Button = %TypeGlassesBtn
@onready var type_contacts_btn: Button = %TypeContactsBtn
@onready var type_both_btn: Button = %TypeBothBtn
@onready var concussion_yes_btn: Button = %ConcussionYesBtn
@onready var concussion_no_btn: Button = %ConcussionNoBtn

var _vision_correction: String = ""
var _vision_type: String = ""
var _concussion_history: String = ""


func _ready() -> void:
	_init_step_ui(4)
	_restore_step()
	_connect_step_signals()
	_refresh_selection_buttons()
	vision_yes_btn.grab_focus()


func _connect_step_signals() -> void:
	back_btn.pressed.connect(_on_back_pressed)
	continue_btn.pressed.connect(_on_continue_pressed)

	vision_yes_btn.pressed.connect(func(): _set_vision("Yes"))
	vision_no_btn.pressed.connect(func(): _set_vision("No"))

	type_glasses_btn.pressed.connect(func(): _set_vision_type("Glasses"))
	type_contacts_btn.pressed.connect(func(): _set_vision_type("Contact Lenses"))
	type_both_btn.pressed.connect(func(): _set_vision_type("Both"))

	concussion_yes_btn.pressed.connect(func(): _set_concussion("Yes"))
	concussion_no_btn.pressed.connect(func(): _set_concussion("No"))


func _set_vision(val: String) -> void:
	_vision_correction = val
	_clear_error()
	vision_type_group.visible = (_vision_correction == "Yes")
	if _vision_correction != "Yes":
		_vision_type = ""
	_refresh_selection_buttons()


func _set_vision_type(val: String) -> void:
	_vision_type = val
	_clear_error()
	_refresh_selection_buttons()


func _set_concussion(val: String) -> void:
	_concussion_history = val
	_clear_error()
	_refresh_selection_buttons()


func _refresh_selection_buttons() -> void:
	_apply_toggle_style(vision_yes_btn, _vision_correction == "Yes")
	_apply_toggle_style(vision_no_btn, _vision_correction == "No")
	_apply_toggle_style(type_glasses_btn, _vision_type == "Glasses")
	_apply_toggle_style(type_contacts_btn, _vision_type == "Contact Lenses")
	_apply_toggle_style(type_both_btn, _vision_type == "Both")
	_apply_toggle_style(concussion_yes_btn, _concussion_history == "Yes")
	_apply_toggle_style(concussion_no_btn, _concussion_history == "No")


func _collect_step() -> Dictionary:
	return {
		"vision_correction": _vision_correction,
		"vision_correction_type": _vision_type if _vision_correction == "Yes" else "",
		"concussion_history": _concussion_history
	}


func _restore_step() -> void:
	var draft := _get_draft()
	if draft.is_empty():
		return
	_vision_correction = str(draft.get("vision_correction", ""))
	_vision_type = str(draft.get("vision_correction_type", ""))
	_concussion_history = str(draft.get("concussion_history", ""))
	vision_type_group.visible = (_vision_correction == "Yes")


func _on_back_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	back_btn.disabled = true
	_merge_draft(_collect_step())
	SceneManager.goto_demographic_step_c()


func _on_continue_pressed() -> void:
	if _is_navigating:
		return

	var data := _collect_step()
	if str(data["vision_correction"]).is_empty():
		_show_error("Please indicate Vision Correction (Yes or No).", vision_yes_btn)
		return

	if str(data["vision_correction"]) == "Yes" and str(data["vision_correction_type"]).is_empty():
		_show_error("Please select Vision Correction Type (Glasses, Contact Lenses, or Both).", type_glasses_btn)
		return

	if str(data["concussion_history"]).is_empty():
		_show_error("Please indicate Concussion History (Yes or No).", concussion_yes_btn)
		return

	var full_draft := _merge_draft(data)
	# Sanity check prior steps are also complete
	if str(full_draft.get("name", "")).strip_edges().length() < 2:
		_show_error("Personal Information is incomplete. Please return to Step 1.", back_btn)
		return
	if str(full_draft.get("height_cm", "")).strip_edges().is_empty():
		_show_error("Physical Information is incomplete. Please return to Step 2.", back_btn)
		return
	if str(full_draft.get("primary_sport", "")).strip_edges().is_empty():
		_show_error("Sports Information is incomplete. Please return to Step 3.", back_btn)
		return

	_is_navigating = true
	continue_btn.disabled = true
	continue_btn.text = "SAVING PROFILE..."

	var structured_profile := {
		"name": str(full_draft["name"]),
		"age_years": str(full_draft["age"]).to_int(),
		"gender": str(full_draft["gender"]),
		"height_cm": str(full_draft["height_cm"]).to_float(),
		"handedness": str(full_draft["handedness"]),
		"footedness": str(full_draft["footedness"]),
		"primary_sport": str(full_draft["primary_sport"]),
		"secondary_sport": str(full_draft.get("secondary_sport", "None / Not Applicable")),
		"level": str(full_draft["level"]),
		"position": str(full_draft["position"]),
		"vision_correction": str(full_draft["vision_correction"]) == "Yes",
		"vision_correction_type": str(full_draft["vision_correction_type"]) if str(full_draft["vision_correction"]) == "Yes" else "None",
		"concussion_history": str(full_draft["concussion_history"]) == "Yes"
	}
	AssessmentManager.save_athlete_profile(structured_profile)
	SceneManager.goto_module_1_instruction()
