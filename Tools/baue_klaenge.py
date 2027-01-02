"""Eigene Geräusche für Explosion, Feuer, Einschläge, Blech, Schritte, Wasser und Hupen.

  python -X utf8 Tools/baue_klaenge.py [ORDNER_FUER_WAV]

Alles ist gerechnet. Nur der Raketenabschuss ist die gekürzte Aufnahme aus Tools/Sounds. Jeder Klang entsteht aus dem, was ihn in
Wirklichkeit ausmacht: Druckstoß und Nachhall der Explosion, Eigenschwingungen eines Kotflügels, Luftblasen
im Wasser, einzelne Kiesel unter der Sohle. Von allem, was oft zu hören ist, gibt es mehrere Fassungen.
Ziel ist Godot/strecke/klaenge.bin: "KLG1", Abtastrate, Anzahl, dann je Klang Name (24 Byte), Länge,
Schleife (0/1) und 16-Bit-Werte. klaenge.gd liest es ohne Import. Aufnahmen (Schüsse) bleiben in Tools/Sounds.
"""
import struct
import sys
import wave
from pathlib import Path

import numpy as np

R = 32000
ZIEL = Path(__file__).resolve().parents[1] / "Godot/strecke/klaenge.bin"
TAU = 2 * np.pi


def zeit(sek):
    return np.arange(int(sek * R)) / R


def rauschen(z, n):
    return z.standard_normal(n)


def band(x, unten, oben, steil=2):
    """Bandpass im Frequenzraum mit weichen Flanken."""
    n = len(x)
    f = np.fft.rfftfreq(n, 1 / R)
    g = 1 / (1 + (f / max(oben, 1)) ** (2 * steil))
    if unten > 0:
        g *= 1 - 1 / (1 + (f / unten) ** (2 * steil))
    return np.fft.irfft(np.fft.rfft(x) * g, n)


def wandernd(x, grenze, block=512):
    """Tiefpass, dessen Grenze mit der Zeit wandert: grenze(t) in Hz."""
    n = len(x)
    aus = np.zeros(n + block * 2)
    fenster = np.hanning(block * 2 + 1)[:-1]
    f = np.fft.rfftfreq(block * 4, 1 / R)
    x = np.concatenate([x, np.zeros(block * 2)])
    for a in range(0, n, block):
        stueck = np.fft.rfft(x[a:a + block * 2] * fenster, block * 4)
        g = 1 / (1 + (f / max(25.0, grenze(a / R))) ** 3)
        aus[a:a + block * 2] += np.fft.irfft(stueck * g, block * 4)[:block * 2]
    aus[:block] += x[:block] * fenster[block:] * 0.0
    return aus[:n]


def knall(n, ms):
    """Druckstoß: schlagartig hoch, dann Unterdruck, in rund ms Millisekunden vorbei."""
    t = np.arange(n) / R * 1000
    return (1 - t / ms) * np.exp(-t / ms * 1.3)


def setze(ziel, was, ort, laut=1.0):
    a = int(ort * R)
    if a >= len(ziel):
        return
    e = min(len(ziel), a + len(was))
    ziel[a:e] += was[:e - a] * laut


def toene(z, sek, f, laut, klang, verstimmt=0.0):
    """Summe abklingender Eigenschwingungen: Frequenzen, Lautstärken, Abklingzeiten."""
    t = zeit(sek)
    aus = np.zeros(len(t))
    for fi, l, k in zip(f, laut, klang):
        fi *= 1 + z.normal(0, 1) * verstimmt
        if fi < R * 0.46:
            aus += l * np.exp(-t / k) * np.sin(TAU * fi * t + z.uniform(0, TAU))
    return aus


