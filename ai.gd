extends RefCounted
# Piloto automático. Decide solo con el estado visible de la carrera y la semilla,
# sin guardar nada propio: el mismo estado produce siempre la misma orden.
# Comparte con el jugador los límites de velocidad, los objetos y las recargas.

enum { EASY, NORMAL, HARD }

# throttle: acelerador en cabeza. skill: probabilidad de aprovechar una habilidad
# en cada intervalo. attack: lo mismo para atacar. line: probabilidad de buscar
# el turbo o el salto con premio. defend: probabilidad de responder a un aviso de
# ataque. react: segundos que tarda en responder. whim: segundos de error al valorar una ruta.
const PROFILES := [
	{"throttle": 0.93, "skill": 0.2, "attack": 0.1, "line": 0.55, "defend": 0.2, "react": 0.4, "whim": 0.9},
	{"throttle": 0.97, "skill": 0.5, "attack": 0.25, "line": 0.8, "defend": 0.45, "react": 0.3, "whim": 0.6},
	{"throttle": 1.0, "skill": 0.85, "attack": 0.5, "line": 0.95, "defend": 0.75, "react": 0.2, "whim": 0.4},
]
const WINDOW := 1.2
const PAD := 48.0
const ROCK := 71.0
const CLOSE := 10.0
# Velocidad con turbo para calcular dónde termina un vuelo o un cable.
const CRUISE := 30.0
# Tramo de la vuelta en el que se puede bajar al mar y carril desde el que se salta.
const SEA_START := 65.0
const SEA_LIMIT := 125.0
const SEA_JUMP := 1.5
# Bosque: tramo para apartarse hacia el puente, carril donde se separa y final de la isleta.
const FORK_START := 200.0
const FORK_END := 246.0
const FORK_LANE := -9.6
const BRIDGE_LANE := -17.0
const MERGE := 326.0
# Aros sobre el mar: despegue y punto desde el que se vuelve a la carretera.
const SKY_START := 64.0
const SKY_LIMIT := 78.0
# Un impulso gastado antes de aquí vuelve a estar listo para despegar.
const SKY_SAVE := 750.0
# Segundos que gana o pierde cada ruta frente a la carretera, por vuelta. tests/bench/T065.md
const SEA_VALUE := 0.1
const RINGS_VALUE := -0.15
const BRIDGE_VALUE := -0.2
const BRIDGE_DIG := -0.35
# Metros por delante en los que un rival cuenta como tráfico.
const TRAFFIC := 12.0


