"""Leitet Schilderstandorte aus Straßennamen und Straßengraph ab und zeichnet die Schildertafel.

Eingang: Content/SourceData/Orte/orte.json (Namen), Content/SourceData/Verkehr/netz.json (Graph)
und verkehr.json (Ampeln). Ausgang: Godot/strecke/strassenschilder.json und
Godot/texturen/strassenschilder.png.

Die Namen und die Lage der Kreuzungen sind echt. Vorfahrt, Einfahrtverbot und Sackgasse folgen aus
Straßenklasse, Einbahnrichtung und Netzende. Ein Verzeichnis der wirklichen Schilder liegt nicht vor.
Schrift: Inter (SIL Open Font License 1.1), liegt Blender bei. Ein anderer Pfad lässt sich als erstes
Argument übergeben.
"""
import collections
import json
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

WURZEL = Path(__file__).resolve().parent.parent
QUELLE = WURZEL / "Content/SourceData"
BREITE = 2048
ZEILE = 56
KACHEL = 256
BLAU, WEISS, ROT = (24, 62, 118), (240, 240, 236), (178, 26, 30)
HALB = {0: 3.75, 1: 3.0, 2: 2.9, 3: 1.9, 4: 3.25}
# Von Hand gesetzte Namensschilder aus vorstadthoefe.gd.
VORHANDEN = [(-392.63, 342.65), (-296.35, 311.10), (-328.60, 311.09), (-398.42, 389.24)]
ZEICHEN = ["205", "306", "267", "357", "grau", "gully", "deckel"]


def lies(name):
    return json.loads((QUELLE / name).read_text(encoding="utf-8"))


def winkel(a, b):
    return math.degrees(math.acos(max(-1.0, min(1.0, a[0] * b[0] + a[1] * b[1]))))


# --- Standorte ---------------------------------------------------------------------------

def graph(netz):
    p, e = netz["p"], netz["e"]
    punkte = [(p[i] / 100, p[i + 1] / 100) for i in range(0, len(p), 3)]
    aus = collections.defaultdict(dict)
    for i in range(0, len(e), 3):
        aus[e[i]][e[i + 1]] = e[i + 2]
    arme = collections.defaultdict(dict)   # Knoten -> Nachbar -> (Klasse, hin, her)
    for a in list(aus):
        for b, klasse in aus[a].items():
            her = a in aus.get(b, {})
            arme[a][b] = (klasse, True, her)
            arme[b].setdefault(a, (klasse, her, True))
    return punkte, arme


def verlauf(punkte, arme, a, b, weite):
    """Folgt dem Arm a->b bis zur gewünschten Entfernung oder zur nächsten Verzweigung."""
    kette, rest = [punkte[a], punkte[b]], math.dist(punkte[a], punkte[b])
    vor, hier = a, b
    while rest < weite and len(arme[hier]) == 2:
        nach = next(k for k in arme[hier] if k != vor)
        rest += math.dist(punkte[hier], punkte[nach])
        kette.append(punkte[nach])
        vor, hier = hier, nach
    return kette, rest, hier


def stelle(kette, s):
    """Punkt und Richtung auf der Kette nach s Metern."""
    for a, b in zip(kette, kette[1:]):
        l = math.dist(a, b)
        if l > 0.01 and s <= l:
            r = ((b[0] - a[0]) / l, (b[1] - a[1]) / l)
            return (a[0] + r[0] * s, a[1] + r[1] * s), r
        s -= l
    return None


