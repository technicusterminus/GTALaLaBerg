"""Wandelt die .efkproj eines Ordners mit dem Effekseer-Programm in .efkefc um, nacheinander und ohne Fenster.

  python -X utf8 Tools/Effekte/wandle.py <Ordner mit Effekseer.exe (Tool/bin)> <Ordner mit .efkproj>
"""
import subprocess
import sys
import time
from pathlib import Path

programm = Path(sys.argv[1]).resolve() / "Effekseer.exe"
ordner = Path(sys.argv[2]).resolve()
versteckt = subprocess.STARTUPINFO()
versteckt.dwFlags |= subprocess.STARTF_USESHOWWINDOW
fehler = 0
for quelle in sorted(ordner.glob("*.efkproj")):
    ziel = quelle.with_suffix(".efkefc")
    start = time.time() - 1
    subprocess.run([str(programm), "-cui", "-in", str(quelle), "-o", str(ziel)], cwd=programm.parent, startupinfo=versteckt,
                   creationflags=subprocess.CREATE_NO_WINDOW, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=40)
    neu = ziel.exists() and ziel.stat().st_mtime >= start
    fehler += not neu
    print(ziel.name, ziel.stat().st_size if neu else "NICHT GESCHRIEBEN")
sys.exit(fehler)