def freihall(z, x, sek, hell=2600.0, laut=0.25, echos=7):
    """Nachhall im Freien: ein paar Rückwürfe von Häusern und ein kurzer, dumpfer Schweif."""
    n = len(x) + int(sek * R)
    antwort = np.zeros(int(sek * R))
    t = np.arange(len(antwort)) / R
    antwort += band(rauschen(z, len(t)), 60, hell) * np.exp(-t / (sek * 0.24)) * 0.05 * np.clip(t / 0.03, 0, 1)
    for _ in range(echos):
        ort = z.uniform(0.03, sek * 0.55)
        a = int(ort * R)
        breite = int(R * 0.004)
        antwort[a:a + breite] += np.hanning(breite)[:len(antwort) - a] * z.uniform(0.3, 1.0) * np.exp(-ort / (sek * 0.3)) * 0.08
    nass = np.fft.irfft(np.fft.rfft(x, n + len(antwort)) * np.fft.rfft(antwort, n + len(antwort)), n + len(antwort))[:n]
    aus = np.zeros(n)
    aus[:len(x)] = x
    s = np.abs(nass).max()
    return aus + nass / (s if s > 0 else 1) * np.abs(x).max() * laut


def fertig(x, spitze=0.9, saettigung=0.0, ende=0.02):
    x = x - x.mean()
    x = x / np.abs(x).max()
    if saettigung:
        x = np.tanh(x * (1 + saettigung)) / np.tanh(1 + saettigung)
    n = int(ende * R)
    x[-n:] *= np.linspace(1, 0, n) ** 2
    m = min(len(x), 24)
    x[:m] *= np.linspace(0, 1, m)
    return x / np.abs(x).max() * spitze


def rund(x, sek):
    """Nahtlose Schleife: das Ende wird in den Anfang geblendet."""
    n = int(sek * R)
    k = len(x) - n
    b = np.sin(np.linspace(0, np.pi / 2, k))
    aus = x[:n].copy()
    aus[:k] = x[:k] * b + x[n:n + k] * b[::-1]
    return aus


# --- Explosion ---------------------------------------------------------------------------

def explosion(saat):
    z = np.random.default_rng(saat)
    t = zeit(4.4)
    n = len(t)
    aus = np.zeros(n)
    setze(aus, knall(int(R * .03), 2.2), 0, 2.6)                                  # Druckstoß
    koerper = wandernd(rauschen(z, n), lambda s: 90 + 7200 * np.exp(-s / .055) + 900 * np.exp(-s / .42))
    aus += koerper * (1.9 * np.exp(-t / .11) + .75 * np.exp(-t / .55) + .16 * np.exp(-t / 1.5))
    hub = 62 * np.exp(-t / .22) + 27                                              # der Schlag in die Magengrube
    aus += .95 * np.sin(TAU * np.cumsum(hub) / R) * np.exp(-t / .40) * np.clip(t / .004, 0, 1)
    # Die Mitten tragen den Knall auch auf kleinen Lautsprechern.
    aus += band(rauschen(z, n), 110, 950) * (2.3 * np.exp(-t / .19) + .62 * np.exp(-t / .70)) * np.clip(t / .002, 0, 1)
    grollen = band(rauschen(z, n), 18, 120) * 3.0
    aus += grollen * np.exp(-t / 1.25) * np.clip(t / .09, 0, 1) * (1 + .5 * band(rauschen(z, n), .5, 5) * 20).clip(.3, 1.8)
    for _ in range(3):                                                            # weitere Verpuffungen
        o = z.uniform(.07, .34)
        m = int(R * .5)
        s = np.arange(m) / R
        setze(aus, band(rauschen(z, m), 40, z.uniform(500, 1400)) * np.exp(-s / .09), o, z.uniform(.5, 1.1))
    for _ in range(46):                                                           # Blech und Steine fallen herunter
        o = .55 + 2.9 * z.beta(1.3, 2.6)
        was = blech_klein(z) if z.random() < .45 else krume(z)
        setze(aus, was, o, z.uniform(.015, .085))
    return fertig(freihall(z, aus, 1.8, 2200, .42, 13), .97, 1.5, .5)


def explosion_fern(saat):
    """Aus der Ferne fehlen die Höhen, übrig bleibt ein rollendes Grollen."""
    z = np.random.default_rng(saat)
    t = zeit(5.2)
    n = len(t)
    aus = wandernd(rauschen(z, n), lambda s: 70 + 420 * np.exp(-s / .25)) * (np.exp(-t / .30) + .32 * np.exp(-t / 1.4)) * np.clip(t / .012, 0, 1)
    for _ in range(8):
        o = z.uniform(.15, 2.2)
        m = int(R * 1.3)
        s = np.arange(m) / R
        setze(aus, band(rauschen(z, m), 25, z.uniform(90, 260)) * np.exp(-s / .30) * np.clip(s / .07, 0, 1), o, .9 * np.exp(-o / 1.1))
    return fertig(aus, .9, .5, .9)


