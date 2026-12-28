extends RefCounted
# Piloto automático. Decide solo con el estado visible de la carrera y la semilla,
# sin guardar nada propio: el mismo estado produce siempre la misma orden.
# Comparte con el jugador los límites de velocidad, los objetos y las recargas.

enum { EASY, NORMAL, HARD }

# throttle: acelerador en cabeza. skill: probabilidad de aprovechar una habilidad
# en cada intervalo. attack: lo mismo para atacar. line: probabilidad de buscar
# el turbo o el salto con premio.
const PROFILES := [
	{"throttle": 0.93, "skill": 0.2, "attack": 0.1, "line": 0.55},
	{"throttle": 0.97, "skill": 0.5, "attack": 0.25, "line": 0.8},
	{"throttle": 1.0, "skill": 0.85, "attack": 0.5, "line": 0.95},
]
const WINDOW := 1.2
const PAD := 48.0
const ROCK := 71.0
const CLOSE := 10.0


static func decide(race, i: int, lead: float) -> Dictionary:
	var r: Dictionary = race.racers[i]
	var profile: Dictionary = PROFILES[race.difficulty]
	# Quien va rezagado acelera a fondo y desaprovecha menos habilidades.
	var urgency := smoothstep(12.0, 80.0, lead - r.distance)
	var skill := lerpf(profile.skill, maxf(profile.skill, 0.75), urgency)
	var window := floori(race.elapsed / WINDOW + _noise(race.rng_seed, i, 0))

	var sector := floori(r.distance / 100.0)
	var offset := fmod(r.distance, 100.0)
	var side := 1.0 if sector % 2 == 0 else -1.0
	var sharp: bool = _noise(race.rng_seed, i, 1000 + sector) < lerpf(profile.line, 1.0, urgency)

	# Los carriles laterales opuestos a la roca son la ruta segura.
	var lane := side * 3.4
	if offset < 22.0 and r.stage < 2:
		if sector % 8 % 3 == 0:
			lane = 0.0
	elif offset < PAD and sharp:
		lane = -side * 3.4
	elif offset > PAD and offset < ROCK and r.evolved and sharp:
		lane = 0.0
	# Separación lateral para que no corran superpuestos.
	lane += (_noise(race.rng_seed, i, 1) - 0.5) * 1.1

	var to_rock := ROCK - offset
	var jump: bool = to_rock > 0.0 and to_rock < r.speed * 0.36 and absf(r.lane - side * 3.4) > 1.4

	# El turbo no se acumula: impulsar justo antes de pisar un turbo lo malgasta.
	var pad_ahead: bool = sharp and offset < PAD and PAD - offset < r.speed * 0.5
	var ready: bool = r.stun == 0.0 and r.boost == 0.0
	var evolve: bool = ready and r.stage < 2 and r.energy >= 100.0
	var dash: bool = ready and not evolve and r.dash_cd == 0.0 and not pad_ahead and r.speed > 15.0 \
		and _noise(race.rng_seed, i, 2000 + window) < skill
	var attack: bool = r.stun == 0.0 and r.attack_cd == 0.0 \
		and _noise(race.rng_seed, i, 5000 + window) < profile.attack and _worth_attacking(race, i)
	return {
		"steer": clampf((lane - r.lane) * 1.4, -1.0, 1.0),
		"throttle": lerpf(profile.throttle, 1.0, urgency),
		"jump": jump, "dash": dash, "evolve": evolve, "attack": attack
	}


# Reserva el ataque para un rival adelantable, una ventaja elemental o la última vuelta.
static func _worth_attacking(race, i: int) -> bool:
	var target: int = race.attack_target(i)
	if target == -1:
		return false
	var me: Dictionary = race.racers[i]
	var rival: Dictionary = race.racers[target]
	return rival.distance - me.distance < CLOSE or me.distance > race.LENGTH * (race.LAPS - 1) \
		or (race.ELEMENTS[rival.character] + 1) % 3 == race.ELEMENTS[me.character]


# Ruido reproducible entre 0 y 1 a partir de semilla, puesto y momento.
static func _noise(rng_seed: int, i: int, key: int) -> float:
	var h := (rng_seed * 73856093) ^ ((i + 1) * 19349663) ^ (key * 83492791)
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	h = ((h ^ (h >> 15)) * 1103515245) & 0x7fffffff
	return float((h >> 8) & 0xffff) / 65536.0
