extends RefCounted
# Compara dos imágenes y dos informes de escenas.
const TOLERANCE := 8 # Diferencia por canal, de 0 a 255, que no se distingue a simple vista.


# Devuelve el porcentaje de píxeles distintos, la diferencia media y un mapa en rojo.
static func images(before: Image, after: Image) -> Dictionary:
	if before.get_size() != after.get_size():
		return {}
	var a := before.duplicate() as Image
	var b := after.duplicate() as Image
	a.convert(Image.FORMAT_RGB8)
	b.convert(Image.FORMAT_RGB8)
	var from := a.get_data()
	var to := b.get_data()
	var map := PackedByteArray()
	map.resize(from.size())
	var changed := 0
	var total := 0
	for i in range(0, from.size(), 3):
		var red := absi(from[i] - to[i])
		var green := absi(from[i + 1] - to[i + 1])
		var blue := absi(from[i + 2] - to[i + 2])
		total += red + green + blue
		var top := maxi(red, maxi(green, blue))
		var gray := (from[i] + from[i + 1] + from[i + 2]) / 12
		map[i] = gray
		map[i + 1] = gray
		map[i + 2] = gray
		if top > TOLERANCE:
			changed += 1
			map[i] = mini(255, 90 + top * 2)
	return {"distintos": 300.0 * changed / from.size(), "media": float(total) / from.size(),
		"mapa": Image.create_from_data(a.get_width(), a.get_height(), false, Image.FORMAT_RGB8, map)}


# Antes, después y diferencias, de arriba abajo.
static func sheet(before: Image, after: Image, map: Image) -> Image:
	var size := before.get_size()
	var out := Image.create(size.x, size.y * 3, false, Image.FORMAT_RGB8)
	for row in 3:
		var part := [before, after, map][row].duplicate() as Image
		part.convert(Image.FORMAT_RGB8)
		out.blit_rect(part, Rect2i(Vector2i.ZERO, size), Vector2i(0, size.y * row))
	return out


# Motivos por los que dos capturas no se pueden comparar. Vacío si son equivalentes.
static func mismatch(a: Dictionary, b: Dictionary) -> String:
	for key in ["escena", "personaje", "etapa", "modalidad", "metros", "semilla", "ancho", "alto"]:
		if a[key] != b[key]:
			return "%s: %s y %s" % [key, a[key], b[key]]
	return ""


static func row(a: Dictionary, b: Dictionary, seen: Dictionary) -> String:
	var share := func(x): return 100.0 * x.pantalla[3] / x.alto
	return "| %s | %.1f → %.1f | %.2f → %.2f | %.2f → %.2f | %d → %d px (%.0f → %.0f %%) | %d → %d | %d → %d | %.1f %% | %.1f |" % [
		a.escena, a.fov, b.fov, a.camara[1] - a.corredor[1], b.camara[1] - b.corredor[1], a.distancia, b.distancia, a.pantalla[3], b.pantalla[3],
		share.call(a), share.call(b), a.rivales, b.rivales, a.llamadas, b.llamadas, seen.distintos, seen.media]


const HEADER := "| Escena | FOV (°) | Cámara sobre el corredor (m) | Distancia al corredor (m) | Alto del corredor | Rivales en pantalla | Llamadas de dibujo | Píxeles distintos | Diferencia media (0–255) |\n|---|---|---|---|---|---|---|---|---|"
