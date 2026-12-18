"""Echte Haeuser fuer die Innenstadt: amtliches LoD2 der Bayerischen
Vermessungsverwaltung (CC BY 4.0) statt der Kastenhaeuser des Exporters.

Quelle: Content/SourceData/Geodaten/Hauptplatz/ - 517 Gebaeude zwischen
Hauptplatz und Karolinenbruecke mit ihren vermessenen Dach- und Wandflaechen
(Satteldach, Walm, Mansarde, Zwerchgiebel, Brandmauer - so wie gebaut) und das
Orthofoto DOP40, aus dem die Dachfarbe jedes Hauses stammt: rote Biberschwaenze,
braune Altziegel, graues Blech, Kies auf Flachdaechern.

Was LoD2 nicht kennt, kommt hier dazu - wie beim Exporter, nur auf dem echten
Grundriss: Natursteinsockel, Ladenzone im Erdgeschoss der Altstadt, Traufgesims,
der Dachueberstand an der Traufe und ein Kamin am First.

Die Kastenhaeuser des Exporters fallen dort, wo ein LoD2-Haus steht, Dreieck fuer
Dreieck heraus (Mittelpunkt im Grundriss plus Saum). Ihre Putzfarbe uebernimmt
das echte Haus, damit die Strassenzuege ihr Bild behalten.

Koordinaten: LoD2 liegt in Spielmetern (x Ost, y absolute Hoehe DHHN2016, z Sued)
- Godot: x - 605, y - HOEHE_NULL, z + 100. HOEHE_NULL ist am Gelaende gemessen:
der Median aus 1500 Punkten zwei Meter vor den Hauswaenden (Tools/..., Nov 2026).
"""
import json
import math
from pathlib import Path

import numpy as np

from fensterfelder import EIGEN, ladenjoche, raste_wand, teile_wand
from gelaendekorrektur import GEBIETE
from PIL import Image, ImageDraw, ImageFilter

GEODATEN = Path(__file__).resolve().parent.parent / "Content" / "SourceData" / "Geodaten"
ORDNER = GEODATEN / "Hauptplatz"                       # Orthofoto (Dachfarben) am Hauptplatz
STADT = GEODATEN / "Stadt" / "lod2-stadt-game.json"     # LoD2 der ganzen Stadt (Tools/lod2_stadt.py)
URSPRUNG = (605.0, -100.0)
HOEHE_NULL = 579.75
RASTER = 0.5                       # m je Pixel der Grundrissmaske (ganze Stadt: 11 x 13 km Pixel)
SAUM_PX = 2                        # +-1 m: so weit duerfen Exporterhaeuser danebenliegen
ARTEN_HAUS = {"Wall", "Roof", "Sockel", "Giebel", "Gesims", "Kamin", "Laden", "Tuer"}
ALTSTADT_MITTE = (110.0, -40.0)
ALTSTADT_R = 330.0
ALTHAUS_ANTEIL = 0.3               # ab diesem Anteil LoD2 auf seiner Flaeche entfaellt ein Exporterhaus ganz
UEBERSTAND = 0.45                  # Dachueberstand an der Traufe, in der Dachebene
TIEFER = 2.0                       # Waende reichen so weit unter den LoD2-Fuss


# ------------------------------------------------------------------ Geometrie
def _newell(p: np.ndarray) -> np.ndarray:
    n = np.zeros(3)
    for i in range(len(p)):
        a, b = p[i], p[(i + 1) % len(p)]
        n += [(a[1] - b[1]) * (a[2] + b[2]), (a[2] - b[2]) * (a[0] + b[0]), (a[0] - b[0]) * (a[1] + b[1])]
    return n


def _flaeche2(q: np.ndarray) -> float:
    return 0.5 * float(np.sum(q[:, 0] * np.roll(q[:, 1], -1) - np.roll(q[:, 0], -1) * q[:, 1]))


def _ohren(q: np.ndarray) -> list:
    """Ohrenschneiden fuer ein einfaches Polygon (gegen den Uhrzeigersinn)."""
    rest = list(range(len(q)))
    tris = []
    def kreuz(a, b, c):
        return (q[b, 0] - q[a, 0]) * (q[c, 1] - q[a, 1]) - (q[b, 1] - q[a, 1]) * (q[c, 0] - q[a, 0])
    schutz = 0
    while len(rest) > 3 and schutz < 10000:
        schutz += 1
        n = len(rest)
        gefunden = False
        for k in range(n):
            a, b, c = rest[(k - 1) % n], rest[k], rest[(k + 1) % n]
            if kreuz(a, b, c) <= 1e-12:
                continue
            drin = False
            for j in rest:
                if j in (a, b, c):
                    continue
                if kreuz(a, b, j) >= -1e-12 and kreuz(b, c, j) >= -1e-12 and kreuz(c, a, j) >= -1e-12:
                    if not (np.allclose(q[j], q[a]) or np.allclose(q[j], q[b]) or np.allclose(q[j], q[c])):
                        drin = True
                        break
            if not drin:
                tris.append((a, b, c))
                rest.pop(k)
                gefunden = True
                break
        if not gefunden:      # entartet: den spitzesten Rest einfach faechern
            break
    for k in range(1, len(rest) - 1):
        tris.append((rest[0], rest[k], rest[k + 1]))
    return tris


def dreiecke(ringe: list) -> tuple:
    """Ebenes 3D-Polygon (erster Ring aussen, weitere Loecher) -> (Ecken, Dreiecke),
    jedes Dreieck mit der Polygonnormale gewickelt."""
    aussen = np.asarray(ringe[0], float)
    if np.allclose(aussen[0], aussen[-1]):
        aussen = aussen[:-1]
    n = _newell(aussen)
    if np.linalg.norm(n) < 1e-9:
        return aussen, []
    n /= np.linalg.norm(n)
    achse = int(np.argmax(np.abs(n)))
    ij = [k for k in range(3) if k != achse]
    pkt = aussen
    # Loecher: an der naechstgelegenen Aussenecke anbinden (selten: 3 von 7350).
    for loch in ringe[1:]:
        loch = np.asarray(loch, float)
        if np.allclose(loch[0], loch[-1]):
            loch = loch[:-1]
        d = np.linalg.norm(pkt[:, None, :] - loch[None, :, :], axis=2)
        a, b = np.unravel_index(np.argmin(d), d.shape)
        loch = np.roll(loch, -b, axis=0)
        pkt = np.concatenate([pkt[:a + 1], loch, loch[:1], pkt[a:]])
    q = pkt[:, ij]
    umkehr = _flaeche2(q) < 0
    if umkehr:
        q = q[::-1]
    tris = _ohren(q)
    if umkehr:
        m = len(q) - 1
        tris = [(m - a, m - b, m - c) for a, b, c in tris]
    aus = []
    for a, b, c in tris:
        t = np.cross(pkt[b] - pkt[a], pkt[c] - pkt[a])
        if np.linalg.norm(t) < 1e-6:
            continue
        aus.append((a, b, c) if np.dot(t, n) > 0 else (a, c, b))
    return pkt, aus


# ------------------------------------------------------------------ Gelaende
class Gelaende:
    """Hoehenabfrage auf den Bodendreiecken der Sektoren (5-m-Faecher)."""

    def __init__(self, dreiecke_xyz: np.ndarray):
        t = dreiecke_xyz.astype(np.float64)
        f2 = np.abs((t[:, 1, 0] - t[:, 0, 0]) * (t[:, 2, 2] - t[:, 0, 2])
                    - (t[:, 2, 0] - t[:, 0, 0]) * (t[:, 1, 2] - t[:, 0, 2]))
        self.t = t[f2 > 0.05]
        self.fach = {}
        lo = np.floor(self.t[:, :, [0, 2]].min(axis=1) / 5).astype(int)
        hi = np.floor(self.t[:, :, [0, 2]].max(axis=1) / 5).astype(int)
        for k in range(len(self.t)):
            for i in range(lo[k, 0], hi[k, 0] + 1):
                for j in range(lo[k, 1], hi[k, 1] + 1):
                    self.fach.setdefault((i, j), []).append(k)

    def hoehe(self, x: float, z: float):
        ks = self.fach.get((math.floor(x / 5), math.floor(z / 5)))
        if not ks:
            return None
        t = self.t[ks]
        a, b, c = t[:, 0], t[:, 1], t[:, 2]
        den = (b[:, 2] - c[:, 2]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 2] - c[:, 2])
        den[den == 0] = 1e-12
        w1 = ((b[:, 2] - c[:, 2]) * (x - c[:, 0]) + (c[:, 0] - b[:, 0]) * (z - c[:, 2])) / den
        w2 = ((c[:, 2] - a[:, 2]) * (x - c[:, 0]) + (a[:, 0] - c[:, 0]) * (z - c[:, 2])) / den
        w3 = 1 - w1 - w2
        ok = (w1 >= -1e-6) & (w2 >= -1e-6) & (w3 >= -1e-6)
        if not ok.any():
            return None
        return float(np.max(w1[ok] * a[ok, 1] + w2[ok] * b[ok, 1] + w3[ok] * c[ok, 1]))


# ------------------------------------------------------------------ Haeuser
def _godot(p) -> np.ndarray:
    p = np.asarray(p, float)
    return np.stack([p[..., 0] - URSPRUNG[0], p[..., 1] - HOEHE_NULL, p[..., 2] - URSPRUNG[1]], axis=-1)


def _zusammenhang(bild: np.ndarray) -> tuple:
    """Zusammenhaengende Flaechen einer Maske nummerieren (4er-Nachbarschaft), ohne SciPy:
    Laeufe je Zeile, Union-Find ueber benachbarte Zeilen. -> (Nummer je Pixel, Anzahl)"""
    d = np.diff(np.pad(bild.astype(np.int8), ((0, 0), (1, 1))), axis=1)
    zeile, a = np.nonzero(d == 1)
    e = np.nonzero(d == -1)[1]
    eltern = list(range(len(zeile)))

    def wurzel(x):
        while eltern[x] != x:
            eltern[x] = eltern[eltern[x]]
            x = eltern[x]
        return x

    start = np.searchsorted(zeile, np.arange(bild.shape[0] + 1))
    for k in range(bild.shape[0] - 1):
        i, i1, j, j1 = start[k], start[k + 1], start[k + 1], start[k + 2]
        while i < i1 and j < j1:
            if a[i] < e[j] and a[j] < e[i]:
                eltern[wurzel(i)] = wurzel(j)
            if e[i] < e[j]:
                i += 1
            else:
                j += 1
    aus = np.zeros(bild.shape, np.int32)
    if not len(zeile):
        return aus, 0
    _, nr = np.unique([wurzel(x) for x in range(len(zeile))], return_inverse=True)
    for k in range(len(zeile)):
        aus[zeile[k], a[k]:e[k]] = nr[k] + 1
    return aus, int(nr.max()) + 1


