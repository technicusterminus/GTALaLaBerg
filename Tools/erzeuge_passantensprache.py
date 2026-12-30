#!/usr/bin/env python3
"""Vertont alle Saetze der Passanten (Reaktionen, Gespraeche auf Platz, Bruecke, Klinikum ...)
in acht Stimmen nach Grundmodell - ueber das Audio-Modell auf OpenRouter.

  1. Godot sammelt die Saetze aus den Skripten:
     godot --headless --path Godot -s res://werkzeuge/sammle_saetze.gd -- Tools/passanten_saetze.json
  2. python3 Tools/erzeuge_passantensprache.py

Dateien: Content/SourceData/Generiert/passanten_sprache/<stimme>_<sha1(text)[:6]>.ogg (Git LFS),
der Converter kopiert sie nach Godot/daten/passanten_sprache; Godot/scripts/passantenstimme.gd
findet sie ueber denselben Namen. Vorhandene Dateien werden nicht neu erzeugt. Kosten: rund
0,0005 USD je Satz und Stimme.
"""
import hashlib
import json
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from erzeuge_radio_sprache import sprich  # noqa: E402
from erzeuge_sprache import ogg  # noqa: E402

WURZEL = Path(__file__).resolve().parent.parent
SAETZE = WURZEL / "Tools" / "passanten_saetze.json"
ZIEL = WURZEL / "Content" / "SourceData" / "Generiert" / "passanten_sprache"

## Stimmkategorie (passantenstimme.gd) -> (Stimme, Rolle)
STIMMEN = {
    "mann_a": ("ash", "Mann um die vierzig aus Landsberg am Lech, alltaeglich, leicht bayerisch"),
    "mann_b": ("echo", "Mann um die dreissig, ruhig, Hochdeutsch mit oberbayerischem Einschlag"),
    "frau_a": ("coral", "Frau um die vierzig aus Landsberg, lebhaft, leicht bayerisch"),
    "frau_b": ("shimmer", "junge Frau, freundlich, Hochdeutsch"),
    "senior": ("fable", "alter Mann, brummig, langsam, stark bayerisch"),
    "seniorin": ("ballad", "aeltere Dame, resolut, etwas schrill, bayerisch"),
    "kind": ("nova", "Kind von etwa neun Jahren, hell, schnell, aufgeregt"),
    "jung": ("sage", "Jugendliche, genervt, schnell, cool"),
}


def main() -> None:
    saetze = [e["text"] for e in json.loads(SAETZE.read_text(encoding="utf-8"))]
    # Sprechchoere (nur Grossbuchstaben) rufen Figuren ohne Passanten-Stimme.
    saetze = sorted({s for s in saetze if not s.isupper()})
    ZIEL.mkdir(parents=True, exist_ok=True)
    auftraege = []
    for kat, (stimme, rolle) in STIMMEN.items():
        for s in saetze:
            pfad = ZIEL / ("%s_%s.ogg" % (kat, hashlib.sha1(s.encode("utf-8")).hexdigest()[:6]))
            auftraege.append((pfad, stimme, rolle, s))

    def eine(a):
        pfad, stimme, rolle, text = a
        if pfad.exists():
            return "vorhanden"
        fehler = ""
        for _ in range(3):
            try:
                ogg(sprich(stimme, rolle + ", spricht spontan auf der Strasse", text), pfad)
                return "ok"
            except Exception as e:  # ein Fehlschlag stoppt die uebrigen nicht
                fehler = str(e)
        return "FEHLER " + fehler
    with ThreadPoolExecutor(8) as pool:
        erg = list(pool.map(eine, auftraege))
    print("LALABERG_PASSANTENSPRACHE saetze=%d dateien=%d ok=%d vorhanden=%d fehler=%d" % (
        len(saetze), len(auftraege), erg.count("ok"), erg.count("vorhanden"),
        sum(1 for r in erg if r.startswith("FEHLER"))))


if __name__ == "__main__":
    main()
