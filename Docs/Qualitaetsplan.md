# Qualitätsplan

Maßstab ist GTA V: Spielgefühl, Dichte, Bildqualität. GTA ist Maßstab, nicht Quelle.
Ein Paket ist erst fertig, wenn jedes Kriterium mit Messwert, Testausgabe oder Bild belegt ist.

## Wer arbeitet woran

Vor dem Bearbeiten eintragen, nach dem Push austragen. Offene Dateien des anderen nicht anfassen.

| Agent | Paket | Dateien | Stand |
|---|---|---|---|
| Claude | 1 Gamepad | `project.godot`, `karte.gd`, `kino.gd`, neu: `gamepad.gd`, `tastenzeile.gd`, `pruefung/gamepad.gd` | 20.12.2026 |
| Codex | unbekannt (offen im Hauptordner) | `auto`, `drehbuch`, `hud`, `kamera`, `laeden`, `passant`, `polizei`, `polizist`, `radio`, `sonderfahrzeug`, `spieler`, `stadt`, `verkehr*`, `waffe`, `welt`, `welt_rauchtest`, `wetter` (alle `.gd`) | 20.12.2026 |

## Überblick

| Nr. | Paket | Status |
|---|---|---|
| 1 | Gamepad | in Arbeit |
| 2 | Bewegung und Kamera | offen |
| 3 | Kampf | offen |
| 4 | Fahren | offen |
| 5 | Menschen | offen |
| 6 | Belebte Straßen | offen |
| 7 | Licht und Material | offen |
| 8 | Innenräume | offen |
| 9 | Missionen | offen |
| 10 | Leistung | offen, gilt als Grenze für alle |

## 1 Gamepad

**Ist-Zustand (20.12.2026, Commit 8931a3e).** `welt.gd` `_eingaben()` belegt nur Tasten und die linke
Maustaste. In `project.godot` und allen Skripten gibt es kein Joypad-Ereignis. Läden, Film und Karte
lesen feste Tasten bzw. Mausklicks, Hinweise nennen feste Tasten („F  einsteigen“).

**GTA V.** Belegung je Lage, analoges Gehen, Gas und Bremse auf den Schultertasten, Zielhilfe mit
Einrasten, Vibration bei Schuss und Aufprall, Symbole wechseln sofort mit dem Gerät.

| Nr. | Abnahmekriterium | Beleg | Erfüllt |
|---|---|---|---|
| 1.1 | Jede der Aktionen Gehen, Rennen, Springen, Feuern, Zielen, Ein-/Aussteigen, Ansprechen, Nachladen, Waffe vor/zurück, Karte, Menü ist zu Fuß mit dem Pad erreichbar | gehen 4,50 m/s, rennen 8,50 m/s, Sprung 1,41 m, RT löst „feuer“ aus (ohne Mausfang wird nicht wirklich geschossen), Waffe 0→1→0; Einsteigen, Karte und Menü ausgeführt; Ansprechen und Nachladen nur als Belegung geprüft | ja, zwei davon nur als Belegung |
| 1.2 | Im Wagen: Gas, Bremse, Lenkung analog; halb gedrückter Trigger gibt 40–60 % Gas | halber Trigger = 47 % Gas, halber Stick = 39 % Lenkung | ja |
| 1.3 | Totzone: Stick bei 12 % bewegt weder Figur noch Kamera; bei 100 % volles Tempo | Figur 0,00 m/s, Kamera 0,0000 rad; voll 4,50 m/s | ja |
| 1.4 | Halb geneigter Stick ergibt 35–65 % des Gehtempos | 39 % | ja |
| 1.5 | Kamera: volle Auslenkung dreht 360° in 1,5–3 s, unabhängig von der Bildrate (Abweichung unter 5 % bei 30 und 120 Schritten/s) | 360° in 1,93 s, Abweichung 30/120 Schritte 0,2 % | ja |
| 1.6 | Zielhilfe: Ziel bis 10° neben der Bildmitte ist nach höchstens 0,35 s auf unter 1° anvisiert; hinter einer Wand rastet nichts ein | Einrasten aus −10/−5/+5/+10°: 315/199/336/309 ms bei nur 8–14 Bildern/s; hinter der Wand kein Ziel | ja |
| 1.7 | Vibration bei Schuss, Treffer und Aufprall, abschaltbar | drei Auslöser lösen aus, abschaltbar; gemessen ist der Befehl ans Pad, nicht das Rütteln selbst | ja |
| 1.8 | Symbole wechseln spätestens im übernächsten Bild nach der ersten Eingabe des anderen Geräts, mit Xbox- und PlayStation-Zeichen | Y→F→Y innerhalb von 2 Bildern; PlayStation: Dreieck, R2 | ja |
| 1.9 | Menü, Steuerungsseite, Karte mit Zielpunkt, Laden und Filmentscheidung sind ohne Maus und Tastatur vollständig bedienbar | alle Schritte einzeln geprüft, Zielpunkt 0,00 px daneben, Kauf 5000→3500 €, Prolog mit 23 Mal A in 5,2 s | ja |
| 1.10 | Wird das aktive Pad getrennt, öffnet sich das Pausenmenü | Pausenmenü offen, Spiel steht (Trennung über den Signalempfänger ausgelöst) | ja |
| 1.11 | Einstellungen (Tempo, Umkehr, Vibration, Zielhilfe) überstehen einen Neustart | zweite Instanz liest Tempo und Umkehr aus der Datei; Vibration und Zielhilfe gehen denselben Weg | ja |
| 1.12 | Tastatur und Maus wirken unverändert (Rauchtest), Bildrate nicht messbar niedriger | Rauchtest ok=true, 43 Bilder/s, kein ERROR; Median neu 39/28, alt 25/22,5 Bilder/s im Wechsel gemessen | ja |

