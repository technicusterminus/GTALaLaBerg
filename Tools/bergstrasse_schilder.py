"""Setzt Schilder, Gesimse und Pfosten der Alten Bergstrasse auf die Ladenbaender.

Die Ladenzone folgt dem Gelaende in Stufen; die Schilder standen frueher mit festen Hoehen im
Skript und lagen nach jeder Gelaendekorrektur daneben. Nach der Sektorkonvertierung aufrufen:
python Tools/bergstrasse_schilder.py  (schreibt ZEILEN in Godot/scripts/bergstrasse.gd neu).
"""
import json
import re
from pathlib import Path

import numpy as np

GODOT = Path(__file__).resolve().parent.parent / "Godot"
SEKTOR = "S_P0_P0"
# Fassade von, bis (x, z), fiktive Nutzung, Lackton. Der Name steht auf der breitesten Stufe.
FASSADEN = [
    ((113.60, 23.64), (108.44, 20.28), "Buchbinderei", 1),
    ((108.43, 20.28), (104.95, 16.58), "", 4),
    ((104.95, 16.58), (101.20, 12.75), "Kaffee & Kuchen", 2),
    ((100.72, 9.98), (94.02, 3.63), "Papierwaren", 3),
    ((81.33, 2.53), (85.47, 6.04), "Galerie", 2),
    ((85.40, 6.19), (89.09, 10.29), "", 1),
    ((89.22, 10.43), (93.55, 14.83), "Blumen", 3),
    ((93.73, 14.99), (98.46, 19.32), "Atelier", 4),
    ((99.62, 20.66), (103.20, 24.08), "", 0),
    ((103.30, 24.16), (108.78, 29.00), "Teestube", 1),
    ((108.78, 29.00), (114.87, 33.29), "Werkstatt", 2),
    ((114.87, 33.29), (120.96, 36.90), "", 4),
    ((120.91, 28.80), (113.60, 23.64), "Optik", 0),
    ((125.88, 31.95), (120.91, 28.80), "", 1),
    ((130.32, 34.85), (125.88, 31.95), "Lechgold", 3),
    ((122.94, 37.51), (128.71, 42.10), "Feinkost", 2),
]


def baender() -> np.ndarray:
    """Vorderkanten unten (n, 2, 3) aller Ladenbaender des Sektors."""
    karte = json.loads((GODOT / "daten" / "sektoren.json").read_text(encoding="utf-8"))
    eintrag = next(e for e in karte["sektoren"] if e["id"] == SEKTOR)
    roh = (GODOT / "daten" / "sektoren" / (SEKTOR + ".msh")).read_bytes()
    o, aus = 0, []
    for a in eintrag["abschnitte"]:
        if a["n"] == "LoD2_Laden":
            # quader_band legt je Band acht Ecken ab, die ersten beiden sind die untere Vorderkante.
            aus.append(np.frombuffer(roh, "<f4", a["v"] * 3, o).reshape(-1, 8, 3)[:, :2].astype(float))
        o += a["v"] * 12 + a["i"] * 4 + (a["v"] * 8 if a.get("uv") else 0)
    return np.concatenate(aus)


def zeilen() -> list:
    alle, aus = baender(), []
    for a, b, name, lack in FASSADEN:
        a, b = np.array(a), np.array(b)
        laenge = float(np.linalg.norm(b - a))
        d = (b - a) / laenge
        stufen = []
        for band in alle:
            r = band[:, [0, 2]] - a
            s, quer = r @ d, np.abs(r @ np.array([-d[1], d[0]]))
            if quer.max() < 0.25 and 0 < s.mean() < laenge:
                stufen.append(band if s[0] < s[1] else band[::-1])
        if not stufen:
            raise SystemExit(f"Kein Ladenband an der Fassade {a} - {b} ({name or 'ohne Namen'})")
        stufen.sort(key=lambda q: float((q[0, [0, 2]] - a) @ d))
        breiten = [float(np.linalg.norm((q[1] - q[0])[[0, 2]])) for q in stufen]
        for i, q in enumerate(stufen):
            if breiten[i] >= 0.8:
                aus.append((q, name if i == int(np.argmax(breiten)) else "", lack))
    return aus


def main() -> None:
    skript = GODOT / "scripts" / "bergstrasse.gd"
    text = skript.read_bytes().decode("utf-8")
    nl = "\r\n" if "\r\n" in text else "\n"
    liste = zeilen()
    neu = nl.join("\t[Vector3(%.2f,%.2f,%.2f),Vector3(%.2f,%.2f,%.2f), \"%s\", %d]," % (*q[0], *q[1], n, l)
                  for q, n, l in liste)
    text, zahl = re.subn(r"(const ZEILEN := \[\r?\n).*?(\r?\n\])", lambda m: m[1] + neu + m[2], text, flags=re.S)
    assert zahl == 1
    skript.write_bytes(text.encode("utf-8"))
    print(f"Bergstrasse: {len(liste)} Ladenstufen an {len(FASSADEN)} Fassaden")


if __name__ == "__main__":
    main()
