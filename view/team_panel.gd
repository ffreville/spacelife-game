extends FloatingPanel
## Panneau de l'équipe : métier, trait et priorités de chaque colon.

const PRIORITY_NAMES: Array[String] = ["Jamais", "Oui", "D'abord"]
const PRIORITY_COLORS: Array[Color] = [Color("8b93a3"), Color("e6e9f0"), Color("7ee081")]

var _colony: Colony
var _grid: GridContainer
## Colons affichés, dans l'ordre ; la grille est refaite quand la liste change.
var _shown: Array[Colonist] = []
var _buttons: Array[Array] = []
var _moods: Array[Dictionary] = []


func _ready() -> void:
	super()
	title.text = "Équipe"
	add_label(column, 14, Color("a9b2c3")).text = "Cliquez pour changer ce que chacun accepte de faire."
	_grid = GridContainer.new()
	_grid.columns = 2 + Colonist.WORK_NAMES.size()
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
		_refresh_mood(_shown[i], _moods[i])


func _refresh_mood(c: Colonist, labels: Dictionary) -> void:
	var word := "ça va"
	if c.sulk_hours > 0:
		word = "à bout, encore %d h" % c.sulk_hours
	elif c.morale < Colonist.LOW_MORALE:
		word = "au plus bas, travaille moins vite"
	elif c.morale >= Colonist.HIGH_MORALE:
		word = "en pleine forme, travaille plus vite"
	labels.level.text = "%d, %s" % [roundi(c.morale), word]
	labels.level.modulate = Color("ff8a6b").lerp(Color("7ee081"), clampf((c.morale - 20.0) / 55.0, 0.0, 1.0))
	var factors := c.mood_factors()
	var names := factors.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return absi(factors[a]) > absi(factors[b]))
	var parts := names.slice(0, 2).map(func(n: String) -> String: return "%s %+d" % [n, factors[n]])
	labels.factors.text = ", ".join(parts) if parts else "rien de particulier"
	var ties: Array[String] = []
	if c.friends():
		ties.append("Amis : " + ", ".join(c.friends()))
	if c.rivals():
		ties.append("Rivaux : " + ", ".join(c.rivals()))
	labels.ties.text = ". ".join(ties)


func _rebuild() -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_buttons.clear()
	_moods.clear()
	add_label(_grid, 14)
	for work_name in Colonist.WORK_NAMES:
		add_label(_grid, 14, Color("a9b2c3")).text = work_name
	add_label(_grid, 14, Color("a9b2c3")).text = "Moral"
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
			button.custom_minimum_size.x = 72
			button.size_flags_vertical = SIZE_SHRINK_CENTER
			button.pressed.connect(func() -> void:
				colonist.priorities[work] = (colonist.priorities[work] + 1) % PRIORITY_NAMES.size())
			row.append(button)
		_buttons.append(row)
		var mood := VBoxContainer.new()
		mood.add_theme_constant_override("separation", 0)
		mood.custom_minimum_size.x = 270
		_grid.add_child(mood)
		_moods.append({level = add_label(mood, 15), factors = add_label(mood, 12, Color("a9b2c3")),
				ties = add_label(mood, 12, Color("8fe3ff"))})
		for label: Label in _moods[-1].values():
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	reset_size.call_deferred()