# plan impone rutas en las mediciones: {"bay": "tierra", "mar" o "aros", "forest": "puente" o "calzada"}.
static func decide(race, i: int, lead: float, plan := {}) -> Dictionary:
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
		if race.travel_mode(r) == "water":
			# Surfeando alcanza los orbes laterales desde el centro.
			lane = 0.0
		elif sector % 8 % 3 == 0:
			lane = 0.0
	elif offset < PAD and sharp:
		lane = -side * 3.4
	elif offset > PAD and offset < ROCK and r.evolved and sharp:
		lane = 0.0
	# Elegir mar o asfalto por afinidad. En el agua se sigue hasta que la orilla se nivela:
	# antes, el acantilado cierra el paso. Pasado SEA_LIMIT ya no compensa bajar.
	var coast := fmod(r.distance, 800.0)
	var at_sea: bool = r.lane > race.SHORE and race.sea_drop(r.distance) > 0.0
	# Las rutas solo se valoran en los tramos donde se pueden elegir.
	var shore := "tierra"
	if coast >= SKY_SAVE or coast < SEA_LIMIT:
		shore = plan.bay if plan.has("bay") else bay_route(race, i, urgency)
	var sky: bool = (shore == "aros" or r.piloting) and _can_fly(race, r, coast)
	var bay: bool = not sky and (at_sea or (shore == "mar" and coast >= SEA_START and coast < SEA_LIMIT))
	if bay:
		lane = 10.0 if coast < 98.0 else (16.0 if coast < 123.0 else (12.0 if coast < 154.0 else 7.5))
	var bridge: bool = _on_bridge(race, r, coast)
	if not bridge and _can_fork(race, r, coast):
		bridge = (plan.forest if plan.has("forest") else forest_route(race, i, urgency)) == "puente"
	if bridge:
		lane = BRIDGE_LANE if coast < MERGE else 0.0
	# Separación lateral para que no corran superpuestos.
	lane += (_noise(race.rng_seed, i, 1) - 0.5) * 1.1

	var to_rock := ROCK - offset
	var jump: bool = not at_sea and not bridge and to_rock > 0.0 and to_rock < r.speed * 0.36 and absf(r.lane - side * 3.4) > 1.4
	# Salta al mar cuando el borde queda al alcance del desplazamiento en el aire.
	if bay and not at_sea and r.lane > SEA_JUMP:
		jump = true

	# El turbo no se acumula: impulsar justo antes de pisar un turbo lo malgasta.
	var pad_ahead: bool = not bay and not bridge and sharp and offset < PAD and PAD - offset < r.speed * 0.5
	var ready: bool = r.stun == 0.0 and r.boost == 0.0
	var evolve: bool = ready and r.stage < 2 and r.energy >= 100.0
	var dash: bool = r.stun == 0.0 and r.boost <= _spare_boost(race, r) and not evolve and r.dash_cd == 0.0 and not pad_ahead and r.speed > 15.0 \
		and _noise(race.rng_seed, i, 2000 + window) < skill and _good_launch(race, r, sharp)
	var attack: bool = r.stun == 0.0 and r.attack_cd == 0.0 \
		and _noise(race.rng_seed, i, 5000 + window) < profile.attack and _worth_attacking(race, i)
	var block := false
	if _reacts(race, i, profile):
		match _defense(race, r):
			"block":
				block = true
			"dig":
				dash = true
				jump = false
			"dodge":
				lane = _dodge_lane(race, r, lane)
	var order := {
		"steer": race.aim(r, lane),
		"throttle": lerpf(profile.throttle, 1.0, urgency),
		"jump": jump, "dash": dash, "evolve": evolve, "attack": attack, "block": block
	}
	if shore == "aros" and r.stage == 2 and (coast >= SKY_SAVE or coast < SKY_START):
		order.dash = false
	if sky:
		order.merge(_fly(race, r, coast), true)
	return order


# Ruta de la bahía: "tierra", "mar" para quien surfea o "aros" para el vuelo adulto. La
# forma juvenil no llega a los aros más altos. La excavación no gana nada en el agua.
static func bay_route(race, i: int, urgency: float) -> String:
	var r: Dictionary = race.racers[i]
	var kind: String = race.travel_kind(r.character)
	if kind == "water" and r.stage > 0:
		# Quien aún no es adulto aprovecha los tres orbes del mar.
		var value := SEA_VALUE + (0.3 if r.stage < 2 else 0.0)
		return "mar" if _worth_leaving(race, i, urgency, value, 11000, r.lane > SEA_JUMP and r.height > 0.0) else "tierra"
	if kind == "air" and r.stage == 2:
		return "aros" if _worth_leaving(race, i, urgency, RINGS_VALUE, 12000, false) else "tierra"
	return "tierra"


static func forest_route(race, i: int, urgency: float) -> String:
	var r: Dictionary = race.racers[i]
	var value: float = BRIDGE_DIG if race.travel_kind(r.character) == "dig" else BRIDGE_VALUE
	return "puente" if _worth_leaving(race, i, urgency, value, 13000, r.lane < -4.0) else "calzada"


