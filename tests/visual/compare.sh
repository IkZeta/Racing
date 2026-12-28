#!/usr/bin/env bash
# Compara las mismas escenas de dos versiones. Necesita pantalla y controlador gráfico.
# Uso, en Git Bash: GODOT=/ruta/a/godot tests/visual/compare.sh ANTES DESPUÉS [escenas]
# ANTES y DESPUÉS son revisiones de Git, o . para los archivos actuales.
set -eu
cd "$(dirname "$0")/../.."
godot="${GODOT:-godot}"
[ $# -ge 2 ] || { sed -n '2,4p' "$0" >&2; exit 2; }
before="$1"; after="$2"; shift 2
native() { if command -v cygpath >/dev/null; then cygpath -m "$1"; else echo "$1"; fi; }
mkdir -p build/visual
touch build/.gdignore
out="$(mktemp -d "$PWD/build/visual/run.XXXXXXXX")"
trap 'rm -rf "$out/src-antes" "$out/src-despues"' EXIT

# La copia se importa aparte para no tocar el proyecto ni sus ramas.
prepare() { # revisión, nombre
    mkdir -p "$out/$2" "$out/src-$2"
    if [ "$1" = . ]; then
        git ls-files -z --cached --others --exclude-standard | tar --null --ignore-failed-read -cf - -T - 2>/dev/null | tar xf - -C "$out/src-$2"
    else
        git archive "$1" | tar xf - -C "$out/src-$2"
    fi
    # En Windows la primera importación de Godot 4.7.2 puede cerrarse sin terminar.
    for try in 1 2 3 4; do
        timeout 180 "$godot" --headless --path "$(native "$out/src-$2")" --import >"$out/$2/import.log" 2>&1 && return
    done
    cat "$out/$2/import.log" >&2; return 1
}
capture() { # nombre, escenas
    local name="$1" log="$out/$1/captura.log"; shift
    timeout 180 "$godot" --path "$(native "$out/src-$name")" --resolution 1280x720 --fixed-fps 60 --audio-driver Dummy \
        --script "$(native "$PWD")/tests/visual/capture.gd" -- "$(native "$out/$name")" "$@" >"$log" 2>&1 || true
    if grep ERROR "$log" || ! grep -q '^ESCENAS' "$log"; then echo "Captura incompleta: $log" >&2; return 1; fi
}
git rev-parse --verify --quiet "${before/#./HEAD}^{commit}" >/dev/null || { echo "Revisión desconocida: $before" >&2; exit 2; }
git rev-parse --verify --quiet "${after/#./HEAD}^{commit}" >/dev/null || { echo "Revisión desconocida: $after" >&2; exit 2; }
prepare "$before" antes & first=$!
prepare "$after" despues & second=$!
wait $first; wait $second
capture antes "$@"
capture despues "$@"
"$godot" --headless --script tests/visual/report.gd -- "$(native "$out/antes")" "$(native "$out/despues")" "$(native "$out")" "$before" "$after" | grep -E '^(#|\||NO)' || true
[ -s "$out/informe.md" ]
echo "Imágenes en $out"
