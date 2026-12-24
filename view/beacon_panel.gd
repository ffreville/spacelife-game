extends FloatingPanel
## Panneau de la balise : les fragments retrouvés, les fouilles en cours et la construction finale.

signal dig_toggled
signal building_chosen(data: BuildingData)

const BEACON := preload("res://data/buildings/beacon.tres")

var _colony: Colony
var _fragments: Array[Label] = []
var _state: Label
var _progress: ProgressBar
var _dig: Button
var _build: Button


func _ready() -> void:
	super()
	custom_minimum_size.x = 460
	title.text = "La balise"
	var intro := add_label(column, 14, Color("a9b2c3"))
	intro.text = "Une ancienne balise, brisée en trois. Rebâtie, elle pourrait appeler à travers les étoiles."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for planet in Colony.PLANETS:
		_fragments.append(add_label(column, 16))
	_state = add_label(column, 14)
	_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_progress = ProgressBar.new()
	_progress.custom_minimum_size.y = 16
	column.add_child(_progress)
	_dig = add_button(column)
	_dig.custom_minimum_size.y = 36
	_dig.pressed.connect(func() -> void: dig_toggled.emit())
	_build = add_button(column)
	_build.custom_minimum_size.y = 36
	_build.pressed.connect(func() -> void: building_chosen.emit(BEACON))


func setup(colony: Colony) -> void:
	_colony = colony
	hide()


func refresh() -> void:
	if not visible:
		return
	if size.y > get_combined_minimum_size().y:
		reset_size()
	for i in Colony.PLANETS.size():
		var planet := Colony.PLANETS[i]
		var found := planet.fragment_id in _colony.fragments
		_fragments[i].text = "%s : %s" % [planet.fragment_name,
				"retrouvé" if found else "enfoui sur %s" % planet.display_name]
		_fragments[i].modulate = Color("6ff0e0") if found else Color("8b93a3")
	var complete := _colony.has_all_fragments()
	var site := _colony.beacon()
	_dig.visible = _colony.can_dig()
	_dig.text = "Suspendre les fouilles" if _colony.dig_ordered else "Fouiller la ruine"
	_build.visible = complete and site == null
	_build.text = "Choisir l'emplacement : %s" % BEACON.cost_text()
	_build.disabled = not _colony.can_afford(BEACON)
	_progress.visible = _colony.can_dig() or site != null
	_progress.value = (site.progress() if site else _colony.dig_progress()) * 100.0
	_state.text = _state_text(complete, site)


func _state_text(complete: bool, site: Building) -> String:
	if site:
		return "La balise se dresse. Une fois achevée, l'aventure sera accomplie."
	if complete:
		return "Les trois fragments sont réunis. Dresser la balise terminera l'aventure."
	if _colony.can_dig():
		return "Une ruine affleure sur %s. Compter %d h de fouilles à une personne ; jusqu'à %d peuvent s'y mettre." % [
			_colony.planet.display_name, roundi(_colony.planet.dig_hours), Colony.MAX_DIGGERS]
	return "Plus rien à trouver ici : les autres fragments attendent sur d'autres planètes. Réparez le vaisseau."