def sprenggranate(saat):
    """Kleine Ladung der Bordkanone: kurz und trocken, damit eine Salve nicht verschwimmt."""
    z = np.random.default_rng(saat)
    n = int(.55 * R)
    t = np.arange(n) / R
    aus = np.zeros(n)
    setze(aus, knall(int(R * .012), .9), 0, 2.2)
    aus += band(rauschen(z, n), 90, 1700) * np.exp(-t / .045) * 2.4
    aus += band(rauschen(z, n), 1800, 9000) * np.exp(-t / .016)
    aus += np.sin(TAU * np.cumsum(62 + 80 * np.exp(-t / .03)) / R) * np.exp(-t / .09)
    for _ in range(14):
        setze(aus, krume(z), .05 + .45 * z.random(), z.uniform(.02, .10))
    return fertig(freihall(z, aus, .7, 2200, .30, 7), .93, 1.0, .15)


# --- Feuer -------------------------------------------------------------------------------

def feuer(saat):
    z = np.random.default_rng(saat)
    sek, zug = 7.0, .6
    n = int((sek + zug) * R)
    t = np.arange(n) / R
    flackern = band(rauschen(z, n), .8, 9)
    flackern /= flackern.std()
    brausen = band(rauschen(z, n), 35, 210) * 5.5 * (1 + .42 * flackern).clip(.15, 2.4)
    zischen = band(rauschen(z, n), 900, 5200) * .20 * (1 + .30 * np.roll(flackern, 1400)).clip(.2, 2)
    aus = brausen + zischen
    for o in np.cumsum(z.exponential(.052, 260)):                                 # Knistern: meist leise, selten laut
        if o > sek + zug - .05:
            break
        m = int(R * z.uniform(.004, .022))
        s = np.arange(m) / R
        f = z.uniform(700, 4600)
        pop = np.sin(TAU * f * s) * np.exp(-s / z.uniform(.0006, .004)) + .6 * rauschen(z, m) * np.exp(-s / .0009)
        setze(aus, pop, o, min(4.5, .28 * z.pareto(1.5) + .15))
    return rund(aus / np.abs(aus).max() * .8, sek)


# --- Einschläge --------------------------------------------------------------------------

def blech_klein(z):
    f = z.uniform(900, 5200) * np.array([1, 1.58, 2.24, 2.91, 3.7])
    return toene(z, .22, f, [1, .7, .5, .35, .2], z.uniform(.015, .05) * np.array([1, .8, .6, .5, .4]), .01)


def krume(z):
    m = int(R * .03)
    s = np.arange(m) / R
    return band(rauschen(z, m), z.uniform(500, 1800), z.uniform(2500, 7000)) * np.exp(-s / z.uniform(.002, .007)) * 2


def treffer_blech(saat):
    """Ein Loch im Kotflügel: harter Schlag, das gedämpfte Blech scheppert kurz nach."""
    z = np.random.default_rng(saat)
    n = int(.50 * R)
    t = np.arange(n) / R
    aus = np.zeros(n)
    setze(aus, knall(int(R * .01), .35), 0, 1.6)
    grund = z.uniform(300, 430)
    f = np.sort(grund * (1 + np.cumsum(z.uniform(.18, .62, 20))))
    setze(aus, toene(z, .45, f, 1.0 / (1 + np.arange(20) * .16) * z.uniform(.4, 1, 20), .048 * (grund / f) ** .5 + .006), .0004, .40)
    aus += band(rauschen(z, n), 1400, 9000) * np.exp(-t / .0045) * 1.5
    aus += np.sin(TAU * z.uniform(105, 150) * t) * np.exp(-t / .028) * .8
    return fertig(freihall(z, aus, .5, 3200, .14, 4), .9, .8, .1)


