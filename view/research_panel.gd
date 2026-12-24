extends FloatingPanel
## Panneau des technologies : une colonne par branche.

signal study_chosen(tech: TechData)

const BRANCH_COLORS: Dictionary[String, Color] = {
	"Survie": Color("6cbf6c"), "Nourriture": Color("e0a045"), "Technique": Color("5b9bd5")}

var _colony: Colony
var _state: Label
## Même ordre que [constant Colony.TECHS].
var _cards: Array[Dictionary] = []


func _ready() -> void:
	super()
	title.text = "Recherche"
	_state = add_label(column, 14, Color("ffd166"))
	var branches := HBoxContainer.new()
	branches.add_theme_constant_override("separation", 22)
	column.add_child(branches)
	var lists: Dictionary[String, VBoxContainer] = {}
	for branch in BRANCH_COLORS:
		var list := VBoxContainer.new()
		list.custom_minimum_size.x = 270
		list.add_theme_constant_override("separation", 14)
		branches.add_child(list)
		add_label(list, 16, BRANCH_COLORS[branch]).text = branch
		lists[branch] = list
	for tech in Colony.TECHS:
		_add_card(lists[tech.branch], tech)


func setup(colony: Colony) -> void:
	_colony = colony
	hide()


func refresh() -> void:
	if not visible:
		return
	if size.y > get_combined_minimum_size().y:  # texte mesuré trop étroit au premier affichage
		reset_size()
	_state.text = _state_text()
	for i in Colony.TECHS.size():
		var tech := Colony.TECHS[i]
		var card := _cards[i]
		var known := tech.id in _colony.researched
		var progress := _colony.research_progress(tech)
		card.progress.value = progress * 100.0
		card.progress.visible = progress > 0.0 and not known
		card.button.disabled = not _colony.can_study(tech) or tech == _colony.studying
		card.box.modulate.a = 0.55 if not known and not _colony.can_study(tech) else 1.0
		if known:
			card.button.text = "Acquis"
		elif tech == _colony.studying:
			card.button.text = "À l'étude"
		elif not _colony.can_study(tech):
			card.button.text = "Après : %s" % tech.requires.display_name.to_lower()
		else:
			card.button.text = "%s (%d h)" % ["Reprendre" if progress > 0.0 else "Étudier",
					ceili(tech.research_hours * (1.0 - progress))]


func _state_text() -> String:
	if _colony.researched.size() == Colony.TECHS.size():
		return "Vous avez tout découvert."
	if _colony.lab() == null:
		return "Il faut un labo terminé pour étudier (B). Vous pouvez déjà choisir un sujet."
	if _colony.studying == null:
		return "Le labo attend : choisissez un sujet."
	var names := _colony.researchers().map(func(c: Colonist) -> String: return c.name)
	if names.is_empty():
		return "Personne au labo pour l'instant : mettez « Recherche » sur « D'abord » pour quelqu'un (E)."
	return "Au labo : %s." % " et ".join(names)


func _add_card(parent: Control, tech: TechData) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	parent.add_child(box)
	add_label(box, 16).text = tech.display_name
	var description := add_label(box, 13, Color("a9b2c3"))
	description.text = tech.description
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var progress := ProgressBar.new()
	progress.custom_minimum_size.y = 14
	progress.add_theme_font_size_override("font_size", 11)
	box.add_child(progress)
	var button := add_button(box)
	button.pressed.connect(func() -> void: study_chosen.emit(tech))
	_cards.append({box = box, progress = progress, button = button})
