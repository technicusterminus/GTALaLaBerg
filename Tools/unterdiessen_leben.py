"""Parkende Wagen, Gehrouten und Fahrkurse für Unterdießen.

Kein eigenes Aufrufziel, baue_unterdiessen.py ruft baue() auf. Ergebnis: strecke/unterdiessen_leben.json
geparkt wie strassenparker.json (Zentimeter), gehrouten wie gehrouten.json, kurse als [x,z,y,...] in Zentimetern.
"""
import heapq
import json
import math
from collections import defaultdict

import unterdiessen_boden as boden

LACKE = [(.56, .57, .58), (.10, .10, .11), (.86, .86, .84), (.28, .30, .33), (.07, .12, .26), (.42, .07, .07), (.20, .27, .21), (.62, .60, .54), (.13, .22, .38)]
# Kurse als Wegpunkte; dazwischen der kürzeste Weg auf den Ortsstraßen. Immer Rechtsverkehr.
KURSE = [[(-3600, 7715), (-3477, 7728), (-3480, 7788), (-3650, 7773)],
         [(-3341, 7737), (-3329, 7675), (-3130, 7685), (-3136, 7750)],
         [(-3480, 7788), (-3482, 7813), (-3346, 7816), (-3341, 7737), (-3477, 7728)]]


