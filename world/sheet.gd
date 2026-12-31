extends RefCounted
# Ficha de carrera del jugador: tres sectores con su ruta principal, velocidad
# máxima, orbes, mejor cadena de copas y adelantamientos. Solo observa la carrera.
const Map = preload("res://world/map.gd")
const Sim = preload("res://world/sim.gd")
const SECTORS := 3
# Metros recorridos sobre una ruta para que pueda dar nombre al sector.
const ENOUGH := 25.0

var sectors := []
var top := 0.0
var orbs := 0
var strikes := 0
var chain := 0
var passes := 0
var whole := 1.0
var _spent := {}
var _began := 0.0
var _rank := 0
var _hold := 0


func start(race) -> void:
	sectors = []
	top = 0.0
	orbs = 0
	strikes = 0
	chain = 0
	passes = 0
	whole = maxf(1.0, race.remaining(race.racers[0]))
	_spent = {}
	_began = 0.0
	_rank = race.rank_of(0)
	_hold = 0


func current() -> int:
	return mini(sectors.size() + 1, SECTORS)


# Después de cada paso. Devuelve el sector recién cerrado o un diccionario vacío.
func follow(race) -> Dictionary:
	var r: Dictionary = race.racers[0]
	top = maxf(top, r.speed)
	var route := Sim.route(r)
	_spent[route] = _spent.get(route, 0.0) + r.speed / 60.0
	for event in race.events:
		if event.source != 0:
			continue
		if event.kind == "strike":
			strikes += 1
		elif event.kind == "pickup":
			orbs += 1
		elif event.kind == "canopy":
			chain = maxi(chain, r.hop)
	# Un puesto cuenta al mantenerse medio segundo, para no sumar roces.
	var rank: int = race.rank_of(0)
	if rank < _rank and r.finish == 0.0:
		_hold += 1
		if _hold >= 30:
			passes += _rank - rank
			_rank = rank
			_hold = 0
	else:
		_hold = 0
		_rank = maxi(_rank, rank)
	if sectors.size() >= SECTORS or (r.finish == 0.0 and r.gate * SECTORS < (sectors.size() + 1) * Sim.Cup.legs.size()):
		return {}
	var done := {"time": (r.finish if r.finish > 0.0 else race.elapsed) - _began, "route": _main()}
	_began += done.time
	_spent = {}
	sectors.append(done)
	return done


# La ruta propia más usada, o la carretera si apenas se ha salido de ella.
func _main() -> String:
	var best := "land"
	var most := ENOUGH
	for key in _spent:
		if key != "land" and _spent[key] > most:
			best = key
			most = _spent[key]
	return best


func fastest() -> int:
	var best := 0
	for i in sectors.size():
		if sectors[i].time < sectors[best].time:
			best = i
	return best
