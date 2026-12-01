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
    # Stoffkorn (Hochpass der Helligkeit) zurueckgeben, damit es nicht glatt wirkt - aber nicht
    # das Korn an Ort und Stelle: das zeichnet die Kanten des Logos nach. Stattdessen aus
    # einem versetzten Stueck Stoff, das selbst kein Loch ist.
    korn = rgb.mean(axis=2) - np.asarray(Image.fromarray((rgb.mean(axis=2) * 255).astype(np.uint8)).filter(
        ImageFilter.GaussianBlur(3)), dtype=np.float32) / 255
    ersatz = np.zeros_like(korn)
    offen = loch.copy()
    for dy, dx in ((0, 173), (0, -173), (151, 0), (-151, 0), (97, 211), (-97, -211), (233, -127), (-233, 127)):
        k2 = np.roll(korn, (dy, dx), axis=(0, 1))
        q2 = np.roll(quelle, (dy, dx), axis=(0, 1))
        nimm = offen & q2
        ersatz[nimm] = k2[nimm]
        offen &= ~nimm
    aus = rgb.copy()
    aus[loch] = np.clip(gefuellt[loch] + ersatz[loch, None] * 0.6, 0, 1)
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
    kern = _grosse_gebiete(_schliesse(kern, 5), 0.004)
    huelle = _schliesse(kern, 15)
    rand = huelle & (h > 205) & (h < 225) & (s > 0.5)
    return kern | rand


def _grosse_gebiete(m, min_anteil):
    """Nur zusammenhaengende Gebiete ab min_anteil der Bildflaeche: Jeansflecken im selben
    Blau wie das Shirt sind klein und bleiben draussen."""
    from collections import deque
    f = 4
    klein = m[::f, ::f]
    gesehen = np.zeros_like(klein)
    behalten = np.zeros_like(klein)
    grenze = min_anteil * klein.size
    for y0, x0 in zip(*np.nonzero(klein)):
        if gesehen[y0, x0]:
            continue
        q = deque([(y0, x0)])
        gesehen[y0, x0] = True
        teil = []
        while q:
            y, x = q.popleft()
            teil.append((y, x))
            for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= ny < klein.shape[0] and 0 <= nx < klein.shape[1] and klein[ny, nx] and not gesehen[ny, nx]:
                    gesehen[ny, nx] = True
                    q.append((ny, nx))
        if len(teil) >= grenze:
            ys, xs = zip(*teil)
            behalten[list(ys), list(xs)] = True
    gross = np.repeat(np.repeat(behalten, f, 0), f, 1)[: m.shape[0], : m.shape[1]]
    gross = np.asarray(_maske_bild(gross).filter(ImageFilter.MaxFilter(2 * f + 1))) > 127
    return m & gross


def ohne_logo(rgb):
    blau = shirtmaske(rgb)
    h, s, v = _hsv(rgb)
    orange = (h > 10) & (h < 50) & (s > 0.45) & (v > 0.4)
    huelle = _schliesse(blau, 61)
    # Nur was im Shirt nicht blau ist (grauer Ring, oranges Logo, Paspeln); Jeansstoff
    # (blaeulich) bleibt unberuehrt, auch wenn er nah am Shirt liegt.
    nicht_blau = (s < 0.32) | orange | ~((h > 195) & (h < 240))
    loch = huelle & ~blau & nicht_blau
    # Kantenpixel des Rings sind halb blau: das Loch ein Stueck weiten, sonst bleibt der Umriss.
    loch = (np.asarray(_maske_bild(loch).filter(ImageFilter.MaxFilter(9))) > 127) & huelle
    return _fuelle(rgb, loch, blau & ~loch)


