"""Baumstandorte, die den Quelldaten fehlen, aus dem DOP40 (Bayerische Vermessungsverwaltung, CC BY 4.0).

Aufruf: python Tools/luftbildbaeume.py   (danach konvertiere_sektoren.py)
Sucht Kronen: gruen, dunkel und unruhig; Aecker sind glatt, der Lech ist kaum gruen.
Schreibt nur Punkte [x, z, groesse, streuwert]: Content/SourceData/Geodaten/Stadt/luftbildbaeume.json
Ob dort wirklich Boden frei ist (Haus, Strasse, Wasser, vorhandener Baum), prueft der Konverter.
"""
import json

import numpy as np
from PIL import Image, ImageFilter

from stadtgruen import GRENZEN, ROOT, luftbild

BEREICH = (-1900, -1500, 1000, 1600)    # bebautes Gebiet und Lechufer
ABSTAND = 9.0


def mittel(a, n):
    """Gleitendes Mittel ueber (2n+1) Pixel im Quadrat."""
    for achse in (0, 1):
        a = sum(np.roll(a, v, axis=achse) for v in range(-n, n + 1)) / (2 * n + 1)
    return a


def main():
    foto = np.asarray(luftbild(ROOT), np.float32)
    s = foto.shape[1] / (GRENZEN[2] - GRENZEN[0])
    r, g, b = foto.transpose(2, 0, 1)
    hell = (r + g + b) / 3
    gruen = mittel((2 * g - r - b) / (r + g + b + 1), 1)
    unruhe = np.sqrt(np.maximum(mittel(hell ** 2, 2) - mittel(hell, 2) ** 2, 0))
    maske = (gruen > 0.05) & (mittel(hell, 1) < 98) & (unruhe > 7.0)
    maske = np.asarray(Image.fromarray(np.uint8(maske * 255)).filter(ImageFilter.MedianFilter(3))) > 0
    anteil = mittel(maske.astype(np.float32), 4)      # rund 11 m: allein stehend oder Bestand
    v, u = np.nonzero(maske)
    x, z = u / s + GRENZEN[0], v / s + GRENZEN[1]
    drin = (x > BEREICH[0]) & (x < BEREICH[2]) & (z > BEREICH[1]) & (z < BEREICH[3])
    u, v, x, z = u[drin], v[drin], x[drin], z[drin]
    wuerfel = np.random.default_rng(1268)
    # Dunkelste Stelle zuerst waere der Schatten, hellste der Kronenrand: gemischt waehlen.
    belegt, punkte = {}, []
    for k in wuerfel.permutation(len(x)):
        zelle = (int(x[k] // ABSTAND), int(z[k] // ABSTAND))
        if any((x[k] - p[0]) ** 2 + (z[k] - p[1]) ** 2 < ABSTAND ** 2
               for i in (-1, 0, 1) for j in (-1, 0, 1) for p in belegt.get((zelle[0] + i, zelle[1] + j), ())):
            continue
        belegt.setdefault(zelle, []).append((x[k], z[k]))
        dicht = float(anteil[v[k], u[k]])
        groesse = 0.62 + 0.55 * dicht + 0.22 * wuerfel.random()
        # Streuwert waehlt die Art (moebel.gd): Nadelbaeume nur dort, wo es sehr dunkel ist.
        t = wuerfel.uniform(0.63, 0.95) if hell[v[k], u[k]] < 52 and wuerfel.random() < 0.45 else wuerfel.uniform(0.0, 0.61)
        punkte.append([round(float(x[k]), 1), round(float(z[k]), 1), round(groesse, 2), round(float(t), 3)])
    punkte.sort()
    ziel = ROOT / "Content/SourceData/Geodaten/Stadt/luftbildbaeume.json"
    ziel.write_text(json.dumps(punkte, separators=(",", ":")), encoding="utf-8")
    print(len(punkte), "moegliche Standorte")


if __name__ == "__main__":
    main()
