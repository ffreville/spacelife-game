extends FloatingPanel
## Événement en cours : le récit, les réponses possibles, puis ce qui s'est passé.

## Une réponse vient d'être donnée.
signal answered

const MAX_CHOICES := 3

var _colony: Colony
var _text: Label
var _rows: Array[Dictionary] = []
var _deadline: Label
var _done: Button
## Récit de la réponse donnée, à lire avant de fermer.
var _story := ""


func _ready() -> void:
	super()
	custom_minimum_size.x = 520
	_text = add_label(column, 16)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i in MAX_CHOICES:
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		column.add_child(row)
		var button := add_button(row)
		button.custom_minimum_size.y = 36
		button.pressed.connect(_on_answer.bind(i))
		_rows.append({row = row, button = button, hint = add_label(row, 13, Color("ffd166"))})
	_deadline = add_label(column, 13, Color("a9b2c3"))
	_deadline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_done = add_button(column)
	_done.text = "Continuer"
	_done.custom_minimum_size.y = 36
	_done.pressed.connect(hide)
	visibility_changed.connect(func() -> void:
		if not visible:
			_story = "")


func setup(colony: Colony) -> void:
	_colony = colony
	hide()


func _on_answer(index: int) -> void:
	_story = _colony.answer(index)
	answered.emit()


func refresh() -> void:
	if not visible:
		return
	var event := _colony.event
	if event == null and _story == "":  # réglé sans le joueur
		hide()
		return
	if size.y > get_combined_minimum_size().y:
		reset_size()
	var pending := _story == ""
	if pending:
		title.text = event.title
	_text.text = _colony.event_text(event.text) if pending else _story
	_done.visible = not pending
	_deadline.visible = pending
	for i in MAX_CHOICES:
		var row := _rows[i]
		row.row.visible = pending and i < event.choices.size()
		if row.row.visible:
			var hint := event.choices[i].hint()
			row.button.text = _colony.event_text(event.choices[i].label)
			row.button.disabled = not _colony.can_answer(i)
			row.hint.text = hint
			row.hint.visible = hint != ""
	if pending:
		_deadline.text = "Sans réponse d'ici %d h : « %s »." % [
			ceili(_colony.event_deadline - _colony.elapsed_hours()), _colony.event_text(event.choices[-1].label).to_lower()]