def treffer_stein(saat):
    """Putz und Ziegel: trockener, dumpfer Schlag, dann rieselt es."""
    z = np.random.default_rng(saat)
    n = int(.75 * R)
    t = np.arange(n) / R
    aus = np.zeros(n)
    setze(aus, knall(int(R * .012), .6), 0, 1.5)
    aus += band(rauschen(z, n), 160, 1500) * np.exp(-t / .013) * 2.6
    aus += band(rauschen(z, n), 2000, 8000) * np.exp(-t / .007) * 1.1
    aus += np.sin(TAU * z.uniform(150, 210) * t) * np.exp(-t / .016) * .7
    for _ in range(38):
        setze(aus, krume(z), .03 + .6 * z.beta(1.1, 2.4), z.uniform(.015, .13))
    return fertig(freihall(z, aus, .5, 2600, .16, 5), .9, .7, .15)


def querschlaeger(saat):
    """Die Kugel überschlägt sich und pfeift davon: fallender Ton, im Takt der Drehung moduliert."""
    z = np.random.default_rng(saat)
    t = zeit(.85)
    f = z.uniform(1500, 2100) + z.uniform(2200, 3200) * np.exp(-t / z.uniform(.16, .30))
    drehung = 1 + .55 * np.sin(TAU * np.cumsum(z.uniform(60, 95) + 45 * np.exp(-t / .2)) / R)
    ton = np.sin(TAU * np.cumsum(f) / R) + .35 * np.sin(TAU * np.cumsum(f * 2.01) / R)
    hauch = band(rauschen(z, len(t)), 1500, 7000) * .5
    aus = (ton * drehung + hauch) * np.exp(-t / .21) * np.clip(t / .006, 0, 1) * .5
    setze(aus, treffer_stein(saat + 50)[:int(.2 * R)], 0, .55)
    return fertig(freihall(z, aus, .6, 3800, .22, 5), .8, .2, .15)


# --- Zusammenstoß ------------------------------------------------------------------------

def aufprall(saat, schwer):
    """Blech knickt in vielen kleinen Rucken ein. Bei schweren Stößen kommen Kunststoff und Splitter dazu."""
    z = np.random.default_rng(saat)
    sek = 1.5 if schwer else .75
    n = int(sek * R)
    t = np.arange(n) / R
    aus = np.sin(TAU * np.cumsum(z.uniform(46, 58) + 55 * np.exp(-t / .03)) / R) * np.exp(-t / (.11 if schwer else .055)) * (2.0 if schwer else 1.1)
    aus += band(rauschen(z, n), 90, 900) * np.exp(-t / (.055 if schwer else .022)) * (3.0 if schwer else 1.5)
    for _ in range(95 if schwer else 24):
        o = z.gamma(1.25, .055 if schwer else .022)
        grund = z.uniform(170, 900)
        f = grund * np.array([1, 1.47, 2.09, 2.56, 3.39, 4.08, 5.2])
        k = z.uniform(.010, .055) * np.array([1, .8, .7, .55, .45, .35, .3])
        ruck = toene(z, .28, f, [1, .8, .75, .6, .5, .35, .25], k, .02)
        ruck[:160] += rauschen(z, 160) * np.linspace(1.6, 0, 160)
        setze(aus, ruck, o, z.uniform(.08, .5) * np.exp(-o / .28))
    if schwer:
        for _ in range(5):                                                        # Kunststoff bricht
            m = int(R * .05)
            s = np.arange(m) / R
            setze(aus, band(rauschen(z, m), 700, 3600) * np.exp(-s / .006), z.uniform(.01, .22), z.uniform(.8, 1.8))
        for _ in range(60):                                                       # Scherben und Teile rieseln
            f = z.uniform(2600, 9000)
            setze(aus, toene(z, .12, [f, f * 1.53, f * 2.2], [1, .6, .3], [.03, .02, .01]), .09 + 1.1 * z.beta(1.2, 3), z.uniform(.01, .07))
    return fertig(freihall(z, aus, .9 if schwer else .5, 2400, .20, 6), .95, 1.2 if schwer else .6, .25)


def koerper(saat):
    """Jemand prallt auf Haube oder Boden: dumpf, Stoff, etwas Blech."""
    z = np.random.default_rng(saat)
    n = int(.55 * R)
    t = np.arange(n) / R
    aus = np.sin(TAU * np.cumsum(58 + 60 * np.exp(-t / .02)) / R) * np.exp(-t / .07) * 2
    aus += band(rauschen(z, n), 70, 620) * np.exp(-t / .035) * 2.2
    setze(aus, band(rauschen(z, int(.2 * R)), 400, 2600) * np.hanning(int(.2 * R)), .05, .28)
    return fertig(aus, .9, .6, .1)


