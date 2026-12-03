# ==============================================================================
# ORIVA - VISUAL PERFORMANCE SYSTEM
# File: scripts/assessment/demographic_step_c.gd
# Description: Step C (3 of 4) – Sports Information
# ==============================================================================
extends DemographicStepBase

@onready var primary_sport_option: OptionButton = %PrimarySportOption
@onready var secondary_sport_option: OptionButton = %SecondarySportOption
@onready var level_option: OptionButton = %LevelOption
@onready var position_option: OptionButton = %PositionOption
@onready var custom_position_input: LineEdit = %CustomPositionInput


func _ready() -> void:
	_init_step_ui(3)
	_populate_dropdowns()
	_restore_step()
	_connect_step_signals()
	primary_sport_option.grab_focus()


func _populate_dropdowns() -> void:
	_fill_option(primary_sport_option, "Select primary sport", SPORTS_LIST)
	_fill_option(secondary_sport_option, "None / Not Applicable", SPORTS_LIST)
	_fill_option(level_option, "Select competition level", COMPETITION_LEVELS)
	_populate_positions_for_sport("")

	for opt in [primary_sport_option, secondary_sport_option, level_option, position_option]:
		_style_option_button(opt)


func _populate_positions_for_sport(sport_name: String, preferred_position: String = "") -> void:
	position_option.clear()
	if sport_name.is_empty():
		position_option.add_item("Select primary sport first", 0)
		position_option.select(0)
		position_option.disabled = true
		custom_position_input.visible = false
		return

	position_option.disabled = false
	var list: Array = SPORT_POSITIONS.get(sport_name, SPORT_POSITIONS["Other"])
	_fill_option(position_option, "Select position", list)

	if not preferred_position.is_empty():
		var matched := false
		for i in range(1, position_option.item_count):
			if position_option.get_item_text(i) == preferred_position:
				position_option.select(i)
				matched = true
				break
		if not matched:
			for i in range(1, position_option.item_count):
				if position_option.get_item_text(i) == "Other":
					position_option.select(i)
					custom_position_input.text = preferred_position
					custom_position_input.visible = true
					break


func _connect_step_signals() -> void:
	back_btn.pressed.connect(_on_back_pressed)
	continue_btn.pressed.connect(_on_continue_pressed)
	primary_sport_option.item_selected.connect(_on_primary_sport_selected)
	secondary_sport_option.item_selected.connect(func(_i): _clear_error())
	level_option.item_selected.connect(func(_i): _clear_error())
	position_option.item_selected.connect(_on_position_selected)
	custom_position_input.text_changed.connect(func(_t): _clear_error())


func _on_primary_sport_selected(index: int) -> void:
	_clear_error()
	var sport := primary_sport_option.get_item_text(index) if index > 0 else ""
	_populate_positions_for_sport(sport)
	custom_position_input.text = ""
	custom_position_input.visible = false


func _on_position_selected(index: int) -> void:
	_clear_error()
	custom_position_input.visible = (index > 0 and position_option.get_item_text(index) == "Other")


func _collect_step() -> Dictionary:
	var p_sport := primary_sport_option.get_item_text(primary_sport_option.selected) if primary_sport_option.selected > 0 else ""
	var s_sport := secondary_sport_option.get_item_text(secondary_sport_option.selected) if secondary_sport_option.selected >= 0 else "None / Not Applicable"
	var lvl := level_option.get_item_text(level_option.selected) if level_option.selected > 0 else ""
	var pos := ""
	var pos_choice := ""
	if not position_option.disabled and position_option.selected > 0:
		pos_choice = position_option.get_item_text(position_option.selected)
		pos = custom_position_input.text.strip_edges() if pos_choice == "Other" else pos_choice
	return {
		"primary_sport": p_sport,
		"secondary_sport": s_sport,
		"level": lvl,
		"position": pos,
		"position_choice": pos_choice,
		"custom_position": custom_position_input.text.strip_edges()
	}


func _restore_step() -> void:
	var draft := _get_draft()
	if draft.is_empty():
		return
	var p_sport := str(draft.get("primary_sport", ""))
	_select_option_by_text(primary_sport_option, p_sport)
	_select_option_by_text(secondary_sport_option, str(draft.get("secondary_sport", "None / Not Applicable")))
	_select_option_by_text(level_option, str(draft.get("level", "")))

	var pos_pref := str(draft.get("position", ""))
	if str(draft.get("position_choice", "")) == "Other":
		_populate_positions_for_sport(p_sport, "Other")
		custom_position_input.text = str(draft.get("custom_position", pos_pref))
		custom_position_input.visible = true
	else:
		_populate_positions_for_sport(p_sport, pos_pref)


func _on_back_pressed() -> void:
	if _is_navigating:
		return
	_is_navigating = true
	back_btn.disabled = true
	_merge_draft(_collect_step())
	SceneManager.goto_demographic_step_b()


func _on_continue_pressed() -> void:
	if _is_navigating:
		return
	var data := _collect_step()
	if str(data["primary_sport"]).is_empty():
		_show_error("Please select Primary Sport.", primary_sport_option)
		return

	if str(data["level"]).is_empty():
		_show_error("Please select Competition Level.", level_option)
		return

	if str(data["position"]).is_empty():
		var target_ctrl: Control = custom_position_input if custom_position_input.visible else position_option
		_show_error("Please select or specify Playing Position.", target_ctrl)
		return

	_is_navigating = true
	continue_btn.disabled = true
	_merge_draft(data)
	SceneManager.goto_demographic_step_d()
