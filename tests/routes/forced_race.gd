extends "res://race.gd"
# La misma carrera, con la opción de imponer a cada puesto las rutas de la bahía y del
# bosque. La física, los objetos y las recargas son los del juego.
var routes := {} # Puesto → {"bay": "tierra", "mar" o "aros", "forest": "puente" o "calzada"}.


func _ai(i: int, lead: float) -> Dictionary:
	return Ai.decide(self, i, lead, routes.get(i, {}))
