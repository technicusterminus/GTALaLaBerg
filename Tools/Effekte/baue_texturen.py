"""Bildfolgen für die Effekseer-Effekte, alles selbst gerechnet (numpy + Pillow, keine fremden Bilder).

Die Flamme stammt aus einer kleinen 2D-Strömungssimulation (Druck über FFT, Auftrieb aus der Temperatur,
Wirbelverstärkung), Feuerball, Rauch und Staub aus quellenden Ballen. Je Folge 8 x 8 Bilder zu 128 px.

  python -X utf8 Tools/Effekte/baue_texturen.py Tools/Effekte/quelle
"""
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

N = 160          # Rechengitter
FELD = 128       # Kantenlänge eines Bildes in der Folge


def rauschen(zufall, n, stufen=(4, 8, 16, 32)):
    """Wertrauschen 0..1, am Rand nahtlos."""
    summe = np.zeros((n, n))
    gewicht = 0.0
    for i, s in enumerate(stufen):
        g = zufall.random((s, s))
        x = np.arange(n) * s / n
        i0 = x.astype(int)
        t = x - i0
        t = t * t * (3 - 2 * t)
        i1 = (i0 + 1) % s
        oben = g[i0][:, i0] * (1 - t) + g[i0][:, i1] * t
        unten = g[i1][:, i0] * (1 - t) + g[i1][:, i1] * t
        summe += (oben * (1 - t[:, None]) + unten * t[:, None]) * 0.55 ** i
        gewicht += 0.55 ** i
    return summe / gewicht


def verschiebe(feld, u, v, dt):
    n = feld.shape[0]
    y, x = np.mgrid[0:n, 0:n].astype(float)
    x = np.clip(x - u * dt, 0, n - 1.001)
    y = np.clip(y - v * dt, 0, n - 1.001)
    i, j = y.astype(int), x.astype(int)
    a, b = y - i, x - j
    return ((feld[i, j] * (1 - b) + feld[i, j + 1] * b) * (1 - a)
            + (feld[i + 1, j] * (1 - b) + feld[i + 1, j + 1] * b) * a)


def stroemung(saat, bilder, quelle, auftrieb, abkuehlung, schwund, wirbel, schritte=3, dt=1.0, unruhe=0.0, bremse=0.965):
    """quelle(k, zufall, y, x) -> (Temperatur, Dichte, Ausdehnung) je Rechenschritt.

    unruhe stößt die Strömung anfangs mit Wirbelrauschen an. Ein feines Muster wandert mit und gibt den Wolken Struktur."""
    zufall = np.random.default_rng(saat)
    y, x = np.mgrid[0:N, 0:N] / N
    u = np.zeros((N, N))
    v = np.zeros((N, N))
    heiss = np.zeros((N, N))
    dicht = np.zeros((N, N))
    f = np.fft.fftfreq(N) * 2 * np.pi
    kx, ky = np.meshgrid(f, f)
    k2 = kx * kx + ky * ky
    k2[0, 0] = 1.0
    muster = np.clip(rauschen(zufall, N, (10, 20, 40, 80)) * 2.2 - 0.6, 0, 1)
    if unruhe:
        dy, dx = np.gradient(rauschen(zufall, N, (4, 9, 18)))
        u += dy * unruhe * N
        v -= dx * unruhe * N
    kante = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y))
    ruhe = np.clip(kante / 0.07, 0, 1)                       # am Rand steht die Luft
    folge = []
    for k in range(bilder * schritte):
        t, d, dehnung = quelle(k / schritte, zufall, y, x)
        heiss = np.maximum(heiss, t)
        dicht = np.clip(dicht + d, 0, 2.5)
        v -= auftrieb * heiss * dt                      # Bild-y zeigt nach unten
        rot = np.gradient(v, axis=1) - np.gradient(u, axis=0)
        gy, gx = np.gradient(np.abs(rot))
        laenge = np.sqrt(gx * gx + gy * gy) + 1e-5
        u += wirbel * gy / laenge * rot * dt
        v -= wirbel * gx / laenge * rot * dt
        div = np.gradient(u, axis=1) + np.gradient(v, axis=0) - dehnung
        p = np.fft.fft2(div) / -k2
        p[0, 0] = 0
        u -= np.real(np.fft.ifft2(1j * kx * p))
        v -= np.real(np.fft.ifft2(1j * ky * p))
        u, v = verschiebe(u, u, v, dt) * bremse * ruhe, verschiebe(v, u, v, dt) * bremse * ruhe
        zuviel = np.maximum(1, np.hypot(u, v) / 3.2)         # sonst schaukelt sich die Wirbelverstärkung auf
        u, v = u / zuviel, v / zuviel
        heiss = verschiebe(heiss, u, v, dt) * abkuehlung
        dicht = verschiebe(dicht, u, v, dt) * schwund
        muster = verschiebe(muster, u, v, dt)
        if k % schritte == schritte - 1:
            folge.append((heiss * (0.72 + 0.50 * muster), dicht * (0.35 + 1.15 * muster)))
    return folge


