class_name BuildingData
extends Resource
## Description d'un bâtiment. L'état en jeu vit dans [Building].

@export var id: StringName
@export var display_name: String
@export var description: String
@export var size := Vector2i(2, 2)
@export var wood_cost := 0
@export var metal_cost := 0
## Durée du chantier pour un colon seul, en heures de jeu.
@export var work_hours := 4.0
@export var beds := 1
@export var sleep_per_hour := 10.0
@export var heal_per_hour := 0.0
## Solidité perdue par heure de tempête, sur 100.
@export var storm_wear_per_hour := 7.0
## Un seul exemplaire à la fois.
@export var unique := false
## Culture : nourriture par récolte et heures de pousse (0 : ce n'est pas un champ).
@export var harvest_food := 0
@export var grow_hours := 0.0
## Culture à l'abri : ni le climat ni les tempêtes ne la ralentissent.
@export var enclosed := false
## Postes de recherche.
@export var research_desks := 0
## Demande tous les fragments, et termine l'aventure une fois construite.
@export var is_beacon := false
## Gain de vitesse de travail pour toute la colonie.
@export var tool_bonus := 0.0
## Rayon, en cases, dans lequel les dégâts de tempête sont réduits.
@export var protection_radius := 0.0
## Rayon, en cases, dans lequel il ne fait plus froid.
@export var heat_radius := 0.0
## Rayon, en cases, à l'ombre.
@export var shade_radius := 0.0
## Moral gagné en mangeant ici plutôt que près de l'épave.
@export var meal_mood := 0
@export var color := Color.WHITE
@export var upgrade_to: BuildingData


## Rayon à montrer au moment de choisir la place.
func effect_radius() -> float:
	return maxf(protection_radius, maxf(heat_radius, shade_radius))


func cost_text() -> String:
	var parts: Array[String] = []
	if wood_cost > 0:
		parts.append("%d bois" % wood_cost)
	if metal_cost > 0:
		parts.append("%d métal" % metal_cost)
	return ", ".join(parts)
