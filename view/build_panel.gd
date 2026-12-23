extends FloatingPanel
## Liste des bâtiments à construire.

signal building_chosen(data: BuildingData)

const CHOICES: Array[BuildingData] = [
	preload("res://data/buildings/shelter.tres"),
	preload("res://data/buildings/field.tres"),
	preload("res://data/buildings/brazier.tres"),
	preload("res://data/buildings/workshop.tres"),
	preload("res://data/buildings/lightning_rod.tres"),
]

var _colony: Colony
var _buttons: Array[Button] = []


func _ready() -> void:
	super()
	custom_minimum_size.x = 440
	title.text = "Construire"
	for data in CHOICES:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		column.add_child(row)
		var texts := VBoxContainer.new()
		texts.add_theme_constant_override("separation", 0)
		texts.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(texts)
		add_label(texts, 16).text = data.display_name
		var description := add_label(texts, 13, Color("a9b2c3"))
		description.text = data.description
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var button := add_button(row)
		button.custom_minimum_size.x = 150
		button.size_flags_vertical = SIZE_SHRINK_CENTER
		button.pressed.connect(func() -> void: building_chosen.emit(data))
		_buttons.append(button)


func setup(colony: Colony) -> void:
	_colony = colony
	hide()


func refresh() -> void:
	if not visible:
		return
	for i in CHOICES.size():
		var built := _colony.is_already_built(CHOICES[i])
		_buttons[i].text = "Déjà construit" if built else CHOICES[i].cost_text()
		_buttons[i].disabled = built or not _colony.can_afford(CHOICES[i])