# Deja la carretera si la ruta compensa: valor propio de la especie, rivales que amenazan
# desde atrás, tráfico delante y un margen de error que depende de la dificultad. Quien va
# rezagado no se arriesga con una ruta más lenta. already evita cambiar de idea a medio camino.
static func _worth_leaving(race, i: int, urgency: float, value: float, key: int, already: bool) -> bool:
	var r: Dictionary = race.racers[i]
	var own := value
	var threats := 0
	var traffic := 0
	for j in race.racers.size():
		var rival: Dictionary = race.racers[j]
		var gap: float = rival.distance - r.distance
		if j == i or rival.finish > 0.0 or absf(rival.lane) > race.EDGE:
			continue
		if gap < 0.0 and gap > -race.attack_range(j) and rival.attack_cd < 1.0:
			threats += 1
		elif gap >= 0.0 and gap < TRAFFIC:
			traffic += 1
	value += minf(0.3, threats * 0.05) + minf(0.2, traffic * 0.05)
	value += urgency * (0.2 if own >= 0.0 else -0.2)
	# La próxima bahía se valora desde SKY_SAVE, antes de cruzar la meta.
	var lap := floori((r.distance + race.LENGTH - SKY_SAVE) / race.LENGTH)
	value += (_noise(race.rng_seed, i, key + lap) - 0.5) * PROFILES[race.difficulty].whim
	return value + (0.4 if already else 0.0) > 0.0


static func _on_bridge(race, r: Dictionary, coast: float) -> bool:
	return r.lane < -race.EDGE and coast > FORK_START and coast < 360.0


# Hay sitio para llegar a la rama izquierda antes de que la isleta cierre el paso.
static func _can_fork(race, r: Dictionary, coast: float) -> bool:
	return coast >= FORK_START and coast < FORK_END \
		and (r.lane - FORK_LANE) / race.agility(r) * maxf(r.speed, 10.0) < FORK_END - coast


static func _can_fly(race, r: Dictionary, coast: float) -> bool:
	if r.stage < 2 or r.stun > 0.0 or race.travel_kind(r.character) != "air":
		return false
	if r.piloting:
		return coast >= SKY_START and coast < 215.0
	return coast >= SKY_START and coast < SKY_LIMIT and r.dash_cd == 0.0


# Pasa por los aros que quedan y baja a la carretera.
static func _fly(race, r: Dictionary, coast: float) -> Dictionary:
	var lane := 1.0
	var height: float = 5.5 if r.lane > race.SHORE else 0.0
	for gate in race.SKY_GATES:
		if coast < gate.x:
			lane = gate.y
			height = gate.z
			break
	var gap: float = height - r.height
	# Todavía sobre la carretera: la altura se cuenta desde el agua.
	if r.lane <= race.SHORE and coast < 160.0:
		gap -= race.sea_drop(r.distance)
	return {"steer": race.aim(r, lane), "dash": not r.piloting, "jump": false,
		"rise": gap > 0.3 or not r.piloting, "dive": r.piloting and gap < -0.5}


# El vuelo y el cable pasan por encima de los turbos. Solo compensan si el trayecto
# no se salta uno y no termina sobre una roca. Surf y túnel no tienen esa pega.
static func _good_launch(race, r: Dictionary, sharp: bool) -> bool:
	if r.stage == 0:
		return true
	var duration: float = race.TRAVEL_DURATION[r.stage]
	var offset := fmod(r.distance, 100.0)
	var to_pad := fposmod(PAD - offset, 100.0)
	if race.can_wire(r):
		return not sharp or to_pad > CRUISE * duration
	if race.travel_kind(r.character) != "air":
		return true
	# Al acabar el impulso cae desde la altura de vuelo con la gravedad de la carrera.
	var altitude := 1.45 if r.stage == 1 else 2.1
	var reach := CRUISE * (duration + sqrt(2.0 * altitude / 23.0))
	var to_rock := fposmod(ROCK - offset, 100.0)
	return (not sharp or to_pad > reach) and to_rock > 6.0 and (to_rock < reach - 10.0 or to_rock > reach + 9.0)


