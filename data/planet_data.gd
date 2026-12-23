class_name PlanetData
extends Resource
## Règles et contenu d'une planète : en ajouter une = ajouter un fichier .tres.

@export var display_name: String
@export var map_size := Vector2i(36, 20)
## Nourriture à embarquer pour décoller.
@export var departure_food := 20
## Réserves à réunir pour fonder une colonie, une fois l'épave entièrement démontée.
@export var settle_food := 60
## Durée d'une journée en secondes réelles, à vitesse x1.
@export var day_seconds := 60.0
@export var trees := 90
@export var rocks := 30
@export var bushes := 14
@export var bush_regrow_hours := 40.0
@export var start_wood := 0
@export var start_metal := 5
@export var start_food := 12
## Santé perdue par heure en dormant dehors la nuit.
@export var cold_per_hour := 3.0
## Première tempête, puis délai moyen entre deux tempêtes, en heures de jeu.
@export var first_storm_hour := 54.0
@export var storm_gap_hours := 66.0
@export var storm_hours := 9.0
@export var storm_warning_hours := 8.0
## Santé perdue par heure passée dehors pendant une tempête.
@export var storm_harm_per_hour := 2.0
@export var colonist_names: Array[String] = ["Mara", "Ilan", "Noor"]
@export var ground_color := Color("4a5a3c")
@export var night_color := Color("0b1238")
