extends "res://race.gd"
# La misma carrera, con la opción de imponer la ruta de la bahía a cada puesto.
# Solo cambia lo que la IA cree sobre su afinidad mientras decide. La física, los
# objetos y las recargas son los del juego.
const Base = preload("res://race.gd")
const START := 60.0
const END := 200.0
static var _belief := ""
var routes := {} # Puesto → "tierra" o "mar". Sin entrada, decide la IA.


func _ai(i: int, lead: float) -> Dictionary:
	var coast := fmod(racers[i].distance, LENGTH)
	if routes.has(i) and coast >= START and coast < END:
		# Por tierra, quien no surfea conserva su modalidad y decide igual que siempre.
		var own := Base.travel_kind(racers[i].character)
		_belief = "water" if routes[i] == "mar" else ("none" if own == "water" else own)
	var order := super(i, lead)
	_belief = ""
	return order


static func travel_kind(character: int) -> String:
	return Base.travel_kind(character) if _belief.is_empty() else _belief
