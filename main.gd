extends Node
## Relie la simulation, l'affichage et les commandes du joueur.

enum Tool { SELECT, GATHER, BUILD, UPGRADE, CANCEL }

const SPEEDS: Array[float] = [0.0, 1.0, 2.0, 4.0]
const MAX_TICKS_PER_FRAME := 20
## Durée du décollage avant l'écran de fin.
const LAUNCH_SECONDS := 4.0
## Durée du signal de la balise avant l'écran de fin.
const BEAM_SECONDS := 5.0
const AUTOSAVE_SECONDS := 20.0

@export var planet: PlanetData

var colony: Colony
var tool := Tool.SELECT
## Bâtiment à poser avec l'outil BUILD.
var build_data: BuildingData
var speed_index := 1

var _last_speed := 1
var _time_bank := 0.0
var _since_save := 0.0
## Le jeu s'est mis en pause tout seul pour un événement.
var _paused_for_event := false
var _drag_start := Vector2i(-1, -1)

@onready var world: Node2D = $WorldView
@onready var hud: Control = $UI/Hud
@onready var ship_panel: FloatingPanel = $UI/ShipPanel
@onready var team_panel: FloatingPanel = $UI/TeamPanel
@onready var pod_panel: FloatingPanel = $UI/PodPanel
@onready var build_panel: FloatingPanel = $UI/BuildPanel
@onready var research_panel: FloatingPanel = $UI/ResearchPanel
@onready var event_panel: FloatingPanel = $UI/EventPanel
@onready var beacon_panel: FloatingPanel = $UI/BeaconPanel
@onready var panels: Array[FloatingPanel] = [ship_panel, team_panel, pod_panel, build_panel, research_panel,
	event_panel, beacon_panel]
@onready var travel: ColorRect = $UI/Travel
@onready var menu: ColorRect = $UI/Menu
@onready var sound: Node = $Sound


func _ready() -> void:
	hud.tool_chosen.connect(choose_tool)
	build_panel.building_chosen.connect(_on_building_chosen)
	hud.speed_chosen.connect(set_speed)
	hud.restart_requested.connect(new_game)
	hud.menu_requested.connect(open_menu)
	hud.alert_requested.connect(toggle_alert)
	world.thundered.connect(sound.play.bind(&"thunder"))
	hud.button_pressed.connect(sound.play.bind(&"click"))
	hud.ship_requested.connect(toggle_panel.bind(ship_panel))
	hud.team_requested.connect(toggle_panel.bind(team_panel))
	hud.pod_requested.connect(toggle_panel.bind(pod_panel))
	hud.event_requested.connect(toggle_panel.bind(event_panel))
	event_panel.answered.connect(sound.play.bind(&"place"))
	event_panel.visibility_changed.connect(_on_event_panel_toggled)
	hud.beacon_requested.connect(toggle_panel.bind(beacon_panel))
	beacon_panel.dig_toggled.connect(_on_dig_toggled)
	beacon_panel.building_chosen.connect(_on_building_chosen)
	hud.research_requested.connect(toggle_panel.bind(research_panel))
	research_panel.study_chosen.connect(_on_study_chosen)
	pod_panel.rescue_toggled.connect(_on_rescue_toggled)
	ship_panel.ordered.connect(_on_ship_ordered)
	menu.new_game_requested.connect(new_game)
	menu.continue_requested.connect(_on_continued)
	travel.landed.connect(_on_landed)
	travel.stopped.connect(_on_travel_stopped)
	travel.button_pressed.connect(sound.play.bind(&"click"))
	menu.volume_changed.connect(sound.set_volume)
	menu.closed.connect(_on_menu_closed)
	var saved := SaveGame.read()
	if saved:
		_start(saved, "Partie reprise.")
		menu.open(true, "En vol : choisissez une destination." if saved.finished
				else "Partie sauvegardée : %s" % hud.date_text(), sound.volumes)
	else:
		_start(Colony.new(planet, randi()), "")
		menu.open(false, "Survivez au crash. Bâtissez. Repartez.", sound.volumes)


func new_game() -> void:
	_start(Colony.new(planet, randi()), "Le vaisseau s'est écrasé. Tout le monde est vivant.")
	save_game()


## Une partie quittée en plein vol reprend au choix de la destination.
func _on_continued() -> void:
	if colony.finished:
		world.start_launch()
		travel.open(colony)


func _on_landed(destination: PlanetData, cargo: Dictionary[StringName, int]) -> void:
	_start(colony.travel_to(destination, cargo, randi()),
			"Atterrissage brutal sur %s. Seule la coque a tenu." % destination.display_name)
	sound.play(&"pod")
	save_game()


