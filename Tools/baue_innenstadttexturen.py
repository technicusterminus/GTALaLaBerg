"""Erzeugt die kachelbaren Materialkarten der Innenstadt (selbst gerechnet, keine fremden Bilder).

Aufruf: python Tools/baue_innenstadttexturen.py   ->  Godot/texturen/innenstadt_*.png
Kanaele: R, G = Gefaelle entlang der Texturachsen (0,5 = eben, +-GEFAELLE), B = Helligkeit
(0,5 = neutral), A = Fuge/Vertiefung (0 = Fuge, 1 = Stein- bzw. Kornoberflaeche).
"""
from pathlib import Path
import numpy as np
from PIL import Image

N = 2048
GEFAELLE = 1.2
ZIEL = Path(__file__).resolve().parent.parent / "Godot" / "texturen"
rng = np.random.default_rng(1158)


def rauschen(wellen_min, wellen_max, exponent=1.0):
    """Nahtlos kachelndes Rauschen, Mittel 0, Streuung 1; Frequenzen in Wellen je Kachel."""
    f = np.fft.fftfreq(N, 1.0 / N)
    k = np.hypot(*np.meshgrid(f, f))
    band = (k >= wellen_min) & (k <= wellen_max)
    filt = np.where(band, 1.0 / np.maximum(k, 1.0) ** exponent, 0.0)
    b = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * filt).real
    return (b - b.mean()) / b.std()


def verschoben(a, i, j):
    return a[i % a.shape[0], j % a.shape[1]]


def koerner(zellen, r_min, r_max):
    """Halbkugelige Zuschlagkoerner auf gestoertem Gitter, Hoehe 0..1."""
    dx, dy, r = rng.random((3, zellen, zellen))
    r = r_min + (r_max - r_min) * r
    y, x = np.mgrid[0:N, 0:N].astype(np.float32) * (zellen / N)
    iy, ix = y.astype(int), x.astype(int)
    h = np.zeros((N, N), np.float32)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            zy, zx = iy + a, ix + b
            ey = zy + verschoben(dy, zy, zx) - y
            ex = zx + verschoben(dx, zy, zx) - x
            rr = verschoben(r, zy, zx)
            h = np.maximum(h, np.sqrt(np.maximum(0.0, rr * rr - ex * ex - ey * ey)) / r_max)
    return h


