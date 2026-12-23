extends FloatingPanel
## Panneau de l'équipe : métier, trait et priorités de chaque colon.

const PRIORITY_NAMES: Array[String] = ["Jamais", "Oui", "D'abord"]
const PRIORITY_COLORS: Array[Color] = [Color("8b93a3"), Color("e6e9f0"), Color("7ee081")]

var _colony: Colony
var _grid: GridContainer
## Colons affichés, dans l'ordre ; la grille est refaite quand la liste change.
var _shown: Array[Colonist] = []
var _buttons: Array[Array] = []


func _ready() -> void:
	super()
	title.text = "Équipe"
	add_label(column, 14, Color("a9b2c3")).text = "Cliquez pour changer ce que chacun accepte de faire."
	_grid = GridContainer.new()
	_grid.columns = 1 + Colonist.WORK_NAMES.size()
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	column.add_child(_grid)


func setup(colony: Colony) -> void:
	_colony = colony
	_shown.clear()
	hide()


func refresh() -> void:
	if not visible:
		return
	var alive := _colony.colonists.filter(func(c: Colonist) -> bool: return c.alive)
	if alive != _shown:
		_shown.assign(alive)
		_rebuild()
	for i in _shown.size():
		for work in Colonist.WORK_NAMES.size():
			var priority := _shown[i].priorities[work]
			var button: Button = _buttons[i][work]
			button.text = PRIORITY_NAMES[priority]
			button.modulate = PRIORITY_COLORS[priority]


func _rebuild() -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_buttons.clear()
	add_label(_grid, 14)
	for work_name in Colonist.WORK_NAMES:
		add_label(_grid, 14, Color("a9b2c3")).text = work_name
	for colonist in _shown:
		var who := VBoxContainer.new()
		who.add_theme_constant_override("separation", 0)
		_grid.add_child(who)
		add_label(who, 15).text = "%s, métier : %s" % [colonist.name, Colonist.WORK_NAMES[colonist.profession].to_lower()]
		add_label(who, 12, Color("ffd166")).text = colonist.quirk.display_name
		add_label(who, 12, Color("a9b2c3")).text = colonist.quirk.description
		var row: Array[Button] = []
		for work in Colonist.WORK_NAMES.size():
			var button := add_button(_grid)
			button.custom_minimum_size.x = 78
			button.size_flags_vertical = SIZE_SHRINK_CENTER
			button.pressed.connect(func() -> void:
				colonist.priorities[work] = (colonist.priorities[work] + 1) % PRIORITY_NAMES.size())
			row.append(button)
		_buttons.append(row)
	reset_size.call_deferred()
