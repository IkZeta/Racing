#!/usr/bin/env bash
# Exporta el ejecutable x64 de Windows y mide una carrera completa por zona.
# Uso, en Git Bash: GODOT=/ruta/a/godot tests/bench/perf.sh [libre|real]
set -eu
cd "$(dirname "$0")/../.."
godot="${GODOT:-godot}"
out="build/perfil"
rm -rf "$out"
mkdir -p "$out"
"$godot" --headless --import >"$out/import.log" 2>&1
"$godot" --headless --export-release "Windows Desktop" "$out/Rafaga.exe" >"$out/export.log" 2>&1 || { cat "$out/export.log"; exit 1; }
printf '[autoload]\nPerfil="*%s/tests/bench/perf.gd"\n' "$(cygpath -m "$PWD")" >"$out/override.cfg"
echo "Revisión: $(git rev-parse --short HEAD)"
"$out/Rafaga.exe" --log-file "$(cygpath -m "$PWD")/$out/perfil.log" -- "${1:-libre}" >/dev/null 2>&1
sed -n '/^Modo:/,/^Por tick/p' "$out/perfil.log"
grep -E 'ERROR' "$out/perfil.log" && exit 1 || true
