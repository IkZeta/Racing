extends SceneTree
# Une dos carpetas de capture.gd. Argumentos tras --: antes, después, salida y sus dos nombres.


func _initialize() -> void:
	var diff = load("res://tests/visual/diff.gd")
	var args := OS.get_cmdline_user_args()
	var before: Array = JSON.parse_string(FileAccess.get_file_as_string(args[0].path_join("escenas.json")))
	var after: Array = JSON.parse_string(FileAccess.get_file_as_string(args[1].path_join("escenas.json")))
	var lines := ["# Comparación visual: %s → %s" % [args[3], args[4]], "", diff.HEADER]
	var failed := before.size() != after.size() or before.is_empty()
	for i in mini(before.size(), after.size()):
		var a: Dictionary = before[i]
		var b: Dictionary = after[i]
		var problem: String = diff.mismatch(a, b)
		if problem:
			print("NO COMPARABLE ", a.escena, ": ", problem)
			failed = true
			continue
		var old := Image.load_from_file(args[0].path_join(a.escena + ".png"))
		var new := Image.load_from_file(args[1].path_join(a.escena + ".png"))
		var seen: Dictionary = diff.images(old, new)
		lines.append(diff.row(a, b, seen))
		diff.sheet(old, new, seen.mapa).save_png(args[2].path_join(a.escena + ".png"))
	var text := "\n".join(lines) + "\n"
	var file := FileAccess.open(args[2].path_join("informe.md"), FileAccess.WRITE)
	file.store_string(text)
	file.close()
	print(text)
	quit(int(failed))
