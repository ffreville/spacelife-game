extends FloatingPanel
## Panneau d'une capsule de survie : qui est à bord, et faut-il y aller ?

signal rescue_toggled

var _colony: Colony
var _who: Label
var _quirk: Label
var _oxygen: Label
var _cost: Label
var _rescue: Button


func _ready() -> void:
	super()
	custom_minimum_size.x = 380
	title.text = "Capsule de survie"
	_who = add_label(column, 16)
	_quirk = add_label(column, 14, Color("ffd166"))
	_quirk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_oxygen = add_label(column, 15)
	_cost = add_label(column, 14, Color("a9b2c3"))
	_cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rescue = add_button(column)
	_rescue.pressed.connect(func() -> void: rescue_toggled.emit())


func setup(colony: Colony) -> void:
	_colony = colony
	hide()


func refresh() -> void:
	if not visible:
		return
	var pod := _colony.pod
	if pod == null:
		hide()
		return
	_who.text = "%s, métier : %s" % [pod.survivor.name, Colonist.WORK_NAMES[pod.survivor.profession].to_lower()]
	_quirk.text = "%s. %s" % [pod.survivor.quirk.display_name, pod.survivor.quirk.description]
	_oxygen.text = "Air restant : %d h" % ceili(pod.oxygen)
	_oxygen.modulate = Color("ff8a6b") if pod.oxygen < 6.0 else Color.WHITE
	_cost.text = "%d rations à bord. Il faudra ensuite une place à l'abri et de quoi nourrir une personne de plus." \
			% _colony.planet.pod_food
	_rescue.text = "Annuler le sauvetage" if pod.rescue_ordered else "Envoyer quelqu'un"
