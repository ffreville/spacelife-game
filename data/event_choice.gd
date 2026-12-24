class_name EventChoice
extends Resource
## Une réponse possible à un événement.

@export var label: String
@export var wood_cost := 0
@export var metal_cost := 0
@export var food_cost := 0
@export var success_chance := 1.0
@export var success: EventOutcome
## Seulement si la réussite n'est pas certaine.
@export var failure: EventOutcome


## Ce que le joueur doit savoir avant de choisir.
func hint() -> String:
	var parts: Array[String] = []
	for cost: Array in [[wood_cost, "bois"], [metal_cost, "métal"], [food_cost, "nourriture"]]:
		if cost[0] > 0:
			parts.append("coûte %d %s" % cost)
	if success_chance < 1.0:
		parts.append("%d %% de réussite" % roundi(success_chance * 100))
	return ", ".join(parts)