def namensschilder(orte):
    arme = collections.defaultdict(list)
    for strasse in orte["strassen"]:
        for t in strasse["teile"]:
            punkte = [(t[i] / 100, t[i + 1] / 100) for i in range(0, len(t), 2)]
            for i, p in enumerate(punkte):
                for j in (i - 1, i + 1):
                    if 0 <= j < len(punkte):
                        l = math.dist(p, punkte[j])
                        if l > 0.5:
                            arme[p].append((strasse["n"], ((punkte[j][0] - p[0]) / l, (punkte[j][1] - p[1]) / l)))
    ergebnis = []
    for p, liste in arme.items():
        if len({n for n, _ in liste}) < 2 or any(math.dist(p, v) < 18 for v in VORHANDEN):
            continue
        # Die Ecke, an der sich zwei verschieden benannte Straßen am klarsten kreuzen.
        paare = [(abs(winkel(a[1], b[1]) - 90), a, b) for i, a in enumerate(liste) for b in liste[i + 1:]
                 if a[0] != b[0]]
        guete, a, b = min(paare, key=lambda q: (round(q[0], 3), q[1][0], q[2][0]))
        if guete > 50:
            continue
        x, y = a[1][0] + b[1][0], a[1][1] + b[1][1]
        l = math.hypot(x, y)
        ergebnis.append((p, (x / l, y / l), a, b))
    return ergebnis


def verkehrszeichen(netz, verkehr):
    punkte, arme = graph(netz)
    ampeln = [(a["x"] / 100, a["y"] / 100) for a in verkehr["ampeln"]]
    rand = [f(p[i] for p in punkte) for i in (0, 1) for f in (min, max)]
    ergebnis = []
    vorfahrt = []
    for k in sorted(arme):
        nachbarn = arme[k]
        if len(nachbarn) < 3:
            continue
        p = punkte[k]
        klassen = [a[0] for a in nachbarn.values()]
        gemischt = min(klassen) <= 1 and 2 in klassen
        haupt = max(HALB[a] for a in klassen if a <= 1) if min(klassen) <= 1 else 2.9
        geregelt = any(math.dist(p, a) < 28 for a in ampeln)
        for b, (klasse, hin, her) in sorted(nachbarn.items()):
            kette, laenge, ende = verlauf(punkte, arme, k, b, 60)
            if laenge < haupt + 5:
                continue

            def setze(zeichen, abstand, ankommend):
                ort = stelle(kette, min(abstand, laenge - 1.0))
                if ort is None:
                    return
                q, r = ort
                # Fahrtrichtung; das Schild steht rechts davon und blickt dem Fahrer entgegen.
                f = (-r[0], -r[1]) if ankommend else r
                ergebnis.append([zeichen, q, (-f[1], f[0]), (-f[0], -f[1])])

            if klasse == 2:
                if gemischt and her and not geregelt:
                    setze("205", haupt + 2.2, True)
                if her and not hin:
                    setze("267", haupt + 2.0, False)
                elif hin and laenge < 60 and len(arme[ende]) == 1 and laenge > 35:
                    e = punkte[ende]
                    if rand[0] + 60 < e[0] < rand[1] - 60 and rand[2] + 60 < e[1] < rand[3] - 60:
                        setze("357", haupt + 3.5, False)
            elif klasse <= 1 and gemischt and her and not geregelt:
                # Nicht an jeder kleinen Einmündung wiederholen.
                ort = stelle(kette, min(16, laenge - 1.0))
                if ort and not any(math.dist(ort[0], q) < 180 and winkel(ort[1], r) < 60 for q, r in vorfahrt):
                    vorfahrt.append(ort)
                    setze("306", 16, True)
    return ergebnis


# --- Tafel -------------------------------------------------------------------------------

