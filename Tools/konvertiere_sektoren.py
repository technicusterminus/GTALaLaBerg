#!/usr/bin/env python3
"""Wandelt die Stadtsektoren (Content/SourceData/Sectors/*.json) in das kompakte
Binaerformat, das das Godot-Projekt unter Godot/ direkt einliest.

Aufruf:  python3 Tools/konvertiere_sektoren.py

Koordinaten: Die Quelle liegt in Zentimetern, x vorwaerts, y rechts, z oben.
Godot bekommt Meter und (x, z, y), also y nach oben. Die Achsen werden dabei
getauscht (Determinante -1); das gleicht den Wechsel von Unreals linkshaendigem
zum rechtshaendigen Godot-System aus. Die Wicklung muss dabei gedreht werden:
nach dem Achsentausch laeuft sie gegen den Uhrzeigersinn, Godot erwartet die
Vorderseite im Uhrzeigersinn. Ohne Drehung traegt der Boden von oben nicht
(Kollisionsform) und liegt mit der Rueckseite nach oben. Gemessen am Spawn:
Normale vorher +1, nachher -1 (rechtshaendig gerechnet, Godot-Vorderseite).

Je Sektor entstehen zwei Dateien in Godot/daten/sektoren/:
  <id>.msh  je Abschnitt hintereinander: float32 Positionen (3 je Ecke),
            dann int32 Indizes
  <id>.col  float32, 9 je Dreieck (Kollision: Boden, Strassen, Waende ...)
sowie Godot/daten/sektoren.json als Verzeichnis dazu.
"""
import json
import re
import shutil
import sys
from pathlib import Path

import numpy as np

WURZEL = Path(__file__).resolve().parent.parent
QUELLE = WURZEL / "Content" / "SourceData"
ZIEL = WURZEL / "Godot" / "daten"

# Diese Abschnittsarten tragen: man steht darauf oder stoesst dagegen.
KOLLISION = {"Ground", "Road", "Sidewalk", "Gehweg", "Plaza", "Wall", "Sockel", "Roof", "Rail", "Stone"}
# "Giebel" entsteht erst hier (siehe genaue_art) und traegt wie die Wand.
KOLLISION_GENAU = KOLLISION | {"Giebel"}


def art(name: str) -> str:
    return re.sub(r"_.*", "", name)


def genaue_art(name: str, pos: np.ndarray, idx: np.ndarray) -> str:
    """Wie art(), aber mit einer Korrektur: der Exporter (prepare-stadt.cjs) legt
    die Giebeldreiecke unter "Sockel" ab - sie bekommen dort nur eine eigene Farbe.
    Fuer den Shader sind Sockel und Giebel aber zweierlei: unten Naturstein, oben
    Putz mit Fenstern. Merkmal: ein Sockelband steht 10 cm vor der Wand und hat
    deshalb eine waagerechte Oberseite (haussband in prepare-stadt.cjs); ein
    Giebeldreieck ist rein senkrecht. Die Hoehe taugt nicht - am Hang reicht der
    Sockel bis zum Gelaende hinunter, oft mehrere Meter."""
    a = art(name)
    if a != "Sockel" or len(idx) == 0:
        return a
    d = pos[idx.reshape(-1, 3)].astype(np.float64)
    nrm = np.cross(d[:, 1] - d[:, 0], d[:, 2] - d[:, 0])
    laenge = np.linalg.norm(nrm, axis=1)
    gueltig = laenge > 1e-9
    waagerecht = np.abs(nrm[gueltig, 1]) / laenge[gueltig] > 0.9
    return a if waagerecht.any() else "Giebel"


def _streuung(x: float, z: float) -> float:
    """Wie streuung() im Exporter (prepare-stadt.cjs), bitgenau mit Int32-XOR:
    gleiche Lage, gleicher Wert - so wird derselbe Baum wieder zur Fichte."""
    def runde(v):
        return int(np.floor(v + 0.5))

    def int32(v):
        v &= 0xFFFFFFFF
        return v - (1 << 32) if v >= (1 << 31) else v
    h = abs(int32(int32(runde(x * 7.3) * 73856093) ^ int32(runde(z * 7.3) * 19349663)))
    return (h % 1000) / 1000


