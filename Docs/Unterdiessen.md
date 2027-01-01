# Unterdießen

Der Ort wird Haus für Haus nachgebaut. Vorlage sind die amtlichen Baukörper (Grundriss, Traufe, First),
OpenStreetMap (Hausnummern, Wege, Zufahrten, Bach, Masten) und eigene Beobachtungen in Street View.
Aus Street View stammt keine Datei und keine Textur: Alle Flächen zeichnet der Shader selbst.

## Dateien

| Datei | Inhalt |
|---|---|
| `Tools/unterdiessen_quelle.json` | Auszug aus OpenStreetMap, © OpenStreetMap-Mitwirkende, ODbL |
| `Tools/baue_unterdiessen.py` | Häuser: Dach mit Überstand, Fenster, Läden, Türen, Tore, Balkone, Schalung, Kamine |
| `Tools/unterdiessen_boden.py` | Abstandskarte für Fahrbahn, Gehweg, Zufahrten und Bach |
| `Tools/unterdiessen_garten.py` | Zäune, Hecken, Bachgeländer, Laternen, Masten, Bäume, Feldkreuze, Bänke, Haltestellen |
| `Tools/unterdiessen_leben.py` | Parkplätze, Gehrouten und drei Fahrkurse |
| `Godot/strecke/unterdiessen.bin` | fertige Netze in Zellen zu 100 m |
| `Godot/strecke/unterdiessen_boden.bin` | R Fahrbahnrand, G Wegrand, B Bachrand, A Belag; 0,4 m je Bildpunkt |
| `Godot/strecke/unterdiessen_garten.json` | Bäume, gerodete Gehölzzellen, Laternen, Kollision der Zäune und Hecken |
| `Godot/strecke/unterdiessen_leben.json` | geparkte Wagen, Gehrouten, Fahrkurse |
| `Godot/scripts/unterdiessen.gd` | lädt die Zellen, blendet die einfachen Häuser der Kacheln aus, beleuchtet nachts |
| `Godot/scripts/unterdiessen_leben.gd` | neun Wagen auf den Kursen, Parker und Gehrouten für Verkehr und Belebung |
| `Godot/shader/dorfhaus.gdshader`, `dorfzaun.gdshader`, `dorfboden.gdshaderinc` | Oberflächen |

Neu erzeugen: `python Tools/baue_unterdiessen.py` (rund 30 s). Das Programm bricht ab, wenn ein Bauteil
außerhalb seiner Zelle oder Höhe landet.

## Ein Haus nach Street View anpassen

In `STIL` steht je Hausnummer, was vom Regelfall abweicht (Putz, Läden, Dach, Schalung, Balkon, Stallteil).
Gebäude ohne Hausnummer werden über ihren Ort benannt: `"@-3784,7824"`. Alles andere entscheidet eine
feste Zufallszahl aus der Hausnummer, damit sich der Ort zwischen zwei Läufen nicht ändert.

Keine Namen, Kennzeichen oder Personen aus Street View übernehmen.

## Prüfen

Der Rauchtest enthält `dorf_zellen`, `dorf_haus_baut`, `dorf_zaun_fest`, `dorf_gaerten`, `dorf_boden`
und `dorf_wagen`.

`Godot/pruefung/unterdiessen.gd` fotografiert von den Standorten aus Street View
(`--bild=ORDNER/ --nur=platz,gemeinde`, mit `--zeit=22.5` auch nachts).

`Godot/pruefung/unterdiessen_leben.gd` beobachtet den Ort 45 Sekunden: Die Wagen müssen fahren, im Ort
bleiben, auf der Fahrbahn und am Boden sein und dürfen nicht stecken bleiben; Passanten müssen gehen.
