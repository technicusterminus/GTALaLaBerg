#!/usr/bin/env python3
"""Rechnet die Klaenge der lebendigen Stadt und der Sonderfahrzeuge (numpy, keine Aufnahmen)
nach Tools/Sounds; konvertiere_sektoren.py kopiert sie nach Godot/daten/ton.

    python Tools/erzeuge_stadtklang.py

Alles nahtlos schleifbar (ganze Zahl von Perioden, weiche Naht), 44,1 kHz, 16 Bit, mono.
- SFX_Rotor      Rettungshubschrauber (EC 135): Vierblatt-Hauptrotor 6,5 U/s -> 26 Hz
                 Blattfolge mit Blattschlag, Heckrotor, Turbinenpfeifen, Luftrauschen
- SFX_Panzer     Zwoelfzylinder-Diesel im Standgas mit unregelmaessiger Zuendung, Turbolader,
                 Kettenklirren und -quietschen
- SFX_Verkehr    Stadtverkehr in der Ferne: tiefes Rollen, ab und zu ein vorbeifahrender Wagen
- SFX_Voegel     Amsel, Spatz, Meise in Gaerten und Anlagen
- SFX_Wind       Wind im Laub, in Boeen
- SFX_Glocke     ein Schlag der grossen Glocke (Teiltoene wie eine gestimmte Kirchenglocke)
- SFX_Regen      Landregen auf Pflaster und Daecher: dichtes Rauschen, einzelne Tropfen,
                 hier und da eine Regenrinne, die plaetschert
"""
import wave
from pathlib import Path

import numpy as np

SR = 44100
ZIEL = Path(__file__).resolve().parent / "Sounds"
rng = np.random.default_rng(1729)


