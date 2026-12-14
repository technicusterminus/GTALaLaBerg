"""Grünanteil aus dem DOP40, für den pauschal gepflasterten Geländeraster und die Wiesen.

Quelle: Bayerische Vermessungsverwaltung, DOP40, CC BY 4.0
https://geoservices.bayern.de/od/wms/dop/v1/dop40
https://creativecommons.org/licenses/by/4.0/
Aufruf: python Tools/stadtgruen.py [--luftbild lokales-getmap.jpg]
Die Karte enthält nur abgeleitete Flächenanteile, keine Fototextur.
"""
import argparse
import io
import json
from pathlib import Path
from urllib.parse import urlencode
from urllib.request import urlopen

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
DIENST = "https://geoservices.bayern.de/od/wms/dop/v1/dop40"
GRENZEN = (-3000, -2500, 2000, 2500)  # Godot x/z, linke obere und rechte untere Ecke


def luftbild(root, grenzen=GRENZEN):
    referenz = root / "Content/SourceData/Geodaten/Hauptplatz/orthophoto-game.json"
    daten = json.loads(referenz.read_text())
    g, w = daten["gameBounds"], daten["wgs84Bounds"]
    def lon(x):
        return w["west"] + (x + 605 - g["xMin"]) * (w["east"] - w["west"]) / (g["xMax"] - g["xMin"])
    def lat(z):
        return w["north"] + (z - 100 - g["zMin"]) * (w["south"] - w["north"]) / (g["zMax"] - g["zMin"])
    x0, z0, x1, z1 = grenzen
    bbox = ",".join(f"{v:.9f}" for v in [lon(x0), lat(z1), lon(x1), lat(z0)])
    url = DIENST + "?" + urlencode(dict(service="WMS", version="1.1.1", request="GetMap",
        layers="by_dop40c", styles="", srs="EPSG:4326", bbox=bbox, width=4000, height=4000,
        format="image/jpeg"))
    with urlopen(url, timeout=90) as antwort:
        return Image.open(io.BytesIO(antwort.read())).convert("RGB")


def gruenanteil(bild):
    r, g, b = np.asarray(bild.convert("RGB"), dtype=np.float32).transpose(2, 0, 1)
    # Der blaue Kanal trennt Vegetation von neutralem Asphalt, der rote von Ziegeldächern.
    pflanze = np.clip((g - r + 3) / 12, 0, 1) * np.clip((g - b - 2) / 13, 0, 1)
    # Baumkronen und ihr Schatten sind dunkel: dort zaehlt der relative Gruenueberschuss.
    # Der Lech liegt bei 0,03, Laub und Nadelwald bei 0,07 bis 0,10.
    krone = np.clip(((2 * g - r - b) / (r + g + b + 1) - 0.035) / 0.035, 0, 1)
    pflanze = np.maximum(pflanze, krone)
    maske = Image.fromarray(np.uint8(pflanze * 255)).filter(ImageFilter.MedianFilter(3))
    # Schattenloecher zwischen den Kronen schliessen (rund 4 m), Wege bleiben offen.
    maske = maske.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MedianFilter(5))
    return maske.resize((2000, 2000), Image.Resampling.LANCZOS)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--luftbild", type=Path)
    parser.add_argument("--ausgabe", type=Path, default=ROOT / "Godot/strecke/stadtgruen.png")
    args = parser.parse_args()
    bild = Image.open(args.luftbild) if args.luftbild else luftbild(ROOT)
    gruenanteil(bild).save(args.ausgabe, optimize=True)