class Lod2:
    def __init__(self):
        quelle = STADT if STADT.exists() else ORDNER / "lod2-buildings-game.json"
        self.daten = json.loads(quelle.read_text())
        self.haeuser = []
        for b in self.daten["buildings"]:
            fl = []
            for s in b["surfaces"]:
                fl.append({"typ": s["type"], "ringe": [_godot(r) for r in s["rings"]]})
            grund = [f["ringe"][0] for f in fl if f["typ"] == "GroundSurface"]
            fuss = min(float(r[:, 1].min()) for f in fl for r in f["ringe"])
            self.haeuser.append({"id": b["id"], "flaechen": fl, "grund": grund, "fuss": fuss,
                                 "dachart": b["properties"].get("roofType", ""),
                                 "funktion": b["properties"].get("function", ""),
                                 "hoehe": float(b["properties"].get("measuredHeight") or 0.0),
                                 "flaeche": sum(abs(_flaeche2(g[:, [0, 2]])) for g in grund)})
        # Maske und Hausnummern auf 25 cm: wo stehen echte Haeuser?
        alle = np.concatenate([g[:, [0, 2]] for h in self.haeuser for g in h["grund"]])
        self.x0, self.z0 = alle.min(axis=0) - 5
        x1, z1 = alle.max(axis=0) + 5
        self.b = int((x1 - self.x0) / RASTER) + 1
        self.h = int((z1 - self.z0) / RASTER) + 1
        nummer = Image.new("I", (self.b, self.h), 0)
        zeichne = ImageDraw.Draw(nummer)
        for k, haus in enumerate(self.haeuser):
            for g in haus["grund"]:
                zeichne.polygon([self._px(x, z) for x, z in g[:, [0, 2]]], fill=k + 1)
        self.nummer = np.asarray(nummer, dtype=np.int32).astype(np.uint16 if len(self.haeuser) < 65000 else np.int32)
        del nummer, zeichne
        maske = Image.fromarray(((self.nummer > 0) * 255).astype(np.uint8))
        self.maske = np.asarray(maske.filter(ImageFilter.MaxFilter(2 * SAUM_PX + 1))) > 0
        del maske
        # Hausnummern mit Saum: Exporterwaende liegen auf oder knapp vor der Kante.
        breit = self.nummer.copy()
        for _ in range(SAUM_PX):
            for dj, di in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                nach = np.roll(np.roll(breit, dj, axis=0), di, axis=1)
                breit = np.where(breit == 0, nach, breit)
        self.nummer_breit = breit
        self.wandfarben = [dict() for _ in self.haeuser]
        self.althaus = None      # Hausnummer der Exporterhaeuser je Pixel, siehe plane_althaeuser
        self.althaus_weg = None  # je Hausnummer: entfaellt ganz?
        self.flachdach = {}      # geschuetztes Exporterhaus -> [(x, z, Traufhoehe)], siehe ebne_dach
        self.satteldaecher = []  # (a, b, nach hinten, Traufhoehe): neue Daecher geschuetzter Haeuser
        self.ersetzt = set()     # LoD2-Haeuser, die einem geschuetzten Exporterhaus weichen

    def _px(self, x, z):
        return ((x - self.x0) / RASTER, (z - self.z0) / RASTER)

    def _ij(self, x: np.ndarray, z: np.ndarray):
        i = np.floor((x - self.x0) / RASTER).astype(int)
        j = np.floor((z - self.z0) / RASTER).astype(int)
        drin = (i >= 0) & (j >= 0) & (i < self.b) & (j < self.h)
        return np.clip(i, 0, self.b - 1), np.clip(j, 0, self.h - 1), drin

    def deckt(self, x: float, z: float) -> bool:
        """Steht hier (mit Saum) ein LoD2-Haus?"""
        i, j, drin = self._ij(np.array([x]), np.array([z]))
        return bool(drin[0] and self.maske[j[0], i[0]])

    def haus_an(self, x: float, z: float) -> int:
        i, j, drin = self._ij(np.array([x]), np.array([z]))
        return int(self.nummer[j[0], i[0]]) - 1 if drin[0] else -1

    # -------------------------------------------------------- Exporter raus
    def plane_althaeuser(self, daecher: list, geschuetzt: list) -> dict:
        """Entscheidet je Exporterhaus, ob es ganz bleibt oder ganz entfaellt.

        Frueher fiel jedes Dreieck fuer sich, sobald sein Schwerpunkt auf einem LoD2-Haus
        lag. Die Haeuser des Exporters stehen aber meist ein paar Meter versetzt: von 1767
        Haeusern blieben halbe Waende, Giebel und Traufbretter vor den echten Fassaden
        stehen (354 000 m2). Ein Haus ist hier eine zusammenhaengende Dachflaeche.

        daecher: Dachdreiecke (n, 3, 3) je Abschnitt. geschuetzt: Punkte (x, z) auf Waenden,
        an denen Spielskripte haengen; dort bleibt das Exporterhaus, das LoD2-Haus weicht."""
        bild = Image.new("1", (self.b, self.h))
        zeichne = ImageDraw.Draw(bild)
        for tri in daecher:
            for t in tri:
                zeichne.polygon([self._px(x, z) for x, z in t[:, [0, 2]]], fill=1)
        nr, n = _zusammenhang(np.asarray(bild))
        lod_hier = self.nummer > 0
        flaeche = np.bincount(nr.ravel(), minlength=n + 1)
        anteil = np.bincount(nr.ravel(), weights=lod_hier.ravel(), minlength=n + 1) / np.maximum(flaeche, 1)
        weg = anteil >= ALTHAUS_ANTEIL
        # Waende, Sockel und Traufen stehen bis 1,5 m neben der Dachflaeche.
        for _ in range(3):
            for dj, di in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                nr = np.where(nr == 0, np.roll(nr, (dj, di), (0, 1)), nr)
        fest = set()
        traufen, geneigt, flache = {}, set(), 0
        for (ax, az), (bx, bz), traufe in geschuetzt:
            x, z = (ax + bx) / 2, (az + bz) / 2
            i, j, drin = self._ij(np.array([x]), np.array([z]))
            if drin[0] and nr[j[0], i[0]]:
                fest.add(int(nr[j[0], i[0]]))
                traufen.setdefault(int(nr[j[0], i[0]]), []).append((x, z, traufe))
        for f in fest:
            weg[f] = False
        if fest:
            auf_fest = np.isin(nr, list(fest))
            eigen = np.bincount(self.nummer.ravel(), minlength=len(self.haeuser) + 1)
            dort = np.bincount(self.nummer.ravel(), weights=auf_fest.ravel(), minlength=len(self.haeuser) + 1)
            self.ersetzt = {int(k) - 1 for k in np.nonzero(dort > 0.3 * np.maximum(eigen, 1))[0] if k > 0}
            # Hat das echte Haus ueberwiegend ein Flachdach, bekommt es auch das stehen gebliebene.
            for f in fest:
                unter = np.bincount(self.nummer[nr == f], minlength=len(self.haeuser) + 1)[1:]
                flach = sum(int(unter[k]) for k in np.nonzero(unter)[0]
                            if self.haeuser[k]["dachart"] in ("1000", "2100", "2200"))
                self.flachdach[f] = traufen[f]
                if flach > 0.5 * max(int(unter.sum()), 1):
                    flache += 1
                else:
                    geneigt.add(f)
            # Alle erfundenen Zwerchgiebel verschwinden. Wo das echte Haus ein geneigtes Dach
            # hat, entsteht ueber der Wandlinie ein schlichtes Satteldach.
            ecken = np.concatenate([t.reshape(-1, 3) for t in daecher])
            for (ax, az), (bx, bz), traufe in geschuetzt:
                i, j, drin = self._ij(np.array([(ax + bx) / 2]), np.array([(az + bz) / 2]))
                if int(nr[j[0], i[0]]) not in geneigt:
                    continue
                a, b = np.array([ax, az]), np.array([bx, bz])
                laenge = np.linalg.norm(b - a)
                t = (b - a) / laenge
                quer = np.array([-t[1], t[0]])
                r = ecken[:, [0, 2]] - a
                u, v = r @ t, r @ quer
                nah = (u > -0.5) & (u < laenge + 0.5) & (np.abs(v) < 20) & (np.abs(ecken[:, 1] - traufe) < 1.2)
                tiefe = float(v[nah][np.abs(v[nah]).argmax()]) if nah.any() else 0.0
                if 5.0 < abs(tiefe) < 20.0:
                    self.satteldaecher.append((a, b, quer * tiefe, traufe))
        weg[0] = False
        self.althaus, self.althaus_weg = nr, weg
        return {"althaeuser": n, "entfallen": int(weg.sum()), "geschuetzt": len(fest),
                "lod2_gewichen": len(self.ersetzt), "davon_flach": flache, "satteldaecher": len(self.satteldaecher)}

    def ebne_dach(self, art: str, pos: np.ndarray) -> None:
        """Erfundene Zwerchgiebel auf geschuetzten Haeusern bis zur Traufe herunternehmen."""
        if art not in ARTEN_HAUS or not self.flachdach or not len(pos):
            return
        i, j, drin = self._ij(pos[:, 0], pos[:, 2])
        nr = np.where(drin, self.althaus[j, i], 0)
        for f, orte in self.flachdach.items():
            hier = np.nonzero(nr == f)[0]
            if not len(hier):
                continue
            orte = np.asarray(orte)
            d = (pos[hier, 0, None] - orte[:, 0]) ** 2 + (pos[hier, 2, None] - orte[:, 1]) ** 2
            # Schornsteine verschwinden unter der neuen Dachflaeche.
            grenze = orte[d.argmin(axis=1), 2] + (-0.4 if art == "Kamin" else 0.12)
            pos[hier, 1] = np.minimum(pos[hier, 1], grenze)

    def entfaellt(self, x, z) -> np.ndarray:
        """Faellt ein Bauteil des Exporters an dieser Stelle weg? Je Haus einheitlich."""
        i, j, drin = self._ij(np.atleast_1d(x), np.atleast_1d(z))
        frei = drin & self.maske[j, i]
        if self.althaus is None:
            return frei
        nr = self.althaus[j, i]
        return np.where(drin & (nr > 0), self.althaus_weg[nr], frei)

    def filtere(self, art: str, farbe: list, pos: np.ndarray, idx: np.ndarray) -> np.ndarray:
        """Entfernt Hausdreiecke des Exporters, die auf einem LoD2-Haus liegen,
        und merkt sich dabei die Putzfarbe fuer das echte Haus."""
        if art not in ARTEN_HAUS or len(idx) == 0:
            return idx
        d = pos[idx.reshape(-1, 3)].astype(np.float64)
        m = d.mean(axis=1)
        i, j, drin = self._ij(m[:, 0], m[:, 2])
        weg = drin & self.maske[j, i]
        if art == "Wall" and weg.any():
            fl = 0.5 * np.linalg.norm(np.cross(d[:, 1] - d[:, 0], d[:, 2] - d[:, 0]), axis=1)
            nr = self.nummer_breit[j, i].astype(np.int64) - 1
            schluessel = tuple(farbe)
            for k in np.nonzero(weg & (nr >= 0))[0]:
                wf = self.wandfarben[nr[k]]
                wf[schluessel] = wf.get(schluessel, 0.0) + fl[k]
        weg = self.entfaellt(m[:, 0], m[:, 2])
        return np.ascontiguousarray(idx.reshape(-1, 3)[~weg]).reshape(-1)

    # -------------------------------------------------------- Dachfarben
    def dachfarben(self) -> list:
        """Je Haus die Dachfarbe aus dem Orthofoto: Mittel der Dachpixel ohne die
        dunkelsten (Schatten der Nachbarn, Gauben) und hellsten (Glanz, Schnee)."""
        meta = json.loads((ORDNER / "orthophoto-game.json").read_text())
        foto = np.asarray(Image.open(ORDNER / "orthophoto-game.png").convert("RGB"), dtype=np.float64) / 255
        gb = meta["gameBounds"]
        s = meta["groundPixelMeters"]["x"]
        nummer = Image.new("I", (meta["width"], meta["height"]), 0)
        zeichne = ImageDraw.Draw(nummer)
        for k, haus in enumerate(self.haeuser):
            for f in haus["flaechen"]:
                if f["typ"] != "RoofSurface":
                    continue
                r = f["ringe"][0]
                gx, gz = r[:, 0].mean() + URSPRUNG[0], r[:, 2].mean() + URSPRUNG[1]
                if not (gb["xMin"] < gx < gb["xMax"] and gb["zMin"] < gz < gb["zMax"]):
                    continue
                pts = [((x + URSPRUNG[0] - gb["xMin"]) / s - 0.5, (z + URSPRUNG[1] - gb["zMin"]) / s - 0.5)
                       for x, z in r[:, [0, 2]]]
                zeichne.polygon(pts, fill=k + 1)
        nr = np.asarray(nummer, dtype=np.int32)
        # Den Rand jedes Dachs nicht mitnehmen: dort mischt sich Strasse hinein.
        rand = np.asarray(Image.fromarray(nr).filter(ImageFilter.MinFilter(3)), dtype=np.int32)
        nr = np.where(rand == nr, nr, 0)
        farben = []
        messung = ORDNER.parent / "Stadt" / "dachfarben.json"
        stadt = json.loads(messung.read_text(encoding="utf-8")) if messung.exists() else {}

        def entdunsten(c):
            # Das DOP40 ist aus der Luft durch Dunst aufgenommen: alles wird blass
            # und rosa. Gegenrechnen - Kontrast und Saettigung zurueck, dann sind
            # Biberschwaenze wieder orangerot und Blech grau.
            hell = float(c @ np.array([0.299, 0.587, 0.114]))
            ziel = (hell - 0.5) * 1.1 + 0.42
            return np.clip(ziel + (c - hell) * 1.75, 0.03, 0.95)

        flach = np.ravel(nr)
        pix = foto.reshape(-1, 3)
        ordnung = np.argsort(flach, kind="stable")
        grenzen = np.searchsorted(flach[ordnung], np.arange(len(self.haeuser) + 2))
        for k in range(len(self.haeuser)):
            sel = ordnung[grenzen[k + 1]:grenzen[k + 2]]
            if len(sel) < 6:
                # Ausserhalb des Hauptplatzfotos: Messung aus dem DOP40 (Tools/dachfarben.py).
                c = stadt.get(self.haeuser[k]["id"])
                farben.append(None if c is None else entdunsten(np.array(c) / 255))
                continue
            p = pix[sel]
            hell = p @ np.array([0.299, 0.587, 0.114])
            lo, hi = np.percentile(hell, [30, 95])
            p = p[(hell >= lo) & (hell <= hi)]
            if not len(p):
                farben.append(None)
                continue
            farben.append(entdunsten(p.mean(axis=0)))
        return farben


