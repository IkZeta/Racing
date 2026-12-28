extends RefCounted
# Los cuatro retos del circuito de práctica. Cada uno ocupa un tramo distinto de la
# misma vuelta. start y end: metros. orbs: los que hacen falta. gold: segundos.
# text usa los nombres de las teclas asignadas.
const LIST := [
	{"id": "air", "title": "VUELO", "place": "Bosque de cerezos", "start": 185.0, "end": 405.0,
		"orbs": 0, "gold": 8.75, "text": "Los campos de rocas son más largos que un salto.\nDespega con {dash} justo antes de cada uno.",
		"miss": "Tienes que volar"},
	{"id": "water", "title": "SURF", "place": "Laguna", "start": 50.0, "end": 192.0,
		"orbs": 5, "gold": 6.4, "text": "Zigzaguea por la laguna y recoge 5 de los 6 orbes.\nSurfeando giras más y los atraes.",
		"miss": "Te faltan orbes"},
	{"id": "dig", "title": "TÚNEL", "place": "Cueva de cristales", "start": 400.0, "end": 605.0,
		"orbs": 0, "gold": 8.9, "text": "Los muros solo se cruzan por debajo.\nExcava con {dash}. Los dos últimos, de una vez.",
		"miss": "Tienes que excavar"},
	{"id": "wire", "title": "CABLE", "place": "Volcanes", "start": 598.0, "end": 795.0,
		"orbs": 2, "gold": 9.0, "text": "Pulsa {dash} con el aviso para subir al cable\ny pasar las rocas. Después recoge 2 orbes.",
		"miss": "Tienes que usar el cable y recoger 2 orbes"}
]
const MEDALS := ["", "BRONCE", "PLATA", "ORO"]


# Personajes que sirven para el reto, en el orden del juego.
static func runners(race_script, id: String) -> Array:
	if id == "wire":
		return race_script.WIRE_CHARACTERS
	return range(race_script.TRAVEL_KINDS.size()).filter(func(c): return race_script.TRAVEL_KINDS[c] == id)


# Oro: sin choques y a tiempo. Plata: un choque como mucho. Bronce: terminar.
static func medal(challenge: Dictionary, time: float, hits: int) -> int:
	if hits == 0 and time <= challenge.gold:
		return 3
	return 2 if hits <= 1 else 1
