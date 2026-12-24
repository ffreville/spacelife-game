extends ColorRect
## Après le décollage : choisir une planète et remplir la soute, ou s'arrêter là.

signal landed(planet: PlanetData, cargo: Dictionary[StringName, int])
signal stopped
signal button_pressed

const STEP := 5
const KIND_NAMES: Dictionary[StringName, String] = {&"food": "Nourriture", &"wood": "Bois", &"metal": "Métal"}

var _colony: Colony
var _cargo: Dictionary[StringName, int] = {}
var _destination: PlanetData
var _summary: Label
var _planets: VBoxContainer
var _hold: Label
var _rows: Dictionary[StringName, Dictionary] = {}
var _land: Button


func _ready() -> void:
	color = Color(0.03, 0.04, 0.08, 0.9)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 560
	column.add_theme_constant_override("separation", 12)
	center.add_child(column)

	var title := _add_label(column, 36)
	title.text = "Décollage réussi !"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary = _add_label(column, 16, Color("a9b2c3"))
	_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_add_label(column, 19).text = "Destination"
	_planets = VBoxContainer.new()
	_planets.add_theme_constant_override("separation", 8)
	column.add_child(_planets)
	_hold = _add_label(column, 19)
	for kind in KIND_NAMES:
		_add_cargo_row(column, kind)
	_land = _add_button(column, "")
	_land.pressed.connect(func() -> void:
		hide()
		landed.emit(_destination, _cargo.duplicate()))
	_add_button(column, "Terminer l'aventure ici").pressed.connect(func() -> void:
		hide()
		stopped.emit())
	hide()


func open(colony: Colony) -> void:
	_colony = colony
	_cargo = Colony.default_cargo(colony.stock, colony.hold_capacity())
	var alive := colony.alive_count()
	_summary.text = "%s à bord. L'atterrissage sera rude : seule la coque tiendra." % (
			"%d personnes" % alive if alive > 1 else "Une personne")
	for child in _planets.get_children():
		_planets.remove_child(child)
		child.queue_free()
	var group := ButtonGroup.new()
	_destination = null
	for planet in Colony.PLANETS:
		if planet.resource_path != colony.planet.resource_path:
			_add_planet(planet, group)
	_refresh()
	show()
	_land.grab_focus()


func _refresh() -> void:
	var room := _room()
	_hold.text = "Soute : %d / %d" % [_colony.hold_capacity() - room, _colony.hold_capacity()]
	for kind in _rows:
		_rows[kind].amount.text = "%d  (sur %d)" % [_cargo[kind], _colony.stock[kind]]
		_rows[kind].less.disabled = _cargo[kind] == 0
		_rows[kind].more.disabled = room == 0 or _cargo[kind] == _colony.stock[kind]
	_land.text = "Se poser sur %s" % _destination.display_name


func _room() -> int:
	return _colony.hold_capacity() - _cargo[&"food"] - _cargo[&"wood"] - _cargo[&"metal"]


func _change(kind: StringName, amount: int) -> void:
	_cargo[kind] += clampi(amount, -_cargo[kind], mini(_room(), _colony.stock[kind] - _cargo[kind]))
	button_pressed.emit()
	_refresh()


func _add_planet(planet: PlanetData, group: ButtonGroup) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_planets.add_child(row)
	var button := _add_button(row, planet.display_name)
	button.custom_minimum_size.x = 130
	button.toggle_mode = true
	button.button_group = group
	var normal := StyleBoxFlat.new()
	normal.bg_color = planet.ground_color.darkened(0.45)
	normal.set_corner_radius_all(6)
	var chosen: StyleBoxFlat = normal.duplicate()
	chosen.bg_color = planet.ground_color.darkened(0.15)
	chosen.set_border_width_all(2)
	chosen.border_color = Color.WHITE
	button.add_theme_stylebox_override("normal", normal)
	for state: String in ["pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, chosen)
	var text := _add_label(row, 14, Color("c9d2df"))
	text.text = "%s %s" % [planet.description, "Son fragment est déjà retrouvé." if planet.fragment_id in _colony.fragments
			else "Un fragment de balise y dort."]
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	if _destination == null:
		_destination = planet
		button.button_pressed = true
	button.pressed.connect(func() -> void:
		_destination = planet
		button_pressed.emit()
		_refresh())


func _add_cargo_row(parent: Control, kind: StringName) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var name_label := _add_label(row, 16)
	name_label.text = KIND_NAMES[kind]
	name_label.custom_minimum_size.x = 130
	var less := _add_button(row, "- %d" % STEP)
	less.pressed.connect(_change.bind(kind, -STEP))
	var amount := _add_label(row, 16)
	amount.custom_minimum_size.x = 130
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var more := _add_button(row, "+ %d" % STEP)
	more.pressed.connect(_change.bind(kind, STEP))
	for button: Button in [less, more]:
		button.custom_minimum_size = Vector2(60, 34)
	_rows[kind] = {less = less, amount = amount, more = more}


func _add_label(parent: Control, font_size: int, tint := Color.WHITE) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.modulate = tint
	parent.add_child(label)
	return label


func _add_button(parent: Control, text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 42
	parent.add_child(button)
	return button