func _on_travel_stopped() -> void:
	SaveGame.erase()
	sound.play(&"victory")
	hud.show_end()


func open_menu() -> void:
	if colony.finished or menu.visible:
		return
	save_game()
	menu.open(true, "Partie sauvegardée : %s" % hud.date_text(), sound.volumes)


func _on_menu_closed() -> void:
	sound.save_volumes()
	sound.play(&"click")


func save_game() -> void:
	_since_save = 0.0
	if not colony.finished:
		_write_save()


func _write_save() -> void:
	var error := SaveGame.write(colony)
	if error != OK:
		hud.add_log("Sauvegarde impossible (%s)." % error_string(error))


func _notification(what: int) -> void:
	# Fermeture de la fenêtre, ou onglet du navigateur quitté.
	# Tant que le menu est ouvert, rien n'a changé depuis la dernière sauvegarde.
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT] \
			and is_node_ready() and not menu.visible:
		save_game()


func _on_ended(ending: StringName) -> void:
	_close_panels()
	if ending == &"departure":
		_write_save()  # fermer le jeu en vol ne doit rien perdre
		world.start_launch()
		await get_tree().create_timer(LAUNCH_SECONDS).timeout
		travel.open(colony)
		return
	SaveGame.erase()
	sound.play(&"defeat" if ending == &"lost" else &"victory")
	if ending == &"beacon":
		await get_tree().create_timer(BEAM_SECONDS).timeout
	hud.show_end()


## Ouvre ou ferme un panneau ; un seul est ouvert à la fois.
func toggle_panel(panel: FloatingPanel) -> void:
	var opening := not panel.visible and not colony.finished and (panel != pod_panel or colony.pod != null) \
			and (panel != event_panel or colony.event != null)
	_close_panels()
	panel.visible = opening


## Renvoie vrai si un panneau était ouvert.
func _close_panels() -> bool:
	var was_open := panels.any(func(p: FloatingPanel) -> bool: return p.visible)
	for panel in panels:
		panel.hide()
	return was_open


func _on_dig_toggled() -> void:
	colony.toggle_dig()
	sound.play(&"place")


func _on_rescue_toggled() -> void:
	colony.toggle_rescue()
	sound.play(&"place")


## Un événement s'affiche aussitôt et suspend le temps jusqu'à la fermeture du panneau.
func _on_event_started() -> void:
	_close_panels()
	event_panel.show()


func _on_event_panel_toggled() -> void:
	if event_panel.visible and speed_index != 0:
		_paused_for_event = true
		_time_bank = 0.0
		set_speed(0)
	elif not event_panel.visible and _paused_for_event:
		_paused_for_event = false
		if speed_index == 0:
			set_speed(_last_speed)


func _on_study_chosen(tech: TechData) -> void:
	colony.study(tech)
	sound.play(&"place")


func toggle_alert() -> void:
	if colony.finished:
		return
	colony.alert = not colony.alert
	var missing := colony.missing_refuges()
	if colony.alert and missing > 0:
		sound.play(&"error")
		hud.add_log("Il manque %d place%s à l'abri." % [missing, "s" if missing > 1 else ""])


func _on_ship_ordered(kind: StringName, index: int) -> void:
	match kind:
		&"repair": colony.repair(index)
		&"salvage": colony.salvage(index)
		&"cancel": colony.cancel_ship_job(index)
		&"launch": colony.launch()
	if kind != &"launch":
		sound.play(&"place")


func _start(new_colony: Colony, message: String) -> void:
	colony = new_colony
	colony.sounded.connect(sound.play)
	colony.ended.connect(_on_ended)
	colony.talked.connect(world.show_talk)
	colony.event_started.connect(_on_event_started)
	_time_bank = 0.0
	_drag_start = Vector2i(-1, -1)
	hud.setup(colony)
	if message:
		hud.add_log(message)
	world.setup(colony)
	for panel in panels:
		panel.setup(colony)
	set_speed(1)
	set_tool(Tool.SELECT)


func set_speed(index: int) -> void:
	if index > 0:
		_last_speed = index
	speed_index = index
	hud.show_speed(index)


## Construire passe d'abord par le choix du bâtiment ; les autres outils sont immédiats.
func choose_tool(new_tool: Tool) -> void:
	if new_tool == Tool.BUILD:
		set_tool(Tool.SELECT)
		toggle_panel(build_panel)
	else:
		set_tool(new_tool)


func _on_building_chosen(data: BuildingData) -> void:
	_close_panels()
	build_data = data
	sound.play(&"click")
	set_tool(Tool.BUILD)


func set_tool(new_tool: Tool) -> void:
	tool = new_tool
	_drag_start = Vector2i(-1, -1)
	hud.show_tool(tool, build_data)


