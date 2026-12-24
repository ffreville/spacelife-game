class_name TechData
extends Resource
## Technologie à étudier au labo. Les effets s'ajoutent entre eux et valent sur toutes les planètes.

@export var id: StringName
@export var display_name: String
@export var description: String
## Colonne du panneau Recherche.
@export var branch: String
## Heures de travail pour une personne seule.
@export var research_hours := 10.0
@export var requires: TechData
## Bâtiment qui devient constructible.
@export var unlocks: BuildingData
## Santé rendue en plus par heure.
@export var heal_bonus := 0.0
## Part des dégâts du climat et des tempêtes évitée par les colons.
@export var exposure_cut := 0.0
## Satiété rendue en plus par ration.
@export var meal_bonus := 0.0
## Unités en plus par arbre ou rocher.
@export var yield_bonus := 0.0
## Part de l'usure des tempêtes évitée par les bâtiments.
@export var wear_cut := 0.0
## Unités en plus dans la soute.
@export var hold_bonus := 0.0