def _kmeans(x: np.ndarray, k: int, runden: int = 30) -> tuple:
    rng = np.random.default_rng(5)
    mitten = x[rng.choice(len(x), k, replace=False)]
    for _ in range(runden):
        zu = np.argmin(((x[:, None] - mitten[None]) ** 2).sum(axis=2), axis=1)
        for c in range(k):
            if (zu == c).any():
                mitten[c] = x[zu == c].mean(axis=0)
    return mitten, zu


PUTZ = [(0.93, 0.87, 0.74), (0.90, 0.80, 0.66), (0.86, 0.84, 0.78), (0.91, 0.76, 0.62),
        (0.84, 0.80, 0.70), (0.80, 0.76, 0.68)]
# Nachkriegssiedlung Katharinenvorstadt (Danziger, Breslauer, Koenigsberger Strasse): die
# Wohnblocks der 1950er tragen gedeckte Pastelltoene - Kalkweiss, Hellgelb, Ocker, Lachs,
# Blassgruen, Hellgrau, Elfenbein, Altrosa. Gebiet in Godot-x/z wie PARKGEBIET im Konverter.
SIEDLUNG = (-1110.0, 470.0, -430.0, 1350.0)
SIEDLUNGSPUTZ = [(0.93, 0.91, 0.84), (0.95, 0.88, 0.64), (0.90, 0.79, 0.58), (0.93, 0.81, 0.71),
                 (0.83, 0.86, 0.74), (0.85, 0.85, 0.82), (0.95, 0.92, 0.80), (0.88, 0.77, 0.72),
                 (0.94, 0.86, 0.70), (0.80, 0.84, 0.82)]


# Anstriche der uebrigen Stadt, nach Haeufigkeit: Kalkweiss und Creme ueberwiegen, dazu
# Hellgelb, Sand, Ocker, wenig Lachs, Blassgruen und Hellgrau.
STADTPUTZ = [(0.95, 0.93, 0.87), (0.94, 0.91, 0.82), (0.96, 0.94, 0.90), (0.93, 0.89, 0.78),
             (0.95, 0.90, 0.74), (0.94, 0.86, 0.66), (0.90, 0.85, 0.74), (0.92, 0.82, 0.64),
             (0.91, 0.89, 0.85), (0.94, 0.84, 0.74), (0.85, 0.87, 0.78), (0.86, 0.86, 0.84)]
# In der Altstadt behaelt jedes Haus seinen Farbton aus den Daten, aber als Kalkfarbe statt
# als Platzhalter: der Exporter kennt nur Stufen aus 0,75 und 1,0 (Bonbonrosa, Flieder).
ALTSTADTPUTZ = {
    "rosa": [(0.91, 0.77, 0.67), (0.93, 0.83, 0.72), (0.87, 0.71, 0.60)],
    "gelb": [(0.94, 0.85, 0.62), (0.92, 0.79, 0.53), (0.95, 0.90, 0.74)],
    "gruen": [(0.79, 0.84, 0.72), (0.84, 0.87, 0.77)],
    "blau": [(0.82, 0.85, 0.85), (0.90, 0.89, 0.85), (0.77, 0.82, 0.82)],
    "grau": [(0.93, 0.91, 0.86), (0.90, 0.86, 0.77)],
}


def naturputz(farbe, schluessel: str, altstadt: bool) -> list:
    """Glaubhafter Anstrich statt der Platzhalterfarbe des Exporters, je Haus fest gewaehlt."""
    w = _streuung(schluessel + "putz")
    if altstadt:
        r, g, b = farbe[:3]
        if max(r, g, b) - min(r, g, b) < 0.06:
            art = "grau"
        elif b > r:
            art = "blau"
        elif g > r:
            art = "gruen"
        else:
            art = "gelb" if g - b > r - g else "rosa"
        toene = ALTSTADTPUTZ[art]
    else:
        toene = STADTPUTZ
    ton = toene[int(w * len(toene)) % len(toene)]
    hell = (0.96, 0.98, 1.0)[int(_streuung(schluessel + "alt") * 3) % 3]
    return [round(v * hell, 4) for v in ton]


def _streuung(s: str) -> float:
    h = 0
    for ch in s:
        h = (h * 131 + ord(ch)) & 0xFFFFFFFF
    return (h % 10007) / 10007.0