def rand(y, x):
    """Zum Bildrand weich auf null, sonst sieht man das Viereck des Partikels."""
    r = np.hypot(x - 0.5, y - 0.5) * 2
    s = np.clip((0.98 - r) / 0.26, 0, 1)
    return s * s * (3 - 2 * s)


def glut(t):
    """Farbe heißer Gase: dunkelrot, orange, gelb, fast weiß."""
    stufen = np.array([0.0, 0.18, 0.38, 0.62, 0.85, 1.0])
    rot = np.array([0.02, 0.36, 0.92, 1.0, 1.0, 1.0])
    gruen = np.array([0.01, 0.05, 0.27, 0.60, 0.86, 0.97])
    blau = np.array([0.01, 0.01, 0.03, 0.14, 0.45, 0.80])
    return np.stack([np.interp(t, stufen, k) for k in (rot, gruen, blau)], -1)


def speichere(folge, pfad):
    blatt = Image.new("RGBA", (FELD * 8, FELD * 8))
    for i, bild in enumerate(folge[:64]):
        b = Image.fromarray((np.clip(bild, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").resize((FELD, FELD), Image.LANCZOS)
        blatt.paste(b, (i % 8 * FELD, i // 8 * FELD))
    blatt.save(pfad, optimize=True)


def ballen(saat, zahl=120, bilder=64, tempo=7.0, aufstieg=0.10, rau=1.0):
    """Quellende Wolke aus vielen Ballen: je Bild (Helligkeit, Dicke, Tiefe, Muster).

    Jeder Ballen ist eine Kugel, die nach außen treibt und wächst. Sichtbar ist die vorderste Oberfläche,
    mit Rauschen aufgeraut. Daraus kommen Licht von oben, verschattete Ritzen und weiche Ränder."""
    z = np.random.default_rng(saat)
    y, x = (np.mgrid[0:N, 0:N] + 0.5) / N * 2 - 1
    richt = z.normal(size=(zahl, 3))
    richt /= np.linalg.norm(richt, axis=1)[:, None]
    fern = z.random(zahl) ** 0.5 * 0.56
    dick = z.uniform(0.11, 0.27, zahl) * (1.20 - 0.62 * fern)
    dreh = z.uniform(-1, 1, (zahl, 2)) * 0.05
    grob = rauschen(z, N, (6, 12, 24))
    fein = rauschen(z, N, (16, 32, 64))
    biege = [rauschen(z, N, (5, 11, 23, 47)) - 0.5 for _ in range(2)]
    for i in range(bilder):
        t = i / (bilder - 1)
        auf = 1 - np.exp(-t * tempo)                     # schlagartig auf, dann nur noch treiben
        mass = 0.42 + 0.74 * auf + 0.12 * t
        # Rauschen wandert nach außen mit, sonst schwimmt das Muster über die Wolke
        k = 1 / mass
        sx = np.clip(((x * k + 1) / 2 * N).astype(int), 0, N - 1)
        sy = np.clip((((y + aufstieg * t) * k + 1) / 2 * N).astype(int), 0, N - 1)
        g, f = grob[sy, sx], fein[sy, sx]
        bieg = (0.34 + 0.28 * rau) * mass                              # verbeult die Kugeln zu Quellwolken
        bx, by = x + bieg * biege[0][sy, sx], y + bieg * biege[1][sy, sx]
        hoehe = np.full((N, N), -1.0)
        dicke = np.zeros((N, N))
        for j in range(zahl):
            ort = richt[j] * fern[j] * mass
            r = dick[j] * mass * (0.80 + 0.20 * auf)
            q = r * r - (bx - ort[0] - dreh[j, 0] * t) ** 2 - (by - ort[1] + aufstieg * t - dreh[j, 1] * t) ** 2
            w = np.sqrt(np.clip(q, 0, None))
            hoehe = np.maximum(hoehe, np.where(q > 0, ort[2] + w, -1.0))
            dicke += w * w * 4
        h = hoehe + rau * (0.16 * (g - 0.5) + 0.085 * (f - 0.5))
        gy, gx = np.gradient(h, 2 / N)
        nz = 1 / np.sqrt(1 + gx * gx + gy * gy)
        licht = np.clip(0.40 + 0.46 * (gy * 0.86 + gx * 0.30) * nz + 0.26 * nz, 0.07, 1)
        tief = np.clip((h + 0.35) / 1.0, 0, 1)            # 0 in den Ritzen, 1 vorn
        yield licht * (0.50 + 0.50 * tief), dicke, tief, 0.6 * g + 0.4 * f


def weich(a, b, w):
    t = np.clip((w - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def feuerball(pfad):
    """Explosion: glühende Ballen, zuletzt glimmt es nur noch in den Ritzen, dann reißt der Ruß auf."""
    y, x = np.mgrid[0:N, 0:N] / N
    m = rand(y, x)
    aus = []
    for i, (licht, dicke, tief, muster) in enumerate(ballen(3, tempo=8.0)):
        t = i / 63
        hitze = np.clip(1.02 - 1.72 * t ** 0.66 + (1 - licht) * 0.95 * (1 - 0.45 * t) + (muster - 0.5) * 1.15 - 0.30 * tief, 0, 1)
        russ = (0.045 + 0.20 * licht)[..., None] * np.array([1.0, 0.95, 0.90])
        an = weich(0.16, 0.52, hitze)[..., None]
        farbe = russ * (1 - an) + glut(hitze) * an * (0.66 + 0.55 * licht)[..., None]
        zerfall = weich(t * 1.25 - 0.62, t * 1.25 - 0.30, muster) if t > 0.28 else 1.0
        a = (1 - np.exp(-dicke * (4.6 - 2.6 * t))) * zerfall * m * np.clip((63 - i) / 16, 0, 1)
        aus.append(np.dstack([farbe, a]))
    speichere(aus, pfad)


def flamme(pfad):
    """Dauerbrand am Motor, als Endlosschleife überblendet."""
    def quelle(k, zufall, y, x):
        t = np.zeros((N, N))
        for j in range(5):
            mx = 0.5 + 0.115 * np.sin(k * 0.31 * (1 + j * 0.37) + j * 2.1)
            s = 0.5 + 0.5 * np.sin(k * 0.23 * (1 + j * 0.21) + j)
            t = np.maximum(t, np.clip(1 - np.hypot((x - mx) / 0.12, (y - 0.86) / 0.06), 0, 1) * (0.6 + 0.7 * s))
        return np.clip(t * 1.6, 0, 1.15), t * 0.02, 0.035 * t
    y, x = np.mgrid[0:N, 0:N] / N
    m = weich(0.0, 0.17, 0.95 - y) * np.clip(y / 0.2, 0, 1) * np.clip((0.5 - np.abs(x - 0.5)) / 0.12, 0, 1)
    f = [np.clip(t, 0, 1) for t, _ in stroemung(11, 64 + 60 + 12, quelle, 0.100, 0.966, 0.97, 0.14, unruhe=0.2, bremse=0.985)][60:]
    aus = []
    for i in range(64):
        t = f[i] if i < 52 else f[i] * (64 - i) / 12 + f[i - 52] * (i - 52) / 12
        aus.append(np.dstack([glut(np.clip(t * 1.15, 0, 1)), np.clip(t * 2.3 - 0.12, 0, 1) * m]))
    speichere(aus, pfad)


def verwischt(a, r):
    """Zweimal gemittelt über (2r + 1) Bildpunkte."""
    for _ in range(2):
        for achse in (0, 1):
            s = np.cumsum(np.concatenate([np.repeat(a.take([0], achse), r + 1, achse), a, np.repeat(a.take([-1], achse), r, achse)], achse), achse)
            n = a.shape[achse]
            a = (s.take(range(2 * r + 1, n + 2 * r + 1), achse) - s.take(range(0, n), achse)) / (2 * r + 1)
    return a


def wolke(pfad, saat, dichte, tempo, zerreiss):
    """Rauch oder Staub in Grau: gefärbt wird erst im Effekt."""
    y, x = np.mgrid[0:N, 0:N] / N
    m = rand(y, x)
    aus = []
    for i, (licht, dicke, tief, muster) in enumerate(ballen(saat, tempo=tempo, rau=0.30)):
        t = i / 63
        # Die Falten verschwimmen, während sich die Wolke verteilt. Scharf gezeichnet sähe sie nach Knetmasse aus.
        fein = verwischt(licht, 1)
        licht = fein + (verwischt(licht, 5) - fein) * (0.30 + 0.62 * min(1.0, t * 1.9))
        grau = np.clip(0.56 + 0.46 * licht, 0, 1)
        zerfall = weich(t * zerreiss - 0.55, t * zerreiss - 0.12, muster)
        a = (1 - np.exp(-dicke * dichte * (1 - 0.55 * t))) * zerfall * m * np.clip((63 - i) / 24, 0, 1)
        aus.append(np.dstack([grau, grau, grau, a]))
    speichere(aus, pfad)


def einzelbilder(ziel):
    n = 128
    y, x = (np.mgrid[0:n, 0:n] + 0.5) / n * 2 - 1
    r = np.hypot(x, y)

    def weiss(a, name):
        Image.fromarray((np.dstack([np.ones((n, n, 3)), np.clip(a, 0, 1)]) * 255 + 0.5).astype(np.uint8), "RGBA").save(ziel / name, optimize=True)
    weiss(np.clip(np.exp(-r * r * 5.5) - 0.004, 0, 1) * (r < 1), "glimmen.png")
    # Funkenstrich: vorn hell und rund, nach hinten dünn auslaufend (oben im Bild ist vorn)
    lang = np.clip((1 - y) / 2, 0, 1) ** 1.6
    weiss(np.exp(-(x / (0.05 + 0.13 * lang)) ** 2) * lang * np.clip((y + 1) / 0.12, 0, 1), "strich.png")
    weiss(np.exp(-((r - 0.80) / 0.055) ** 2) * (r < 0.99) + 0.10 * np.clip(r / 0.8, 0, 1) ** 3 * (r < 0.8), "druckring.png")
    # Mündungsfeuer: unregelmäßiger Stern mit hellem Kern
    w = np.arctan2(y, x)
    z = np.random.default_rng(5)
    zacken = sum(z.uniform(0.5, 1) * np.cos(k * w + z.uniform(0, 6.3)) for k in (3, 5, 7, 11)) / 4
    grenze = 0.46 + 0.42 * np.clip(zacken, -0.6, 1)
    stern = np.clip(1 - r / np.clip(grenze, 0.16, 0.95), 0, 1) ** 1.3
    t = np.clip(stern * 1.35 + np.exp(-r * r * 26) * 0.8, 0, 1)
    Image.fromarray((np.clip(np.dstack([glut(0.35 + 0.65 * t), np.clip(t * 1.5, 0, 1)]), 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(ziel / "muendung.png", optimize=True)
    # Splitter: vier kantige Bruchstücke nebeneinander (2 x 2)
    blatt = np.zeros((n, n, 4))
    h = n // 2
    yy, xx = (np.mgrid[0:h, 0:h] + 0.5) / h * 2 - 1
    for i in range(4):
        a = np.ones((h, h))
        for j in range(6):
            b = j / 6 * 2 * np.pi + z.uniform(-0.35, 0.35)
            a = np.minimum(a, np.clip((z.uniform(0.42, 0.80) - (xx * np.cos(b) + yy * np.sin(b))) * 12, 0, 1))
        hell = np.clip(0.62 + 0.30 * (-yy * 0.8 + xx * 0.35) + 0.25 * (rauschen(z, h, (4, 8, 16)) - 0.5), 0, 1)
        blatt[i // 2 * h:i // 2 * h + h, i % 2 * h:i % 2 * h + h] = np.dstack([hell, hell, hell, a])
    Image.fromarray((blatt * 255 + 0.5).astype(np.uint8), "RGBA").save(ziel / "splitter.png", optimize=True)
    # Wassertropfen: heller Rand, klare Mitte
    tropfen = np.clip((0.82 - r) * 9, 0, 1) * (0.34 + 0.66 * np.clip(r / 0.8, 0, 1) ** 2)
    weiss(tropfen + np.exp(-((x + 0.28) ** 2 + (y + 0.30) ** 2) * 42), "tropfen.png")


if __name__ == "__main__":
    ziel = Path(sys.argv[1])
    ziel.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(3) as p:
        for a in [p.submit(feuerball, ziel / "feuerball.png"), p.submit(flamme, ziel / "flamme.png"),
                  p.submit(wolke, ziel / "rauch.png", 21, 2.5, 4.5, 1.20),
                  p.submit(wolke, ziel / "staub.png", 34, 1.5, 7.0, 1.35),
                  p.submit(einzelbilder, ziel)]:
            a.result()
    print("fertig:", *sorted(f"{d.name} {d.stat().st_size // 1024} KB" for d in ziel.glob("*.png")))
