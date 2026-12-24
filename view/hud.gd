extends Control
## Barre d'état, panneau des colons, outils et écran de fin.

signal tool_chosen(tool: int)
signal speed_chosen(index: int)
signal restart_requested
signal menu_requested
signal ship_requested
signal alert_requested
signal team_requested
signal pod_requested
signal research_requested
signal event_requested
signal beacon_requested
## N'importe quel bouton de la barre a été cliqué.
signal button_pressed

const SIDEBAR_WIDTH := 248
const TOP_HEIGHT := 44
const BOTTOM_HEIGHT := 60
const MAX_LOGS := 6
# Même ordre que l'enum Tool de main.gd.
const TOOLS: Array[String] = ["Observer (Échap)", "Récolter (R)", "Construire (B)",
	"Maison (U)", "Annuler (X)"]
const HINTS: Array[String] = [
	"Survolez la carte pour l'inspecter.",
	"Glissez sur des arbres, rochers ou buissons à récolter.",
	"%s : cliquez sur une zone libre de %d x %d.",
	"Cliquez sur un abri terminé pour en faire une maison : 15 bois, 10 métal.",
	"Glissez pour annuler des récoltes ou des chantiers (remboursés).",
]
const GAUGES: Array[String] = ["Satiété", "Énergie", "Santé", "Moral"]
const GAUGE_COLORS: Array[Color] = [Color("e0a045"), Color("5b9bd5"), Color("6cbf6c"), Color("c58af0")]
const SPEEDS: Array[String] = ["Pause", "x1", "x2", "x4"]

var _colony: Colony
var _logs: Array[String] = []
var _tool := 0
var _build_data: BuildingData

var _stock_label: Label
var _time_label: Label
var _storm_label: Label
var _alert_button: Button
var _pod_button: Button
var _research_button: Button
var _event_button: Button
var _beacon_button: Button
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
	_card_nodes.clear()
	_log_label.text = ""


func add_log(text: String) -> void:
	_logs.push_front(text)
	_logs.resize(mini(_logs.size(), MAX_LOGS))
	_log_label.text = "\n".join(_logs)


func show_tool(tool: int, build_data: BuildingData) -> void:
	_tool = tool
	_build_data = build_data
	_tool_buttons[tool].button_pressed = true  # le groupe relâche les autres


func show_speed(index: int) -> void:
	_speed_buttons[index].button_pressed = true


func refresh(hovered: Vector2i) -> void:
	_stock_label.text = "Bois  %d      Métal  %d      Nourriture  %d" % [
		_colony.stock[&"wood"], _colony.stock[&"metal"], _colony.stock[&"food"]]
	_time_label.text = "%s    %s" % [_colony.planet.display_name, date_text()]
	_goal_label.text = _goal_text() + _beacon_goal()
	_storm_label.text = _storm_text()
	_storm_label.modulate = Color("ff8a6b") if _colony.is_storm() or _colony.is_hot() else Color("ffd166")
	_alert_button.set_pressed_no_signal(_colony.alert)
	var info := _describe(hovered)
	if _tool == 0 and info:
		_hint_label.text = info
	elif _tool == 2:
		_hint_label.text = HINTS[_tool] % [_build_data.display_name, _build_data.size.x, _build_data.size.y]
	else:
		_hint_label.text = HINTS[_tool]
	# En couleur quand le labo n'a plus rien à étudier.
	var waiting := _colony.lab() != null and _colony.studying == null \
			and _colony.researched.size() < Colony.TECHS.size()
	_research_button.modulate = Color("ffd166") if waiting else Color.WHITE
	# En couleur quand il ne manque plus que de la bâtir.
	_beacon_button.modulate = Color("6ff0e0") if _colony.has_all_fragments() and _colony.beacon() == null else Color.WHITE
	_event_button.visible = _colony.event != null
	_pod_button.visible = _colony.pod != null
	if _colony.pod:
		_pod_button.text = "Capsule : %d h d'air (C)" % ceili(_colony.pod.oxygen)
	if _card_nodes.size() != _colony.alive_count():
		_rebuild_cards()
	for card in _card_nodes:
		var c: Colonist = card.colonist
		card.status.text = c.status()
		card.satiety.value = c.satiety
		card.energy.value = c.energy
		card.health.value = c.health
		card.morale.value = c.morale


func date_text() -> String:
	var hour := _colony.hour()
	return "Jour %d    %02d:%02d" % [_colony.day(), int(hour), int(fmod(hour, 1.0) * 6.0) * 10]


func _storm_text() -> String:
	if _colony.is_storm():
		return "Tempête : encore %d h" % ceili(_colony.storm_end - _colony.elapsed_hours())
	if _colony.is_storm_forecast():
		return "Tempête dans %d h" % ceili(_colony.storm_start - _colony.elapsed_hours())
	if _colony.is_hot():
		return "Soleil brûlant : encore %d h" % ceili(Colony.HEAT_END - _colony.hour())
	return ""