def baue(lod: Lod2, gelaende: Gelaende, sektorgroesse: float) -> dict:
    """Alle LoD2-Haeuser als Abschnitte, nach Sektor: {(i, j): [(art, farbe, pos, idx), ...]}.
    Abschnitte gleicher Art und Farbe eines Sektors werden zusammengelegt."""
    roh = lod.dachfarben()
    gueltig = [k for k, f in enumerate(roh) if f is not None]
    mitten, zu = _kmeans(np.array([roh[k] for k in gueltig]), 16)
    dachfarbe = {}
    for n, k in enumerate(gueltig):
        dachfarbe[k] = [round(float(v), 4) for v in mitten[zu[n]]]
    # Ausserhalb des Orthofotos: die Farben, die das Foto am Hauptplatz zeigt, in ihrer
    # gemessenen Haeufigkeit - Ziegelrot, Altziegel, Braun, Anthrazit, Blechgrau.
    haeufig = np.bincount(zu, minlength=len(mitten)).astype(float)
    haeufig /= haeufig.sum()
    stufen = np.cumsum(haeufig)
    for k, haus in enumerate(lod.haeuser):
        if k in dachfarbe:
            continue
        t = _streuung(haus["id"] or str(k))
        dachfarbe[k] = [round(float(v), 4) for v in mitten[int(np.searchsorted(stufen, t))]]
    ersatz = [round(float(v), 4) for v in np.median(mitten, axis=0)]

    eimer = {}

    def lege(sektor, art, farbe, pkt, tris):
        if not len(tris):
            return
        e = eimer.setdefault(sektor, {}).setdefault((art, tuple(farbe)), {"pos": [], "idx": [], "n": 0})
        e["pos"].append(np.asarray(pkt, np.float32))
        # Godot-Vorderseite im Uhrzeigersinn: umdrehen (siehe konvertiere_sektoren).
        e["idx"].append(np.asarray([(a, c, b) for a, b, c in tris], np.int32).reshape(-1) + e["n"])
        e["n"] += len(pkt)

    def quader_band(sektor, art, farbe, a, b, y0, y1, aussen, vor):
        """Band vor einer Wand von a nach b (xz), y0..y1, 'vor' Meter nach aussen."""
        if y1 - y0 < 0.05:
            return
        aus3 = np.array([aussen[0], 0.0, aussen[1]])
        o = aus3 * vor
        p = [np.array([a[0], y0, a[1]]) + o, np.array([b[0], y0, b[1]]) + o,
             np.array([b[0], y1, b[1]]) + o, np.array([a[0], y1, a[1]]) + o]
        q = [pp - o for pp in p]
        # Front (nach aussen), Oberseite (nach oben), Unterseite (nach unten).
        pkt = p + [q[3], q[2], q[0], q[1]]
        roh = [((0, 1, 2), aus3), ((0, 2, 3), aus3), ((3, 2, 5), (0, 1, 0)), ((3, 5, 4), (0, 1, 0)),
               ((6, 7, 1), (0, -1, 0)), ((6, 1, 0), (0, -1, 0))]
        tris = []
        for (i, j, l), soll in roh:
            nrm = np.cross(pkt[j] - pkt[i], pkt[l] - pkt[i])
            tris.append((i, j, l) if np.dot(nrm, soll) > 0 else (i, l, j))
        lege(sektor, art, farbe, pkt, tris)

    zaehler = {"haeuser": 0, "dach": 0, "wand": 0, "sockel": 0, "laden": 0, "gesims": 0,
               "ueberstand": 0, "kamin": 0}
    for k, haus in enumerate(lod.haeuser):
        alle = np.concatenate([r for f in haus["flaechen"] for r in f["ringe"]])
        # Den Umriss zum Freistellen des alten Stadtmodells beibehalten.
        # Fahrbahn und Gehwege liefert das eingemessene Brückenprofil.
        if haus["id"] == "DEBY_LOD2_107650003" or k in lod.ersetzt:
            continue
        mitte = alle[:, [0, 2]].mean(axis=0)
        sektor = (math.floor(mitte[0] / sektorgroesse), math.floor(mitte[1] / sektorgroesse))
        fuss = haus["fuss"]
        # Am Hang und bei Abweichungen zwischen Gelaendemodell und LoD2: das Haus auf die
        # tiefste Gelaendehoehe seiner Ecken setzen (LoD2-Fuss = tiefster Gelaendepunkt).
        boden = [gelaende.hoehe(x, z) for g in haus["grund"] for x, z in g[:, [0, 2]][::max(1, len(g) // 8)]]
        boden = [b for b in boden if b is not None]
        schub = (min(boden) - fuss) if boden else 0.0
        # In den korrigierten Gebieten (gelaendekorrektur.py) ist auch ein groesserer Rest echt.
        freigelegt = any(x0 < mitte[0] < x1 and z0 < mitte[1] < z1 for x0, z0, x1, z1 in GEBIETE)
        if schub > (7.0 if freigelegt else 4.0) or schub < -4.0:
            schub = 0.0
        # Rathaus, Schmalzturm und Bayertor: Fassade und Torbogen stehen im Shader und in den
        # Modellen auf festen Hoehen, das Haus darunter bleibt, wo es ist.
        if any(math.hypot(mitte[0] - ex, mitte[1] - ez) < 11.0 for ex, ez, _ in EIGEN):
            schub = 0.0
        if schub != 0.0:
            for f in haus["flaechen"]:
                f["ringe"] = [r + np.array([0.0, schub, 0.0]) for r in f["ringe"]]
            haus["grund"] = [g + np.array([0.0, schub, 0.0]) for g in haus["grund"]]
            fuss += schub
            alle = alle + np.array([0.0, schub, 0.0])
        # Sockelbau des Mutterturms: im LoD2 ein Flachdachklotz bis unter die Galerie, der den
        # Rundturm verschluckt. Am echten Turm reicht er nur bis gut zur halben Hoehe.
        sockelbau = haus["id"] != MUTTERTURM and math.dist(mitte, MUTTERTURM_MITTE) < 8.0
        if sockelbau and float(alle[:, 1].max()) - fuss > 20.0:
            f_y = 12.5 / (float(alle[:, 1].max()) - fuss)
            for f in haus["flaechen"]:
                f["ringe"] = [np.column_stack([r[:, 0], fuss + (r[:, 1] - fuss) * f_y, r[:, 2]]) for r in f["ringe"]]
            alle = np.column_stack([alle[:, 0], fuss + (alle[:, 1] - fuss) * f_y, alle[:, 2]])
        oben = float(alle[:, 1].max())
        in_altstadt = math.dist(mitte, ALTSTADT_MITTE) < ALTSTADT_R
        wf = lod.wandfarben[k]
        if wf:
            putz = list(max(wf, key=wf.get))
        else:
            putz = list(PUTZ[int(_streuung(haus["id"]) * len(PUTZ)) % len(PUTZ)])
        putz = naturputz(putz, haus["id"] or str(k), in_altstadt)
        if sockelbau:
            putz = list(TUFFSTEIN)
        if SIEDLUNG[0] < mitte[0] < SIEDLUNG[2] and SIEDLUNG[1] < mitte[1] < SIEDLUNG[3]:
            # Jedes Haus seinen Anstrich, leicht verwittert und je Haus um ein paar Prozent
            # verschoben, damit Nachbarn derselben Farbe nicht wie aus einem Eimer wirken.
            w = _streuung((haus["id"] or "") + "putz")
            ton = SIEDLUNGSPUTZ[int(w * len(SIEDLUNGSPUTZ)) % len(SIEDLUNGSPUTZ)]
            dreh = (_streuung((haus["id"] or "") + "alt") - 0.5) * 0.05
            putz = [round(min(1.0, max(0.0, v * (0.97 + dreh))), 4) for v in ton]
        dach = dachfarbe.get(k, ersatz)
        zaehler["haeuser"] += 1
        art = hausart(haus)
        if haus["id"] in (KIRCHE_FALTWERK, KIRCHTURM):
            art = "beton"
            dach = ZINKDACH
        elif ist_kirche(haus):
            art = "kirche"
        zaehler[art] = zaehler.get(art, 0) + 1
        wandart = {"wohnhaus": "Wall", "modern": "WandModern", "halle": "WandHalle",
                   "schuppen": "WandSchuppen", "dach": "WandSchuppen", "beton": "WandBeton",
                   "kirche": "WandKirchenputz"}[art]
        if art in ("modern", "halle"):
            # Moderne Bauten und Hallen: hell, kuehl, gedeckt - kein Altstadtputz.
            hell = [0.82, 0.83, 0.82] if art == "modern" else HALLENFARBEN[int(_streuung(haus["id"] or "") * len(HALLENFARBEN)) % len(HALLENFARBEN)]
            putz = [round(0.35 * v + 0.65 * w, 4) for v, w in zip(putz, hell)] if art == "modern" else hell
        elif art == "kirche":
            putz = TUFFSTEIN if haus["id"] == MUTTERTURM else KIRCHENPUTZ[
                int(_streuung(haus["id"] or "") * len(KIRCHENPUTZ)) % len(KIRCHENPUTZ)]
        elif art in ("schuppen", "dach"):
            # Garagen und Schuppen: Holz (Braun), Putz (Weiss, Grau) - nicht die Farbe des Nachbarhauses.
            putz = SCHUPPENFARBEN[int(_streuung((haus["id"] or "") + "s") * len(SCHUPPENFARBEN)) % len(SCHUPPENFARBEN)]

        hauben = TURMHAUBEN.get(haus["id"], ())
        ebenen = {}     # Wandebene -> Dreiecke; die Fensterfelder werden je Ebene geprueft
        for f in haus["flaechen"]:
            if f["typ"] == "GroundSurface":
                continue
            if any(_gehoert_zur_haube(h, f["ringe"][0], schub) for h in hauben):
                continue    # vereinfachte Pyramide der Vermessung: dort sitzt die Zwiebelhaube
            ringe = [r.copy() for r in f["ringe"]]
            if f["typ"] == "WallSurface":
                for r in ringe:
                    r[r[:, 1] <= fuss + 0.05, 1] -= TIEFER
            pkt, tris = dreiecke(ringe)
            if not tris:
                continue
            n = _newell(pkt)
            n /= max(np.linalg.norm(n), 1e-9)
            if f["typ"] == "RoofSurface":
                if n[1] < 0:
                    tris = [(a, c, b) for a, b, c in tris]
                if abs(n[1]) > 0.97:
                    # Flachdach: Kies, Bitumen oder (auf modernen Bauten) begruent.
                    t = _streuung((haus["id"] or "") + "f")
                    flach = FLACHDACH[2] if art == "modern" and t < 0.2 else FLACHDACH[0 if t < 0.82 else 1]
                    lege(sektor, "Flachdach", flach, pkt, tris)
                else:
                    lege(sektor, "Echtdach", dach, pkt, tris)
                zaehler["dach"] += 1
                if n[1] < 0.97:
                    zaehler["ueberstand"] += _ueberstand(lod, k, pkt, n if n[1] > 0 else -n, dach, sektor, lege)
            else:
                # Wandnormale vom Haus weg.
                c = pkt.mean(axis=0)
                if np.dot(n[[0, 2]], c[[0, 2]] - mitte) < 0:
                    tris = [(a, c2, b) for a, b, c2 in tris]
                glas = haus["id"] == KIRCHE_FALTWERK and float(pkt[:, 1].min()) > fuss + 5.5
                zaehler["wand"] += 1
                if wandart == "Wall" and not glas:
                    pkt, schritt = raste_wand(pkt, n)
                    w = math.radians(schritt / 2)
                    schluessel = (schritt, round((math.sin(w) * c[0] - math.cos(w) * c[2]) * 8))
                    ebenen.setdefault(schluessel, []).append(pkt[np.asarray(tris)])
                    continue
                lege(sektor, "WandKirchenglas" if glas else wandart, putz, pkt, tris)

        for teile in ebenen.values():
            d = np.concatenate(teile)
            eben = d.reshape(-1, 3)
            folge = np.arange(len(eben)).reshape(-1, 3)
            nrm = np.cross(d[:, 1] - d[:, 0], d[:, 2] - d[:, 0]).sum(axis=0)[[0, 2]]
            nrm = nrm / max(np.linalg.norm(nrm), 1e-9)

            def boden_vor(x, z, nrm=nrm):
                # Hoechster Boden auf 4,4 m links und rechts: so weit reicht eine Stufe des Ladenbands,
                # das Fenster liegt also nie tiefer als das Band, das es verdecken koennte.
                hs = [gelaende.hoehe(x + nrm[0] - nrm[1] * s, z + nrm[1] + nrm[0] * s) for s in (-4.4, -2.2, 0.0, 2.2, 4.4)]
                hs = [y for y in hs if y is not None and abs(y - fuss) <= 6]
                return max(hs) if hs else fuss

            lang = float(np.ptp(eben[:, [0, 2]] @ np.array([-nrm[1], nrm[0]])))
            mit_laden = in_altstadt and not ist_oeffentlich(haus) and oben - fuss >= 6.0 and lang >= 2.5
            geteilt = teile_wand(eben, folge, boden_vor, 2.85 if mit_laden else None)
            if geteilt is None:
                lege(sektor, "Wall", putz, eben, folge)
                continue
            for wand, stuecke in zip(("Wall", "WandBlind"), geteilt):
                if stuecke:
                    q = np.concatenate(stuecke)
                    lege(sektor, wand, putz, q, np.arange(len(q)).reshape(-1, 3))
            zaehler["wand_geteilt"] = zaehler.get("wand_geteilt", 0) + 1

        # Sockel, Ladenzone und Gesims laufen nur an Aussenkanten: dort, wo vor
        # der Wand kein Nachbarhaus anschliesst.
        hoehe = oben - fuss
        sockelfarbe = [round(putz[0] * 0.45 + 0.43 * 0.55, 4), round(putz[1] * 0.45 + 0.42 * 0.55, 4),
                       round(putz[2] * 0.45 + 0.38 * 0.55, 4)]
        gesimsfarbe = [round(min(1.0, v * 0.7 + 0.3), 4) for v in putz]
        portal = None
        if haus["id"] == KIRCHE_FALTWERK:
            # Hauptportal: die Aussenkante, die dem ueberdachten Gang zum Pfarrheim am naechsten liegt.
            beste = 1e9
            for gi, g in enumerate(haus["grund"]):
                ring = g[:-1] if np.allclose(g[0], g[-1]) else g
                for e in range(len(ring)):
                    m = (ring[e][[0, 2]] + ring[(e + 1) % len(ring)][[0, 2]]) / 2
                    if np.linalg.norm(ring[(e + 1) % len(ring)][[0, 2]] - ring[e][[0, 2]]) >= 5.0:
                        dd = float(np.linalg.norm(m - np.array(KIRCHENVORPLATZ)))
                        if dd < beste:
                            beste, portal = dd, (gi, e)
        for gi, g in enumerate(haus["grund"]):
            ring = g[:-1] if np.allclose(g[0], g[-1]) else g
            flaeche = _flaeche2(ring[:, [0, 2]])
            for e in range(len(ring)):
                a3, b3 = ring[e], ring[(e + 1) % len(ring)]
                a, b = a3[[0, 2]], b3[[0, 2]]
                laenge = float(np.linalg.norm(b - a))
                if laenge < 0.8:
                    continue
                d = (b - a) / laenge
                # Aussen: bei gegen den Uhrzeigersinn umlaufendem Ring (x, z) rechts.
                aussen = np.array([d[1], -d[0]]) if flaeche > 0 else np.array([-d[1], d[0]])
                m = (a + b) / 2
                nachbar = lod.haus_an(*(m + aussen * 0.6))
                if nachbar >= 0 and nachbar != k:
                    continue
                y_g = gelaende.hoehe(*(m + aussen * 1.0))
                y_g = fuss if y_g is None or abs(y_g - fuss) > 6 else y_g
                # Am Hang laufen Sockel und Ladenband in Stufen von hoechstens 4 m mit dem Gelaende,
                # jede Stufe ueber dem hoechsten Boden davor: sonst steckt die Ladenzone bergseitig
                # zur Haelfte in der Strasse. Mit Laden liegen die Stufen in den Pfeilern zwischen den
                # gemalten Schaufenstern, sonst schneidet jede Stufe eine Scheibe durch.
                stufen = []
                mit_laden = (in_altstadt and art == "wohnhaus" and not ist_oeffentlich(haus)
                             and hoehe >= 6.0 and laenge >= 2.5)
                if mit_laden:
                    a, b, schnitte, laden_von, laden_bis = ladenjoche(a, b, aussen)
                    d = (b - a) / laenge
                else:
                    zahl_st = max(1, int(math.ceil(laenge / 4.0)))
                    schnitte = [laenge * s_i / zahl_st for s_i in range(1, zahl_st)]
                for s0, s1 in zip([0.0] + schnitte, schnitte + [laenge]):
                    sa, sb = a + d * s0, a + d * s1
                    hs = [gelaende.hoehe(*(p + aussen * 1.0)) for p in (sa, (sa + sb) / 2, sb)]
                    hs = [y for y in hs if y is not None and abs(y - fuss) <= 6]
                    y_s = max(hs) if hs else y_g
                    if stufen and abs(stufen[-1][2] - y_s) < 0.12:
                        stufen[-1] = (stufen[-1][0], sb, max(stufen[-1][2], y_s))   # gleich hoch: ein Band
                    else:
                        stufen.append((sa, sb, y_s))
                if art in ("wohnhaus", "modern", "kirche"):
                    for sa, sb, y_s in stufen:
                        quader_band(sektor, "Sockel", sockelfarbe, sa, sb, fuss - TIEFER, y_s + 0.52, aussen, 0.10)
                    zaehler["sockel"] += 1
                t_kante = _streuung((haus["id"] or "") + str(e))
                if art == "halle" and hoehe > 5.5 and laenge > 6.0:
                    # Lichtband unter der Traufe, ein Sektionaltor an manchen Seiten.
                    y0 = y_g + min(hoehe - 1.6, max(3.2, hoehe * 0.6))
                    quader_band(sektor, "Lichtband", [0.80, 0.82, 0.80], a, b, y0, y0 + 1.0, aussen, 0.03)
                    if laenge > 9.0 and t_kante < 0.55:
                        tm = a + d * (laenge * (0.3 + 0.4 * t_kante))
                        quader_band(sektor, "Tor", [0.62, 0.64, 0.66], tm - d * 2.0, tm + d * 2.0, y_g,
                                    y_g + min(4.3, hoehe - 1.2), aussen, 0.05)
                        zaehler["tor"] = zaehler.get("tor", 0) + 1
                if art == "schuppen" and 2.4 <= laenge and hoehe >= 2.0 and t_kante < 0.5:
                    zahl = max(1, min(4, int(laenge // 3.0)))
                    for g_i in range(zahl):
                        tm = a + d * (laenge * (g_i + 0.5) / zahl)
                        quader_band(sektor, "Garagentor", GARAGENTORE[int(t_kante * 9) % len(GARAGENTORE)],
                                    tm - d * 1.2, tm + d * 1.2, y_g, y_g + min(2.15, hoehe - 0.3), aussen, 0.04)
                    zaehler["garagentor"] = zaehler.get("garagentor", 0) + zahl
                if mit_laden:
                    for sa, sb, y_s in stufen:
                        s0, s1 = max(laden_von, float((sa - a) @ d)), min(laden_bis, float((sb - a) @ d))
                        if s1 - s0 < 0.05:
                            continue
                        quader_band(sektor, "Laden", [0.21, 0.2, 0.18], a + d * s0, a + d * s1, y_s + 0.55, y_s + 2.85, aussen, 0.03)
                    # Ein an der Hausecke angeschnittenes Schaufenster bekommt dort seinen Putzpfeiler.
                    for s0, y_s, offen in ((0.0, stufen[0][2], laden_von == 0.0),
                                           (laenge - 0.22, stufen[-1][2], laden_bis == laenge)):
                        if offen:
                            quader_band(sektor, "Gesims", gesimsfarbe, a + d * s0, a + d * (s0 + 0.22),
                                        y_s + 0.5, y_s + 2.87, aussen, 0.05)
                    zaehler["laden"] += 1
                if haus["id"] == KIRCHE_FALTWERK:
                    if portal == (gi, e):
                        # Bronzeportal mit zwei Fluegeln, darueber ein auskragendes Betondach.
                        pm = a + d * (laenge * 0.5)
                        quader_band(sektor, "Tuer", [0.30, 0.22, 0.14], pm - d * 1.9, pm + d * 1.9,
                                    y_g, y_g + 3.2, aussen, 0.06)
                        quader_band(sektor, "Sockel", [0.60, 0.59, 0.56], pm - d * 3.0, pm + d * 3.0,
                                    y_g + 3.5, y_g + 3.8, aussen, 2.2)
                        zaehler["portal"] = zaehler.get("portal", 0) + 1
                    elif laenge >= 3.0:
                        # Schmale, hohe Lichtschlitze in Betonglas, einer je 3,5 m.
                        zahl = max(1, int(laenge // 3.5))
                        for s_i in range(zahl):
                            sm = a + d * (laenge * (s_i + 0.5) / zahl)
                            quader_band(sektor, "WandKirchenglas", [0.6, 0.6, 0.6], sm - d * 0.3, sm + d * 0.3,
                                        y_g + 1.4, y_g + 5.0, aussen, 0.02)
                if haus["id"] == KIRCHTURM and laenge >= 2.0:
                    # Glockenstube: hohe, schmale Schallöffnungen unter dem Turmabschluss.
                    for s_i in (0.3, 0.7):
                        sm = a + d * (laenge * s_i)
                        quader_band(sektor, "Sockel", [0.05, 0.05, 0.05], sm - d * 0.45, sm + d * 0.45,
                                    oben - 6.2, oben - 1.6, aussen, 0.02)
                # Traufgesims: Oberkante der Wand an beiden Ecken.
                ya = _wandoben(haus, a)
                yb = _wandoben(haus, b)
                if art in ("wohnhaus", "kirche") and ya is not None and yb is not None and abs(ya - yb) < 0.05 and ya - fuss > 3.0:
                    quader_band(sektor, "Gesims", gesimsfarbe, a, b, ya - 0.34, ya + 0.02, aussen, 0.22)
                    zaehler["gesims"] += 1

        if art == "kirche":
            _kirchenfenster(lod, k, haus, gelaende, sektor, mitte, putz, lege, zaehler, schub)
            for h in hauben:
                _zwiebelhaube(h, schub, sektor, lege)
                zaehler["zwiebelhaube"] = zaehler.get("zwiebelhaube", 0) + 1

        if haus["id"] == KIRCHTURM:
            # Kreuz auf dem Turm: Stahl, vergoldet, 4 m hoch.
            m3 = np.array([mitte[0], oben, mitte[1]])
            for halb, auf in (((0.09, 2.0, 0.09), 2.0), ((0.75, 0.09, 0.09), 2.7)):
                q = [m3 + np.array([sx * halb[0], auf + sy * halb[1], sz * halb[2]])
                     for sx, sy, sz in ((-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1),
                                        (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1))]
                flaechen = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (1, 2, 6, 5), (0, 4, 7, 3)]
                tris = []
                for f4 in flaechen:
                    soll = np.mean([q[x] for x in f4], axis=0) - (m3 + np.array([0.0, auf, 0.0]))
                    for i, j, l2 in ((f4[0], f4[1], f4[2]), (f4[0], f4[2], f4[3])):
                        nrm = np.cross(q[j] - q[i], q[l2] - q[i])
                        tris.append((i, j, l2) if np.dot(nrm, soll) > 0 else (i, l2, j))
                lege(sektor, "Kamin", KREUZ, q, tris)

        # Kamin: knapp unter dem First der groessten Dachflaeche.
        if art == "wohnhaus":
            zaehler["kamin"] += _kamin(haus, sektor, dach, lege)

    aus = {}
    for sektor, gruppen in eimer.items():
        liste = []
        for (art, farbe), e in gruppen.items():
            liste.append((art, list(farbe), np.concatenate(e["pos"]), np.concatenate(e["idx"])))
        aus[sektor] = liste
    print("LoD2: " + ", ".join(f"{k} {v}" for k, v in zaehler.items()))
    # Schlichte Satteldaecher auf den stehen gebliebenen Wohnzeilen (siehe plane_althaeuser).
    for a, b, hinten, traufe in lod.satteldaecher:
        tiefe = np.linalg.norm(hinten)
        t, n = (b - a) / np.linalg.norm(b - a), hinten / tiefe
        first = traufe + 0.12 + tiefe * 0.5 * 0.58
        vor = 0.4

        def punkt(xz, y):
            return np.array([xz[0], y, xz[1]])

        mitte = (a + b) / 2 + hinten / 2
        sektor = (math.floor(mitte[0] / sektorgroesse), math.floor(mitte[1] / sektorgroesse))
        f0, f1 = punkt(a + hinten / 2, first), punkt(b + hinten / 2, first)
        for kante, weg in ((0.0, -vor), (tiefe, vor)):
            y = traufe + 0.12 - vor * 0.58
            p0, p1 = punkt(a + n * (kante + weg), y), punkt(b + n * (kante + weg), y)
            pkt = [p0, p1, f1, f0]
            hoch = np.cross(p1 - p0, f1 - p0)[1] > 0
            lege(sektor, "Echtdach", ersatz, pkt, [(0, 1, 2), (0, 2, 3)] if hoch else [(0, 2, 1), (0, 3, 2)])
        putz = naturputz((0.9, 0.9, 0.9), f"{a[0]:.0f}{a[1]:.0f}", False)
        for e, spitze, aussen in ((a, f0, -t), (b, f1, t)):
            pkt = [punkt(e, traufe), punkt(e + hinten, traufe), spitze]
            nrm = np.cross(pkt[1] - pkt[0], pkt[2] - pkt[0])
            lege(sektor, "Wall", putz, pkt, [(0, 1, 2) if nrm[[0, 2]] @ aussen > 0 else (0, 2, 1)])

    return aus


# Die moderne Pfarrkirche im Westen (Sechzigerjahre): Zentralbau mit zwoelfstrahligem
# Faltdach ueber einem niedrigen Umgang, daneben der freistehende Glockenturm. Sichtbeton,
# Faltdach in Zinkblech, die Giebelfelder des Faltwerks in Betonglas (Dalle de Verre).
KIRCHE_FALTWERK = "DEBY_LOD2_2413020"
KIRCHTURM = "DEBY_LOD2_2413498"
ZINKDACH = [0.47, 0.49, 0.50]
KIRCHENVORPLATZ = (-1000.0, 12.0)   # ueberdachter Gang zwischen Kirche und Pfarrheim
KREUZ = [0.62, 0.52, 0.30]

# Historische Kirchen und Kapellen (ALKIS 3041/3043) und der Mutterturm.
MUTTERTURM = "DEBY_LOD2_2412999"
MUTTERTURM_MITTE = (-439.6, -62.5)
TUFFSTEIN = [0.58, 0.57, 0.53]   # grauer Tuffquader (Mutterturm)
KIRCHENPUTZ = [[0.90, 0.87, 0.79], [0.91, 0.89, 0.84], [0.88, 0.83, 0.70]]


def ist_kirche(haus) -> bool:
    return haus["id"] == MUTTERTURM or (haus["funktion"] or "") in ("31001_3041", "31001_3043")


def _im_ring(ring, s, y) -> bool:
    drin = False
    for (s0, y0), (s1, y1) in zip(ring, np.roll(ring, -1, axis=0)):
        if (y0 > y) != (y1 > y) and s < (s1 - s0) * (y - y0) / (y1 - y0) + s0:
            drin = not drin
    return drin


def _senkrecht_im_ring(ring, s):
    """Unterste und oberste Wandkante bei s (Schnitt der Senkrechten mit dem Ring), sonst None."""
    ys = [y0 + (y1 - y0) * (s - s0) / (s1 - s0)
          for (s0, y0), (s1, y1) in zip(ring, np.roll(ring, -1, axis=0)) if (s0 > s) != (s1 > s)]
    return (min(ys), max(ys)) if len(ys) >= 2 else None


def _bogen(breite, unten, oben, schritte=8, spitz=False) -> list:
    """Rund- oder Spitzbogenoeffnung als (s, y), Mitte bei s = 0, gegen den Uhrzeigersinn."""
    r = breite / 2
    if spitz:
        kaempfer = oben - r * 3 ** 0.5
        halb = [(x, kaempfer + math.sqrt(max(0.0, 4 * r * r - (x + r) ** 2)))
                for x in np.linspace(r, 0, schritte // 2 + 1)]
        return [(-r, unten), (r, unten)] + halb + [(-x, y) for x, y in halb[-2::-1]]
    return [(-r, unten), (r, unten)] + [(r * math.cos(w), oben - r + r * math.sin(w))
                                        for w in np.linspace(0, math.pi, schritte + 1)]


# Zwiebelhauben nach Fotos (Wikimedia Commons). Lage, Schaftbreite und Hoehen aus dem LoD2;
# der Turm der Stadtpfarrkirche ist 70,6 m hoch. Mitte, Turmachse, halbe Breite, Gesims von/bis,
# Spitze, Farbe, ab welcher Hoehe die vereinfachten Flaechen entfallen.
TURMHAUBEN = {
    "DEBY_LOD2_2462047": [dict(mitte=(9.4, -160.8), achse=(7.3, 0.7), halb=3.65, gesims=(65.4, 66.5),
                               spitze=75.9, farbe=[0.17, 0.155, 0.16], ab=65.5)],
    "DEBY_LOD2_2462133": [dict(mitte=(219.0, 25.35), achse=(0.9, 5.3), halb=2.7, gesims=(81.4, 83.2),
                               spitze=93.4, farbe=[0.27, 0.44, 0.37], ab=80.0),
                          dict(mitte=(216.0, 6.55), achse=(0.9, 5.3), halb=2.7, gesims=(81.4, 83.2),
                               spitze=93.4, farbe=[0.27, 0.44, 0.37], ab=80.0)],
}
# Halbmesser und Hoehe, bezogen auf Haubenbreite und Haubenhoehe.
HAUBENPROFIL = ((0.88, 0.0), (0.98, 0.05), (1.03, 0.12), (1.02, 0.19), (0.93, 0.27), (0.76, 0.34),
                (0.55, 0.40), (0.40, 0.44), (0.34, 0.47), (0.30, 0.48), (0.30, 0.57), (0.38, 0.58),
                (0.46, 0.63), (0.47, 0.68), (0.40, 0.74), (0.27, 0.79), (0.14, 0.84), (0.06, 0.89), (0.03, 1.0))
GOLD = [0.80, 0.60, 0.22]


def _gehoert_zur_haube(h, ring, schub) -> bool:
    nah = np.linalg.norm(ring[:, [0, 2]] - np.array(h["mitte"]), axis=1).max() < h["halb"] * 1.9
    y = ring[:, 1] - schub
    return bool(nah and y.max() > h["gesims"][1] + 1.0 and y.min() > h["ab"])


def _zwiebelhaube(h, schub, sektor, lege) -> None:
    m = np.array(h["mitte"])
    t = np.array(h["achse"]) / np.linalg.norm(h["achse"])
    q = np.array([-t[1], t[0]])
    g0, g1 = (v + schub for v in h["gesims"])

    def flaeche(art, farbe, pkt, weg):
        pkt = [np.asarray(p, float) for p in pkt]
        tris = []
        for i in range(1, len(pkt) - 1):
            n = np.cross(pkt[i] - pkt[0], pkt[i + 1] - pkt[0])
            if np.linalg.norm(n) > 1e-6:
                tris.append((0, i, i + 1) if n @ weg > 0 else (0, i + 1, i))
        lege(sektor, art, farbe, pkt, tris)

    def quader(art, farbe, mitte, halb_t, halb_q, y0, y1):
        ecken = [mitte + t * a * halb_t + q * b * halb_q for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for i in range(4):
            a, b = ecken[i], ecken[(i + 1) % 4]
            weg = (a + b) / 2 - mitte
            flaeche(art, farbe, [(a[0], y0, a[1]), (b[0], y0, b[1]), (b[0], y1, b[1]), (a[0], y1, a[1])],
                    np.array([weg[0], 0.0, weg[1]]))
        flaeche("Haube", farbe, [(e[0], y1, e[1]) for e in ecken], np.array([0.0, 1.0, 0.0]))
        flaeche("Haube", farbe, [(e[0], y0, e[1]) for e in ecken], np.array([0.0, -1.0, 0.0]))

    # Kraeftiges Gesims: verdeckt die ungleich hohen Wandkronen der Vermessung.
    quader("WandKirchenputz", [0.90, 0.88, 0.82], m, h["halb"] + 0.22, h["halb"] + 0.22, g0, g1)
    hoch, seiten = h["spitze"] + schub - g1, 28

    def ring(r, y):
        return [(m[0] + r * math.cos(2 * math.pi * i / seiten), y, m[1] + r * math.sin(2 * math.pi * i / seiten))
                for i in range(seiten)]

    def drehe(profil):
        for (r0, y0, farbe), (r1, y1, _) in zip(profil, profil[1:]):
            unten, oben = ring(r0, y0), ring(r1, y1)
            for i in range(seiten):
                j = (i + 1) % seiten
                w = 2 * math.pi * (i + 0.5) / seiten
                weg = np.array([math.cos(w) * (y1 - y0), r0 - r1, math.sin(w) * (y1 - y0)])
                flaeche("Haube", farbe, [unten[i], unten[j], oben[j], oben[i]], weg)

    dunkel = [0.06, 0.06, 0.06]
    drehe([(r * h["halb"], g1 + y * hoch, dunkel if abs(y - 0.48) < 1e-6 else h["farbe"]) for r, y in HAUBENPROFIL])
    for i in range(8):      # Pfosten der Laterne vor der dunklen Glockenstube
        w = 2 * math.pi * i / 8
        quader("Haube", h["farbe"], m + 0.30 * h["halb"] * np.array([math.cos(w), math.sin(w)]), 0.10, 0.10,
               g1 + 0.475 * hoch, g1 + 0.58 * hoch)
    y = g1 + 0.97 * hoch
    drehe([(0.02, y - 0.26, GOLD), (0.19, y - 0.18, GOLD), (0.26, y, GOLD), (0.19, y + 0.18, GOLD), (0.02, y + 0.26, GOLD)])
    quader("Haube", GOLD, m, 0.045, 0.045, y + 0.2, y + 1.75)
    quader("Haube", GOLD, m, 0.42, 0.045, y + 1.10, y + 1.20)


def _uhr(setze_flaeche, mitte_s, mitte_y, r) -> None:
    for radius, farbe, dick in ((r, [0.86, 0.80, 0.62], 0.10), (r * 0.90, [0.07, 0.07, 0.08], 0.13)):
        setze_flaeche([(mitte_s + radius * math.cos(w), mitte_y + radius * math.sin(w))
                       for w in np.linspace(0, 2 * math.pi, 24, endpoint=False)], farbe, dick)
    for i in range(12):
        w = 2 * math.pi * i / 12
        c, s = math.cos(w), math.sin(w)
        setze_flaeche([(mitte_s + a * c - b * s, mitte_y + a * s + b * c)
                       for a, b in ((r * 0.70, -0.03), (r * 0.84, -0.03), (r * 0.84, 0.03), (r * 0.70, 0.03))], GOLD, 0.15)
    for w, l in ((2.45, 0.48), (0.9, 0.74)):       # zehn nach zehn
        c, s = math.cos(w), math.sin(w)
        setze_flaeche([(mitte_s + a * c - b * s, mitte_y + a * s + b * c)
                       for a, b in ((0, -0.05), (r * l, -0.03), (r * l, 0.03), (0, 0.05))], GOLD, 0.17)


def _rundfenster(lod, k, haus, kurz, setze, gotisch, zaehler) -> None:
    """Fenster in runden Bauteilen (Westrund, Apsis): deren Facetten sind einzeln zu schmal.
    Kreis durch die Facettenmitten legen und die Fenster tangential auf den Bogen setzen."""
    if len(kurz) < 8:
        return
    # Bezug ist die tiefste Facette: haus["fuss"] kennt den Hoehenschub am Hang nicht.
    sohle = min(u for _, u, _ in kurz)
    teile = [(m, u, o) for m, u, o in kurz if u < sohle + 1.5 and o - u >= 6.0]
    if len(teile) < 8:
        return
    p = np.array([m for m, _, _ in teile])

    def kreis(q):
        # Kreis nach Kasa: x^2 + z^2 + D x + E z + F = 0
        dd, ee, ff = np.linalg.lstsq(np.c_[q, np.ones(len(q))], -(q ** 2).sum(1), rcond=None)[0]
        cc = np.array([-dd / 2, -ee / 2])
        r2 = float(cc @ cc - ff)
        return (cc, math.sqrt(r2)) if r2 > 0 else (cc, 0.0)

    # Robust: aus Punkttripeln den Kreis mit den meisten Facetten waehlen (Treppentuerme,
    # Schiffsecken und Anbauten liegen daneben), dann mit allen Treffern nachrechnen.
    beste = None
    n = min(len(p), 40)
    for i in range(n):
        for j in range(i + 1, n):
            for l in range(j + 1, n):
                cc, rr = kreis(p[[i, j, l]])
                if not 2.0 < rr < 12.0:
                    continue
                treffer = int((np.abs(np.linalg.norm(p - cc, axis=1) - rr) < 0.25).sum())
                if beste is None or treffer > beste[0]:
                    beste = (treffer, cc, rr)
    if beste is None or beste[0] < 8:
        return
    nah = np.abs(np.linalg.norm(p - beste[1], axis=1) - beste[2]) < 0.25
    c, rad = kreis(p[nah])
    if not 2.0 < rad < 12.0:
        return
    nah = np.abs(np.linalg.norm(p - c, axis=1) - rad) < 0.3
    if nah.sum() < 8:
        return
    p = p[nah]
    unten = np.array([u for _, u, _ in teile])[nah]
    oben = np.array([o for _, _, o in teile])[nah]
    w = np.sort(np.arctan2(p[:, 1] - c[1], p[:, 0] - c[0]))
    # Der Bogen beginnt hinter der groessten Luecke (dort schliesst das Schiff an).
    luecken = np.diff(np.r_[w, w[0] + 2 * math.pi])
    i0 = (int(luecken.argmax()) + 1) % len(w)
    w = np.unwrap(np.r_[w[i0:], w[:i0]])
    winkel_p = np.arctan2(p[:, 1] - c[1], p[:, 0] - c[0])
    bogen = (w[-1] - w[0]) * rad
    if bogen < 3.0:
        return
    zahl = int((bogen - 2.4) // 3.4) + 1
    for s_i in range(zahl):
        th = w[0] + (1.2 + (bogen - 2.4) * ((s_i + 0.5) / zahl if zahl > 1 else 0.5)) / rad
        raus = np.array([math.cos(th), math.sin(th)])
        t = np.array([-raus[1], raus[0]])
        if lod.haus_an(*(c + raus * (rad + 0.8))) >= 0:
            continue    # dort steht das Schiff oder ein Nachbarhaus
        dort = np.abs(np.angle(np.exp(1j * (winkel_p - th)))) * rad < 1.0
        if not dort.any():
            continue
        u, o = float(unten[dort].max()), float(oben[dort].min())
        h = o - u
        if h < 6.0:
            continue
        breite = min(1.3, max(0.75, h * 0.11), rad * 0.45)
        ring = np.array([[-5.0, u], [5.0, u], [5.0, o], [-5.0, o]])
        for y1 in (0.80, 0.70, 0.60):
            if setze(t, raus, c + raus * rad, ring, 0.0,
                     _bogen(breite, u + max(h * 0.30, min(2.5, h * 0.45)), u + h * y1, spitz=gotisch), 0.17,
                     "WandKirchenfenster", [0.15, 0.16, 0.16]):
                zaehler["rundfenster"] = zaehler.get("rundfenster", 0) + 1
                break


def _kirchenfenster(lod, k, haus, gelaende, sektor, mitte, putz, lege, zaehler, schub=0.0) -> None:
    """Hohe Rundbogenfenster im Schiff, Scharten und Schalloeffnungen an Tuermen, ein Portal."""
    rahmen = [round(min(1.0, v * 0.6 + 0.37), 4) for v in putz]
    portale = []
    gotisch = haus["id"] == "DEBY_LOD2_2462047"     # Spitzbogenfenster der Stadtpfarrkirche

    def setze(t, raus, fuss2, ring, s, form, saum, art, farbe) -> bool:
        if not all(_im_ring(ring, s + p * 1.15, y + (0.25 if y > form[0][1] + 0.01 else 0.0)) for p, y in form):
            return False
        ms, my = 0.0, (form[0][1] + form[-1][1]) / 2 + 0.01
        hoch = max(y for _, y in form) - form[0][1]
        breit = form[1][0] * 2
        for teilart, ton, dick, gross in (("WandKirchenputz", rahmen, 0.05, saum), (art, farbe, 0.09, 0.0)):
            fx, fy = 1 + 2 * gross / breit, 1 + 2 * gross / hoch
            pkt = [np.array([fuss2[0] + t[0] * (s + ms + p * fx) + raus[0] * dick, my + (y - my) * fy,
                             fuss2[1] + t[1] * (s + ms + p * fx) + raus[1] * dick]) for p, y in form]
            nrm = np.cross(pkt[1] - pkt[0], pkt[4] - pkt[0])
            vorn = nrm[[0, 2]] @ raus > 0
            lege(sektor, teilart, ton, pkt, [(0, i, i + 1) if vorn else (0, i + 1, i) for i in range(1, len(pkt) - 1)])
        return True

    kurz = []   # schmale Facetten runder Bauteile: Mitte, Unterkante, Oberkante
    for f in haus["flaechen"]:
        if f["typ"] != "WallSurface":
            continue
        r = f["ringe"][0]
        if any(_gehoert_zur_haube(q, r, schub) for q in TURMHAUBEN.get(haus["id"], ())):
            continue    # diese Wand ist der Zwiebelhaube gewichen
        if np.allclose(r[0], r[-1]):
            r = r[:-1]
        xz = r[:, [0, 2]]
        d = xz[:, None] - xz[None]
        i, j = np.unravel_index((d ** 2).sum(-1).argmax(), d.shape[:2])
        a, b = xz[i], xz[j]
        laenge = float(np.linalg.norm(b - a))
        if laenge < (0.9 if haus["id"] == MUTTERTURM else 2.2):
            if haus["id"] not in (MUTTERTURM, KIRCHE_FALTWERK) and laenge > 0.2:
                kurz.append(((a + b) / 2, float(r[:, 1].min()), float(r[:, 1].max())))
            continue
        t = (b - a) / laenge
        n = _newell(r)
        raus = np.array([n[0], n[2]])
        raus /= max(np.linalg.norm(raus), 1e-9)
        m = (a + b) / 2
        # Aussen ist die Seite, auf der das Haus nicht weitergeht; bei Waenden ueber einem
        # niedrigeren Anbau liegt es beiderseits, dann gilt die Flaechennormale.
        vor, hinter = lod.haus_an(*(m + raus * 0.8)), lod.haus_an(*(m - raus * 0.8))
        if vor == k and hinter != k:
            raus, vor = -raus, hinter
        if vor >= 0 and vor != k:
            continue
        ring = np.c_[(xz - a) @ t, r[:, 1]]
        unten, oben = float(ring[:, 1].min()), float(ring[:, 1].max())
        boden = gelaende.hoehe(*(m + raus)) if vor != k else None
        if boden is not None and abs(boden - unten) < 6:
            unten = max(unten, boden)
        # Traufe: Wandhoehe nahe beider Enden; am Giebel liegt die Spitze hoeher.
        enden = [ring[np.abs(ring[:, 0] - e) < 0.6, 1].max() for e in (0.0, laenge)]
        traufe = float(min(enden))
        h = traufe - unten
        turm = laenge <= 11.0 and (h >= 15.0 or (vor == k and h >= 3.5))
        if turm:
            oben_am_turm = any(np.linalg.norm(m - np.array(q["mitte"])) < q["halb"] * 1.5
                               and traufe > q["gesims"][0] + schub - 3.0
                               for q in TURMHAUBEN.get(haus["id"], ()))
            # Zeigt die Wand zum Nachbarturm, liegt davor das Kirchendach: kein Zifferblatt.
            tuerme = [np.array(q["mitte"]) for q in TURMHAUBEN.get(haus["id"], ())]
            if any(np.linalg.norm(z - m) > 8.0 and (z - m) @ raus > 0.8 * np.linalg.norm(z - m) for z in tuerme):
                oben_am_turm = False
            if oben_am_turm:
                # Uhrblatt unter der Haube, darunter die Schalloeffnung.
                r_uhr = min(1.45, laenge * 0.24)
                s_m, y_m = laenge / 2, traufe - 2.6
                if r_uhr > 0.9 and all(_im_ring(ring, s_m + a, y_m + b) for a, b in
                                       ((r_uhr, 0), (-r_uhr, 0), (0, r_uhr), (0, -r_uhr))):
                    def scheibe(form, farbe, dick):
                        pkt = [np.array([a[0] + t[0] * s + raus[0] * dick, y, a[1] + t[1] * s + raus[1] * dick])
                               for s, y in form]
                        vorn = np.cross(pkt[1] - pkt[0], pkt[2] - pkt[0])[[0, 2]] @ raus > 0
                        lege(sektor, "Haube", farbe, pkt, [(0, i, i + 1) if vorn else (0, i + 1, i)
                                                           for i in range(1, len(pkt) - 1)])
                    _uhr(scheibe, s_m, y_m, r_uhr)
                    zaehler["turmuhr"] = zaehler.get("turmuhr", 0) + 1
                    traufe -= 3.6
            # Schalloeffnung in der Glockenstube, darunter kleine Scharten.
            if h >= 3.5 and setze(t, raus, a, ring, laenge / 2,
                                  _bogen(min(1.5, max(0.45, laenge * 0.26)), traufe - min(5.0, h * 0.8), traufe - 1.3),
                                  0.16, "Sockel", [0.06, 0.055, 0.05]):
                zaehler["glockenstube"] = zaehler.get("glockenstube", 0) + 1
            y = unten + 5.0
            while y < traufe - 8.5:
                setze(t, raus, a, ring, laenge / 2, _bogen(min(0.55, laenge * 0.45), y, y + 1.5), 0.12, "WandKirchenfenster", [0.15, 0.16, 0.16])
                y += 5.5
        elif h >= 2.6 and laenge >= 3.0:
            breite = min(1.7, max(0.75, h * 0.14))
            zahl = max(1, int(laenge // max(3.2, breite * 2.7)))
            # Obergaden ueber dem Seitenschiffdach: die Wand beginnt dort hoeher als an den Enden.
            # Eine gemeinsame Fensterreihe je Wand, bezogen auf die meistvorkommende Unterkante.
            kanten = [_senkrecht_im_ring(ring, laenge * (s_i + 0.5) / zahl) for s_i in range(zahl)]
            u_s = max(unten, float(np.median([kk[0] for kk in kanten if kk] or [unten])))
            h_s = traufe - u_s
            for s_i in range(zahl):
                s = laenge * (s_i + 0.5) / zahl
                if h_s < 2.6:
                    continue
                for y1 in (0.82, 0.70, 0.58):
                    if setze(t, raus, a, ring, s, _bogen(breite, u_s + max(h_s * 0.30, min(2.5, h_s * 0.45)), u_s + h_s * y1, spitz=gotisch), 0.17,
                             "WandKirchenfenster", [0.15, 0.16, 0.16]):
                        zaehler["kirchenfenster"] = zaehler.get("kirchenfenster", 0) + 1
                        break
        if vor != k and laenge >= 5.0:
            # Portal bevorzugt in der hoechsten Giebelwand.
            portale.append((oben - traufe, h, t, raus, a, ring, laenge, unten))
    _rundfenster(lod, k, haus, kurz, setze, gotisch, zaehler)
    for _, h, t, raus, a, ring, laenge, unten in sorted(portale, key=lambda p: (-p[0], -p[1])):
        # Im Schiff liegt die Fensterbank bei 30 % der Wandhoehe; das Portal bleibt darunter.
        hoch = min(3.4, max(2.2, h * 0.28))
        if setze(t, raus, a, ring, laenge / 2, _bogen(hoch * 0.6, unten + 0.06, unten + hoch), 0.20, "Tuer", [0.25, 0.16, 0.09]):
            zaehler["portal"] = zaehler.get("portal", 0) + 1
            break


GARAGENTORE = [[0.80, 0.80, 0.78], [0.45, 0.30, 0.18], [0.30, 0.32, 0.34], [0.62, 0.62, 0.60]]
HALLENFARBEN = [[0.62, 0.66, 0.70], [0.78, 0.79, 0.78], [0.45, 0.52, 0.48], [0.55, 0.36, 0.30], [0.36, 0.42, 0.52]]
FLACHDACH = [[0.46, 0.45, 0.43], [0.27, 0.27, 0.28], [0.30, 0.40, 0.18]]   # Kies, Bitumen, Gruendach
SCHUPPENFARBEN = [[0.52, 0.38, 0.24], [0.42, 0.30, 0.20], [0.70, 0.68, 0.64], [0.82, 0.80, 0.74], [0.55, 0.55, 0.53]]

# Gebaeudefunktion (ALKIS) -> Fassade. 31001_1000 Wohngebaeude, _2000 Gewerbe, _2463 Garage,
# _30xx oeffentlich (Schule, Kirche, Krankenhaus, Kindergarten, Polizei, Feuerwehr),
# 51009_1610 Ueberdachung, 51009_1700 Mauer, 53001_1800 Bruecke, 53009_2050 Wehr.
def ist_oeffentlich(haus) -> bool:
    """Schule, Theater, Museum, Amt, Klinik, Kirche (ALKIS 30xx/32xx): kein Geschaeftshaus."""
    return (haus["funktion"] or "").startswith(("31001_30", "31001_32"))


def hausart(haus) -> str:
    f = haus["funktion"] or ""
    dach = haus["dachart"] or ""
    flach = dach in ("1000", "2100", "2200")
    h, fl = haus["hoehe"], haus["flaeche"]
    if f.startswith("53") or f.startswith("51009_1700"):
        return "beton"
    if f.startswith("51009_1610"):
        return "dach"            # Ueberdachung, Carport: Stuetzen und Dach, keine Tore
    if f.endswith("_2463") or f.endswith("_2461") or f.endswith("_2465"):
        return "schuppen"
    if ist_oeffentlich(haus):
        if f in ("31001_3041", "31001_3043", "31001_3046"):
            return "wohnhaus"    # Kirchen klassisch
        # Stadtmuseum, Stadttheater, Schulen der Altstadt mit Steildach: Putzbauten, keine Glasbueros.
        if not flach and haus["grund"] and math.dist(haus["grund"][0][:, [0, 2]].mean(axis=0),
                                                     ALTSTADT_MITTE) < ALTSTADT_R:
            return "wohnhaus"
        return "modern"
    if f.endswith("_2000") or f.endswith("_2523") or f.endswith("_2513"):
        if fl < 45 and h < 5:
            return "schuppen"
        if flach and h > 9 and fl < 2500:
            return "modern"
        if flach or fl > 600:
            return "halle"
        return "wohnhaus"
    if f.endswith("_1000"):
        return "modern" if flach and h > 9 else "wohnhaus"
    return "halle" if flach and fl > 400 else "wohnhaus"


def _wandoben(haus, p) -> float:
    """Hoechster Wandpunkt genau an dieser Grundrissecke (Traufe bzw. Giebelfuss)."""
    best = None
    for f in haus["flaechen"]:
        if f["typ"] != "WallSurface":
            continue
        r = f["ringe"][0]
        nah = np.linalg.norm(r[:, [0, 2]] - p, axis=1) < 0.05
        if nah.any():
            y = float(r[nah, 1].max())
            best = y if best is None else max(best, y)
    return best


def _ueberstand(lod, k, pkt, n, farbe, sektor, lege) -> int:
    """Traufe: die tiefste waagerechte Kante einer Dachflaeche um UEBERSTAND in
    der Dachebene verlaengern - aber nur, wo kein Nachbardach anschliesst."""
    y_min = float(pkt[:, 1].min())
    abwaerts = np.array([0.0, -1.0, 0.0]) - n * (-n[1])
    abwaerts /= max(np.linalg.norm(abwaerts), 1e-9)
    gesetzt = 0
    for i in range(len(pkt)):
        a, b = pkt[i], pkt[(i + 1) % len(pkt)]
        if abs(a[1] - y_min) > 0.05 or abs(b[1] - y_min) > 0.05:
            continue
        if np.linalg.norm(b - a) < 0.8:
            continue
        mitte = (a + b) / 2 + abwaerts * 0.8
        nachbar = lod.haus_an(mitte[0], mitte[2])
        if nachbar >= 0 and nachbar != k:
            continue
        if nachbar == k:          # Kante liegt innen (Kehle, Anbau)
            continue
        c, d = b + abwaerts * UEBERSTAND, a + abwaerts * UEBERSTAND
        q = [a, b, c, d]
        t = [(0, 1, 2), (0, 2, 3)]
        if np.dot(np.cross(b - a, c - a), n) < 0:
            t = [(0, 2, 1), (0, 3, 2)]
        lege(sektor, "Echtdach", farbe, q, t)
        gesetzt += 1
    return gesetzt


def _kamin(haus, sektor, farbe, lege) -> int:
    daecher = [f for f in haus["flaechen"] if f["typ"] == "RoofSurface"]
    if not daecher:
        return 0
    groesste, fl, nn = None, 0.0, None
    for f in daecher:
        r = f["ringe"][0]
        n = _newell(r)
        a = np.linalg.norm(n)
        if a < 1e-9:
            continue
        n = n / a
        if abs(n[1]) > 0.97 or abs(n[1]) < 0.3:
            continue
        if a / 2 > fl:
            groesste, fl, nn = r, a / 2, (n if n[1] > 0 else -n)
    if groesste is None or fl < 25:
        return 0
    r = groesste
    oben = float(r[:, 1].max())
    first = r[np.abs(r[:, 1] - oben) < 0.05]
    if len(first) < 2:
        return 0
    t = 0.25 + 0.5 * _streuung(haus["id"])
    p = first[0] + (first[-1] - first[0]) * t
    abwaerts = np.array([0.0, -1.0, 0.0]) - nn * (-nn[1])
    abwaerts /= max(np.linalg.norm(abwaerts), 1e-9)
    p = p + abwaerts * 1.2
    s = 0.27
    y0, y1 = p[1] - 1.0, oben + 0.9
    ecken = [(-s, -s), (s, -s), (s, s), (-s, s)]
    pkt = [np.array([p[0] + dx, y, p[2] + dz]) for y in (y0, y1) for dx, dz in ecken]
    # Kopfplatte etwas breiter.
    w = s + 0.06
    pkt += [np.array([p[0] + dx * w / s, y1 + 0.08, p[2] + dz * w / s]) for dx, dz in ecken]
    tris = []
    for i in range(4):
        j = (i + 1) % 4
        tris += [(i, j, 4 + j), (i, 4 + j, 4 + i)]          # Seiten
        tris += [(4 + i, 4 + j, 8 + j), (4 + i, 8 + j, 8 + i)]
    tris += [(8, 10, 9), (8, 11, 10)]
    # Wicklung nach aussen pruefen (Mittelpunkt innen).
    m = np.mean(pkt, axis=0)
    fertig = []
    for a, b, c in tris:
        nrm = np.cross(pkt[b] - pkt[a], pkt[c] - pkt[a])
        mitte = (pkt[a] + pkt[b] + pkt[c]) / 3
        fertig.append((a, b, c) if np.dot(nrm, mitte - m) > 0 else (a, c, b))
    lege(sektor, "Kamin", [0.55, 0.36, 0.28], pkt, fertig)
    return 1
