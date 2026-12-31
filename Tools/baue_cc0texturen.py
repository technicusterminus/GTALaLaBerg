"""Bereitet acht CC0-Fototexturen von Poly Haven fuer die Boden-, Dach- und Rindenshader auf.

Aufruf: python -I Tools/baue_cc0texturen.py <Ordner mit den 2K-JPG>
Erwartet je Aufnahme <name>_Diffuse.jpg, <name>_nor_gl.jpg und <name>_Rough.jpg.

Jede Aufnahme wird von grossen Flecken befreit (sonst sieht man die Kachel) und je Kanal
auf den linearen Mittelwert MITTEL gebracht. Der Shader teilt durch MITTEL und behaelt so
die ortseigene Grundfarbe; das Foto liefert Korn, Halme, Steine und Farbstreuung.
Relief: R,G = Normale x,y (OpenGL, G zeigt zur oberen Bildkante), B = Rauheit.
"""
import site
import sys
from pathlib import Path

sys.path.append(site.getusersitepackages())
import numpy as np
from PIL import Image

ZIEL = Path(__file__).resolve().parents[1] / "Godot" / "texturen"
MITTEL = 0.22
# Satz: (Datei, Kantenlaenge Farbe, Kantenlaenge Relief, [(Aufnahme, Ausgleich, Farbstreuung)])
SAETZE = [
    ("foto_boden", 2048, 1024, [("leafy_grass", 0.85, 0.75), ("withered_grass", 0.80, 0.8),
        ("forest_leaves_02", 0.75, 0.8), ("ganges_river_pebbles", 0.5, 1.0), ("gravel_floor_02", 0.8, 1.0)]),
    ("foto_rinde", 2048, 1024, [("bark_brown_02", 0.85, 0.7), ("pine_bark", 0.7, 0.8)]),
    ("foto_dach", 2048, 2048, [("roof_09", 0.55, 0.85)]),
]


def linear(x):
    return np.where(x <= 0.04045, x / 12.92, ((x + 0.055) / 1.055) ** 2.4)


def srgb(x):
    x = np.clip(x, 0, 1)
    return np.where(x <= 0.0031308, x * 12.92, 1.055 * x ** (1 / 2.4) - 0.055)


def tiefpass(x, wellen):
    """Gauss im Frequenzraum: nahtlos, weil die Aufnahmen kacheln."""
    n = x.shape[0]
    f = np.fft.fftfreq(n) * n
    g = np.exp(-(f[:, None] ** 2 + np.fft.rfftfreq(n)[None, :] ** 2 * n * n) / (2 * wellen ** 2))
    return np.fft.irfft2(np.fft.rfft2(x) * g, s=x.shape)


def lade(p, kante, modus="RGB"):
    im = Image.open(p).convert(modus)
    if im.size != (kante, kante):
        im = im.resize((kante, kante), Image.LANCZOS)
    return np.asarray(im, dtype=np.float32) / 255


def farbe(p, kante, ausgleich, streuung):
    x = linear(lade(p, kante))
    for k in range(3):
        x[..., k] /= np.maximum(tiefpass(x[..., k], 2.2), 0.004) ** ausgleich
        x[..., k] /= x[..., k].mean()
    grau = x.mean(axis=2, keepdims=True)
    x = np.maximum(grau + (x - grau) * streuung, 0)
    x = np.minimum(x, 1 / MITTEL)
    print(f"  {p.stem}: Streuung {x.std():.3f}")
    return (srgb(x / x.mean(axis=(0, 1)) * MITTEL) * 255 + 0.5).astype(np.uint8)


def relief(ordner, name, kante):
    n = lade(ordner / f"{name}_nor_gl.jpg", kante)
    r = lade(ordner / f"{name}_Rough.jpg", kante, "L")
    # Mittlere Neigung herausnehmen, sonst kippt die ganze Flaeche.
    for k in (0, 1):
        n[..., k] += 0.5 - n[..., k].mean()
    return (np.clip(np.dstack([n[..., 0], n[..., 1], r]), 0, 1) * 255 + 0.5).astype(np.uint8)


def main():
    ordner = Path(sys.argv[1])
    for datei, kf, kr, teile in SAETZE:
        print(datei)
        f = np.hstack([farbe(ordner / f"{n}_Diffuse.jpg", kf, a, s) for n, a, s in teile])
        r = np.hstack([relief(ordner, n, kr) for n, _, _ in teile])
        Image.fromarray(f).save(ZIEL / f"{datei}_farbe.jpg", quality=92, subsampling=0)
        Image.fromarray(r).save(ZIEL / f"{datei}_relief.jpg", quality=93, subsampling=0)


main()
