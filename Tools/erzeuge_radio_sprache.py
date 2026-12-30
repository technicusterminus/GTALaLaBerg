#!/usr/bin/env python3
"""Radio mit Charakter: Moderation je Sender, satirische Lokalwerbung und Nachrichten, die auf
das Spiel reagieren - Texte von Claude Opus, Stimmen vom Audio-Modell, beides ueber OpenRouter.

  python3 Tools/erzeuge_radio_sprache.py texte     (schreibt Tools/radio_texte.json neu)
  python3 Tools/erzeuge_radio_sprache.py stimmen   (vertont fehlende Zeilen)
  python3 Tools/erzeuge_radio_sprache.py           (beides, Texte nur, wenn sie fehlen)

Die Texte liegen in Tools/radio_texte.json und duerfen von Hand verbessert werden; geaenderte
Zeilen bekommen eine neue Kennung und werden beim naechsten Lauf neu vertont. Die Ogg-Dateien
landen in Content/SourceData/Generiert/radio_sprache/ (Git LFS), der Converter kopiert sie nach
Godot/daten/radio_sprache. Dateinamen: <gruppe>_<art>_<kennung>.ogg, z. B. Lech_an_3f2a.ogg,
alle_werbung_91c0.ogg, alle_nachrichten_07de.ogg, ereignis_panzer_5b1e.ogg (radio.gd sucht so).
Danach Godot/pruefung/radio_pegel.gd mit -- --schreibe laufen lassen: gleicht die Lautstaerken an.
Kosten: Texte rund 0,10 USD, Stimmen rund 0,0005 USD je Zeile.
"""
import hashlib
import json
import os
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from erzeuge_sprache import BEKANNTE, ogg  # noqa: E402

import base64  # noqa: E402
import urllib.request  # noqa: E402

WURZEL = Path(__file__).resolve().parent.parent
TEXTE = WURZEL / "Tools" / "radio_texte.json"
ZIEL = WURZEL / "Content" / "SourceData" / "Generiert" / "radio_sprache"
TEXTMODELL = "anthropic/claude-opus-5.5"
STIMMMODELL = "openai/gpt-audio-mini"

## Sender (Namen wie in Godot/scripts/radio.gd) mit Moderator und Stimme.
SENDER = {
    "Blasmusik": ("ash", "Sepp Hubinger, gemuetlicher oberbayerischer Volksmusik-Moderator, "
                  "warm, ein bisschen langsam, stark bayerisch, liebt Blechblaeser und Brotzeit"),
    "Klassik": ("sage", "Dr. Annette Lerch, Klassik-Moderatorin, gebildet, leise, trocken-ironisch, "
                "nennt nie echte Komponisten falsch, schwaermt fuer den Lech als 'Moldau Bayerns'"),
    "Lech": ("nova", "Kiki vom Lech, junge, schnelle Pop-Moderatorin vom Lokalsender, frech, "
             "gut gelaunt, ein bisschen Landsberger Dialekt"),
    "Elektronische Nachtfahrt": ("echo", "DJ Nebel, Nacht-Moderator fuer elektronische Musik, "
                                 "leise, tief, langsam, philosophisch, fast fluesternd"),
}
NACHRICHTEN = ("onyx", "sachlicher Nachrichtensprecher eines Lokalradios, klar, neutral, mit einer "
               "Spur Ironie bei kuriosen Meldungen")
WERBESTIMMEN = ["fable", "ballad", "coral", "shimmer", "verse"]
EREIGNISSE = {
    "autodiebstahl": "in Landsberg wurde gerade ein Auto am helllichten Tag gestohlen",
    "schiesserei": "jemand hat in der Stadt mit Farbkugeln auf Passanten geschossen",
    "unfall": "ein Fahrer hat einen Fussgaenger angefahren und ist weitergefahren",
    "polizei": "jemand hat auf eine Polizeistreife geschossen (mit Farbkugeln)",
    "verfolgung": "die Polizei liefert sich eine wilde Verfolgungsjagd durch die Stadt",
    "revier": "eine Bande hat ein ganzes Viertel mit ihren Farben uebersprueht und uebernommen",
    "panzer": "ein Panzer faehrt durch die Landsberger Innenstadt",
}

AUFTRAG = """Schreibe Radiotexte fuer das satirische Open-World-Spiel "GTA LaLaBerg", das in
Landsberg am Lech (Oberbayern) spielt. Ton: wie die Radiosender in GTA - bissig, absurd,
liebevoll-boese, aber ohne Beleidigungen echter Personen, ohne echte Firmen- oder Markennamen
(nur erfundene Geschaefte), keine Gewaltverherrlichung, keine Politik. Lokalkolorit: Lech,
Lechwehr, Hauptplatz, Bayertor, Schmalzturm, Mutterturm, Klinikum, Inselbad, Katharinenvorstadt,
Spaetzle, Brotzeit, Blasmusik, Touristen, Parkplatznot, Baustellen. Jede Zeile ist ein fertiger,
gesprochener Text auf Deutsch (eine Moderation 1-3 Saetze, eine Werbung 3-5 Saetze, eine Meldung
2-3 Saetze), ohne Regieanweisungen, ohne Anfuehrungszeichen.

Gib NUR gueltiges JSON zurueck, genau in dieser Form:
{
  "sender": {
%s
  },
  "werbung": [10 Werbespots fuer erfundene Landsberger Geschaefte],
  "nachrichten": [8 kuriose Lokalnachrichten aus Landsberg ohne Bezug zum Spieler],
  "ereignisse": {
%s
  }
}"""


