extends Control
## Barre d'état, panneau des colons, outils et écran de fin.

signal tool_chosen(tool: int)
signal speed_chosen(index: int)
signal restart_requested
signal menu_requested
signal ship_requested
signal alert_requested
## N'importe quel bouton de la barre a été cliqué.
signal button_pressed

const SIDEBAR_WIDTH := 248
const TOP_HEIGHT := 44
const BOTTOM_HEIGHT := 60
const MAX_LOGS := 6
# Même ordre que l'enum Tool de main.gd.
const TOOLS: Array[String] = ["Observer (Échap)", "Récolter (R)", "Abri : 10 bois (B)",
	"Maison : 15 bois, 10 métal (U)", "Annuler (X)"]
const HINTS: Array[String] = [
	"Survolez la carte pour l'inspecter.",
	"Glissez sur des arbres, rochers ou buissons à récolter.",
	"Cliquez sur une zone libre de 2 x 2 cases.",
	"Cliquez sur un abri terminé pour l'améliorer.",
	"Glissez pour annuler des récoltes ou des chantiers (remboursés).",
]
const SPEEDS: Array[String] = ["Pause", "x1", "x2", "x4"]

var _colony: Colony
var _logs: Array[String] = []
var _tool := 0

var _stock_label: Label
var _time_label: Label
var _storm_label: Label
var _alert_button: Button
var _hint_label: Label
var _log_label: Label
var _goal_label: Label
var _tool_buttons: Array[Button] = []
var _speed_buttons: Array[Button] = []
var _cards: VBoxContainer
var _card_nodes: Array[Dictionary] = []
var _end_screen: Control
var _end_title: Label
var _end_text: Label


func _ready() -> void:
	_build_top_bar()
	_build_sidebar()
	_build_bottom_bar()
	_build_end_screen()


func setup(colony: Colony) -> void:
	_colony = colony
	_logs.clear()
	_colony.logged.connect(add_log)
	_end_screen.hide()
	for child in _cards.get_children():
		child.queue_free()
	_card_nodes.clear()
	for colonist in colony.colonists:
		_add_card(colonist)
	_log_label.text = ""


func add_log(text: String) -> void:
	_logs.push_front(text)
	_logs.resize(mini(_logs.size(), MAX_LOGS))
	_log_label.text = "\n".join(_logs)


func show_tool(tool: int) -> void:
	_tool = tool
	_tool_buttons[tool].button_pressed = true  # le groupe relâche les autres


func show_speed(index: int) -> void:
	_speed_buttons[index].button_pressed = true


func refresh(hovered: Vector2i) -> void:
	_stock_label.text = "Bois  %d      Métal  %d      Nourriture  %d" % [
		_colony.stock[&"wood"], _colony.stock[&"metal"], _colony.stock[&"food"]]
	_time_label.text = date_text()
	_goal_label.text = _goal_text()
	_storm_label.text = _storm_text()
	_storm_label.modulate = Color("ff8a6b") if _colony.is_storm() else Color("ffd166")
	_alert_button.set_pressed_no_signal(_colony.alert)
	var info := _describe(hovered)
	_hint_label.text = info if _tool == 0 and info else HINTS[_tool]
	for card in _card_nodes:
		var c: Colonist = card.colonist
		card.status.text = c.status()
		card.satiety.value = c.satiety
		card.energy.value = c.energy
		card.health.value = c.health


func date_text() -> String:
	var hour := _colony.hour()
	return "Jour %d    %02d:%02d" % [_colony.day(), int(hour), int(fmod(hour, 1.0) * 6.0) * 10]


func _storm_text() -> String:
	if _colony.is_storm():
		return "Tempête : encore %d h" % ceili(_colony.storm_end - _colony.elapsed_hours())
	if _colony.is_storm_forecast():
		return "Tempête dans %d h" % ceili(_colony.storm_start - _colony.elapsed_hours())
	return ""


