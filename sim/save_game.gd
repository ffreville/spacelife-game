class_name SaveGame
extends RefCounted
## Une seule partie sauvegardée. L'en-tête change quand le format change :
## une sauvegarde d'un autre format est ignorée plutôt que mal lue.

const PATH := "user://colony.save"
const HEADER := "SPACELIFE-1"


static func write(colony: Colony, path := PATH) -> Error:
	# Écrire à côté puis renommer : une coupure ne peut pas abîmer la sauvegarde existante.
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_buffer(HEADER.to_ascii_buffer())
	file.store_var(colony.to_state())
	var error := file.get_error()
	file.close()
	return error if error != OK else DirAccess.rename_absolute(temporary, path)


## Renvoie null s'il n'y a pas de sauvegarde lisible.
static func read(path := PATH) -> Colony:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_buffer(HEADER.length()) != HEADER.to_ascii_buffer():
		return null
	var state: Variant = file.get_var()
	return Colony.from_state(state) if state is Dictionary else null


static func erase(path := PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