def frage_texte() -> dict:
    sender = ",\n".join('    "%s": [10 Moderationen von %s, zwischen zwei Titeln: Ansagen, Wetter, '
                        'Gruesse, Gedanken, Ueberleitungen]' % (n, art) for n, (_, art) in SENDER.items())
    ereignisse = ",\n".join('    "%s": [3 Eilmeldungen, wenn %s - ohne den Taeter zu kennen]' % (k, v)
                            for k, v in EREIGNISSE.items())
    body = {"model": TEXTMODELL, "max_tokens": 12000, "reasoning": {"effort": "low"},
            "messages": [{"role": "user", "content": AUFTRAG % (sender, ereignisse)}]}
    antwort = _post(body)
    text = antwort["choices"][0]["message"]["content"].strip()
    if text.startswith("```"):
        text = text.split("\n", 1)[1].rsplit("```", 1)[0]
    daten = json.loads(text)
    print("LALABERG_RADIOTEXTE Kosten", antwort.get("usage", {}).get("cost"))
    return daten


def _post(body: dict) -> dict:
    anfrage = urllib.request.Request(
        "https://openrouter.ai/api/v1/chat/completions", data=json.dumps(body).encode(),
        headers={"Content-Type": "application/json", "Authorization": "Bearer "
                 + os.environ.get("OPENROUTER_API_KEY", "proxy-injected")})
    with urllib.request.urlopen(anfrage, timeout=600) as r:
        return json.load(r)


def sprich(stimme: str, art: str, text: str, beruf: str = "Radiosprecher") -> bytes:
    """Wie erzeuge_sprache.sprich, aber mit freier Rolle (Radiomoderation, Werbung, Passanten)."""
    stimme = stimme if stimme in BEKANNTE else "alloy"
    auftrag = ("Du bist " + beruf + ". Sprich den folgenden deutschen Text genau so, ohne etwas "
               "hinzuzufuegen oder wegzulassen, in der Rolle: %s. Nur den Text sprechen, kein "
               "Kommentar.\n\nTEXT: %s" % (art, text))
    body = {"model": STIMMMODELL, "modalities": ["text", "audio"], "stream": True,
            "audio": {"voice": stimme, "format": "pcm16"},
            "messages": [{"role": "user", "content": auftrag}]}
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
    # 24 kHz, 16 Bit: Schneller als 30 Zeichen je Sekunde spricht niemand, dann ist die Aufnahme abgebrochen.
    if len(daten) < len(text) / 30 * 48000:
        raise RuntimeError("Aufnahme abgebrochen")
    return daten


def auftraege(t: dict):
    """(Dateiname, Stimme, Rolle, Text) fuer jede Zeile; die Kennung haengt am Text."""
    def kennung(text):
        return hashlib.sha1(text.encode()).hexdigest()[:4]
    for name, zeilen in t["sender"].items():
        stimme, art = SENDER.get(name, ("alloy", "Radiomoderator"))
        for z in zeilen:
            yield ("%s_an_%s.ogg" % (name.replace(" ", "-"), kennung(z)), stimme, art, z)
    for i, z in enumerate(t["werbung"]):
        yield ("alle_werbung_%s.ogg" % kennung(z), WERBESTIMMEN[i % len(WERBESTIMMEN)],
               "Werbesprecher eines Lokalradios, ueberdreht und schnell, wie ein Werbespot", z)
    for z in t["nachrichten"]:
        yield ("alle_nachrichten_%s.ogg" % kennung(z), NACHRICHTEN[0], NACHRICHTEN[1], z)
    for art, zeilen in t["ereignisse"].items():
        for z in zeilen:
            yield ("ereignis_%s_%s.ogg" % (art, kennung(z)), NACHRICHTEN[0],
                   NACHRICHTEN[1] + ", Eilmeldung", z)


def vertone(t: dict) -> None:
    ZIEL.mkdir(parents=True, exist_ok=True)
    liste = list(auftraege(t))

    def eine(a):
        datei, stimme, art, text = a
        pfad = ZIEL / datei
        if pfad.exists():
            return "vorhanden"
        fehler = ""
        for _ in range(3):
            try:
                ogg(sprich(stimme, art, text), pfad)
                return "ok"
            except Exception as e:  # eine Zeile stoppt die uebrigen nicht
                fehler = str(e)
        return "FEHLER " + fehler
    with ThreadPoolExecutor(6) as pool:
        erg = list(pool.map(eine, liste))
    print("LALABERG_RADIOSPRACHE zeilen=%d ok=%d vorhanden=%d fehler=%d" % (
        len(liste), erg.count("ok"), erg.count("vorhanden"),
        sum(1 for r in erg if r.startswith("FEHLER"))))


def main() -> None:
    was = sys.argv[1] if len(sys.argv) > 1 else "alles"
    if was == "texte" or (was == "alles" and not TEXTE.exists()):
        TEXTE.write_text(json.dumps(frage_texte(), ensure_ascii=False, indent=1), encoding="utf-8")
    if was in ("stimmen", "alles"):
        vertone(json.loads(TEXTE.read_text(encoding="utf-8")))


if __name__ == "__main__":
    main()
