class_name EventOutcome
extends Resource
## Conséquences d'un choix. Dans les textes, {a} et {b} sont les personnes concernées.

@export var text: String
@export var wood := 0
@export var metal := 0
@export var food := 0
## Santé gagnée ou perdue par {a}. Un événement ne tue jamais.
@export var health := 0
## Souvenir laissé, et son effet sur le moral de tous, de {a} et de {b}.
@export var memory: String
@export var memory_hours := 36
@export var mood_all := 0
@export var mood_a := 0
@export var mood_b := 0
## Changement de l'opinion entre {a} et {b}.
@export var relation := 0.0
## Heures de travail offertes sur la technologie à l'étude.
@export var research_hours := 0.0
## Quelqu'un rejoint la colonie.
@export var newcomer := false