# Turbo que se puede sacrificar al impulsar. Entre un turbo del suelo y el siguiente
# queda poco sitio para volar o engancharse, y Cobre adulto recupera otro al soltarse.
static func _spare_boost(race, r: Dictionary) -> float:
	if r.stage == 0:
		return 0.0
	if race.can_wire(r):
		return 1.0 if r.character == 11 and r.stage == 2 else 0.35
	return 0.35 if race.travel_kind(r.character) == "air" else 0.0


# Responde o no a cada disparo: la tirada es la misma mientras dura el aviso.
static func _reacts(race, i: int, profile: Dictionary) -> bool:
	var r: Dictionary = race.racers[i]
	var shot: Dictionary = r.incoming
	if shot.is_empty() or r.stun > 0.0 or r.guard > 0.0 or shot.remaining > race.ATTACK_DELAY - profile.react:
		return false
	return _noise(race.rng_seed, i, 9000 + shot.source * 20000 + int((shot.lane + race.EDGE) * 1000.0)) < profile.defend


# Agua bloquea para recortar su impulso, Viento esquiva para ganar turbo y el túnel
# se oculta. El resto bloquea, o esquiva si está recargando.
static func _defense(race, r: Dictionary) -> String:
	if race.travel_mode(r) in ["dig", "wire"] and r.travel_left > r.incoming.remaining:
		return "" if race.travel_mode(r) == "dig" else "block"
	var types: Array = race.Affinity.types(race.ELEMENTS[r.character], r.character, r.stage)
	var away: bool = absf(r.lane - r.incoming.lane) >= race.DODGE_WIDTH
	var can_block: bool = r.block_cd == 0.0
	if r.stage > 0:
		if race.Affinity.WATER in types and can_block:
			return "block"
		if race.Affinity.WIND in types:
			# Si no llega a apartarse, bloquea en el último momento.
			return "block" if can_block and not away and r.incoming.remaining < 0.06 else "dodge"
		if race.travel_kind(r.character) == "dig" and r.dash_cd == 0.0 and r.height == 0.0 and not race.can_wire(r):
			return "dig"
	return "block" if can_block else "dodge"


# Se aparta del carril del disparo hacia el lado que menos desvía la ruta.
static func _dodge_lane(race, r: Dictionary, lane: float) -> float:
	var margin: float = race.DODGE_WIDTH + 0.5
	if absf(lane - r.incoming.lane) >= margin:
		return lane
	var side := signf(lane - r.incoming.lane)
	if side == 0.0:
		side = 1.0
	var at_sea: bool = r.lane > race.SHORE
	var low: float = race.SHORE if at_sea else -race.EDGE
	var high: float = race.right_edge(r.distance) if at_sea else race.EDGE
	var target: float = r.incoming.lane + side * margin
	if target < low or target > high:
		side = -side
	return r.incoming.lane + side * margin


# Reserva el ataque para un rival adelantable, una ventaja elemental o la última vuelta.
static func _worth_attacking(race, i: int) -> bool:
	var target: int = race.attack_target(i)
	if target == -1:
		return false
	var me: Dictionary = race.racers[i]
	var rival: Dictionary = race.racers[target]
	# Bajo tierra el disparo se pierde.
	if race.travel_mode(rival) == "dig" and rival.travel_left > race.ATTACK_DELAY:
		return false
	# Con Fuego, acertar recorta la recarga del impulso.
	if me.stage > 0 and me.dash_cd > 0.8 \
			and race.Affinity.FIRE in race.Affinity.types(race.ELEMENTS[me.character], me.character, me.stage):
		return true
	return rival.distance - me.distance < CLOSE or me.distance > race.LENGTH * (race.LAPS - 1) \
		or race.Affinity.advantage(race.ELEMENTS, me, rival)


# Ruido reproducible entre 0 y 1 a partir de semilla, puesto y momento.
static func _noise(rng_seed: int, i: int, key: int) -> float:
	var h := (rng_seed * 73856093) ^ ((i + 1) * 19349663) ^ (key * 83492791)
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	h = ((h ^ (h >> 15)) * 1103515245) & 0x7fffffff
	return float((h >> 8) & 0xffff) / 65536.0
