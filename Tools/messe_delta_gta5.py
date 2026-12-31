"""Messbarer Abstand LaLaBerg - GTA V.

  python Tools/messe_delta_gta5.py                    Bericht und Messreihe schreiben
  python Tools/messe_delta_gta5.py --nur-zeigen       nur ausgeben
  python Tools/messe_delta_gta5.py --fps LOG [LOG..]  Bildraten aus pruefung/querfahrt.gd uebernehmen

LaLaBerg wird bei jedem Lauf neu aus Skripten und Spieldaten gezaehlt, GTA V steht mit
Quellen in Docs/Delta/gta5_referenz.json. Deckung = LaLaBerg / GTA V; bei Spannen gelten
beide Enden. Der Gesamtwert ist das geometrische Mittel der Umfangswerte, je Wert bei
100 % gekappt: ein starker Bereich kann einen schwachen nicht verstecken.
Umfang ist nicht Qualitaet: Bild, Fahrgefuehl und KI misst dieses Werkzeug nicht.
"""
import json
import math
import re
import statistics
import subprocess
import sys
from datetime import date
from pathlib import Path

W = Path(__file__).resolve().parents[1]
S = W / "Godot/scripts"
D = W / "Docs/Delta"


def daten(name):
    return json.loads((W / "Godot/daten" / name).read_text("utf8"))


def skript(name):
    return (S / name).read_text("utf8")


def liste(name, konstante):
    return re.findall(r'"([^"]+)"', re.search(konstante + r"\s*:=\s*\[([^\]]*)\]", skript(name))[1])


def flaeche():
    # Vereinigung aus Stadtkarte und Fuchstalkacheln im 10-m-Raster, nichts doppelt.
    k = daten("karte.json")
    m = k["cmProPixel"] / 100
    felder = {(x, z) for x in range(int(k["x0"] / 1000), int(k["x0"] / 1000 + k["breite"] * m / 10))
              for z in range(int(k["y0"] / 1000), int(k["y0"] / 1000 + k["hoehe"] * m / 10))}
    for p in (W / "Godot/strecke/fuchstal").glob("*_*.bin"):
        x, z = map(int, p.stem.split("_"))
        felder |= {(math.floor(x / 10) + i, math.floor(z / 10) + j) for i in range(40) for j in range(40)}
    return round(len(felder) / 1e4, 1)


def fahrzeuge():
    fahrwerk = re.search(r"const FAHRWERK := \{(.*?)\n\}", skript("auto.gd"), re.S)[1]
    aufbau = re.search(r"const TYPEN := \{(.*?)\n\}", skript("lieferaufbau.gd"), re.S)[1]
    boden = set(re.findall(r'"(\w+)":', fahrwerk)) | set(re.findall(r'"(\w+)":', aufbau))
    return len(boden) + 4          # Panzer, Hubschrauber, zwei Sportflugzeuge


def strassen():
    n = daten("netz.json")
    p, e = n["p"], n["e"]
    paare = {tuple(sorted(e[i:i + 2])) for i in range(0, len(e) - 2, 3)}
    return round(sum(math.hypot(p[3 * a] - p[3 * b], p[3 * a + 1] - p[3 * b + 1]) for a, b in paare) / 1e5, 1)


def bahn():
    km = 0
    for name, feld in (("rueckweg.json", "gleis"), ("fuchstalbahn.json", "achse")):
        g = json.loads((W / "Godot/strecke" / name).read_text("utf8"))[feld]
        km += sum(math.dist(a, b) for a, b in zip(g, g[1:])) / 1000
    return round(km, 1)


def zaehle(fps):
    v = daten("verkehr.json")
    werte = {
        "flaeche": ("Spielfläche", "km²", flaeche()),
        "hauptmissionen": ("Hauptmissionen", "", len(daten("drehbuch.json")["missionen"])),
        "nebenmissionen": ("Nebenmissionen", "", len(daten("missionen.json")["missionen"])),
        "figuren": ("Spielbare Figuren", "", len(liste("figurenwahl.gd", "NAMEN"))),
        "fahrzeuge": ("Benutzbare Fahrzeugtypen", "", fahrzeuge()),
        "waffen": ("Waffen", "", len(liste("waffe.gd", "NAMEN"))),
        "radio": ("Radiosender", "", len(liste("radio.gd", "SENDER"))),
        "sammelbares": ("Sammelobjekte", "", int(re.search(r"const ANZAHL := (\d+)", skript("farbdosen.gd"))[1])),
        "tageslaenge": ("Länge eines Spieltags", "min",
                        round(24 / float(re.search(r"var minuten_je_sekunde := ([\d.]+)", skript("wetter.gd"))[1]))),
    }
    if fps:
        werte["bildrate"] = ("Bildrate in der Messfahrt", "FPS", fps)
    bord = json.loads((W / "Godot/strecke/strassenparker.json").read_text("utf8"))
    ohne = {"Straßennetz": f"{strassen()} km", "Benannte Straßen": len(daten("orte.json")["strassen"]),
            "Bahnstrecke": f"{bahn()} km", "Kreuzungen": len(v["kreuzungen"]), "Ampeln": len(v["ampeln"]),
            "Fahrende KI-Autos": len(v["autos"]), "Geparkte Autos": len(v["geparkt"]) + len(bord["geparkt"]) - len(bord["entfernt"])}
    return werte, ohne