def baeume_aus_staemmen(pos: np.ndarray, idx: np.ndarray) -> list:
    """Die Baumstandorte stecken in den Staemmen der Daten: je Baum ein
    fuenfseitiger Kegelstumpf (zehn Ecken, siehe prepare-stadt.cjs). Je
    zusammenhaengendem Stamm: Fusspunkt, Groesse und der Streuwert, aus dem der
    Exporter Laub- oder Nadelbaum gewaehlt hat. Liste aus [x, y, z, groesse, t]."""
    eltern = np.arange(len(pos))

    def wurzel(i):
        while eltern[i] != i:
            eltern[i] = eltern[eltern[i]]
            i = eltern[i]
        return i
    for d in idx.reshape(-1, 3):
        a, b, c = wurzel(d[0]), wurzel(d[1]), wurzel(d[2])
        eltern[b] = a
        eltern[wurzel(c)] = a
    gruppen = {}
    for i in range(len(pos)):
        gruppen.setdefault(wurzel(i), []).append(i)
    liste = []
    for ecken in gruppen.values():
        p = pos[ecken]
        unten_y = p[:, 1].min()
        unten = p[p[:, 1] < unten_y + 0.05]
        oben = p[p[:, 1] > p[:, 1].max() - 0.05]
        mx, mz = float(unten[:, 0].mean()), float(unten[:, 2].mean())
        r_oben = float(np.hypot(oben[:, 0] - oben[:, 0].mean(), oben[:, 2] - oben[:, 2].mean()).mean())
        groesse = max(0.4, r_oben / 0.16)
        t = _streuung(mx + 605.0, mz - 100.0)
        liste.append([round(mx, 2), round(float(unten_y) + 0.2, 2), round(mz, 2), round(groesse, 2), round(t, 3)])
    return liste


def nach_godot(p: np.ndarray) -> np.ndarray:
    """(n*3) Zentimeter in Unreal-Achsen -> (n,3) Meter in Godot-Achsen."""
    v = p.reshape(-1, 3).astype(np.float64) / 100.0
    return v[:, [0, 2, 1]].astype(np.float32)


