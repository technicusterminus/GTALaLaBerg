"""Erzeuge eine durchgehende Ufermaske ohne künstliche Kanten zwischen Sektoren."""
from pathlib import Path
import json
import numpy as np
from PIL import Image,ImageDraw,ImageFilter

def wasser(daten):
    for sektor in json.loads((daten/'sektoren.json').read_text(encoding="utf-8-sig"))["sektoren"]:
        if not any(t["a"]=="Water" for t in sektor["abschnitte"]):
            continue
        with (daten/'sektoren'/(sektor["id"]+".msh")).open("rb") as f:
            for t in sektor["abschnitte"]:
                v, i = int(t["v"]), int(t["i"])
                if t["a"]=="Water":
                    pos = np.fromfile(f,"<f4",3*v).reshape(-1,3)
                    ind = np.fromfile(f,"<u4",i)
                    yield pos[ind].reshape(-1,3,3)
                    f.seek(v*(8 if t.get("uv") else 0),1)
                else:
                    f.seek(v*(20 if t.get("uv") else 12)+4*i,1)


def erzeuge(basis):
    # Die Gewässer liegen in x [-792,182]. Zwei Texel pro Meter im Spiel.
    bild = Image.new("L", (4096, 13360))
    stift = ImageDraw.Draw(bild)
    zahl = 0
    for dreiecke in wasser(basis / 'daten'):
        punkte = np.rint((dreiecke[:, :, ::2] + [800, 1160]) * 4).astype(int)
        for tri in punkte:
            stift.polygon([tuple(p) for p in tri], fill=255)
            zahl += 1
    # Außen und innen verschiedene Helligkeiten. Kleine Buchten bleiben erhalten.
    bild = bild.filter(ImageFilter.GaussianBlur(radius=4.8))
    bild = bild.resize((2048, 6680), Image.Resampling.BOX)
    bild.save(basis / "strecke" / "ufermaske.bin",format="PNG",optimize=True)
    print(f"{zahl} Wasserdreiecke, Ufermaske {bild.size}")


if __name__ == "__main__":
    erzeuge(Path(__file__).resolve().parents[1] / "Godot")
