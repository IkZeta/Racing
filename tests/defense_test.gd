extends "res://tests/harness.gd"

const Race = preload("res://race.gd")
const TICK := 1.0 / 60.0
const WINDOW := roundi(Race.ATTACK_DELAY / TICK)
var peers := {}


# El primer rival va 5 m detrás. Los demás están fuera de la acción.
func duel(character := 0) -> RefCounted:
	var race := Race.new(character)
	race.racers[0].distance = 105.0
	race.racers[1].distance = 100.0
	return race


func fire(race, defense := {}) -> void:
	peers[1] = {"attack": true}
	race.step(TICK, defense, peers)
	peers[1] = {}


func event(race, kind: String) -> bool:
	return race.events.any(func(e): return e.kind == kind and e.source == 1 and e.target == 0)


func run() -> void:
	for i in range(1, 12):
		peers[i] = {}

	var race = duel()
	var hero: Dictionary = race.racers[0]
	race.step(TICK, {"block": true}, peers)
	check(hero.block_cd == 0.0, "sin ataque no se gasta bloqueo")
	fire(race, {"block": true})
	check(hero.block_cd == 0.0 and event(race, "attack"), "sin aviso previo no se gasta bloqueo")
	check(hero.incoming.source == 1 and hero.incoming.lane == 0.0, "origen y carril publicados")
	check(is_equal_approx(hero.incoming.remaining, Race.ATTACK_DELAY - TICK), "tiempo de reacción")
	race.racers[2].distance = 102.0
	race.racers[3].distance = 110.0
	check(race.attack_target(2) == 3, "otro atacante elige al siguiente vulnerable")
	for tick in range(WINDOW - 2):
		race.step(TICK, {}, peers)
	check(hero.stun == 0.0 and not hero.incoming.is_empty(), "se puede reaccionar hasta el último tick")
	race.step(TICK, {"block": true}, peers)
	check(event(race, "block") and hero.stun == 0.0 and hero.incoming.is_empty(), "bloqueo a tiempo")
	check(hero.block_cd == Race.BLOCK_COOLDOWN and hero.guard > 0.0, "el bloqueo entra en recarga")
	race.step(1.0, {}, peers)
	check(hero.guard == 0.0 and hero.block_cd > 0.0, "el escudo expira antes de la recarga")
	peers[2] = {"attack": true}
	race.step(TICK, {}, peers)
	peers[2] = {}
	race.step((WINDOW - 1) * TICK, {"block": true}, peers)
	check(hero.stun > 0.0 and hero.incoming.is_empty(), "en recarga el ataque impacta")

	for side in [-1, 1]:
		race = duel(4) # El atacante es Chispa, con absorción al acertar.
		hero = race.racers[0]
		fire(race)
		race.step((WINDOW - 1) * TICK, {"steer": side}, peers)
		check(event(race, "dodge") and hero.stun == 0.0 and hero.incoming.is_empty(), "esquiva al salir del carril")
		check(hero.block_cd == 0.0 and hero.guard > 0.0, "esquivar no gasta bloqueo")
		check(race.racers[1].boost == 0.0, "sin absorción al fallar")

	race = duel(4)
	hero = race.racers[0]
	fire(race)
	race.step((WINDOW - 1) * TICK, {}, peers)
	check(event(race, "hit") and hero.stun > 0.0, "sin defender se recibe el golpe")
	check(race.racers[1].boost > 0.0, "absorción solo cuando impacta")

	race = duel(1)
	fire(race)
	race.step(TICK, {"dash": true, "block": true}, peers)
	check(event(race, "block") and race.racers[0].block_cd == 0.0, "el escudo de Brasa conserva el bloqueo")

	race = duel()
	hero = race.racers[0]
	hero.distance = 70.7
	hero.speed = 22.0
	race.racers[1].distance = 60.0
	fire(race)
	check(hero.stun > 0.0 and hero.incoming.is_empty(), "la roca interrumpe el aviso y aturde")

	race = duel()
	hero = race.racers[0]
	hero.distance = Race.FINISH - 0.5
	hero.speed = 22.0
	race.racers[1].distance = hero.distance - 2.0
	fire(race)
	race.step(TICK, {}, peers)
	check(hero.finish > 0.0 and hero.incoming.is_empty() and hero.stun == 0.0, "meta cancela el aviso")

	race = duel()
	race.racers[2].distance = 110.0
	race.step(TICK, {"attack": true}, peers)
	peers[2] = {"block": true}
	race.step(TICK, {}, peers)
	check(race.racers[2].block_cd > 0.0, "un jugador remoto también puede bloquear")