def schreibe(name, x, spitze=0.85):
    x = np.asarray(x, np.float64)
    x = x / max(1e-9, np.max(np.abs(x))) * spitze
    daten = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(str(ZIEL / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(daten.tobytes())
    print(f"{name}: {len(x) / SR:.2f} s")


def filter_band(x, lo, hi):
    """Bandpass im Frequenzraum (zyklisch: passt zu Schleifen)."""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    maske = ((f >= lo) & (f <= hi)).astype(float)
    # weiche Flanken
    breite = max(5.0, (hi - lo) * 0.08)
    maske = np.clip(np.minimum((f - lo + breite) / breite, (hi + breite - f) / breite), 0, 1) * (f > 0)
    return np.fft.irfft(X * maske, len(x))


def braun(n):
    """Braunes Rauschen (zyklisch), mittelwertfrei."""
    w = rng.standard_normal(n)
    X = np.fft.rfft(w)
    f = np.fft.rfftfreq(n, 1 / SR)
    X[1:] /= np.maximum(f[1:], 20.0)
    X[0] = 0
    return np.fft.irfft(X, n)


def naht(x, s=0.04):
    """Kreuzblende der Enden, damit die Schleife nicht knackt."""
    k = int(SR * s)
    a = np.linspace(0, 1, k)
    x = x.copy()
    x[:k] = x[:k] * a + x[-k:] * (1 - a)
    return x[:-k]


# ------------------------------------------------------------------------ Hubschrauber
def rotor(dauer=2.04):
    n = int(SR * dauer)
    t = np.arange(n) / SR
    bpf = 26.0                                  # 4 Blaetter x 6,5 U/s, 52 Schlaege in 2 s
    phase = (t * bpf) % 1.0
    # Blattschlag (BVI): kurzer, harter Impuls mit breitem Band, jedes Blatt minimal anders.
    blatt = (np.floor(t * bpf) % 4).astype(int)
    staerke = np.array([1.0, 0.92, 1.05, 0.96])[blatt]
    impuls = np.exp(-phase * 38.0) * staerke
    knall = filter_band(rng.standard_normal(n), 180, 2400) * impuls * 2.4
    # Tiefes Wummern der Blattfolge mit Oberschwingungen.
    wumm = sum(np.sin(2 * np.pi * bpf * k * t + k) / k for k in range(1, 7)) * (0.6 + 0.4 * impuls)
    # Heckrotor: schnelleres, helleres Brummen (ca. 4,7-fache Drehzahl, 2 Blaetter).
    heck = filter_band(rng.standard_normal(n), 90, 900) * (0.55 + 0.45 * np.sin(2 * np.pi * 122.0 * t) ** 8)
    # Turbine: zwei Pfeiftoene, leicht schwebend.
    turbine = (np.sin(2 * np.pi * 4860.0 * t + 0.3 * np.sin(2 * np.pi * 0.5 * t)) * 0.05
               + np.sin(2 * np.pi * 7290.0 * t) * 0.025 + np.sin(2 * np.pi * 1215.0 * t) * 0.03)
    luft = filter_band(rng.standard_normal(n), 300, 6000) * 0.18
    x = knall * 0.9 + wumm * 0.55 + heck * 0.22 + turbine + luft
    x = np.tanh(x * 1.2)
    schreibe("SFX_Rotor", naht(x))


# ------------------------------------------------------------------------ Panzer
def panzer(dauer=2.04):
    n = int(SR * dauer)
    t = np.arange(n) / SR
    drehzahl = 720.0
    zuend = drehzahl / 60.0 * 12 / 2           # 72 Zuendungen/s
    anregung = np.zeros(n)
    k = 0
    zeit = 0.0
    while zeit < dauer:
        i = int(zeit * SR)
        if i >= n:
            break
        laenge = min(n - i, int(SR * 0.012))
        anregung[i:i + laenge] += np.exp(-np.arange(laenge) / SR * 420.0) * (0.75 + 0.5 * rng.random())
        zeit += 1.0 / zuend * (1.0 + rng.uniform(-0.04, 0.04))
        k += 1
    diesel = (filter_band(anregung, 30, 110) * 1.6 + filter_band(anregung, 110, 320) * 0.8
              + filter_band(anregung, 320, 1200) * 0.25)
    turbo = np.sin(2 * np.pi * (3150.0 + 40 * np.sin(2 * np.pi * 0.5 * t)) * t) * 0.03
    # Kette: Glieder schlagen auf das Turasrad (ca. 9 pro Sekunde), dazu Rasseln und Quietschen.
    glied = (t * 9.0) % 1.0
    klack = filter_band(rng.standard_normal(n), 900, 4200) * np.exp(-glied * 26.0) * 0.9
    rasseln = filter_band(rng.standard_normal(n), 1500, 6000) * (0.10 + 0.06 * np.sin(2 * np.pi * 2.0 * t))
    quietschen = np.sin(2 * np.pi * (2300.0 + 180 * np.sin(2 * np.pi * 0.5 * t)) * t) * \
        np.clip(np.sin(2 * np.pi * 1.0 * t), 0, 1) ** 4 * 0.06
    tief = filter_band(braun(n), 20, 90) * 3.0
    x = np.tanh((diesel + tief) * 1.4) * 0.9 + klack + rasseln + quietschen + turbo
    schreibe("SFX_Panzer", naht(x))


# ------------------------------------------------------------------------ Stadt
def verkehr(dauer=12.0):
    n = int(SR * dauer)
    t = np.arange(n) / SR
    rollen = filter_band(braun(n), 25, 420)
    rollen /= np.max(np.abs(rollen))
    x = rollen * 0.55
    # Vorbeifahrende Wagen: Reifenrauschen schwillt an und ab, der Ton sinkt (Doppler).
    for start in (0.8, 3.1, 5.9, 8.4, 10.6):
        dauer_v = rng.uniform(2.5, 3.8)
        mitte = start + dauer_v / 2
        huelle = np.exp(-((t - mitte) / (dauer_v / 4.5)) ** 2)
        reifen = filter_band(rng.standard_normal(n), 250, 1500) * huelle * rng.uniform(0.35, 0.6)
        f0 = rng.uniform(70, 110)
        ton = np.sin(2 * np.pi * np.cumsum(f0 * (1 + 0.06 * np.tanh(-(t - mitte) * 3.0))) / SR) * huelle * 0.12
        x = x + reifen + ton
    schreibe("SFX_Verkehr", naht(x, 0.3), 0.7)


def voegel(dauer=14.0):
    n = int(SR * dauer)
    x = filter_band(rng.standard_normal(n), 2000, 9000) * 0.004   # Luft
    zeit = 0.3
    while zeit < dauer - 1.5:
        art = rng.choice(["amsel", "spatz", "meise"], p=[0.3, 0.45, 0.25])
        i = int(zeit * SR)
        if art == "amsel":
            # floetende Phrase: 4-7 Toene 1,6-3,2 kHz mit Gleitern
            for k in range(rng.integers(4, 8)):
                l = int(SR * rng.uniform(0.08, 0.2))
                tt = np.arange(l) / SR
                f = rng.uniform(1600, 3200) * (1 + rng.uniform(-0.15, 0.15) * tt / tt[-1])
                ton = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.clip(np.sin(np.pi * tt / tt[-1]), 0, 1) ** 1.5
                if i + l < n:
                    x[i:i + l] += ton * 0.5
                i += l + int(SR * rng.uniform(0.02, 0.06))
            zeit += rng.uniform(2.5, 4.5)
        elif art == "spatz":
            for k in range(rng.integers(2, 6)):
                l = int(SR * rng.uniform(0.05, 0.09))
                tt = np.arange(l) / SR
                f = 4200 - 1600 * tt / tt[-1]
                ton = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt * 30) * (1 + 0.3 * np.sin(2 * np.pi * 90 * tt))
                if i + l < n:
                    x[i:i + l] += ton * 0.35
                i += l + int(SR * rng.uniform(0.05, 0.15))
            zeit += rng.uniform(0.8, 2.0)
        else:
            for k in range(rng.integers(3, 6)):   # Kohlmeise "zi-zi-baeh"
                for f0, l_s in ((6200, 0.06), (4100, 0.11)):
                    l = int(SR * l_s)
                    tt = np.arange(l) / SR
                    ton = np.sin(2 * np.pi * f0 * tt) * np.sin(np.pi * tt / tt[-1])
                    if i + l < n:
                        x[i:i + l] += ton * 0.3
                    i += l + int(SR * 0.04)
            zeit += rng.uniform(1.5, 3.5)
    schreibe("SFX_Voegel", naht(x, 0.2), 0.6)


def wind(dauer=12.0):
    n = int(SR * dauer)
    t = np.arange(n) / SR
    rascheln = filter_band(rng.standard_normal(n), 600, 5000)
    boeen = 0.45 + 0.55 * (0.5 + 0.5 * np.sin(2 * np.pi * t / dauer * 2 + 0.5 * np.sin(2 * np.pi * t / dauer * 5)))
    rauschen = filter_band(braun(n), 60, 500) * 2.0
    x = rascheln * boeen * 0.5 + rauschen * boeen
    schreibe("SFX_Wind", naht(x, 0.3), 0.6)


def glocke(dauer=7.0):
    n = int(SR * dauer)
    t = np.arange(n) / SR
    f = 196.0   # g
    # Teiltoene einer Kirchenglocke: Unterton, Prim, kleine Terz, Quinte, Oktave, Duodezime, Doppeloktave
    teile = [(0.5, 1.0, 0.45), (1.0, 0.9, 0.9), (1.19, 0.7, 1.4), (1.5, 0.45, 1.6),
             (2.0, 0.55, 2.0), (2.5, 0.3, 2.8), (3.0, 0.25, 3.2), (4.07, 0.15, 4.5)]
    x = np.zeros(n)
    for verh, a, abkling in teile:
        x += a * np.sin(2 * np.pi * f * verh * t * (1 + 0.0008 * np.sin(2 * np.pi * 1.3 * t))) * np.exp(-t * abkling * 0.55)
    anschlag = filter_band(rng.standard_normal(n), 800, 5000) * np.exp(-t * 60) * 0.6
    schreibe("SFX_Glocke", x + anschlag, 0.8)


def regen(dauer=10.0):
    n = int(SR * dauer)
    t = np.arange(n) / SR
    # Flaeche: viele kleine Einschlaege verschmelzen zu einem hellen Rauschen, darunter tiefer.
    flaeche = filter_band(rng.standard_normal(n), 900, 9000) * 0.55 + filter_band(braun(n), 80, 700) * 2.2
    flaeche *= 0.85 + 0.15 * np.sin(2 * np.pi * t / dauer * 3)
    # Einzelne nahe Tropfen: kurze Klicks mit hellem Nachklang.
    tropfen = np.zeros(n)
    for _ in range(int(dauer * 55)):
        i = rng.integers(0, n - 2000)
        k = np.arange(1800)
        f = rng.uniform(1800, 5200)
        tropfen[i:i + 1800] += rng.uniform(0.2, 1.0) * np.sin(2 * np.pi * f * k / SR * (1 - k / 6000)) * np.exp(-k / rng.uniform(60, 220))
    # Regenrinne: ein gluckerndes Plaetschern, leise.
    rinne = filter_band(rng.standard_normal(n), 300, 1400) * (0.5 + 0.5 * np.sin(2 * np.pi * 7.3 * t) ** 8) * 0.4
    x = flaeche + tropfen * 0.25 + rinne
    schreibe("SFX_Regen", naht(x, 0.3), 0.6)


def wehr():
    """Drei zyklische Rauschbänder für Strömung, Walze und Sprühwasser."""
    n = SR * 11
    wasser = np.random.default_rng(3607)

    def band(lo, hi):
        x = filter_band(wasser.standard_normal(n), lo, hi)
        return x / x.std()

    # Langsame, voneinander unabhängige Schübe. Keine Einzelgeräusche
    # mit erkennbarer Wiederkehr, auch an der Schleifengrenze.
    schub = np.tanh(band(0.2, 1.7))
    gischt = np.tanh(band(0.4, 4.4))
    grund = band(42, 225) * (0.71 + 0.085 * schub)
    walze = band(170, 1640) * (0.81 + 0.13 * gischt)
    spruehen = band(1230, 8400) * (0.44 + 0.096 * schub + 0.082 * gischt)
    schreibe("SFX_Lechwehr", grund + walze + spruehen, 0.74)


if __name__ == "__main__":
    ZIEL.mkdir(exist_ok=True)
    rotor()
    panzer()
    verkehr()
    voegel()
    wind()
    glocke()
    regen()
    wehr()