## Guide les premières minutes, tant que rien n'est construit. Déduit de l'état : rien à sauvegarder.
func _first_steps() -> String:
	if not _colony.buildings.is_empty() or _colony.is_ship_gone():
		return ""
	var wood: int = _colony.stock[&"wood"]
	if _colony.planet.day_cold_per_hour > 0.0:
		return "Premiers pas : la coque vous abrite la nuit. De jour, posez un brasero (B) là où l'équipe récolte."
	if _colony.planet.heat_per_hour > 0.0:
		return "Premiers pas : le soleil brûle de 11 h à 17 h. Tendez une toile (B) là où l'équipe récolte, ou rentrez (A)."
	if wood >= 10:
		return "Premiers pas : construisez un abri avant la nuit. Appuyez sur B, puis choisissez sa place."
	if _colony.marked.is_empty():
		return "Premiers pas : appuyez sur R, puis glissez sur des arbres et des buissons pour les récolter."
	return "Premiers pas : l'équipe récolte. Il faut 10 bois pour un abri (%d / 10)." % wood


func _goal_text() -> String:
	var first_steps := _first_steps()
	if first_steps:
		return first_steps
	if _colony.is_ship_gone():
		return "Fonder une colonie :\n- maisons : %d / %d places\n- réserves : %d / %d nourriture" % [
			_colony.house_beds(), _colony.alive_count(), _colony.stock[&"food"], _colony.settle_food()]
	if _colony.repaired_count() == _colony.ship.size():
		return "Le vaisseau est prêt : décollez depuis le panneau Épave, avec %d nourriture à bord." % _colony.departure_food()
	var text := "Réparer le vaisseau pour repartir (%d / %d), ou le démonter et rester." % [
		_colony.repaired_count(), _colony.ship.size()]
	if _colony.planet.day_cold_per_hour > 0.0:
		return text + "\nLe froid blesse même le jour : un brasero (B) protège ceux qui travaillent autour."
	if _colony.planet.heat_per_hour > 0.0:
		return text + "\nLe soleil blesse de 11 h à 17 h, sauf à l'ombre d'une toile (B) ou à l'abri (A)."
	return text if _colony.is_camp_heated() else text + "\nLes nuits dehors sont glaciales !"


## Rappel du but à long terme, une fois les premiers pas passés.
func _beacon_goal() -> String:
	if _first_steps():
		return ""
	if _colony.beacon():
		return "\nLa balise est allumée !" if _colony.finished else "\nLa balise est en chantier."
	if _colony.has_all_fragments():
		return "\nLes trois fragments sont réunis : dressez la balise (F) !"
	if _colony.can_dig():
		return "\nUne ruine à fouiller (F) : %d / %d fragments." % [_colony.fragments.size(), Colony.PLANETS.size()]
	return ""


func _describe(cell: Vector2i) -> String:
	for c in _colony.colonists:
		if c.alive and c.cell() == cell:
			return "%s (%s). %s : %s" % [c.name, Colonist.WORK_NAMES[c.profession].to_lower(),
				c.quirk.display_name.to_lower(), c.quirk.description.to_lower()]
	if _colony.pod and _colony.pod.cell == cell:
		return "Capsule de survie : cliquez pour voir qui est à bord"
	var building := _colony.building_at(cell)
	if building:
		if building.target:
			return "Chantier : %s (%d %%)" % [building.target.display_name, building.progress() * 100]
		var text := building.data.display_name
		if building.is_field():
			text += " : prêt à récolter" if building.is_ripe() \
					else " : récolte dans %d h" % ceili(building.data.grow_hours - building.growth)
		elif building.data.beds > 0:
			text += " : %d places" % building.data.beds
		elif building.data.research_desks > 0:
			text += " : %s, %d %%" % [_colony.studying.display_name.to_lower(),
				_colony.research_progress(_colony.studying) * 100] if _colony.studying else " : cliquez pour choisir un sujet"
		return text if building.integrity >= 100.0 else text + ", solidité %d %%" % ceili(building.integrity)
	if _colony.ruin_area().has_point(cell):
		return "Ruine : fouilles à %d %%, cliquez pour les diriger" % (_colony.dig_progress() * 100) if _colony.can_dig() \
				else "Ruine : le fragment a été retrouvé"
	match _colony.features.get(cell, Colony.Feature.NONE):
		Colony.Feature.TREE: return "Arbre : %d bois" % _colony.yield_of(Colony.Feature.TREE)
		Colony.Feature.ROCK: return "Rocher : %d métal" % _colony.yield_of(Colony.Feature.ROCK)
		Colony.Feature.BUSH:
			if _colony.regrowing.has(cell):
				return "Buisson vide : repousse dans %d h" % ceili(_colony.regrowing[cell])
			return "Buisson : 2 nourriture, puis repousse"
		Colony.Feature.WRECK: return "Stock de la colonie" if _colony.is_ship_gone() else "Épave : cliquez pour réparer ou démonter"
	return ""