def ohne_logo_hell(rgb):
    """Weisses Shirt: oranges Logo, grauer Ring und Schriftzug. Die orangen Flecken geben den
    Ort, ein Kasten um jeden (breit genug fuer "MAKE" links davon) wird gefuellt, soweit er
    nicht weiss ist - aus dem weissen Stoff ringsum."""
    h, s, v = _hsv(rgb)
    oben = np.zeros_like(v, bool)
    oben[: int(rgb.shape[0] * 0.42)] = True        # die Shirts liegen in der oberen Haelfte
    orange = (h > 10) & (h < 50) & (s > 0.45) & (v > 0.4) & oben
    if not orange.any():
        return rgb
    weit = _schliesse(orange, 41)
    from PIL import Image as _I
    import numpy as _np
    beschr = _np.asarray(_I.fromarray((weit * 255).astype(_np.uint8)).filter(ImageFilter.MaxFilter(41))) > 127
    # Zusammenhaengende Gebiete grob ueber Zeilen/Spalten-Laeufe: Kasten je Gebiet
    from collections import deque
    hoehe, breite = beschr.shape
    gesehen = _np.zeros_like(beschr)
    kasten = _np.zeros_like(beschr)
    klein = beschr[::8, ::8]
    gesehen = _np.zeros_like(klein)
    for y0, x0 in zip(*_np.nonzero(klein)):
        if gesehen[y0, x0]:
            continue
        q = deque([(y0, x0)])
        gesehen[y0, x0] = True
        ys, xs = [], []
        while q:
            y, x = q.popleft()
            ys.append(y)
            xs.append(x)
            for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= ny < klein.shape[0] and 0 <= nx < klein.shape[1] and klein[ny, nx] and not gesehen[ny, nx]:
                    gesehen[ny, nx] = True
                    q.append((ny, nx))
        a, b = min(ys) * 8, (max(ys) + 1) * 8
        l, r = min(xs) * 8, (max(xs) + 1) * 8
        bw, bh = r - l, b - a
        a, b = max(0, a - bh // 3), min(hoehe, b + bh // 3)
        l, r = max(0, l - int(bw * 1.1)), min(breite, r + bw // 4)
        kasten[a:b, l:r] = True
    stoff = float(np.median(v[kasten & (s < 0.08)])) if (kasten & (s < 0.08)).any() else 0.8
    nicht_weiss = (v < stoff * 0.9) | (s > 0.18)
    loch = kasten & (_np.asarray(_I.fromarray((nicht_weiss * 255).astype(_np.uint8)).filter(ImageFilter.MaxFilter(5))) > 127)
    weiss = oben & ~nicht_weiss & ~loch
    return _fuelle(rgb, loch, weiss, radius=18)


def shirtfarbe(rgb, farbe):
    """Shirtblau auf eine neue Farbe (r, g, b 0..1), Helligkeitsverlauf und Falten bleiben."""
    m = shirtmaske(rgb)
    hell = rgb.mean(axis=2)
    ref = np.median(hell[m]) if m.any() else 0.4
    neu = rgb.copy()
    f = np.array(farbe, np.float32)
    neu[m] = np.clip(f * (hell[m] / max(ref, 1e-3))[:, None], 0, 1)
    # Kragen- und Aermelbund (kraeftigeres Blau direkt am Shirt): dunkler Ton der neuen Farbe.
    h, s, v = _hsv(rgb)
    nah = np.asarray(_maske_bild(m).filter(ImageFilter.MaxFilter(25))) > 127
    # Der Bund ist kraeftig gesaettigt (Jeans hoechstens maessig) - nur darueber wachsen.
    blauton = (h > 200) & (h < 235) & (s > 0.6)
    bund = nah & ~m & blauton
    for _ in range(8):                      # dem Bund entlang wachsen, nur ueber blaue Pixel
        bund |= (np.asarray(_maske_bild(bund).filter(ImageFilter.MaxFilter(9))) > 127) & blauton & ~m
    # Nur der Kragen selbst (ein grosses Gebiet), nicht einzelne satte Pixel an der Jeans.
    bund = _grosse_gebiete(bund, 0.001)
    # Innerer, hellerer Kragenring: vom Kragen aus ein paar Schritte ueber Hellblau.
    hellblau = (h > 195) & (h < 240) & (s > 0.25)
    for _ in range(3):
        bund |= (np.asarray(_maske_bild(bund).filter(ImageFilter.MaxFilter(9))) > 127) & hellblau & ~m
    # Orange Paspeln an Saum und Naehten: ebenfalls im dunklen Ton (nur lange Streifen direkt
    # am Shirt - die orangen Ziernaehte der Jeans sind kurz und bleiben).
    orange = (h > 10) & (h < 50) & (s > 0.45) & (v > 0.35)
    nah_o = np.asarray(_maske_bild(m).filter(ImageFilter.MaxFilter(31))) > 127
    paspel = _grosse_gebiete(orange & nah_o, 0.0004)
    paspel = (np.asarray(_maske_bild(paspel).filter(ImageFilter.MaxFilter(5))) > 127) & nah_o & ~m
    bund |= paspel
    neu[bund] = np.clip(f * 0.62 * (hell[bund] / max(float(np.median(hell[bund])) if bund.any() else 1.0, 1e-3))[:, None], 0, 1)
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
        rgb = ohne_logo(rgb) if shirtmaske(rgb).mean() > 0.03 else ohne_logo_hell(rgb)
    if "--shirt" in sys.argv:
        rgb = shirtfarbe(rgb, [float(x) for x in sys.argv[sys.argv.index("--shirt") + 1].split(",")])
    if "--leder" in sys.argv:
        rgb = leder(rgb)
    speichere(rgb, aus)