def fps_aus(logs):
    # Je Lauf die Gesamtbilder durch die Gesamtzeit; zwischen Laeufen der Median.
    laeufe = []
    for p in logs:
        t = Path(p).read_text("utf8", errors="replace")
        m = re.findall(r"QUER Gesamt.*?FPS=([\d.]+)", t) or re.findall(r"QUER .*?FPS=([\d.]+)", t)
        if m:
            laeufe.append(statistics.harmonic_mean(map(float, m)))
    return round(statistics.median(laeufe), 1) if laeufe else None


def zahl(x):
    return f"{x:g}".replace(".", ",")


def main():
    arg = sys.argv[1:]
    fps = fps_aus(arg[arg.index("--fps") + 1:]) if "--fps" in arg else None
    reihe = D / "messreihe.json"
    alt = json.loads(reihe.read_text("utf8")) if reihe.exists() else []
    fps_vom = str(date.today())
    if fps is None and alt:
        # Ohne neue Messfahrt gilt der letzte Wert weiter, mit seinem eigenen Datum.
        fps = alt[-1]["werte"].get("bildrate")
        fps_vom = alt[-1].get("bildrate_vom", alt[-1]["datum"])
    ref = json.loads((D / "gta5_referenz.json").read_text("utf8"))
    werte, ohne = zaehle(fps)
    zeilen, deckung = [], []
    for k, (name, einheit, l) in werte.items():
        g = ref["werte"][k]
        lo, hi = l / g["bis"], l / g["von"]
        if k not in ("tageslaenge", "bildrate"):
            deckung.append((min(1, lo), min(1, hi)))
        spanne = zahl(g["von"]) if g["von"] == g["bis"] else f'{zahl(g["von"])}–{zahl(g["bis"])}'
        prozent = f"{lo:.0%}" if round(lo, 2) == round(hi, 2) else f"{lo * 100:.0f}–{hi:.0%}"
        fehlt = (g["von"] - l, g["bis"] - l)
        delta = "erreicht" if fehlt[1] <= 0 else f"−{zahl(round(fehlt[1], 1))}" if fehlt[0] == fehlt[1] else \
            f"{'0' if fehlt[0] <= 0 else '−' + zahl(round(fehlt[0], 1))} bis −{zahl(round(fehlt[1], 1))}"
        quellen = ", ".join(f"[{i + 1}]({q})" for i, q in enumerate(g["quellen"]))
        zeilen.append(f"| {name} | {zahl(l)} {einheit} | {spanne} {einheit} | {delta} | {prozent.replace('%', ' %')} | {quellen} |")
    gm = [math.exp(sum(math.log(d[i]) for d in deckung) / len(deckung)) for i in (0, 1)]
    stand = subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=W, capture_output=True, text=True).stdout.strip()
    text = f"""# Delta LaLaBerg – GTA V

Erzeugt mit `python Tools/messe_delta_gta5.py` am {date.today():%d.%m.%Y}, Ausgangsstand `{stand}`.

**Umfang insgesamt: {gm[0] * 100:.0f}–{gm[1] * 100:.0f} % von GTA V** (geometrisches Mittel der {len(deckung)} Umfangswerte, je Wert höchstens 100 %).

| Messgröße | LaLaBerg | GTA V | Es fehlen | Deckung | Quelle |
|---|---|---|---|---|---|
""" + "\n".join(zeilen) + f"""

Tageslänge und Bildrate zählen nicht zum Umfang. Für GTA V stehen 30 FPS (ursprüngliche Konsolen) und
60 FPS (Leistungsmodus der aktuellen). Die LaLaBerg-Bildrate stammt aus `Godot/pruefung/querfahrt.gd` vom {date.fromisoformat(fps_vom):%d.%m.%Y}
auf dem Entwicklungsrechner (Radeon PRO, 1600 × 900). Gleiche Läufe streuen dort um mehrere FPS.

## Nur bei LaLaBerg gemessen

Für GTA V war dazu kein nachprüfbarer Wert zu finden, deshalb gibt es hier kein Delta.

| Messgröße | LaLaBerg |
|---|---|
""" + "\n".join(f"| {k} | {str(v).replace('.', ',')} |" for k, v in ohne.items()) + """

## Was die Zahl nicht sagt

Gemessen wird Umfang, nicht Güte. Eine Mission zählt als eine, gleich wie aufwendig sie inszeniert ist.
Bildqualität, Fahrgefühl, KI-Verhalten und Vertonung brauchen eine eigene Bewertung, siehe `Docs/Qualitaetsplan.md`.
""" + ref["hinweis"] + "\n"
    print(text)
    if "--nur-zeigen" not in arg:
        (D / "README.md").write_text(text, "utf8", newline="\n")
        neu = {"datum": str(date.today()), "ausgangsstand": stand, "werte": {k: w[2] for k, w in werte.items()},
               "bildrate_vom": fps_vom, "umfang_prozent": [round(g * 100, 1) for g in gm]}
        if alt and alt[-1]["datum"] == neu["datum"]:
            alt.pop()
        reihe.write_text(json.dumps(alt + [neu], ensure_ascii=False, indent=1) + "\n", "utf8", newline="\n")


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf8")
    main()
