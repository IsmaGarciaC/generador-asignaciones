"""Construye el ZIP de instalación sin conexión desde la revisión Git confirmada."""

import argparse
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZIP_DEFLATED, ZipFile

RAIZ = Path(__file__).resolve().parents[1]
FUENTES = ("v2/pyproject.toml", "v2/src", "v2/instalar.cmd", "v2/README.md")
MODULO = "generador_asignaciones_v2"


def construir(destino: Path) -> Path:
    if sys.platform != "win32" or sys.version_info[:2] != (3, 12) or sys.maxsize <= 2**32:
        raise SystemExit("Construye el paquete con Python 3.12 x64 en Windows.")
    revision = subprocess.check_output(
        ["git", "rev-parse", "--short", "HEAD"], cwd=RAIZ, text=True
    ).strip()
    destino.mkdir(parents=True, exist_ok=True)
    salida = destino / f"Generador-Asignaciones-V2-Windows-x64-{revision}.zip"
    with TemporaryDirectory(prefix="paquete-v2-") as temporal:
        trabajo = Path(temporal)
        fuentes = trabajo / "fuentes.zip"
        subprocess.run(
            ["git", "archive", "--format=zip", f"--output={fuentes}", "HEAD", *FUENTES],
            cwd=RAIZ,
            check=True,
        )
        with ZipFile(fuentes) as archivo:
            archivo.extractall(trabajo)
        proyecto = trabajo / "v2"
        ruedas = trabajo / "ruedas"
        subprocess.run(
            [
                sys.executable, "-m", "pip", "wheel", "--only-binary=:all:",
                "--wheel-dir", str(ruedas), str(proyecto),
            ],
            check=True,
        )
        (app,) = ruedas.glob(f"{MODULO}-*.whl")
        with ZipFile(app) as rueda:
            for nombre in rueda.namelist():
                ruta = Path(nombre)
                if ruta.parts[0].endswith(".dist-info"):
                    continue
                if ruta.parts[0] != MODULO or ruta.suffix != ".py":
                    raise ValueError(f"Archivo inesperado en la rueda de V2: {nombre}")
        with ZipFile(salida, "x", compression=ZIP_DEFLATED) as paquete:
            paquete.write(proyecto / "instalar.cmd", "Instalar V2.cmd")
            paquete.write(proyecto / "README.md", "README.md")
            for rueda in sorted(ruedas.glob("*.whl")):
                paquete.write(rueda, f"ruedas/{rueda.name}")
    return salida


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destino", type=Path)
    opciones = parser.parse_args()
    print(construir(opciones.destino.resolve()))