# --- Schritte ----------------------------------------------------------------------------

def schritt(saat, art):
    """Ferse, Abrollen, Ballen. Der Untergrund entscheidet, was dabei zu hören ist."""
    z = np.random.default_rng(saat)
    n = int(.36 * R)
    t = np.arange(n) / R
    aus = np.zeros(n)
    ballen = z.uniform(.085, .125)
    for ort, laut in ((.004, 1.0), (ballen, z.uniform(.45, .70))):
        m = n - int(ort * R)
        s = np.arange(m) / R
        if art == "asphalt":
            setze(aus, np.sin(TAU * np.cumsum(z.uniform(95, 125) + 70 * np.exp(-s / .006)) / R) * np.exp(-s / .016), ort, laut * .9)
            setze(aus, band(rauschen(z, m), 380, 2100) * np.exp(-s / .0065), ort, laut * 1.5)
            setze(aus, band(rauschen(z, m), 2500, 8500) * np.exp(-s / .010), ort, laut * .42)
        elif art == "kies":
            setze(aus, band(rauschen(z, m), 90, 420) * np.exp(-s / .020), ort, laut * 1.0)
            for _ in range(34):
                o = ort + abs(z.normal(0, .028))
                k = int(R * .012)
                u = np.arange(k) / R
                f = z.uniform(1500, 6200)
                setze(aus, (np.sin(TAU * f * u) + rauschen(z, k) * .8) * np.exp(-u / z.uniform(.0007, .0024)), o, laut * z.uniform(.1, .75))
        elif art == "gras":
            h = np.clip(s / .014, 0, 1) * np.exp(-s / .050)
            setze(aus, band(rauschen(z, m), 60, 260) * np.exp(-s / .026), ort, laut * 1.3)
            setze(aus, band(rauschen(z, m), 900, 5200) * h * (1 + .6 * np.sign(band(rauschen(z, m), 20, 160))), ort, laut * .62)
    schleifen = band(rauschen(z, n), 1800, 7000) * np.exp(-((t - ballen * .55) / .03) ** 2)
    aus += schleifen * (.16 if art == "asphalt" else .10)
    return fertig(aus, .8, .2, .06)


def sprosse(saat):
    """Schuh auf einer Leitersprosse: dünnes Stahlrohr, kurz angeschlagen."""
    z = np.random.default_rng(saat)
    f = z.uniform(560, 640)
    aus = toene(z, .40, [f, f * 2.76, f * 5.4, f * 8.9], [1, .8, .5, .25], [.07, .05, .028, .015], .01)
    aus += band(rauschen(z, len(aus)), 200, 2400) * np.exp(-zeit(.40)[:len(aus)] / .006) * 1.6
    return fertig(aus, .7, .2, .08)


# --- Wasser ------------------------------------------------------------------------------

def blase(z, tief=500, hoch=3200):
    """Eine Luftblase im Wasser klingt wie ein Glöckchen, dessen Ton beim Aufsteigen höher wird."""
    f = np.exp(z.uniform(np.log(tief), np.log(hoch)))
    d = z.uniform(.006, .035) * (900 / f) ** .4
    s = np.arange(int(R * d * 5)) / R
    return np.sin(TAU * (f * s + f * z.uniform(.5, 2.5) * s * s)) * np.exp(-s / d) * np.clip(s / .0015, 0, 1)


