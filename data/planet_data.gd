class_name PlanetData
extends Resource
## Règles et contenu d'une planète : en ajouter une = ajouter un fichier .tres.

@export var display_name: String
@export_multiline var description: String
@export var map_size := Vector2i(36, 20)
## Nourriture à embarquer pour décoller, par personne.
@export var departure_food_each := 7
## Réserves pour fonder une colonie, une fois l'épave entièrement démontée : base, plus une part
## par personne.
@export var settle_food_base := 60
@export var settle_food_each := 10
## Durée d'une journée en secondes réelles, à vitesse x1.
@export var day_seconds := 60.0
@export var trees := 90
## Arbres qui repoussent chaque matin, sans dépasser le nombre de départ.
@export var trees_per_day := 4
@export var rocks := 30
@export var bushes := 14
@export var bush_regrow_hours := 40.0
## Vitesse de pousse des champs, hors de portée d'un brasero ou d'une toile.
@export var crop_growth := 1.0
@export var start_wood := 0
@export var start_metal := 5
@export var start_food := 12
## Santé perdue par heure en dormant dehors la nuit.
@export var cold_per_hour := 3.0
## Santé perdue par heure passée dehors, même de jour, loin de toute chaleur.
@export var day_cold_per_hour := 0.0
## Santé perdue par heure en plein soleil, au milieu de la journée.
@export var heat_per_hour := 0.0
## Santé rendue en plus à l'abri.
@export var shelter_heal_per_hour := 0.0
## Première tempête, puis délai moyen entre deux tempêtes, en heures de jeu.
@export var first_storm_hour := 54.0
@export var storm_gap_hours := 66.0
@export var storm_hours := 9.0
@export var storm_warning_hours := 8.0
## Santé perdue par heure passée dehors pendant une tempête.
@export var storm_harm_per_hour := 2.0
@export var colonist_names: Array[String] = ["Mara", "Ilan", "Noor"]
## Première capsule de survie, puis délai moyen entre deux capsules, en heures de jeu.
@export var first_pod_hour := 30.0
@export var pod_gap_hours := 60.0
@export var pod_oxygen_hours := 20.0
## Rations trouvées dans la capsule en cas de sauvetage.
@export var pod_food := 10
@export var max_colonists := 6
@export var survivor_names: Array[String] = ["Zoé", "Tariq", "Lena", "Oskar", "Yuna", "Milo", "Inès", "Rafa"]
## Fragment de balise caché dans la ruine de cette planète, et durée des fouilles pour une personne.
@export var fragment_id: StringName
@export var fragment_name: String
@export var dig_hours := 16.0
## Neige sur les arbres et dans le ciel.
@export var snowy := false
## Végétation sèche et tempêtes de sable.
@export var arid := false
@export var ground_color := Color("4a5a3c")
@export var night_color := Color("0b1238")


## Vrai si rester dehors blesse, même de jour et sans tempête.
func is_harsh() -> bool:
	return day_cold_per_hour > 0.0 or heat_per_hour > 0.0