func show_end() -> void:
	var alive := _colony.alive_count()
	var days := _colony.past_days + _colony.day()
	var stage := "" if _colony.journey == 1 else " Planètes visitées : %d, jours en tout : %d." % [_colony.journey, days]
	var people := "%d survivant%s" % [alive, "s" if alive > 1 else ""]
	match _colony.ending:
		&"departure":
			_end_title.text = "Décollage réussi !"
			_end_text.text = "%s en route vers les étoiles, au jour %d.%s" % [people, _colony.day(), stage]
		&"settled":
			_end_title.text = "Une colonie est née !"
			_end_text.text = "%s, chez soi sur %s, au jour %d.%s" % [people, _colony.planet.display_name, _colony.day(), stage]
		&"beacon":
			_end_title.text = "La balise s'illumine !"
			_end_text.text = "Quelque part, on a répondu. %s, au jour %d sur %s.%s" % [people, _colony.day(), _colony.planet.display_name, stage]
		_:
			_end_title.text = "Colonie perdue"
			_end_text.text = "Plus personne n'est en vie sur %s, au jour %d.%s" % [_colony.planet.display_name, _colony.day(), stage]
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
	_pod_button = Button.new()
	_pod_button.focus_mode = Control.FOCUS_NONE
	_pod_button.modulate = Color("8fe3ff")
	_pod_button.pressed.connect(func() -> void:
		button_pressed.emit()
		pod_requested.emit())
	row.add_child(_pod_button)
	_event_button = Button.new()
	_event_button.text = "Événement (N)"
	_event_button.focus_mode = Control.FOCUS_NONE
	_event_button.modulate = Color("ffd166")
	_event_button.pressed.connect(func() -> void:
		button_pressed.emit()
		event_requested.emit())
	row.add_child(_event_button)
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
	var team_button := Button.new()
	team_button.text = "Équipe (E)"
	team_button.focus_mode = Control.FOCUS_NONE
	team_button.pressed.connect(func() -> void:
		button_pressed.emit()
		team_requested.emit())
	row.add_child(team_button)
	_research_button = Button.new()
	_research_button.text = "Recherche (T)"
	_research_button.focus_mode = Control.FOCUS_NONE
	_research_button.pressed.connect(func() -> void:
		button_pressed.emit()
		research_requested.emit())
	row.add_child(_research_button)
	_beacon_button = Button.new()
	_beacon_button.text = "Balise (F)"
	_beacon_button.focus_mode = Control.FOCUS_NONE
	_beacon_button.pressed.connect(func() -> void:
		button_pressed.emit()
		beacon_requested.emit())
	row.add_child(_beacon_button)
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
	var legend := HBoxContainer.new()
	column.add_child(legend)
	for i in GAUGES.size():
		var label := _add_label(legend, 12, GAUGE_COLORS[i])
		label.text = GAUGES[i]
		label.size_flags_horizontal = SIZE_EXPAND_FILL
	_cards = VBoxContainer.new()
	_cards.add_theme_constant_override("separation", 8)
	column.add_child(_cards)
	_add_label(column, 17).text = "Journal"
	_log_label = _add_label(column, 13, Color("a9b2c3"))
	_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_label.size_flags_vertical = SIZE_EXPAND_FILL
	_log_label.clip_text = true  # les messages les plus anciens s'effacent en bas


## Seules les personnes en vie ont une fiche.
func _rebuild_cards() -> void:
	for child in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	_card_nodes.clear()
	for i in _colony.colonists.size():
		if _colony.colonists[i].alive:
			_add_card(_colony.colonists[i], WorldView.colonist_color(i))


func _add_card(colonist: Colonist, color: Color) -> void:
	var card := VBoxContainer.new()
	card.add_theme_constant_override("separation", 1)
	_cards.add_child(card)
	var header := HBoxContainer.new()
	card.add_child(header)
	var name_label := _add_label(header, 15, color)
	name_label.text = colonist.name
	var job := _add_label(header, 12, Color("a9b2c3"))
	job.text = Colonist.WORK_NAMES[colonist.profession].to_lower()
	job.size_flags_horizontal = SIZE_EXPAND_FILL
	var status := _add_label(header, 13, Color("a9b2c3"))
	var gauges := HBoxContainer.new()
	card.add_child(gauges)
	_card_nodes.append({
		colonist = colonist,
		status = status,
		satiety = _add_gauge(gauges, GAUGE_COLORS[0]),
		energy = _add_gauge(gauges, GAUGE_COLORS[1]),
		health = _add_gauge(gauges, GAUGE_COLORS[2]),
		morale = _add_gauge(gauges, GAUGE_COLORS[3]),
	})


func _add_gauge(parent: Control, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	bar.size_flags_horizontal = SIZE_EXPAND_FILL
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("fill", fill)
	parent.add_child(bar)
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
