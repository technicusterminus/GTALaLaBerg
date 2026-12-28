# Streetball am Klinikum

## Befund am 28.12.2026

Der vorhandene Asphaltplatz westlich des P+R befindet sich neben dem Rasenplatz. In der Realität ist er im Bebauungsplan Nr. 2320 der Stadt Landsberg und im [Umweltbericht zum Plan 2450](https://www.landsberg.de/fileadmin/user_upload/download/Rathaus-Bauleitplanung/Bebauungsplanentwurf_2450_Klinikum_UMWELTBERICHT.pdf) dokumentiert. Die beiden Körbe aus `katharinenschule.gd` gehören zur Katharinenschule und bleiben dort. In der Nähe des Klinikums ist der Platz im exportierten Stadtboden als `Ground_222` enthalten. In `S_N4_P0` fehlen bisher die Spielfeldlinien, Netze und Korbträger. Auf der Südseite verläuft der Weg als `Road_111`.

Kartennachweis für die Umrisse und den Zugang, © [OpenStreetMap-Mitwirkende, ODbL 1.0](https://www.openstreetmap.org/copyright). [Asphaltplatz 305753037](https://www.openstreetmap.org/way/305753037), [Kiesweg 305753046](https://www.openstreetmap.org/way/305753046), Metallzäune [305753033](https://www.openstreetmap.org/way/305753033) und [305753035](https://www.openstreetmap.org/way/305753035). Die WGS84-Koordinaten werden wie in `Tools/lod2_stadt.py` auf die Kartenachsen übertragen und um den Ursprung der Godot-Welt verschoben. Die Farbe der Spielfeldzonen, die genauen Ringpositionen, Maße der Körbe, das Linienbild und die Ausführung der Netze sind Spielgestaltung. Die Kartendaten enthalten keine vermessenen Ringe.

## Abnahme vor dem Bau

1. Mitte des Platzes in S_N4_P0, Abweichung vom Mittel der vier OSM-Ecken unter 2 cm. Länge 20,277 m, Breite 10,753 m. Alle Ecken höchstens 3 cm vom OSM-Polygon entfernt.
2. Spielfläche 10 × 19 m, Mittelkreis, Freiwurflinien und beidseitige Distanzbögen vollständig innerhalb der Ränder.
3. Der Spielboden liegt an allen 5555 vermessenen Stützpunkten zwischen 0 und 3 cm über der ursprünglichen Kollisionsfläche. Die Unterseite ist ins Gelände eingebunden.
4. Eine Kollision für die Fläche, je Seite eine für den Pfosten und das Brett, keine unsichtbare Wand am Einstieg.
5. Zwei gegenüberliegende Ringe bei X = 0, Y = 3,05 und Z = ±8,60 m im lokalen Raum. Innenradius 22,5 cm. Brettvorderflächen bei Z = ±8,975 m.
6. Netzbewegung je nach getroffener Seite getrennt. Erneuter Treffer während der Bewegung startet den Impuls neu, ohne das Netz dauerhaft zu verziehen.
7. Zugang an der Südostecke vom Kiesweg. Öffnung im Metallzaun über 3 m breit. Kein Pfosten oder Sperrkörper zwischen Zugang und Spielfeld.
8. Statische Geometrie in gemeinsamen Netzen. Keine dauerhaft laufende Physik- oder Zeichenroutine für die ruhenden Netze. Wiederholtes Aufbauen erzeugt keine doppelten Körper.
9. Freigabe erst nach Spielbildern von beiden Stirnseiten und begehbarem Zugang, Messungen mit Testkonto und bestandenem Rauchtest.

## Vermessung vor dem Bau

Den höchsten Schnitt der Senkrechten mit `Godot/daten/sektoren/S_N4_P0.col` an 55 × 101 Punkten auswerten. Dazu lokale X-Werte von −5,40 bis +5,40 m und Z-Werte von −10,14 bis +10,14 m gleichmäßig verteilen und mit 0,35242 rad um die positive Y-Achse in die Welt drehen. Die Ausgleichsebene liegt bei 26,67571 m + 0,002078 · X + 0,006092 · Z. Abweichungen zur Kollisionsgeometrie reichen von −8,2 bis +8,9 mm. Die neue Oberfläche hat ihren Mittelpunkt bei (−1795,14908 / 26,694 / 143,68702). Der Weg endet am Zugangsmarker (−1784,558 / 26,7903 / 151,459). Seine beiden Schnittflächen bei 26,7224 m und 26,7903 m sind Erdreich und Weg.

Die Ergebnisse zur Bildprüfung und zur Bildrate stehen im [Qualitätsplan](Qualitaetsplan.md).

## Nachmessung

Mit derselben Abtastung und der orthonormalen Basis aus `platz.gd` liegen die 5555 Punkte 9,41 bis 26,47 mm über dem Boden. Die vier Eckabweichungen betragen 10,59 / 10,16 / 10,60 / 10,16 mm. Der Zugang liegt im lokalen Raum bei (7,258 / 0,015 / 10,950). Die Ringzentren liegen bei (−1798,130 / 29,692 / 135,600) und (−1792,193 / 29,796 / 151,743). Diese Zahlen stammen aus dem rechnerischen Abgleich mit der Kollisionsdatei. Die Sichtprüfung in Godot ist separat erforderlich.

## Platzgeräusche vor dem Bau

Das bestehende Spiel bündelt kurze räumliche Geräusche in `AudioStreamPlayer3D`. Für Streetball entstehen fünf eigene Klänge ohne Musik, Fremdaufnahmen oder Netzverbindung.

1. `spiele(art, ort)` akzeptiert Ball, Schuh, Brett, Ring und Netz in Kleinschreibung.
2. Fünf verschiedene, nicht leere Mono-Signale mit 16 Bit bei 22.050 Hz.
3. Ball mit kurzem Federimpuls, Schuh mit Reibegeräusch, Brett mit dumpfer Resonanz, Ring mit Metallnachklang und Netz mit kurzem Rascheln.
4. Einmalige Synthese und höchstens acht räumliche Stimmen je aktiver Instanz.
5. Die Position der Stimme ist relativ zum Platz. Keine Höhenverschiebung im geneigten lokalen Raum.
6. Auch bei pausierter Hauptwelt nutzbar. Spielpause des Minispiels löst keine neuen Signale aus, wenn die Ereignisse ausbleiben.
7. Keine laufende Positionsabfrage oder fortlaufende Synthese nach der Erzeugung. Unbekannte Ereignisse bleiben folgenlos.
8. Signale laufen an beiden Enden auf null aus. Vor der Abnahme stumm mit Testkonto prüfen und später tatsächliche Hörprobe kennzeichnen.

## Korrekturen anhand der Spielfotos

Im Motiv `feld2Team.png` ragten an der hinteren Ecke des Nordkorbs Grashalme durch den blauen Belag. Die Sektorquelle enthält dort überlappende Böden vom Typ Ground_221gruen und Ground_222. Der neue Belag meldet nun ausschließlich die beiden Dreiecke innerhalb der Betonfassung bei der bestehenden Sektorroutine für feste Bodenflächen an. So bleiben die Pflanzen auf der Wiese ringsum erhalten. Es gibt keinen zusätzlichen Prüfaufwand je Bild.

Die einzelnen dünnen Drähte im Ballfang wurden bei schrägem Blick dünner als ein Pixel. Statt hunderten dünner Stäbe gibt es jetzt je Zaunseite ein Flächennetz mit nach tatsächlich belegter Pixelbreite gefilterten Metallmaschen. Die Pfosten sowie drei waagerechte Zugdrähte je Seite behalten ihre räumliche Geometrie.
