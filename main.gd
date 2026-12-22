extends Node
## Relie la simulation, l'affichage et les commandes du joueur.

enum Tool { SELECT, GATHER, SHELTER, UPGRADE, CANCEL }

const SHELTER := preload("res://data/buildings/shelter.tres")
const SPEEDS: Array[float] = [0.0, 1.0, 2.0, 4.0]
const MAX_TICKS_PER_FRAME := 20

@export var planet: PlanetData

var colony: Colony
var tool := Tool.SELECT
var speed_index := 1

var _last_speed := 1
var _time_bank := 0.0
var _drag_start := Vector2i(-1, -1)

@onready var world: Node2D = $WorldView
@onready var hud: Control = $UI/Hud


func _ready() -> void:
	hud.tool_chosen.connect(set_tool)
	hud.speed_chosen.connect(set_speed)
	hud.restart_requested.connect(new_game)
	new_game()


func new_game() -> void:
	colony = Colony.new(planet, randi())
	_time_bank = 0.0
	_drag_start = Vector2i(-1, -1)
	hud.setup(colony)
	world.setup(colony)
	set_speed(1)
	set_tool(Tool.SELECT)


func set_speed(index: int) -> void:
	if index > 0:
		_last_speed = index
	speed_index = index
	hud.show_speed(index)


func set_tool(new_tool: Tool) -> void:
	tool = new_tool
	_drag_start = Vector2i(-1, -1)
	hud.show_tool(tool)


func _process(delta: float) -> void:
	var step := 1.0 / Colony.TICKS_PER_SECOND
	_time_bank = minf(_time_bank + delta * SPEEDS[speed_index], step * MAX_TICKS_PER_FRAME)
	while _time_bank >= step:
		_time_bank -= step
		colony.tick()
	_update_preview()
	world.refresh(_time_bank / step)
	hud.refresh(world.hovered_cell())


func _update_preview() -> void:
	var cell: Vector2i = world.hovered_cell()
	world.preview = Rect2i()
	match tool:
		Tool.GATHER, Tool.CANCEL:
			world.preview = _drag_area(cell) if _drag_start.x >= 0 else Rect2i(cell, Vector2i.ONE)
			world.preview_ok = tool == Tool.GATHER
		Tool.SHELTER:
			world.preview = Rect2i(cell, SHELTER.size)
			world.preview_ok = colony.can_afford(SHELTER) and colony.is_area_free(SHELTER, cell)
		Tool.UPGRADE:
			var building := colony.building_at(cell)
			world.preview = Rect2i(building.cell, building.size) if building else Rect2i(cell, Vector2i.ONE)
			world.preview_ok = colony.can_upgrade(building)


func _drag_area(cell: Vector2i) -> Rect2i:
	var start := _drag_start.min(cell)
	return Rect2i(start, _drag_start.max(cell) - start + Vector2i.ONE)


func _unhandled_input(event: InputEvent) -> void:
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
			KEY_ESCAPE: set_tool(Tool.SELECT)
			KEY_R: set_tool(Tool.GATHER)
			KEY_B: set_tool(Tool.SHELTER)
			KEY_U: set_tool(Tool.UPGRADE)
			KEY_X: set_tool(Tool.CANCEL)


func _on_click(cell: Vector2i, pressed: bool) -> void:
	if tool in [Tool.GATHER, Tool.CANCEL]:
		if pressed:
			_drag_start = cell if colony.in_bounds(cell) else Vector2i(-1, -1)
		elif _drag_start.x >= 0:
			_apply_to_area(_drag_area(cell))
			_drag_start = Vector2i(-1, -1)
	elif pressed and colony.in_bounds(cell):
		if tool == Tool.SHELTER:
			if colony.place(SHELTER, cell):
				set_tool(Tool.SELECT)
			else:
				hud.add_log("Impossible : place occupée ou bois insuffisant.")
		elif tool == Tool.UPGRADE:
			if colony.upgrade(colony.building_at(cell)):
				set_tool(Tool.SELECT)
			else:
				hud.add_log("Il faut un abri terminé, 15 bois et 10 métal.")


func _apply_to_area(area: Rect2i) -> void:
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if tool == Tool.GATHER:
				colony.mark(Vector2i(x, y))
			else:
				colony.cancel(Vector2i(x, y))