def zeichne(name):
    g = 4 * KACHEL
    b = Image.new("RGB", (g, g), (150, 153, 154))
    z = ImageDraw.Draw(b)
    m = g / 2
    if name == "205":
        # Gleichseitiges Dreieck mit der Spitze nach unten.
        def dreieck(r, farbe):
            z.polygon([(m + r * math.cos(w), m - g * 0.115 + r * math.sin(w))
                       for w in (math.pi / 2, math.pi * 7 / 6, math.pi * 11 / 6)], fill=farbe)
        z.rectangle((0, 0, g, g), fill=ROT)
        dreieck(g * 0.35, WEISS)
    elif name == "306":
        z.rectangle((0, 0, g, g), fill=WEISS)
        z.rectangle((g * 0.045,) * 2 + (g * 0.955,) * 2, outline=(20, 20, 20), width=g // 60)
        z.rectangle((g * 0.17,) * 2 + (g * 0.83,) * 2, fill=(236, 172, 14), outline=(20, 20, 20), width=g // 60)
    elif name == "267":
        z.rectangle((0, 0, g, g), fill=WEISS)
        z.ellipse((g * 0.025,) * 2 + (g * 0.975,) * 2, fill=ROT)
        z.rectangle((g * 0.17, g * 0.41, g * 0.83, g * 0.59), fill=WEISS)
    elif name == "357":
        z.rectangle((0, 0, g, g), fill=WEISS)
        z.rectangle((g * 0.03,) * 2 + (g * 0.97,) * 2, fill=(12, 72, 148))
        z.rectangle((g * 0.42, g * 0.36, g * 0.58, g * 0.86), fill=WEISS)
        z.rectangle((g * 0.24, g * 0.18, g * 0.76, g * 0.34), fill=ROT, outline=WEISS, width=g // 50)
    elif name == "gully":
        # Aufsatz 500 x 500 mm: Gussrahmen, quer liegende Schlitze, Mittelsteg.
        z.rectangle((0, 0, g, g), fill=(74, 72, 69))
        z.rectangle((g * 0.075,) * 2 + (g * 0.925,) * 2, fill=(52, 50, 48))
        for i in range(8):
            y = g * (0.135 + i * 0.0965)
            for x in (0.13, 0.53):
                z.rounded_rectangle((g * x, y, g * (x + 0.34), y + g * 0.052), g * 0.024, fill=(9, 9, 10))
        z.rectangle((g * 0.075,) * 2 + (g * 0.925,) * 2, outline=(24, 23, 22), width=g // 90)
    elif name == "deckel":
        # Rahmen und Deckel aus Guss mit Betonfüllung und Lüftungslöchern.
        def kreis(radius, farbe, x=0.0, y=0.0):
            z.ellipse((m + g * (x - radius), m + g * (y - radius), m + g * (x + radius), m + g * (y + radius)), fill=farbe)
        z.rectangle((0, 0, g, g), fill=(70, 68, 66))
        kreis(0.435, (22, 21, 20))
        kreis(0.423, (78, 75, 71))
        kreis(0.350, (112, 108, 101))
        for i in range(16):
            w = i * math.tau / 16
            kreis(0.016, (12, 12, 12), 0.387 * math.cos(w), 0.387 * math.sin(w))
        for x in (-0.25, 0.25):
            z.rounded_rectangle((m + g * (x - 0.045), m - g * 0.02, m + g * (x + 0.045), m + g * 0.02), g * 0.015, fill=(18, 17, 16))
    return b.resize((KACHEL, KACHEL), Image.LANCZOS)


def lade_schrift(namen):
    if len(sys.argv) > 1:
        pfad = sys.argv[1]
    else:
        pfade = sorted(Path("C:/Program Files/Blender Foundation").glob("*/*/datafiles/fonts/Inter.woff2"))
        if not pfade:
            sys.exit("Schrift Inter nicht gefunden, bitte als Argument angeben")
        pfad = str(pfade[-1])
    schrift = ImageFont.truetype(pfad, 4 * 33)
    schrift.set_variation_by_axes([560 if a["name"] in (b"Weight", "Weight") else a["default"]
                                   for a in schrift.get_variation_axes()])
    # Ein fehlendes Zeichen erscheint als Kästchen. Lieber abbrechen als „Stra□e“ aufstellen.
    leer = bytes(schrift.getmask("\u0378"))
    fehlt = [c for c in sorted(set("".join(namen)) - {" "}) if bytes(schrift.getmask(c)) == leer]
    if fehlt:
        sys.exit("Schrift kennt nicht: " + "".join(fehlt))
    return schrift


def tafel(namen):
    """Namen zeilenweise packen. Liefert Bild, Rechtecke und Schildlängen."""
    schrift = lade_schrift(namen)
    teile = []
    for n in namen:
        kasten = schrift.getbbox(n)
        breite = min(BREITE, math.ceil((kasten[2] - kasten[0]) / 4) + 44)
        teile.append((breite, n, kasten))
    teile.sort(key=lambda t: (-t[0], t[1]))
    zeilen = []
    for t in teile:
        ziel = next((z for z in zeilen if z[0] + t[0] <= BREITE), None)
        if ziel is None:
            ziel = [0, []]
            zeilen.append(ziel)
        ziel[1].append((ziel[0], t))
        ziel[0] += t[0]
    hoehe = -(-(KACHEL + len(zeilen) * ZEILE) // 64) * 64
    bild = Image.new("RGB", (BREITE, hoehe), BLAU)
    feld = {}
    for i, name in enumerate(ZEICHEN):
        bild.paste(zeichne(name), (i * KACHEL, 0))
        feld[name] = [i * KACHEL, 0, KACHEL, KACHEL]
    for i, (_, liste) in enumerate(zeilen):
        for x, (breite, n, kasten) in liste:
            gross = Image.new("RGB", (breite * 4, ZEILE * 4), BLAU)
            z = ImageDraw.Draw(gross)
            z.rounded_rectangle((12, 12, breite * 4 - 13, ZEILE * 4 - 13), 22, outline=WEISS, width=8)
            z.text(((breite * 4 - kasten[2] + kasten[0]) / 2 - kasten[0], ZEILE * 2 + 0.36 * 4 * 33), n,
                   font=schrift, fill=WEISS, anchor="ls")
            y = KACHEL + i * ZEILE
            bild.paste(gross.resize((breite, ZEILE), Image.LANCZOS), (x, y))
            feld[n] = [x, y, breite, ZEILE]
    return bild, feld


def main():
    orte, netz, verkehr = lies("Orte/orte.json"), lies("Verkehr/netz.json"), lies("Verkehr/verkehr.json")
    ecken, zeichen = namensschilder(orte), verkehrszeichen(netz, verkehr)
    namen = sorted({a[0] for _, _, a, _ in ecken} | {b[0] for _, _, _, b in ecken})
    bild, feld = tafel(namen)
    r2 = lambda v: [round(v[0], 2), round(v[1], 2)]
    r3 = lambda v: [round(v[0], 3), round(v[1], 3)]
    daten = {
        "quelle": "Straßennamen und Netz: © OpenStreetMap-Mitwirkende, ODbL 1.0; Schrift Inter, OFL 1.1",
        "tafel": [bild.width, bild.height],
        "feld": feld,
        # Ort, Richtung zur Ecke, Name und Richtung der ersten und der zweiten Straße
        "ecken": [[*r2(p), *r3(d), a[0], *r3(a[1]), b[0], *r3(b[1])] for p, d, a, b in ecken],
        # Zeichen, Ort auf der Achse, Richtung zum Straßenrand, Blickrichtung des Schildes
        "zeichen": [[n, *r2(p), *r3(q), *r3(v)] for n, p, q, v in zeichen],
    }
    ziel = WURZEL / "Godot"
    bild.save(ziel / "texturen/strassenschilder.png", optimize=True)
    text = json.dumps(daten, ensure_ascii=False, separators=(",", ":"))
    (ziel / "strecke/strassenschilder.json").write_text(text, encoding="utf-8", newline="\n")
    print("Tafel", bild.size, "Namen", len(namen), "Ecken", len(ecken), "Zeichen",
          dict(collections.Counter(z[0] for z in zeichen)), "kB", len(text) // 1024)


if __name__ == "__main__":
    main()
