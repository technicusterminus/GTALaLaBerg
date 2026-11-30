"""Bearbeitet Kleidungstexturen aus dem MakeHuman-Paket fuer Tools/baue_menschen.py:

- ohne_logo(bild): nimmt das MakeHuman-Logo, den Ring und die orangen Paspeln vom blauen
  T-Shirt (Loecher im Shirtblau werden mit dem umliegenden Stoff gefuellt)
- shirtfarbe(bild, farbe): faerbt das gesaettigte Shirtblau um, Jeans bleiben (weniger satt)
- leder(bild): macht aus der grauen Jacke schwarzes Leder (dunkel, mehr Kontrast)

Alles auf numpy-Arrays (H, B, 3) mit Werten 0..1.
"""
import numpy as np
from PIL import Image, ImageFilter


def _hsv(rgb):
    mx = rgb.max(axis=2)
    mn = rgb.min(axis=2)
    d = mx - mn + 1e-6
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    s = np.where(mx > 0, (mx - mn) / (mx + 1e-6), 0)
    return h, s, mx


def _maske_bild(m):
    return Image.fromarray((m * 255).astype(np.uint8))


def _schliesse(m, px):
    b = _maske_bild(m).filter(ImageFilter.MaxFilter(px)).filter(ImageFilter.MinFilter(px))
    return np.asarray(b) > 127


def _fuelle(rgb, loch, quelle, radius=24):
    """Loecher mit dem weichgezeichneten Quellstoff fuellen."""
    w = quelle.astype(np.float32)
    acc = np.zeros_like(rgb)
    for k in range(3):
        acc[..., k] = np.asarray(Image.fromarray((rgb[..., k] * w * 255).astype(np.uint8)).filter(
            ImageFilter.GaussianBlur(radius)), dtype=np.float32) / 255
    gew = np.asarray(Image.fromarray((w * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius)),
                     dtype=np.float32) / 255
    gefuellt = acc / np.maximum(gew[..., None], 1e-3)
    # Ein wenig Stoffkorn vom Original zurueckgeben (Helligkeit), damit es nicht glatt wirkt.
    korn = rgb.mean(axis=2, keepdims=True) - np.asarray(Image.fromarray((rgb.mean(axis=2) * 255).astype(np.uint8)).filter(
        ImageFilter.GaussianBlur(3)), dtype=np.float32)[..., None] / 255
    aus = rgb.copy()
    aus[loch] = np.clip(gefuellt[loch] + korn[loch] * 0.5, 0, 1)
    return aus


def _koernung(v, r=3):
    """Ortliche Streuung der Helligkeit: Jeans ist koernig, Shirtstoff glatt."""
    a = np.asarray(Image.fromarray((v * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), dtype=np.float32) / 255
    b = np.asarray(Image.fromarray((v * v * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), dtype=np.float32) / 255
    return np.sqrt(np.maximum(b - a * a, 0))


def shirtmaske(rgb):
    """Das Shirtblau der MakeHuman-Kleidung ist eine flache, sehr enge Farbe (Farbton 214,
    Saettigung 0,68); Jeans streut breit. Erst der enge Kern, dann innerhalb seiner Huelle
    auch die etwas dunkleren Naehte und Kanten."""
    h, s, v = _hsv(rgb)
    kern = (h > 211.5) & (h < 217.5) & (s > 0.62) & (s < 0.75) & (v > 0.42) & (v < 0.63)
    kern = _schliesse(kern, 5)
    huelle = _schliesse(kern, 15)
    rand = huelle & (h > 205) & (h < 225) & (s > 0.5)
    return kern | rand


def ohne_logo(rgb):
    blau = shirtmaske(rgb)
    h, s, v = _hsv(rgb)
    orange = (h > 10) & (h < 50) & (s > 0.45) & (v > 0.4)
    huelle = _schliesse(blau, 61)
    # Nur was im Shirt nicht blau ist (grauer Ring, oranges Logo, Paspeln); Jeansstoff
    # (blaeulich) bleibt unberuehrt, auch wenn er nah am Shirt liegt.
    nicht_blau = (s < 0.32) | orange | ~((h > 195) & (h < 240))
    loch = huelle & ~blau & nicht_blau
    return _fuelle(rgb, loch, blau & ~loch)


def shirtfarbe(rgb, farbe):
    """Shirtblau auf eine neue Farbe (r, g, b 0..1), Helligkeitsverlauf und Falten bleiben."""
    m = shirtmaske(rgb)
    hell = rgb.mean(axis=2)
    ref = np.median(hell[m]) if m.any() else 0.4
    neu = rgb.copy()
    f = np.array(farbe, np.float32)
    neu[m] = np.clip(f * (hell[m] / max(ref, 1e-3))[:, None], 0, 1)
    return neu


def leder(rgb):
    """Graue bis gruenliche Jacke -> schwarzes Leder; Jeans (blau) und Streifen bleiben."""
    h, s, v = _hsv(rgb)
    jacke = (s < 0.28) & (v > 0.12) & ~((h > 195) & (h < 235) & (s > 0.15))
    neu = rgb.copy()
    g = rgb[jacke].mean(axis=1, keepdims=True)
    mittel = float(np.median(g)) if len(g) else 0.4
    neu[jacke] = np.clip(0.11 + (g - mittel) * 1.9, 0.02, 0.6) * np.array([1.0, 0.96, 0.93])
    return neu


def lade(pfad):
    return np.asarray(Image.open(pfad).convert("RGB"), dtype=np.float32) / 255


def speichere(rgb, pfad):
    Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8)).save(pfad)


if __name__ == "__main__":
    # python Tools/kleidertexturen.py EIN AUS [--logo] [--leder] [--shirt r,g,b]
    import sys
    ein, aus = sys.argv[1], sys.argv[2]
    rgb = lade(ein)
    if "--logo" in sys.argv:
        rgb = ohne_logo(rgb)
    if "--shirt" in sys.argv:
        rgb = shirtfarbe(rgb, [float(x) for x in sys.argv[sys.argv.index("--shirt") + 1].split(",")])
    if "--leder" in sys.argv:
        rgb = leder(rgb)
    speichere(rgb, aus)