func _goal_text() -> String:
	if _colony.is_ship_gone():
		return "Fonder une colonie :\n- maisons : %d / %d places\n- réserves : %d / %d nourriture" % [
			_colony.house_beds(), _colony.alive_count(), _colony.stock[&"food"], _colony.planet.settle_food]
	if _colony.repaired_count() == _colony.ship.size():
		return "Le vaisseau est prêt : décollez depuis le panneau Épave, avec %d nourriture à bord." % _colony.planet.departure_food
	var text := "Réparer le vaisseau pour repartir (%d / %d), ou le démonter et rester." % [
		_colony.repaired_count(), _colony.ship.size()]
	return text if _colony.is_camp_heated() else text + "\nLes nuits dehors sont glaciales !"


func _describe(cell: Vector2i) -> String:
	var building := _colony.building_at(cell)
	if building:
		if building.target:
			return "Chantier : %s (%d %%)" % [building.target.display_name, building.progress() * 100]
		var text := "%s : %d places" % [building.data.display_name, building.data.beds]
		return text if building.integrity >= 100.0 else text + ", solidité %d %%" % ceili(building.integrity)
	match _colony.features.get(cell, Colony.Feature.NONE):
		Colony.Feature.TREE: return "Arbre : 3 bois"
		Colony.Feature.ROCK: return "Rocher : 3 métal"
		Colony.Feature.BUSH:
			if _colony.regrowing.has(cell):
				return "Buisson vide : repousse dans %d h" % ceili(_colony.regrowing[cell])
			return "Buisson : 2 nourriture, puis repousse"
		Colony.Feature.WRECK: return "Stock de la colonie" if _colony.is_ship_gone() else "Épave : cliquez pour réparer ou démonter"
	return ""


func show_end() -> void:
	var alive := _colony.alive_count()
	var people := "%d survivant%s" % [alive, "s" if alive > 1 else ""]
	match _colony.ending:
		&"departure":
			_end_title.text = "Décollage réussi !"
			_end_text.text = "%s en route vers les étoiles, au jour %d." % [people, _colony.day()]
		&"settled":
			_end_title.text = "Une colonie est née !"
			_end_text.text = "%s, chez soi sur cette planète, au jour %d." % [people, _colony.day()]
		_:
			_end_title.text = "Colonie perdue"
			_end_text.text = "Plus personne n'est en vie au jour %d." % _colony.day()
	_end_screen.show()


# --- Construction de l'interface ---

func _add_bar(preset: LayoutPreset, left: float, top: float, right: float, bottom: float) -> MarginContainer:
	var panel := PanelContainer.new()
	add_child(panel)
	panel.set_anchors_preset(preset)
	panel.offset_left = left
	panel.offset_top = top
	panel.offset_right = right
	panel.offset_bottom = bottom
	var style := StyleBoxFlat.new()
	style.bg_color = Color("1b1f2a")
	panel.add_theme_stylebox_override("panel", style)
	var margin := MarginContainer.new()
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	panel.add_child(margin)
	return margin


func _add_label(parent: Control, font_size := 15, color := Color("e6e9f0")) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _add_buttons(parent: Control, texts: Array[String], on_pressed: Signal) -> Array[Button]:
	var group := ButtonGroup.new()
	var selected := StyleBoxFlat.new()
	selected.bg_color = Color("3d6f94")
	selected.set_corner_radius_all(3)
	selected.set_content_margin_all(4)
	var buttons: Array[Button] = []
	for i in texts.size():
		var button := Button.new()
		button.text = texts[i]
		button.toggle_mode = true
		button.button_group = group
		for state: String in ["pressed", "hover_pressed"]:
			button.add_theme_stylebox_override(state, selected)
		button.focus_mode = Control.FOCUS_NONE  # sinon Espace activerait le bouton
		button.pressed.connect(func() -> void:
			button_pressed.emit()
			on_pressed.emit(i))
		parent.add_child(button)
		buttons.append(button)
	return buttons


