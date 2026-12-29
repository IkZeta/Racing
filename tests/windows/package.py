"""Exporta el juego y crea un ZIP reproducible a partir del EXE y el PCK."""
import hashlib
import os
from pathlib import Path
import subprocess
import tempfile
import zipfile


ROOT = Path(__file__).resolve().parents[2]


def main():
    godot = os.environ.get("GODOT", "godot")
    build = ROOT / "build"
    build.mkdir(exist_ok=True)
    name = "Rafaga-Windows-x64.zip"
    with tempfile.TemporaryDirectory(dir=build) as temp:
        dest = Path(temp)
        for args in (["--import"], ["--export-release", "Windows Desktop", str(dest / "Rafaga.exe")]):
            subprocess.run([godot, "--headless", "--audio-driver", "Dummy", *args], cwd=ROOT, check=True, timeout=180)
        with zipfile.ZipFile(dest / name, "w") as archive:
            for file in ("Rafaga.exe", "Rafaga.pck"):
                archive.writestr(zipfile.ZipInfo(file), (dest / file).read_bytes(), zipfile.ZIP_DEFLATED)
        (dest / name).replace(build / name)
    print(hashlib.sha256((build / name).read_bytes()).hexdigest(), name)


if __name__ == "__main__":
    main()
