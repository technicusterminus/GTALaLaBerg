#!/usr/bin/env python3
"""Vertont alle Saetze der Passanten (Reaktionen, Gespraeche auf Platz, Bruecke, Klinikum ...)
in acht Stimmen nach Grundmodell - ueber das Audio-Modell auf OpenRouter.

  1. python3 Tools/sammle_passantensaetze.py   (liest die Saetze aus Godot/scripts)
  2. python3 Tools/erzeuge_passantensprache.py [Grenze]   (Grenze: nur die ersten n Saetze, zum Probehoeren)

Dateien: Content/SourceData/Generiert/passanten_sprache/<stimme>_<sha1(text)[:6]>.ogg (Git LFS),
der Converter kopiert sie nach Godot/daten/passanten_sprache; Godot/scripts/passantenstimme.gd
findet sie ueber denselben Namen. Vorhandene Dateien werden nicht neu erzeugt. Kosten: rund
0,0005 USD je Satz und Stimme.
"""
import base64
import difflib
import hashlib
import json
import os
import subprocess
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from erzeuge_radio_sprache import STIMMMODELL  # noqa: E402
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


def sprich(stimme: str, rolle: str, text: str, zitiert: bool = False) -> bytes:
    """Nur der Satz, Wort fuer Wort: das Audiomodell neigt sonst dazu zu antworten
    ("Alles klar, ich sag's so: ...") oder weiterzureden."""
    body = {"model": STIMMMODELL, "modalities": ["text", "audio"], "stream": True,
            "audio": {"voice": stimme, "format": "pcm16"},
            "messages": [
                {"role": "system", "content":
                    "Du bist eine Sprachausgabe fuer ein Videospiel. Du sprichst exakt den Text der "
                    "Nutzernachricht, Wort fuer Wort und sonst nichts: keine Antwort, keine "
                    "Bestaetigung, kein Satz davor oder danach, nichts ergaenzen. Sprechweise: "
                    + rolle + ". Klinge wie ein Mensch auf der Strasse, nicht vorgelesen."},
                {"role": "user", "content": ("Lies wortwoertlich vor, das ist keine Frage an dich: „%s“"
                                             % text) if zitiert else text}]}
    anfrage = urllib.request.Request(
        "https://openrouter.ai/api/v1/chat/completions", data=json.dumps(body).encode(),
        headers={"Content-Type": "application/json", "Authorization": "Bearer "
                 + os.environ.get("OPENROUTER_API_KEY", "proxy-injected")})
    daten = b""
    with urllib.request.urlopen(anfrage, timeout=300) as r:
        for zeile in r:
            z = zeile.decode().strip()
            if not z.startswith("data:") or z.endswith("[DONE]"):
                continue
            for c in json.loads(z[5:]).get("choices", []):
                a = c.get("delta", {}).get("audio")
                if isinstance(a, dict) and a.get("data"):
                    daten += base64.b64decode(a["data"])
    return daten


def sprechdauer(pcm: bytes) -> float:
    """Sekunden vom ersten bis zum letzten hoerbaren Laut (24 kHz, 16 Bit mono)."""
    aus = subprocess.run(["ffmpeg", "-v", "error", "-f", "s16le", "-ar", "24000", "-ac", "1", "-i", "-",
                          "-af", "silenceremove=start_periods=1:start_threshold=-40dB:"
                          "stop_periods=-1:stop_threshold=-40dB:stop_duration=0.4,areverse,"
                          "silenceremove=start_periods=1:start_threshold=-40dB,areverse",
                          "-f", "s16le", "-"], input=pcm, capture_output=True, check=True).stdout
    return len(aus) / 48000.0


HOERMODELL = "google/gemini-3.8-flash"


def hoere(pcm: bytes) -> str:
    """Was in der Aufnahme gesprochen wird (Kontrolle gegen dazuerfundene Saetze)."""
    wav = subprocess.run(["ffmpeg", "-v", "error", "-f", "s16le", "-ar", "24000", "-ac", "1", "-i", "-",
                          "-f", "wav", "-"], input=pcm, capture_output=True, check=True).stdout
    body = {"model": HOERMODELL, "messages": [{"role": "user", "content": [
        {"type": "text", "text": "Transkribiere wortgetreu, was gesprochen wird. Nur die Transkription."},
        {"type": "input_audio", "input_audio": {"data": base64.b64encode(wav).decode(), "format": "wav"}}]}]}
    anfrage = urllib.request.Request(
        "https://openrouter.ai/api/v1/chat/completions", data=json.dumps(body).encode(),
        headers={"Content-Type": "application/json", "Authorization": "Bearer "
                 + os.environ.get("OPENROUTER_API_KEY", "proxy-injected")})
    with urllib.request.urlopen(anfrage, timeout=300) as r:
        return json.load(r)["choices"][0]["message"]["content"] or ""


def woerter(text: str) -> list:
    return "".join(c.lower() if c.isalnum() else " " for c in text).split()


def gleich(soll: str, gehoert: str) -> float:
    return difflib.SequenceMatcher(None, woerter(soll), woerter(gehoert)).ratio()


def passt(text: str, dauer: float) -> bool:
    """Ein Mensch spricht 9 bis 18 Zeichen je Sekunde; wer laenger braucht, hat etwas dazuerfunden."""
    return len(text) / 22.0 <= dauer <= 0.7 + len(text) / 9.0


def main() -> None:
    saetze = [e["text"] for e in json.loads(SAETZE.read_text(encoding="utf-8"))]
    # Sprechchoere (nur Grossbuchstaben) rufen Figuren ohne Passanten-Stimme.
    saetze = sorted({s for s in saetze if not s.isupper()})
    if len(sys.argv) > 1:
        saetze = saetze[:int(sys.argv[1])]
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
        for versuch in range(4):
            try:
                # Fragen beantwortet das Modell gern; ab dem dritten Versuch steht der Satz in Anfuehrung.
                pcm = sprich(stimme, rolle, text, versuch >= 2)
                dauer = sprechdauer(pcm)
                if not passt(text, dauer):
                    fehler = "Dauer %.1f s passt nicht zu %d Zeichen" % (dauer, len(text))
                    continue
                gehoert = hoere(pcm)
                if gleich(text, gehoert) < 0.7:
                    fehler = "gehoert: " + gehoert.strip()
                    continue
                ogg(pcm, pfad)
                return "ok"
            except Exception as e:  # ein Fehlschlag stoppt die uebrigen nicht
                fehler = str(e)
        return "FEHLER %s: %s" % (pfad.name, fehler)
    with ThreadPoolExecutor(8) as pool:
        erg = list(pool.map(eine, auftraege))
    for r in erg:
        if r.startswith("FEHLER"):
            print(r)
    print("LALABERG_PASSANTENSPRACHE saetze=%d dateien=%d ok=%d vorhanden=%d fehler=%d" % (
        len(saetze), len(auftraege), erg.count("ok"), erg.count("vorhanden"),
        sum(1 for r in erg if r.startswith("FEHLER"))))


if __name__ == "__main__":
    main()
