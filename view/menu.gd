extends ColorRect
## Menu de démarrage et de pause : reprendre, recommencer, régler le son.

signal continue_requested
signal new_game_requested
signal volume_changed(bus: StringName, value: float)
signal closed

var _continue_button: Button
var _new_button: Button
var _note: Label
var _sliders: Dictionary[StringName, HSlider] = {}
var _can_continue := false
var _confirming := false


func _ready() -> void:
	color = Color(0.03, 0.04, 0.08, 0.82)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 340
	column.add_theme_constant_override("separation", 12)
	center.add_child(column)

	_add_label(column, "Spacelife", 44)
	_note = _add_label(column, "", 15)
	_note.modulate = Color("a9b2c3")
	_continue_button = _add_button(column, "Continuer")
	_continue_button.pressed.connect(func() -> void: _close(continue_requested))
	_new_button = _add_button(column, "")
	_new_button.pressed.connect(_on_new_pressed)
	for bus: StringName in [&"Musique", &"Ambiance", &"Effets"]:
		_add_slider(column, bus)
	hide()


func open(can_continue: bool, note: String, volumes: Dictionary[StringName, float]) -> void:
	_can_continue = can_continue
	_confirming = false
	_note.text = note
	_continue_button.visible = can_continue
	_new_button.text = "Nouvelle partie"
	for bus in _sliders:
		_sliders[bus].set_value_no_signal(volumes[bus])
	show()
	(_continue_button if can_continue else _new_button).grab_focus()


## Équivaut au bouton « Continuer », s'il est proposé.
func dismiss() -> void:
	if _can_continue:
		_close(continue_requested)


func _on_new_pressed() -> void:
	if _can_continue and not _confirming:
		_confirming = true
		_new_button.text = "Effacer la partie en cours ?"
	else:
		_close(new_game_requested)


func _close(reason: Signal) -> void:
	hide()
	closed.emit()
	reason.emit()


func _add_label(parent: Control, text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _add_button(parent: Control, text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 42
	parent.add_child(button)
	return button


func _add_slider(parent: Control, bus: StringName) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := _add_label(row, bus, 15)
	label.custom_minimum_size.x = 90
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	slider.size_flags_vertical = SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(value: float) -> void: volume_changed.emit(bus, value))
	row.add_child(slider)
	_sliders[bus] = slider
