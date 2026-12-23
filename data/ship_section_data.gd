class_name ShipSectionData
extends Resource
## Une partie du vaisseau écrasé, à réparer ou à démonter.

@export var id: StringName
@export var display_name: String
@export var repair_wood := 0
@export var repair_metal := 10
@export var repair_hours := 12.0
@export var salvage_metal := 10
@export var salvage_hours := 4.0
## Avantage obtenu dès la réparation, affiché au joueur.
@export var bonus: String
