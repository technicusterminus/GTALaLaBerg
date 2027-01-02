"""Fußweg vom Halt Geratshof durch das Gehölz zum Segelflugplatz.

Malt den Weg in das Flurbild einer Kachel und nimmt die Bäume darauf heraus. Höhen bleiben
unverändert, mehrfaches Ausführen ergibt dasselbe Bild. Nach einer Neuerzeugung der
Fuchstal-Kacheln erneut starten. Braucht NumPy und Pillow.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

KACHEL = Path(__file__).resolve().parents[1] / "Godot/strecke/fuchstal"
ECKE = (-2155, 6180)
WEG = [(-1883, 6314), (-1899, 6322), (-1912, 6309), (-1935, 6288), (-1968, 6265)]
FARBE = (181, 157, 118)

pfad = KACHEL / ("%d_%d.rgb" % ECKE)
bild = Image.open(pfad).convert("RGB")
ImageDraw.Draw(bild).line([((x - ECKE[0]) * 3, (z - ECKE[1]) * 3) for x, z in WEG], fill=FARBE, width=8, joint="curve")
bild.save(pfad, format="PNG", optimize=True)

pfad = KACHEL / ("%d_%d.bin" % ECKE)
daten = np.fromfile(pfad, "<f4")
hoehen, baum = daten[:2601], daten[2601:].reshape(-1, 3)
punkte = np.concatenate([np.linspace(a, b, 60) for a, b in zip(np.array(WEG, float), np.array(WEG[1:], float))])
frei = np.array([np.hypot(*(punkte - q[:2]).T).min() >= 3 for q in baum])
np.r_[hoehen, baum[frei].ravel()].astype("<f4").tofile(pfad)
print(int((~frei).sum()), "Bäume auf dem Weg entfernt,", int(frei.sum()), "bleiben")
