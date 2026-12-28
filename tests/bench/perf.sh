#!/usr/bin/env bash
# Exporta el ejecutable x64 de Windows y mide una carrera completa por zona.
# Uso, en Git Bash: GODOT=/ruta/a/godot tests/bench/perf.sh [libre|real]
set -eu
cd "$(dirname "$0")/../.."
godot="${GODOT:-godot}"
mode="${1:-libre}"
case "$mode" in
    libre|real) ;;
    *) echo "Usa libre o real" >&2; exit 2 ;;
esac
mkdir -p build/perfil
out="$(mktemp -d build/perfil/run.XXXXXXXX)"
echo "Resultados en $out"
"$godot" --headless --import >"$out/import.log" 2>&1
"$godot" --headless --export-release "Windows Desktop" "$out/Rafaga.exe" >"$out/export.log" 2>&1 || { cat "$out/export.log"; exit 1; }
printf '[autoload]\nPerfil="*%s/tests/bench/perf.gd"\n' "$(cygpath -m "$PWD")" >"$out/override.cfg"
echo "Revisión: $(git rev-parse --short HEAD)"
"$out/Rafaga.exe" --log-file "$(cygpath -m "$PWD")/$out/perfil.log" -- "$mode" >/dev/null 2>&1
sed -n '/^Modo:/,/^Por tick/p' "$out/perfil.log"
if grep -E 'ERROR' "$out/perfil.log" || ! grep -q '^Por tick:' "$out/perfil.log"; then
    echo "Perfil incompleto o con errores" >&2
    exit 1
fi
