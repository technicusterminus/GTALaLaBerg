"""Baut die Vertonung der klassischen Stadt aus den Texten der Passanten.

Beide Stadtfassungen teilen sich lediglich die Werkzeuge aus sprachsynthese.
Die Spieldateien und die Kataloge bleiben unabhängig voneinander.
"""
import argparse
import ast
import io
import json
import re
from collections import Counter
from pathlib import Path

import numpy as np
import soundfile as sf

from sprachsynthese import HZ, MODELLE, NACHBARN, lade_modell, pruefe, spreche

SPIEL = Path(__file__).resolve().parents[1] / "Godot"
ORDNER = SPIEL / "audio/stadtstimmen"
KATALOG = ORDNER / "katalog.json"


def quelle(name):
    return (SPIEL / "scripts" / f"{name}.gd").read_text("utf-8")


def liste(name, konstante):
    block = re.search(rf"(?ms)^const {konstante}\s*:=\s*(.+?^[\]}}])", quelle(name))
    if not block:
        raise ValueError(f"{konstante} in {name}.gd nicht gefunden")
    return ast.literal_eval(block[1])


def antworten(name, funktion="antwort"):
    block = re.search(rf"(?ms)^func {funktion}\(.*?(?=^func |\Z)", quelle(name))
    # Aus den Verzweigungen nur wörtliche Rede übernehmen. Die übrigen
    # Zeichenketten sind Gruppen, Berufsbezeichnungen und Wörterbuchschlüssel.
    return re.findall(r'"([^"\n]+[.!?…])"', block[0])


def paare():
    for thema, szenen in liste("hauptplatz_leben", "THEMEN").items():
        for frage, antwort in szenen:
            yield thema, frage, antwort
    for szenen in liste("hauptplatz_leben", "SZENEN"):
        for frage, antwort in szenen:
            yield "Tageszeit", frage, antwort


def dialoge():
    # Die Zeitfenster lassen vor dem Sprecherwechsel eine kleine Pause.
    for i, (thema, frage, antwort) in enumerate(paare()):
        zeit = max(1.85, min(2.85, len(frage) * 0.045))
        yield thema, frage, i, None, zeit - 0.09
        yield thema, antwort, i + 1, "neutral", 2.46
    for ort, feld, erste, zweite in (
        ("brueckenleben", "GESPRAECHE", 2.25, 2.90),
        ("frieda_weber", "ZAUNPLAUSCH", 2.35, 3.10),
        ("klinikleben", "DIALOGE", 2.40, 2.90),
    ):
        for i, (frage, antwort) in enumerate(liste(ort, feld)):
            yield ort, frage, i + 2, None, erste
            yield ort, antwort, i + 3, "neutral", zweite

    begruessung = re.search(r'ziel\.begegne\(spieler,\s*"([^"]+)"', quelle("hauptplatz_leben"))
    yield "Begrüßung", begruessung[1], 0, "neutral", 0.89
    for name, funktion in (("hauptplatz_leben", "_lokale_antwort"),
                           ("stadtalltag", "antwort"), ("tagesweg", "antwort")):
        for i, satz in enumerate(antworten(name, funktion)):
            yield name, satz, i, "neutral" if i % 2 else None, 3.20
    arbeit = re.search(r"(?ms)^const ANTWORTEN\s*:=\s*(\[.*?\])", quelle("stadtalltag"))
    for i, satz in enumerate(ast.literal_eval(arbeit[1])):
        yield "Arbeitsplatz", satz, i, None, 3.20
    for i, vorhaben in enumerate(liste("stadtalltag", "VORHABEN")):
        for satz in vorhaben:
            yield "Vorhaben", satz, i, None, 3.20

    # Der Name ist Teil der Einblendung, wird aber nicht mitgesprochen.
    stimmen = {"Mira": 1, "Toni": 0, "Elif": 3, "Ben": 4, "Rosa": 5, "Niko": 2,
               "Samira": 1, "Max": 0, "Anni": 3, "Luis": 4, "Nora": 5, "Piet": 2}
    for name, _, _, _, *saetze in liste("nachbarn", "LEUTE"):
        for satz in saetze:
            yield "Nachbarn", f"{name} · {satz}", stimmen[name], None, 3.20

    reaktionen = {
        "bedroht": ("surprised", 2.50), "rempeln": ("angry", 2.10),
        "rempeln_leicht": ("surprised", 1.50), "zeuge": ("surprised", 1.90),
    }
    for art, gruppe in liste("reaktionen", "SPRUECHE").items():
        ton, grenze = reaktionen[art]
        for i, satz in enumerate(gruppe):
            yield art, satz, i, ton, grenze


def aufnahme(stimmen, text, nummer, ton, grenze):
    gesprochen = text.split(" · ")[-1].replace("REWE", "Rewe").replace("'s", "s")
    klang = NACHBARN[nummer % len(NACHBARN)]
    daten = spreche(stimmen, gesprochen, klang, ton, grenze)
    # Sehr kurze Ausrufe wie „Oha“ dürfen ruhig ausklingen.
    signal, hz = sf.read(io.BytesIO(daten))
    rest = round(0.82 * HZ) - len(signal)
    if rest > 0:
        ziel = io.BytesIO()
        sf.write(ziel, np.pad(signal, (0, rest)), hz, format="OGG", subtype="VORBIS")
        daten = ziel.getvalue()
    return daten


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    modus = parser.add_mutually_exclusive_group(required=True)
    modus.add_argument("--modelle", type=Path, help="Ordner mit den geprüften Piper-Stimmen")
    modus.add_argument("--pruefen", action="store_true", help="Nur die gelieferten Aufnahmen prüfen")
    args = parser.parse_args()
    saetze = list(dialoge())
    katalog = {zeile[1]: f"res://audio/stadtstimmen/{nr:03d}.ogg"
               for nr, zeile in enumerate(saetze, 1)}
    if len(katalog) != len(saetze):
        raise ValueError(f"Doppelte Schlüssel: {[s for s,n in Counter(z[1] for z in saetze).items() if n > 1]}")
    if args.pruefen:
        if katalog != json.loads(KATALOG.read_text("utf-8")):
            raise ValueError("Die Dialoge und ihr Katalog stimmen nicht überein.")
    else:
        stimmen = {name: lade_modell(args.modelle, name) for name in MODELLE}
    clips, dauern = {}, []
    for _, text, nummer, ton, grenze in saetze:
        pfad = SPIEL / katalog[text].removeprefix("res://")
        daten = pfad.read_bytes() if args.pruefen else aufnahme(stimmen, text, nummer, ton, grenze)
        dauern.append(pruefe(daten, grenze, text))
        clips[pfad] = daten
    if len(set(clips.values())) != len(clips):
        raise ValueError("Mindestens zwei Audiodateien sind identisch.")
    if not args.pruefen:
        ORDNER.mkdir(parents=True, exist_ok=True)
        for pfad, daten in clips.items():
            pfad.write_bytes(daten)
        KATALOG.write_text(json.dumps(katalog, ensure_ascii=False, indent=2) + "\n", "utf-8", newline="\n")
    print(dict(Counter(satz[0] for satz in saetze)))
    print(f"{len(dauern)} Zeilen, {min(dauern):.2f} bis {max(dauern):.2f} s, zusammen {sum(dauern):.1f} s")
    print(f"{sum(map(len, clips.values())) / 1048576:.2f} MiB in {len(clips)} geprüften Sprachdateien")


if __name__ == "__main__":
    main()
