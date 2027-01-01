"""Eigene, nahtlos periodische Motor- und Fahrgeräusche für LaLaBerg.
Aufruf mit Python und NumPy. Die fertig berechneten Mono-Spuren liegen im
Spiel, beim Einsteigen werden keine Wellenformen berechnet.
"""
from pathlib import Path
import struct
import numpy as np

ZIEL = Path(__file__).resolve().parents[1] / "Godot/strecke/fahrklang.bin"
RATE, SEK = 24000, 2
N = RATE * SEK
TAU = np.pi * 2
T = np.arange(N) / RATE
F = np.fft.rfftfreq(N, 1 / RATE)
# Typ, Zylinder, Referenz-U/min, Auspuffresonanz, Ansaugresonanz,
# Ungleichlauf, Anteil mechanisches Geräusch. Viertakt mit zwei Umdrehungen.
DATEN = [
    ("city", 3, 2400, 130, 580, .115, .20),
    ("klein", 4, 2400, 115, 490, .065, .18),
    ("limousine", 6, 2400, 124, 350, .022, .10),
    ("kombi", 4, 2280, 100, 420, .075, .16),
    ("bus", 6, 1440, 80, 320, .105, .21),
    ("stadtbus", 6, 1320, 69, 300, .135, .23),
    ("transporter", 4, 1800, 92, 370, .15, .26),
    ("lkw", 6, 1200, 64, 280, .16, .29),
    ("sport", 6, 3000, 155, 640, .017, .11),
    ("super", 8, 3240, 210, 760, .026, .095),
    ("renn", 10, 3600, 291, 960, .012, .12),
    ("motorrad", 4, 4200, 180, 850, .055, .23),
]


def norm(x):
    return x / np.sqrt(np.mean(x*x))


def luft(rng, unten, oben):
    # Bandbegrenztes Rauschen im Frequenzraum. Kein harter Schnitt am Loop.
    spektrum = np.fft.rfft(rng.standard_normal(N))
    spektrum *= (1 - np.exp(-(F/unten)**2)) * np.exp(-(F/oben)**2)
    return norm(np.fft.irfft(spektrum, n=N))


def motor(rng, zylinder, drehzahl, tief, hoch, unruhe, rau):
    # Beide Schichten haben dieselbe Kurbelwelle. Kleine, korrelierte
    # Druckschwankungen verhindern das starre Summen identischer Pulse.
    w = TAU*drehzahl/120*T + (.011 + unruhe*.10)*luft(rng, .9, 3.2)
    phasen = TAU*np.arange(zylinder)/zylinder
    phasen += rng.normal(0, .11*unruhe, zylinder)
    druck = 1 + np.cos(phasen)*unruhe + rng.normal(0, unruhe*.6, zylinder)
    rohr = np.zeros(N)
    gas = np.zeros(N)
    for k in range(1, int(3400*120/drehzahl)):
        hz = k*drehzahl/120
        impuls = np.mean(druck*np.exp(-1j*phasen*k))
        if k == 2:
            impuls += .14
        if k == zylinder:
            impuls += .25
        if k*2 == zylinder:
            impuls += .13
        gewicht = abs(impuls) * (1-np.exp(-(hz/45)**2))
        phase = w*k + np.angle(impuls) + rng.uniform(-.7, .7)
        rohr += gewicht*np.cos(phase)*(.38+1.6*np.exp(-((hz-tief)/85)**2))/(1+(hz/410)**1.85)
        gas += gewicht*np.cos(phase+.42)*(.55+1.35*np.exp(-((hz-hoch)/330)**2))/(1+(hz/1050)**1.8)
    puls = np.cos(w*zylinder)
    grund = norm(rohr)*(.98+.038*luft(rng, 1, 13))
    grund += rau*luft(rng, 90, 810)*(1+.33*puls)+.18*luft(rng, 45, 205)
    voll = norm(gas)*(.94+.08*luft(rng, 2, 19))
    voll += .44*luft(rng, 130, hoch*1.6)*(1+.38*puls)+.19*luft(rng, 480, 2550)
    return grund, voll


def pcm(x):
    # Weiche Begrenzung, danach bei dreifachem Tempo noch unter der
    # halben Abtastrate. Durch Berechnung auf einem Ring bleibt die Naht glatt.
    x = .76*np.tanh(norm(x)*.39)
    x = np.fft.irfft(np.fft.rfft(x)*np.exp(-(F/3400)**10), n=N)
    x -= x.mean()
    assert abs(x).max() < .95 and abs(x[0]-x[-1]) <= np.max(abs(np.diff(x)))
    return np.rint(x*32767).astype("<i2").tobytes()


def bauen():
    rng = np.random.default_rng(102)
    teile = []
    for name, *werte in DATEN:
        grund, voll = motor(rng, *werte)
        teile.extend([(name, grund), (name+"_last", voll)])
    profil = 1 + .064*luft(rng, 2, 10)
    teile += [
        ("asphalt", (.54*luft(rng, 55, 295)+.29*luft(rng, 215, 1250)+.10*luft(rng, 800, 2900))*profil),
        ("wind", (.36*luft(rng, 115, 480)+.28*luft(rng, 430, 2250))*(1+.085*luft(rng, .65, 4))),
    ]
    daten = bytearray(struct.pack("<4sIII", b"FHR1", RATE, N, len(teile)))
    for name, x in teile:
        daten.extend(struct.pack("<20s", name.encode("ascii")))
        daten.extend(pcm(x))
    ZIEL.write_bytes(daten)
    print(f"{len(teile)} eigene Spuren, {RATE} Hz, {len(daten)} Bytes")


if __name__ == "__main__":
    bauen()