Prüfung wiederholen (Fenster verdeckt und stumm, rund 80 s):
`python Tools/teste_godot_verdeckt.py GODOT --path Godot -s res://pruefung/gamepad.gd`

**Durchsichten.**

1. Vom Testlauf belegt: Einrasten zu langsam (bis 417 ms), Entscheidungen außerhalb einer Szene mit dem
   Pad nicht beantwortbar, Missionsziel nannte „Taste F“. Behoben.
2. An Bildern: kein Fadenkreuz, eigene Figur vor dem Ziel, Steuerungsseite zu durchsichtig, „aussteigen“
   doppelt, Schalter ohne an/aus, Taste „Ansicht“ neben dem Wort „Ansicht“. Behoben.
3. An Bildern: „Steig in den Wagen … Waffe wechseln“ durch zu weite Übersetzung. Behoben.
4. Nacht und Regen: Symbole lesbar, „einsteigen“ stand doppelt. Behoben. Die Steuerungsseite nannte
   „nachladen“, das der eingecheckte Stand nicht hat: Die Zeile erscheint nur noch mit Magazin.

**Offene Mängel gegenüber GTA V.**

- Kein Waffenrad: LB und Steuerkreuz links schalten nur der Reihe nach (Paket 3).
- Die Kamera steckt in Baumkronen, Zweige verdecken das Bild (Paket 2).
- Mit der Maus gibt es kein Zielen, Schulterblick und Zoom nur mit dem Pad (Paket 2).
- Belegung nicht frei wählbar.
- Die Prüfungen gehören in den Rauchtest; `welt_rauchtest.gd` ist zurzeit bei Codex offen.
- Fadenkreuz: `gamepad.gd` zeichnet nur, solange `hud.gd` kein `_visier` hat (Codex baut eines).
- Bilder nur am Klinikum, bei Tag sowie bei Nacht mit Regen; ein Abendbild fehlt.

Kein echtes Pad zur Hand: Die Prüfung speist Joypad-Ereignisse in Godot ein. Wie es
sich in der Hand anfühlt, muss ein Mensch prüfen.

## 2–9 Ausgangslage

Aus einer Durchsicht des Codes; genaue Kriterien folgen jeweils zu Beginn des Pakets.

| Nr. | Vorhanden | Fehlt |
|---|---|---|
| 2 | Laufen, Springen, Schwimmen, Bordsteine (`spieler.gd`), Federarm-Kamera (`kamera.gd`) | Ducken, Schleichen, Überklettern, Schulterversatz beim Zielen |
| 3 | 7 Waffenplätze, Ragdoll, Fahndung bis 5 Sterne | Deckung, Nahkampf, Waffenrad, flankierende Gegner |
| 4 | 13 Fahrprofile, Dellen, Reifenschäden, fremde Wagen übernehmen | eigene Garage, Handbremse mit seitlichem Rutschen |
| 5 | animierte Figuren, Tageswege, Flucht vor Schüssen | glaubwürdige Gesichter, Kleidung, Vielfalt |
| 6 | Laternen, Bäume, Pflanzkübel, Bänke | Müll, Kisten, Kabel, Schilderdichte, Abnutzung |
| 7 | Dunst, Filmfarben, verwitterte Fassaden, SSAO | indirektes Licht, Nahschärfe |
| 8 | Waffenladen, Modeladen, REWE, Kirche mit Turm | Wohnung, Lokal, Bank, Polizeiwache |
| 9 | 22 Missionen, 3 Enden, 6 Auftragsarten, Dialoge vertont | Überfall mit Vorbereitung, Handy, Figurenwechsel |

## 10 Leistung

`--fpsmessung`, Median aus 12 Werten: 19.12.2026 47–50,5 Bilder/s. Ziel: stabile 60.
20.12.2026 im Wechsel: neu 39, alt 25, neu 28, alt 22,5. Auch der alte Stand liegt heute weit unter dem
Vortag; Ursache offen (Rechnerlast oder Commit 8931a3e).
