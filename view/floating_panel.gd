class_name FloatingPanel
extends PanelContainer
## Base des panneaux posés sur la carte : fond, titre et bouton « Fermer ».

## Contenu du panneau, sous le titre.
var column: VBoxContainer
var title: Label


func _ready() -> void:
	position = Vector2(12, 56)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("1b1f2aee")
	style.set_corner_radius_all(6)
	style.set_content_margin_all(14)
	add_theme_stylebox_override("panel", style)
	column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	title = add_label(header, 19)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	var close := add_button(header)
	close.text = "Fermer"
	close.pressed.connect(hide)
	hide()


func add_label(parent: Control, font_size: int, color := Color.WHITE) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.modulate = color
	parent.add_child(label)
	return label


func add_button(parent: Control) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	parent.add_child(button)
	return button