def baue(t, q, haeuser, lage, k, zusatz, ziel):
    zufall, grund = t.zufall, t.GRUND
    geparkt = []

    def passt(x, z, dx, dz):
        for a in (-2.5, -1.2, 0, 1.2, 2.5):
            for b in (-1.05, 0, 1.05):
                p = (x + dx * a - dz * b, z + dz * a + dx * b)
                if lage(*p) > -1e8 or k.wert(k.r, *p) > -.1 or k.wert(k.g, *p) < -.25:
                    return False
        return all(math.dist((x, z), (g["x"] / 100, g["y"] / 100)) > 2.9 for g in geparkt)

    def stelle(x, z, dx, dz):
        if not passt(x, z, dx, dz):
            return False
        n = zufall(round(x * 10), round(z * 10), "lack")
        if zufall(round(x), round(z), "dreh") < .3:
            dx, dz = -dx, -dz
        geparkt.append(dict(x=round(x * 100), y=round(z * 100), z=round(grund(x, z) * 100), gier=round(math.degrees(math.atan2(dz, dx)), 1),
                            lack=list(LACKE[int(n * len(LACKE))])))
        return True

    # Vor den Garagen
    for e, halb, _ in zusatz:
        if halb is not None or zufall(round(e[0][0]), round(e[0][1]), "da") > .52:
            continue
        a, b, c, d = e
        tief = math.dist(a, d)
        if tief < 4.9:
            continue
        nx, nz = (d[0] - a[0]) / tief, (d[1] - a[1]) / tief
        breit = math.dist(a, b)
        for seite in ((.28, .72) if breit > 5.2 else (.5,)):
            if breit > 5.2 and zufall(round(a[0]), seite, "zweit") > .6:
                continue
            m = (a[0] + (b[0] - a[0]) * seite, a[1] + (b[1] - a[1]) * seite)
            stelle(m[0] + nx * 3.1, m[1] + nz * 3.1, -nx, -nz)
    # Auf Höfen und langen Zufahrten
    for w in q["wege"]:
        if w["art"] == "service" and zufall(w["p"][0], "hof") < .45:
            a, b = w["p"][-2], w["p"][-1]
            l = math.dist(a, b)
            if l > 6:
                stelle(b[0] - (b[0] - a[0]) / l * 3.0, b[1] - (b[1] - a[1]) / l * 3.0, (b[0] - a[0]) / l, (b[1] - a[1]) / l)
    # Dorfplatz: Reihe vor dem langen weißen Haus, Nase zum Haus
    for f in q["flaechen"]:
        if f["art"] != "parking":
            continue
        p = f["p"]
        a, b = max(zip(p, p[1:]), key=lambda s: math.dist(*s))
        l = math.dist(a, b)
        mx, mz = sum(c[0] for c in p[:-1]) / (len(p) - 1), sum(c[1] for c in p[:-1]) / (len(p) - 1)
        nx, nz = -(b[1] - a[1]) / l, (b[0] - a[0]) / l
        if (mx - a[0]) * nx + (mz - a[1]) * nz < 0:
            nx, nz = -nx, -nz
        for i in range(int(l / 2.75)):
            if zufall(round(mx), i, "platz") < .5:
                s = (i + .7) * 2.75 / l
                stelle(a[0] + (b[0] - a[0]) * s + nx * 3.0, a[1] + (b[1] - a[1]) * s + nz * 3.0, -nx, -nz)

    # Gehrouten: auf dem Gehweg, sonst am Fahrbahnrand; dazu die Fußwege
    routen = []
    for w in q["wege"]:
        if w["art"] in ("tertiary", "residential", "unclassified"):
            s, halb = boden.gehwegseite(w), boden.halbe_breite(w)
            linien = [boden.versetzt(w["p"], s * (halb + 1.0))] if s else [boden.versetzt(w["p"], halb - .55)]
        elif w["art"] in ("path", "footway", "track", "service"):
            linien = [w["p"]]
        else:
            continue
        for p in linien:
            weg = [0.0]
            for a, b in zip(p, p[1:]):
                weg.append(weg[-1] + math.dist(a, b))
            stueck = []
            n = int(weg[-1] / 5)
            for i in range(n + 1):
                s = min(i * 5.0, weg[-1])
                j = next(j for j in range(len(weg) - 1) if weg[j + 1] >= s - 1e-6)
                u = (s - weg[j]) / max(weg[j + 1] - weg[j], 1e-6)
                x, z = p[j][0] + (p[j + 1][0] - p[j][0]) * u, p[j][1] + (p[j + 1][1] - p[j][1]) * u
                innen = boden.X0 + 20 < x < boden.X0 + 1060 and boden.Z0 + 20 < z < boden.Z0 + 1020
                nah = innen and min(math.dist((x, z), h.ort) for h in haeuser) < 60
                gut = nah and all(lage(x + a, z + b) < -1e8 for a, b in ((.5, 0), (-.5, 0), (0, .5), (0, -.5))) and \
                    all(math.dist((x, z), (g["x"] / 100, g["y"] / 100)) > 2.4 for g in geparkt)
                if gut:
                    stueck.append((x, z))
                if not gut or i == n or len(stueck) > 44:
                    if len(stueck) > 4:
                        routen.append(dict(k=3, p=[round(c * 100) for q_ in stueck for c in q_]))
                    stueck = stueck[-1:] if gut else []

    kurse = [fahrkurs(q, punkte, grund) for punkte in KURSE]
    (ziel / "unterdiessen_leben.json").write_text(json.dumps(dict(geparkt=geparkt, gehrouten=routen, kurse=kurse), separators=(",", ":")), "utf8")
    print("Leben: geparkt", len(geparkt), "Gehrouten", len(routen), "km", round(sum(len(r["p"]) for r in routen) * 2.5 / 1000, 1), "Kurse", [len(k["p"]) // 3 for k in kurse])


def fahrkurs(q, punkte, grund):
    netz, breit = defaultdict(dict), {}
    for w in q["wege"]:
        if w["art"] in ("tertiary", "residential", "unclassified"):
            for a, b in zip(w["p"], w["p"][1:]):
                a, b = (round(a[0], 1), round(a[1], 1)), (round(b[0], 1), round(b[1], 1))
                netz[a][b] = netz[b][a] = math.dist(a, b)
                breit[a, b] = breit[b, a] = boden.halbe_breite(w)
    knoten = [min(netz, key=lambda n: math.dist(n, p)) for p in punkte]
    for n, p in zip(knoten, punkte):
        assert math.dist(n, p) < 25, ("Wegpunkt liegt an keiner Straße", p, n)
    kette = []
    for a, b in zip(knoten, knoten[1:] + knoten[:1]):
        d, vor, heap = {a: 0}, {}, [(0, a)]
        while heap:
            e, n = heapq.heappop(heap)
            if n == b:
                break
            for m, l in netz[n].items():
                if kette and len(kette) > 1 and n == a and m == kette[-2]:
                    continue                     # nicht auf der Stelle wenden
                if e + l < d.get(m, 1e9):
                    d[m], vor[m] = e + l, n
                    heapq.heappush(heap, (e + l, m))
        assert b in d, ("kein Weg", a, b)
        teil = [b]
        while teil[-1] != a:
            teil.append(vor[teil[-1]])
        kette += teil[::-1][:-1] if not kette else teil[::-1][:-1]
    # Ecken ausrunden und alle 3 m einen Punkt setzen
    n = len(kette)
    rund = []
    for i in range(n):
        a, b, c = kette[i - 1], kette[i], kette[(i + 1) % n]
        la, lc = math.dist(a, b), math.dist(b, c)
        r = min(7.0, la * .45, lc * .45)
        p, s = [(b[0] + (x[0] - b[0]) / l * r, b[1] + (x[1] - b[1]) / l * r) for x, l in ((a, la), (c, lc))]
        for u in (0, .25, .5, .75, 1):
            rund.append(tuple((1 - u) ** 2 * p[j] + 2 * u * (1 - u) * b[j] + u * u * s[j] for j in (0, 1)))
    aus, rest = [], 0.0
    for a, b in zip(rund, rund[1:] + rund[:1]):
        l = math.dist(a, b)
        s = rest
        while s < l:
            aus.append((a[0] + (b[0] - a[0]) * s / l, a[1] + (b[1] - a[1]) * s / l))
            s += 3.0
        rest = s - l
    return dict(p=[round(c * 100) for x, z in aus for c in (x, z, grund(x, z))], lang=round(len(aus) * 3))