def platsch(saat):
    z = np.random.default_rng(saat)
    n = int(1.9 * R)
    t = np.arange(n) / R
    aus = band(rauschen(z, n), 60, 900) * np.exp(-t / .045) * 3.0
    aus += band(rauschen(z, n), 700, 6500) * (np.exp(-t / .10) + .45 * np.exp(-((t - .30) / .16) ** 2)) * .75
    s = np.arange(int(.35 * R)) / R                                               # die Höhlung schlägt zusammen
    setze(aus, (.30 * np.sin(TAU * np.cumsum(120 + 170 * s / .35) / R) + 1.5 * band(rauschen(z, len(s)), 110, 520)) * np.sin(np.pi * s / .35) ** 2, .10, 1.1)
    for _ in range(150):
        setze(aus, blase(z, 420, 2600), .08 + 1.3 * z.beta(1.3, 3.2), z.uniform(.03, .30))
    for _ in range(90):                                                           # Tropfen fallen zurück
        setze(aus, blase(z, 1400, 5200), .35 + 1.3 * z.beta(1.6, 2.6), z.uniform(.02, .12))
    return fertig(aus, .92, .5, .3)


def schwimmzug(saat):
    z = np.random.default_rng(saat)
    n = int(.95 * R)
    t = np.arange(n) / R
    h = np.clip(t / .10, 0, 1) * np.exp(-np.clip(t - .10, 0, None) / .20)
    aus = band(rauschen(z, n), 250, 2600) * h * (1 + .5 * band(rauschen(z, n), 3, 25) * 9).clip(.1, 2.2)
    for _ in range(46):
        setze(aus, blase(z, 380, 2200), .03 + .75 * z.beta(1.5, 2.4), z.uniform(.05, .42))
    return fertig(aus, .7, .2, .15)


# --- Hupen -------------------------------------------------------------------------------

def hupe(saat, grund, sek, scharf=1.0):
    """Tellerhupen: die Membran schlägt an, deshalb viele Obertöne mit einem Buckel um 2 bis 3 kHz."""
    z = np.random.default_rng(saat)
    t = zeit(sek + .12)
    aus = np.zeros(len(t))
    for f in grund:
        w = TAU * np.cumsum(f * (1 - .035 * np.exp(-t / .018)) * (1 + .0012 * band(rauschen(z, len(t)), 2, 14) * 8)) / R
        for k in range(1, int(R * .44 / f)):
            fk = k * f
            l = (1 / k ** .75) * (1 + 2.6 * scharf * np.exp(-((fk - 2500) / 800) ** 2)) * (1 / (1 + (fk / 5200) ** 4))
            aus += l * np.sin(k * w + z.uniform(0, TAU))
    h = np.clip(t / .012, 0, 1) * np.where(t < sek, 1, np.exp(-(t - sek) / .022))
    return fertig(freihall(z, aus * h, .5, 3000, .12, 5), .85, .5, .08)


def horn(z, t, f, scharf):
    """Druckkammerlautsprecher: kräftige Obertöne, unter 300 Hz und über 4 kHz nichts."""
    aus = np.zeros(len(t))
    w = TAU * np.cumsum(f) / R
    mitte = float(np.median(f))
    for k in range(1, 12):
        fk = k * mitte
        aus += np.sin(k * w + z.uniform(0, TAU)) / k ** .6 * np.exp(-((np.log(fk / 1500)) / scharf) ** 2)
    return aus


def sirene(saat):
    """Martinshorn nach DIN 14610: a' und d'' im Wechsel (440 und 585 Hz), als Schleife."""
    z = np.random.default_rng(saat)
    halb = int(.74 * R)
    t = np.arange(2 * halb) / R
    aus = np.zeros(2 * halb)
    for i, f in enumerate((440.0, 585.0)):
        m = np.arange(halb) / R
        h = np.clip(m / .010, 0, 1) * np.clip((halb / R - m) / .012, 0, 1)
        aus[i * halb:(i + 1) * halb] += (horn(z, m, np.full(halb, f), 1.15) + .55 * horn(z, m, np.full(halb, f * 1.0035), 1.15)) * h
    hall = freihall(z, aus / np.abs(aus).max(), .6, 2800, .20, 6)                  # der Hall läuft in den Anfang weiter
    hall[:len(hall) - len(t)] += hall[len(t):]
    hall = hall[:len(t)]
    return np.tanh(hall / np.abs(hall).max() * 1.5) / np.tanh(1.5) * .85