def schreibe(name, hoehe_m, hell, tiefe, meter):
    px = meter / N
    gy = (np.roll(hoehe_m, -1, 0) - np.roll(hoehe_m, 1, 0)) / (2 * px)
    gx = (np.roll(hoehe_m, -1, 1) - np.roll(hoehe_m, 1, 1)) / (2 * px)
    bild = np.stack([0.5 + 0.5 * gx / GEFAELLE, 0.5 + 0.5 * gy / GEFAELLE, hell, tiefe], -1)
    ZIEL.mkdir(exist_ok=True)
    Image.fromarray((np.clip(bild, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(ZIEL / name)
    print(name, "Gefaelle p99 %.2f" % np.percentile(np.hypot(gx, gy), 99), "Helligkeit %.3f" % hell.mean())


def putz():
    """Kornputz: 2 bis 3 mm Koerner, dazwischen Kellenzug und vereinzelt gezogene Rillen."""
    m = 2.4
    grob = koerner(340, 0.45, 0.95)
    fein = koerner(900, 0.35, 0.6)
    zug = rauschen(3, 60, 1.1)
    dichte = np.clip(0.75 + 0.22 * rauschen(4, 30, 1.0), 0.25, 1.0)
    h = 0.0021 * grob * dichte + 0.0006 * fein + 0.0011 * zug
    vertieft = np.clip(grob * dichte * 0.8 + fein * 0.35, 0, 1)
    hell = 0.5 + 0.10 * (vertieft - vertieft.mean()) + 0.012 * zug + 0.010 * rauschen(200, 900, 0.2)
    schreibe("innenstadt_putz.png", h, hell, vertieft, m)


def steinflaeche(rand_m, steinwert, neigung, staerke):
    """Gemeinsame Oberflaeche fuer Pflaster: gewoelbter Kopf, gebrochene Kante, sandige Fuge."""
    kopf = 1.0 - np.exp(-np.maximum(rand_m, 0.0) / 0.0075)
    bruch = rauschen(20, 220, 0.9)
    rauh = rauschen(150, 1000, 0.35)
    fuge = np.clip(rand_m / 0.0045, 0, 1)
    h = staerke * kopf + kopf * (0.0007 * bruch + 0.00028 * rauh + neigung)
    h += (1 - fuge) * 0.0004 * rauschen(300, 1000, 0.1)
    glimmer = rauschen(500, 1024, 0.0)
    stein = 0.5 + 0.17 * (steinwert - 0.5) * 2 + 0.030 * bruch + 0.030 * rauh + 0.035 * np.clip(glimmer, -2, 2)
    stein -= 0.10 * np.exp(-np.maximum(rand_m, 0.0) / 0.006)
    sand = 0.19 + 0.045 * rauschen(60, 700, 0.3)
    return h, stein * fuge + sand * (1 - fuge), fuge


def segmentbogen():
    """Kleinsteinpflaster im Segmentbogen: je 1,5 m breitem Feldstreifen lauter gleiche
    Viertelkreisboegen, Schar ueber Schar versetzt; an den Streifengrenzen treffen sie sich."""
    m, B, R, scharen, steine = 3.0, 1.5, 1.06, 32, 17
    G = m / scharen
    y, x = np.mgrid[0:N, 0:N] * (m / N)
    x = x + 0.0050 * rauschen(2, 26, 0.7)
    y = y + 0.0060 * rauschen(2, 26, 0.7)
    feld = np.floor(x / B)
    ax = np.clip(x - (feld + 0.5) * B, -B / 2, B / 2)
    bogen = np.sqrt(R * R - ax * ax)
    lage = (y - bogen + R) / G
    schar = np.floor(lage)
    fr = lage - schar
    theta = np.arcsin(ax / R)
    halb = np.arcsin(B / 2 / R)
    sn_nr = np.mod(schar, scharen)
    lauf = (theta / halb * 0.5 + 0.5) * steine + 0.5 * np.mod(schar, 2)
    sn = np.floor(lauf)
    fs = lauf - sn
    breite = 2 * halb * R / steine
    dicke = G * np.cos(theta)
    a = np.minimum(fr, 1 - fr) * dicke - 0.0036
    b = np.minimum(fs, 1 - fs) * breite - 0.0036
    b = np.minimum(b, (B / 2 - np.abs(ax)) - 0.0030)
    ecke = 0.012
    rand = np.where((a < ecke) & (b < ecke), ecke - np.hypot(ecke - a, ecke - b), np.minimum(a, b))
    nr = (np.mod(feld, 2) * 2000 + sn_nr * 40 + sn).astype(np.int64)
    tab = rng.random((3, 4096))
    neig = 0.072 * ((tab[1][nr] - 0.5) * (fr - 0.5) * G + (tab[2][nr] - 0.5) * (fs - 0.5) * breite)
    h, hell, fuge = steinflaeche(rand, tab[0][nr], neig, 0.0062)
    schreibe("innenstadt_segmentbogen.png", h, hell, fuge, m)


def reihen():
    """Gesaegtes Granitpflaster des Hauptplatzes in Reihen, Steine 12 cm tief, 15 bis 23 cm lang."""
    m, zeilen = 2.88, 24
    y, x = np.mgrid[0:N, 0:N] * (m / N)
    x = x + 0.0012 * rauschen(2, 30, 0.7)
    y = y + 0.0012 * rauschen(2, 30, 0.7)
    zn = np.floor(y / (m / zeilen)).astype(int) % zeilen
    fy = y / (m / zeilen) % 1.0
    nr, fx, lang = np.zeros((N, N), int), np.zeros((N, N)), np.zeros((N, N))
    for z in range(zeilen):
        w = rng.uniform(0.15, 0.23, 15)
        kanten = np.concatenate([[0], np.cumsum(w / w.sum() * m)])
        maske = zn == z
        xx = np.mod(x[maske] + rng.uniform(0, m), m)
        k = np.clip(np.searchsorted(kanten, xx, side="right") - 1, 0, 14)
        lang[maske] = np.diff(kanten)[k]
        fx[maske] = (xx - kanten[k]) / lang[maske]
        nr[maske] = z * 20 + k
    a = np.minimum(fx, 1 - fx) * lang - 0.0028
    b = np.minimum(fy, 1 - fy) * (m / zeilen) - 0.0028
    ecke = 0.006
    rand = np.where((a < ecke) & (b < ecke), ecke - np.hypot(ecke - a, ecke - b), np.minimum(a, b))
    tab = rng.random((3, 600))
    neig = 0.010 * ((tab[1][nr] - 0.5) * (fx - 0.5) * lang + (tab[2][nr] - 0.5) * (fy - 0.5) * 0.12) * 4
    h, hell, fuge = steinflaeche(rand, tab[0][nr], neig, 0.0030)
    schreibe("innenstadt_granitreihen.png", h, 0.5 + (hell - 0.5) * 0.85, fuge, m)


if __name__ == "__main__":
    putz()
    segmentbogen()
    reihen()
