extends PanelContainer
## Panneau de l'épave : réparer ou démonter chaque partie, puis décoller.

## [param kind] vaut "repair", "salvage", "cancel" ou "launch".
signal ordered(kind: StringName, index: int)

const CONDITIONS: Array[String] = ["en panne", "en état", "en pièces"]
const CONDITION_COLORS: Array[Color] = [Color("e0a045"), Color("6cbf6c"), Color("8b93a3")]

var _colony: Colony
var _rows: Array[Dictionary] = []
var _launch: Button
var _footer: Label
## Partie dont le démontage, définitif, attend une confirmation (-1 : aucune).
var _confirming := -1


func _ready() -> void:
	position = Vector2(12, 56)
	custom_minimum_size.x = 430
	var style := StyleBoxFlat.new()
	style.bg_color = Color("1b1f2aee")
	style.set_corner_radius_all(6)
	style.set_content_margin_all(14)
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := _add_label(header, 19)
	title.text = "Épave du vaisseau"
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	_add_button(header).pressed.connect(hide)
	(header.get_child(1) as Button).text = "Fermer"
	for i in Colony.SHIP.size():
		_add_row(column, i)
	_footer = _add_label(column, 14)
	_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_launch = _add_button(column)
	_launch.pressed.connect(func() -> void: ordered.emit(&"launch", -1))
	hide()


func setup(colony: Colony) -> void:
	_colony = colony
	_confirming = -1
	hide()


func toggle() -> void:
	visible = not visible
	_confirming = -1


func refresh() -> void:
	if not visible:
		return
	var gone := _colony.is_ship_gone()
	for i in _rows.size():
		var section := _colony.ship[i]
		var row := _rows[i]
		var working := section.job != ShipSection.Job.NONE
		row.state.text = CONDITIONS[section.condition]
		row.state.modulate = CONDITION_COLORS[section.condition]
		row.bonus.visible = not gone
		row.progress.visible = working
		row.progress.value = section.progress() * 100.0
		row.cancel.visible = working
		row.cancel.text = "Annuler la réparation" if section.job == ShipSection.Job.REPAIR else "Annuler le démontage"
		row.repair.visible = not working and not gone and section.condition != ShipSection.Condition.REPAIRED
		row.repair.disabled = not _colony.can_repair(i)
		row.repair.text = "Réparer : " + _cost_text(section)
		row.salvage.visible = not working and section.condition != ShipSection.Condition.SALVAGED
		row.salvage.text = "Renoncer à partir ?" if _confirming == i else "Démonter : +%d métal" % section.data.salvage_metal
	_launch.visible = not gone
	_launch.disabled = not _colony.can_launch()
	_launch.text = "Décollage impossible pendant la tempête" if _colony.is_storm() \
			else "Décoller (%d nourriture)" % _colony.planet.departure_food
	if gone:
		_footer.text = "Il ne reste que des caisses. Votre avenir est ici."
	else:
		_footer.text = "Réparez les trois parties pour partir. Une partie démontée peut être reconstruite, mais plus cher. Tout démonter, c'est rester pour de bon."


func _cost_text(section: ShipSection) -> String:
	if section.data.repair_wood == 0:
		return "%d métal" % section.repair_metal()
	return "%d bois, %d métal" % [section.data.repair_wood, section.repair_metal()]


func _on_salvage(index: int) -> void:
	if _colony.is_last_salvage(index) and _confirming != index:
		_confirming = index
		return
	_confirming = -1
	ordered.emit(&"salvage", index)


func _add_row(parent: Control, index: int) -> void:
	var data := Colony.SHIP[index]
	var box := VBoxContainer.new()
	parent.add_child(box)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	box.add_child(header)
	_add_label(header, 16).text = data.display_name
	var state := _add_label(header, 13)
	var bonus := _add_label(box, 13)
	bonus.text = data.bonus
	bonus.modulate = Color("a9b2c3")
	var progress := ProgressBar.new()
	progress.custom_minimum_size.y = 16
	box.add_child(progress)
	var buttons := HBoxContainer.new()
	box.add_child(buttons)
	var repair := _add_button(buttons)
	repair.pressed.connect(func() -> void: ordered.emit(&"repair", index))
	var salvage := _add_button(buttons)
	salvage.pressed.connect(_on_salvage.bind(index))
	var cancel := _add_button(buttons)
	cancel.pressed.connect(func() -> void: ordered.emit(&"cancel", index))
	_rows.append({state = state, bonus = bonus, progress = progress, repair = repair, salvage = salvage, cancel = cancel})


func _add_label(parent: Control, font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _add_button(parent: Control) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	parent.add_child(button)
	return button