def main() -> int:
    manifest_pfad = QUELLE / "Sectors" / "manifest.json"
    if not manifest_pfad.exists() or manifest_pfad.stat().st_size < 1000:
        print("manifest.json fehlt oder ist nur ein LFS-Platzhalter: git lfs pull ausfuehren", file=sys.stderr)
        return 1
    manifest = json.loads(manifest_pfad.read_text())
    (ZIEL / "sektoren").mkdir(parents=True, exist_ok=True)

    verzeichnis = []
    summe_msh = summe_col = dreiecke = 0
    for eintrag in manifest["sectors"]:
        daten = json.loads((QUELLE / "Sectors" / eintrag["file"]).read_text())
        abschnitte = []
        kollision = []
        baeume = []
        with open(ZIEL / "sektoren" / f"{eintrag['id']}.msh", "wb") as msh:
            for a in daten["sections"]:
                pos = nach_godot(np.asarray(a["positions"], dtype=np.float64))
                idx = np.asarray(a["indices"], dtype=np.int32)
                if len(idx) % 3 or idx.max(initial=-1) >= len(pos):
                    raise ValueError(f"{eintrag['id']}/{a['name']}: Indizes passen nicht zu den Ecken")
                idx = np.ascontiguousarray(idx.reshape(-1, 3)[:, [0, 2, 1]]).reshape(-1)
                msh.write(pos.tobytes())
                msh.write(idx.tobytes())
                abschnitte.append({"n": a["name"], "a": genaue_art(a["name"], pos, idx),
                                   "c": [round(float(x), 4) for x in a["color"][:3]],
                                   "v": len(pos), "i": len(idx)})
                dreiecke += len(idx) // 3
                if art(a["name"]) == "Trunk":
                    baeume += baeume_aus_staemmen(pos, idx.reshape(-1, 3)[:, [0, 2, 1]].reshape(-1))
                if art(a["name"]) in KOLLISION:  # Giebel stecken im Sockel-Namen
                    kollision.append(pos[idx])
        flaechen = np.concatenate(kollision) if kollision else np.zeros((0, 3), np.float32)
        (ZIEL / "sektoren" / f"{eintrag['id']}.col").write_bytes(flaechen.tobytes())
        summe_msh += (ZIEL / "sektoren" / f"{eintrag['id']}.msh").stat().st_size
        summe_col += flaechen.nbytes
        b = eintrag["boundsCm"]
        verzeichnis.append({"id": eintrag["id"], "index": eintrag["index"],
                            "grenzen": [b[0] / 100, b[1] / 100, b[2] / 100, b[3] / 100],
                            "kollision_ecken": int(len(flaechen)), "abschnitte": abschnitte,
                            "baeume": baeume})

    spawn = manifest["spawn"]
    (ZIEL / "sektoren.json").write_text(json.dumps({
        "sektorgroesse": manifest["cellSizeCm"] / 100,
        "spawn": {"name": spawn["name"], "x": spawn["x"] / 100, "y": spawn["z"] / 100,
                  "z": spawn["y"] / 100, "blick": spawn.get("blick", 0)},
        "sektoren": verzeichnis}, separators=(",", ":")))

    # Kleine Datensaetze unveraendert mitnehmen; die Skripte lesen sie aus res://daten.
    for datei in ("Orte/orte.json", "Fahrzeug/wagen.json", "Verkehr/verkehr.json", "Verkehr/netz.json",
                  "Story/drehbuch.json", "Story/missionen.json"):
        shutil.copy(QUELLE / datei, ZIEL / Path(datei).name)

    # Karte: die kleine Vorlage (3 m je Pixel) reicht fuer Mini- und Vollkarte.
    karte = QUELLE / "Karte" / "karte-klein.png"
    if karte.stat().st_size > 1000:
        shutil.copy(karte, ZIEL / "karte.png")
        shutil.copy(QUELLE / "Karte" / "karte.json", ZIEL / "karte.json")
    else:
        print("Karte fehlt (git lfs pull --include='Content/SourceData/Karte/**')")

    # Klaenge (Schuesse, Motor, Sirene ...): gerechnet bzw. aus Tools/Sounds.
    (ZIEL / "ton").mkdir(parents=True, exist_ok=True)
    for wav in sorted((WURZEL / "Tools" / "Sounds").glob("*.wav")):
        shutil.copy(wav, ZIEL / "ton" / wav.name)

    # Modelle (Panzer, Hubschrauber, Insasse): Godot importiert FBX selbst. Liegt nur
    # der LFS-Platzhalter da (git lfs pull fehlt), wird die Datei uebersprungen.
    (ZIEL / "modelle").mkdir(parents=True, exist_ok=True)
    fehlend = []
    # Baeume aus Tools/baue_baeume.py (Blender): GLB mit eingebetteter Blatttextur.
    # ... und Wahrzeichen wie der Marienbrunnen (Tools/baue_brunnen.py).
    for glb in sorted(list((WURZEL / "Tools" / "Modelle").glob("Baum_*.glb"))
                      + list((WURZEL / "Tools" / "Modelle").glob("Brunnen_*.glb"))):
        shutil.copy(glb, ZIEL / "modelle" / glb.name)
    for fbx in sorted((WURZEL / "Tools" / "Modelle").glob("*.fbx")):
        if fbx.stat().st_size < 1000:
            fehlend.append(fbx.name)
            continue
        shutil.copy(fbx, ZIEL / "modelle" / fbx.name)
    # Menschenfiguren (Quaternius, CC0) mit allen Animationen im Rig.
    for rel in ("People/Casual/Casual.fbx", "People/Worker/Worker.fbx", "Waffen/Pistol.glb",
                "Waffen/Smg.glb", "Waffen/Shotgun.glb", "Waffen/RocketLauncher.glb"):
        quelle = QUELLE / rel
        if quelle.stat().st_size > 1000:
            shutil.copy(quelle, ZIEL / "modelle" / quelle.name)
        else:
            fehlend.append(quelle.name)
    if fehlend:
        print("Modelle fehlen (git lfs pull --include='Tools/Modelle/**'): " + ", ".join(fehlend))

    print(f"{len(verzeichnis)} Sektoren, {dreiecke} Dreiecke, "
          f"Netze {summe_msh / 1e6:.1f} MB, Kollision {summe_col / 1e6:.1f} MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
