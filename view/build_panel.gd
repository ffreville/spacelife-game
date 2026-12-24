extends FloatingPanel
## Liste des bâtiments à construire.

signal building_chosen(data: BuildingData)

const CHOICES: Array[BuildingData] = [
	preload("res://data/buildings/shelter.tres"),
	preload("res://data/buildings/field.tres"),
	preload("res://data/buildings/greenhouse.tres"),
	preload("res://data/buildings/table.tres"),
	preload("res://data/buildings/lab.tres"),
	preload("res://data/buildings/brazier.tres"),
	preload("res://data/buildings/canopy.tres"),
	preload("res://data/buildings/workshop.tres"),
	preload("res://data/buildings/lightning_rod.tres"),
]

var _colony: Colony
var _buttons: Array[Button] = []
var _rows: Array[Control] = []


func _ready() -> void:
	super()
	title.text = "Construire"
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 14)
	column.add_child(grid)
	for data in CHOICES:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.custom_minimum_size.x = 480
		grid.add_child(row)
		_rows.append(row)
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
	for i in CHOICES.size():  # une toile ne sert qu'en plein soleil
		_rows[i].visible = CHOICES[i].shade_radius == 0.0 or colony.planet.heat_per_hour > 0.0
	hide()


func refresh() -> void:
	if not visible:
		return
	if size.y > get_combined_minimum_size().y:  # une ligne masquée, ou un texte mesuré trop étroit
		reset_size()
	for i in CHOICES.size():
		var built := _colony.is_already_built(CHOICES[i])
		var missing := _colony.missing_tech(CHOICES[i])
		_buttons[i].text = "À rechercher (T)" if missing else ("Déjà construit" if built else CHOICES[i].cost_text())
		_buttons[i].disabled = missing != null or built or not _colony.can_afford(CHOICES[i])
