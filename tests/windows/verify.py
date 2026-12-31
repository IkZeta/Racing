"""Ejecuta el ZIP de confianza recién exportado. No necesita el editor en Windows."""
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import zipfile


def verify(archive: Path):
    print("ZIP SHA-256", hashlib.sha256(archive.read_bytes()).hexdigest(), flush=True)
    with tempfile.TemporaryDirectory(prefix="Rafaga T018 ") as temp:
        folder = Path(temp)
        with zipfile.ZipFile(archive) as package:
            if sorted(package.namelist()) != ["Rafaga.exe", "Rafaga.pck"]:
                raise SystemExit("El ZIP debe contener solo Rafaga.exe y Rafaga.pck en la raíz.")
            package.extractall(folder)
        if os.name == "nt":
            if shutil.which("godot") or shutil.which("godot4"):
                raise SystemExit("Se esperaba un entorno sin Godot en PATH.")
            cmd = [str(folder / "Rafaga.exe")]
        else:
            print("Solo comprobación del PCK en Linux. No valida el ejecutable Windows.")
            cmd = [os.environ.get("GODOT", "godot"), "--main-pack", str(folder / "Rafaga.pck")]
        # El arnés se carga desde fuera del ZIP. Solo se añade a la copia temporal.
        script = Path(__file__).resolve().with_name("verify.gd").as_posix()
        (folder / "override.cfg").write_text(f'[autoload]\nVerify="*{script}"\n', encoding="utf-8")
        log = folder / "test.log"
        cmd.extend(["--headless", "--audio-driver", "Dummy", "--fixed-fps", "60",
                    "--quit-after", "65000", "--log-file", log.as_posix()])
        run = subprocess.run(cmd, cwd=folder, timeout=420, stdout=subprocess.PIPE,
                             stderr=subprocess.STDOUT)
        output = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
        console = run.stdout.decode("utf-8", errors="replace")
        print(output or console)
        if run.returncode or "T018 PASS" not in output.splitlines() or "ERROR:" in output + console:
            raise SystemExit(f"Prueba fallida o incompleta. Código de salida {run.returncode}.")
        if os.name == "nt" and "T018 os=Windows driver=Dummy debug=false" not in output:
            raise SystemExit("No se confirmó la ejecución de la versión de distribución en Windows.")


if __name__ == "__main__":
    verify(Path(sys.argv[1]))
