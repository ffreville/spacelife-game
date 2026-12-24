class_name EventData
extends Resource
## Situation qui demande une décision. En ajouter une = un fichier .tres, et une ligne dans Colony.EVENTS.

## Personnes concernées : personne, {a} seul, ou {a} et {b} selon leurs relations.
enum Cast { NOBODY, ONE, TENSE_PAIR, FRIENDS }

@export var id: StringName
@export var title: String
@export var text: String
@export var cast := Cast.NOBODY
@export var min_food := 0
## Seulement s'il reste de la place dans l'équipe.
@export var needs_room := false
## Seulement si le labo a un sujet d'étude.
@export var needs_study := false
## Le dernier choix est gratuit et certain : c'est celui qui s'applique sans réponse du joueur.
@export var choices: Array[EventChoice] = []