func _process(delta: float) -> void:
	var step := 1.0 / Colony.TICKS_PER_SECOND
	if not menu.visible:
		_time_bank = minf(_time_bank + delta * SPEEDS[speed_index], step * MAX_TICKS_PER_FRAME)
		while _time_bank >= step:
			_time_bank -= step
			colony.tick()
		_since_save += delta
		if _since_save >= AUTOSAVE_SECONDS:
			save_game()
	sound.set_ambience(world.darkness(), colony.storm_strength())
	_update_preview()
	world.refresh(_time_bank / step)
	hud.refresh(world.hovered_cell())
	for panel in panels:
		panel.refresh()


func _update_preview() -> void:
	var cell: Vector2i = world.hovered_cell()
	world.preview = Rect2i()
	world.preview_radius = 0.0
	match tool:
		Tool.GATHER, Tool.CANCEL:
			world.preview = _drag_area(cell) if _drag_start.x >= 0 else Rect2i(cell, Vector2i.ONE)
			world.preview_ok = tool == Tool.GATHER
		Tool.BUILD:
			world.preview = Rect2i(cell, build_data.size)
			world.preview_ok = colony.can_afford(build_data) and colony.is_area_free(build_data, cell)
			world.preview_radius = build_data.effect_radius()
		Tool.UPGRADE:
			var building := colony.building_at(cell)
			world.preview = Rect2i(building.cell, building.size) if building else Rect2i(cell, Vector2i.ONE)
			world.preview_ok = colony.can_upgrade(building)


func _drag_area(cell: Vector2i) -> Rect2i:
	var start := _drag_start.min(cell)
	return Rect2i(start, _drag_start.max(cell) - start + Vector2i.ONE)


func _unhandled_input(event: InputEvent) -> void:
	if menu.visible:
		if event.is_action_pressed("ui_cancel"):
			menu.dismiss()
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			set_tool(Tool.SELECT)
		elif event.button_index == MOUSE_BUTTON_LEFT and not colony.finished:
			_on_click(world.hovered_cell(), event.pressed)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_SPACE: set_speed(_last_speed if speed_index == 0 else 0)
			KEY_1: set_speed(1)
			KEY_2: set_speed(2)
			KEY_3: set_speed(3)
		match event.keycode:
			KEY_ESCAPE:
				if not _close_panels():
					if tool == Tool.SELECT:
						open_menu()
					else:
						set_tool(Tool.SELECT)
			KEY_R: choose_tool(Tool.GATHER)
			KEY_B: choose_tool(Tool.BUILD)
			KEY_U: set_tool(Tool.UPGRADE)
			KEY_X: set_tool(Tool.CANCEL)
			KEY_A: toggle_alert()
			KEY_V: toggle_panel(ship_panel)
			KEY_E: toggle_panel(team_panel)
			KEY_T: toggle_panel(research_panel)
			KEY_N: toggle_panel(event_panel)
			KEY_F: toggle_panel(beacon_panel)
			KEY_C: toggle_panel(pod_panel)


func _on_click(cell: Vector2i, pressed: bool) -> void:
	if tool in [Tool.GATHER, Tool.CANCEL]:
		if pressed:
			_drag_start = cell if colony.in_bounds(cell) else Vector2i(-1, -1)
		elif _drag_start.x >= 0:
			_apply_to_area(_drag_area(cell))
			_drag_start = Vector2i(-1, -1)
	elif pressed and colony.in_bounds(cell):
		if tool == Tool.SELECT:
			if colony.features.get(cell) == Colony.Feature.WRECK:
				toggle_panel(ship_panel)
			elif colony.pod and colony.pod.cell == cell:
				toggle_panel(pod_panel)
			elif colony.lab() and colony.building_at(cell) == colony.lab():
				toggle_panel(research_panel)
			elif colony.ruin_area().has_point(cell) or (colony.beacon() and colony.building_at(cell) == colony.beacon()):
				toggle_panel(beacon_panel)
		elif tool == Tool.BUILD:
			if colony.place(build_data, cell):
				sound.play(&"place")
				set_tool(Tool.SELECT)
			else:
				sound.play(&"error")
				hud.add_log("Impossible : place occupée ou ressources insuffisantes.")
		elif tool == Tool.UPGRADE:
			if colony.upgrade(colony.building_at(cell)):
				sound.play(&"place")
				set_tool(Tool.SELECT)
			else:
				sound.play(&"error")
				hud.add_log("Il faut un abri terminé, 15 bois et 10 métal.")


func _apply_to_area(area: Rect2i) -> void:
	sound.play(&"mark")
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if tool == Tool.GATHER:
				colony.mark(Vector2i(x, y))
			else:
				colony.cancel(Vector2i(x, y))