def makrofon(saat):
    """Signalhorn der Bahn: 370 und 660 Hz, mit Druckluft angeblasen."""
    z = np.random.default_rng(saat)
    t = zeit(1.9)
    h = np.clip(t / .05, 0, 1) * np.where(t < 1.6, 1, np.exp(-(t - 1.6) / .05))
    aus = horn(z, t, 370 * (1 - .03 * np.exp(-t / .05)), 1.3) + .8 * horn(z, t, 660 * (1 - .03 * np.exp(-t / .04)), 1.3)
    aus += band(rauschen(z, len(t)), 900, 5000) * .25
    return fertig(freihall(z, aus * h, 2.2, 2000, .35, 12), .88, .5, .5)


def raketenabschuss():
    """Die echte Aufnahme ohne den Einschlag, der darin nach 1,6 Sekunden folgt. Der klingt jetzt am Ziel."""
    with wave.open(str(Path(__file__).parent / "Sounds/SFX_Schuss_Rakete.wav")) as w:
        q = w.getframerate()
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(float) / 32768
    x = x[int(.085 * q):int(1.5 * q)]
    x = np.interp(zeit(len(x) / q), np.arange(len(x)) / q, band(x, 0, 12500, 6) if q == R else x)
    return fertig(x, .92, 0, .5)


def rakete(saat):
    """Flug des Raketentreibsatzes, als Schleife."""
    z = np.random.default_rng(saat)
    n = int(2.3 * R)
    aus = band(rauschen(z, n), 90, 700) * 2.2 + band(rauschen(z, n), 1200, 7000) * .9
    aus *= 1 + .35 * band(rauschen(z, n), 8, 60) * 4
    return rund(aus / np.abs(aus).max() * .8, 2.0)


def alle():
    for i in range(2):
        yield f"Explosion.{i}", explosion(11 + i), 0
    yield "Explosion_Fern.0", explosion_fern(21), 0
    for i in range(3):
        yield f"Explosion_Klein.{i}", sprenggranate(25 + i), 0
    yield "Feuer.0", feuer(31), 1
    for i in range(4):
        yield f"Treffer_Blech.{i}", treffer_blech(41 + i), 0
        yield f"Treffer_Stein.{i}", treffer_stein(51 + i), 0
    for i in range(3):
        yield f"Querschlaeger.{i}", querschlaeger(61 + i), 0
        yield f"Aufprall.{i}", aufprall(71 + i, False), 0
        yield f"Aufprall_Schwer.{i}", aufprall(81 + i, True), 0
    for i in range(2):
        yield f"Koerper.{i}", koerper(91 + i), 0
        yield f"Platsch.{i}", platsch(101 + i), 0
    for i in range(3):
        yield f"Schwimmzug.{i}", schwimmzug(111 + i), 0
    for i in range(4):
        yield f"Sprosse.{i}", sprosse(131 + i), 0
    for i in range(6):
        for art in ("asphalt", "kies", "gras"):
            yield f"Schritt_{art.capitalize()}.{i}", schritt(200 + i * 7 + len(art), art), 0
    yield "Hupe.0", hupe(301, (415, 515), .62), 0
    yield "Hupe.1", hupe(302, (350, 440), .80), 0
    yield "Hupe.2", hupe(303, (478,), .42, 1.3), 0
    yield "Hupe.3", hupe(304, (392, 494), .30), 0
    yield "Hupe_Gross.0", hupe(305, (185, 233, 277), .95, .6), 0
    yield "Rakete.0", rakete(311), 1
    yield "Schuss_Rakete.0", raketenabschuss(), 0
    yield "Sirene.0", sirene(321), 1
    yield "Makrofon.0", makrofon(331), 0


if __name__ == "__main__":
    wav = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    teile = []
    for name, x, schleife in alle():
        assert np.isfinite(x).all() and np.abs(x).max() <= 1.0, name
        d = (x * 32767).round().astype("<i2")
        teile.append(struct.pack("<24sII", name.encode("ascii"), len(d), schleife) + d.tobytes())
        if wav:
            wav.mkdir(parents=True, exist_ok=True)
            with wave.open(str(wav / f"{name}.wav"), "wb") as w:
                w.setnchannels(1)
                w.setsampwidth(2)
                w.setframerate(R)
                w.writeframes(d.tobytes())
    ZIEL.write_bytes(b"KLG1" + struct.pack("<II", R, len(teile)) + b"".join(teile))
    print(len(teile), "Klänge,", round(ZIEL.stat().st_size / 1e6, 2), "MB")