func _build_top_bar() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_add_bar(PRESET_TOP_WIDE, 0, 0, 0, TOP_HEIGHT).add_child(row)
	_stock_label = _add_label(row, 17)
	_stock_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_storm_label = _add_label(row, 17)
	_storm_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_time_label = _add_label(row, 17)
	var gap := Control.new()
	gap.custom_minimum_size.x = 16
	row.add_child(gap)
	_speed_buttons = _add_buttons(row, SPEEDS, speed_chosen)
	var menu_button := Button.new()
	menu_button.text = "Menu"
	menu_button.focus_mode = Control.FOCUS_NONE
	menu_button.pressed.connect(func() -> void:
		button_pressed.emit()
		menu_requested.emit())
	row.add_child(menu_button)


func _build_bottom_bar() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_add_bar(PRESET_BOTTOM_WIDE, 0, -BOTTOM_HEIGHT, 0, 0).add_child(row)
	_tool_buttons = _add_buttons(row, TOOLS, tool_chosen)
	var ship_button := Button.new()
	ship_button.text = "Épave (V)"
	ship_button.focus_mode = Control.FOCUS_NONE
	ship_button.pressed.connect(func() -> void:
		button_pressed.emit()
		ship_requested.emit())
	row.add_child(ship_button)
	_alert_button = Button.new()
	_alert_button.text = "À l'abri ! (A)"
	_alert_button.toggle_mode = true
	_alert_button.focus_mode = Control.FOCUS_NONE
	var active := StyleBoxFlat.new()
	active.bg_color = Color("b5532f")
	active.set_corner_radius_all(3)
	active.set_content_margin_all(4)
	for state: String in ["pressed", "hover_pressed"]:
		_alert_button.add_theme_stylebox_override(state, active)
	_alert_button.pressed.connect(func() -> void:
		button_pressed.emit()
		alert_requested.emit())
	row.add_child(_alert_button)
	_hint_label = _add_label(row, 14, Color("a9b2c3"))
	_hint_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _build_sidebar() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_add_bar(PRESET_RIGHT_WIDE, -SIDEBAR_WIDTH, TOP_HEIGHT, 0, -BOTTOM_HEIGHT).add_child(column)
	_add_label(column, 17).text = "Objectif"
	_goal_label = _add_label(column, 14, Color("a9b2c3"))
	_goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add_label(column, 17).text = "Colons"
	_cards = VBoxContainer.new()
	_cards.add_theme_constant_override("separation", 12)
	column.add_child(_cards)
	_add_label(column, 17).text = "Journal"
	_log_label = _add_label(column, 13, Color("a9b2c3"))
	_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_label.size_flags_vertical = SIZE_EXPAND_FILL
	_log_label.clip_text = true  # les messages les plus anciens s'effacent en bas


func _add_card(colonist: Colonist) -> void:
	var card := VBoxContainer.new()
	_cards.add_child(card)
	var header := HBoxContainer.new()
	card.add_child(header)
	var color: Color = $"../../WorldView".COLONIST_COLORS[_card_nodes.size() % 4]
	var name_label := _add_label(header, 15, color)
	name_label.text = colonist.name
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_card_nodes.append({
		colonist = colonist,
		status = _add_label(header, 13, Color("a9b2c3")),
		satiety = _add_gauge(card, "Satiété", Color("e0a045")),
		energy = _add_gauge(card, "Énergie", Color("5b9bd5")),
		health = _add_gauge(card, "Santé", Color("6cbf6c")),
	})


func _add_gauge(parent: Control, text: String, color: Color) -> ProgressBar:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := _add_label(row, 12, Color("a9b2c3"))
	label.text = text
	label.custom_minimum_size.x = 56
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	bar.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.size_flags_vertical = SIZE_SHRINK_CENTER
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("fill", fill)
	row.add_child(bar)
	return bar


func _build_end_screen() -> void:
	_end_screen = ColorRect.new()
	_end_screen.color = Color(0.03, 0.04, 0.08, 0.8)
	add_child(_end_screen)
	_end_screen.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_end_screen.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	center.add_child(column)
	_end_title = _add_label(column, 40)
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_text = _add_label(column, 18)
	_end_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var button := Button.new()
	button.text = "Nouvelle partie"
	button.pressed.connect(func() -> void: restart_requested.emit())
	column.add_child(button)
	_end_screen.hide()
