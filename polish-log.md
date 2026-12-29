# Lalaberg · Fahrprobe im Westwerk

## 29. Dezember 2026 · erste Integration

- Vor dem Umbau gab es die fiktive Fahrprobe noch nicht. Die ältere Stadt enthält reale Adressen, eigene Spieldaten und getrennte Fortschrittsregeln. Für die neue Fahrt existiert daher keine vergleichbare Vorher-Bildrate.
- Werk0. Die beiden Klangtabellen waren als Stereopaare angelegt, obwohl sie vor dem Mischen jeweils nur einen Kanal enthalten. In Gleitkommatabellen geändert. Außerdem war die Bildschirmkantenglättung im Compatibility-Renderer wirkungslos. Auf Mehrfachabtastung umgestellt.
- Werk1. Die automatische Rundfahrt konnte den Typ des Wegzuwachses nicht ableiten. Die Distanz ist jetzt ausdrücklich in Metern als Gleitkommazahl deklariert.

- Werk2. Die erste Runde war befahrbar. Helle Wandflächen und Gehwege überstrahlten, die Baumkronen wirkten geschlossen und unter dem Wagen fehlte der Kontakt zum Asphalt. Außerdem begann die Messstrecke vier Meter nach der tatsächlichen Startlage.
- Werk3. Sonnen- und Streulicht reduziert, Distanznebel zurückgenommen, Blätter mit unregelmäßiger Silhouette versehen, weichen Kontaktschatten unter dem Auto und einen leicht seitlichen Kamerastand ergänzt. Der Streckenzähler beginnt jetzt bei Z = 85. Die Abnahme erfasst auch die äußerste Position beim Anprall.
- Werk4. Die quer durch Leitplanken laufende Fußgängermarkierung durch eine Ziellinie ersetzt. Bei Handbremsdrift werden die tatsächlichen hinteren Reifenkontakte auf dem Asphalt gezeichnet. Der Speicher bleibt auf 840 Spursegmente begrenzt.

## Abnahme auf dem Werkring

Mit Godot 4.7.2, Compatibility und GodotPhysics3D. Die Funktionsprobe läuft mit festen Simulationsschritten und stummer Ausgabe über den vorgesehenen Hintergrundstarter. Sie misst keine Bildrate. Die Testfahrt gibt Gas, lenkt und bremst über dieselben Aktionen wie der Spieler. Die Prüfschritte passieren die Strecke mit echter Reifenphysik. Niemand setzt den Wagen während einer Runde auf eine Weglinie.

| Kriterium der World Bible | Nachweis aus Werk4 |
| --- | --- |
| 1 · Einstieg | Direkter Start der Hauptszene aus dem Projektordner ohne Editor-Import und ohne Eingabe am Menü. Maus blieb frei. |
| 2 · Stand | Vier Reifen am Boden, in fünf Sekunden 0,23 cm Versatz. |
| 3 · Antritt und Ausrollen | 50,03 km/h nach 4,20 s. Eine Sekunde ohne Gas ergab 13,66 m Weg und 48,18 km/h Restgeschwindigkeit. |
| 4 · Vollbremsung | 11,24 m aus 50 km/h bis unter 0,8 km/h. Kein vorzeitiger Gangwechsel. |
| 5 · Kurve | Beidseits 3,15° Aufbauneigung und 11,74° Richtungsänderung. |
| 6 · Handbremse | Beim Linksdrift 20,19° Schlupf. Haftwert nach dem Lösen wieder 1,48. Beim engeren Rechtsversuch sehr starkes Ausbrechen in der Nähe der Begrenzung. 76 Spursegmente in beiden Versuchen zusammen. |
| 7 · Rückwärts und R | 5,30 m rückwärts. Zwei Rücksetzungen mit 0,073 km/h Restgeschwindigkeit nach dem Einfedern. |
| 8 · Rückmeldung | Im zweiten Gang 50 km/h und 3.889 U/min. Bremslicht aktiv. 182.183 erzeugte Audiobilder mit einer gemessenen Spitze von 0,478. Keine akustische Beurteilung bei stummem Test. |
| 9 · Runde | 950,89 m ohne Versetzen. Maximaler Abstand zur Mittellinie 4,18 m, Leitplanke hielt. 18 automatisierte Einzelprüfungen bestanden, keine Fehler oder Warnungen. |

### Noch offen

Der Rundkurs hat keine Fußgänger oder anderen Verkehrsteilnehmer. Die Scheiben sind getönt, die Kabine ist noch nicht ausgebaut. Die Leitplanken trennen hier auch die Werkseinfahrten ab. Es gibt noch keinen Zugang zu den weiteren Stadtteilen. Im engen Rechtsdrift kann das Heck weit herumschlagen. Die Leistung der künftigen belebten Stadt lässt sich aus dieser Probe nicht ableiten.

## Sichtprüfung und Bildrate

Die erste Messung hatte einen parallel gestarteten Test der älteren Stadt. Sie schwankte zwischen 15,45 und 74,99 FPS und wird nicht als isolierte Messung gewertet. Für Werk5 wurden die Baumgruppen räumlich zusammengefasst und die statische Straße in zehn indizierte Abschnitte zerlegt. Alle 18 Einzelprüfungen bestanden erneut. Die zwölf Aufnahmen aus Werk4 und Werk5 waren bytegleich.

Bei 1280 × 720, deaktivierter Bildsynchronisation und ohne feste Simulationsgeschwindigkeit zählt die Testfahrt die tatsächlich gerenderten Bilder. Der Messabschnitt beginnt nach fünf Sekunden zum Aufwärmen. Es folgen 22 Fenster von je etwa einer Sekunde bei bis zu 58 km/h. Es handelt sich um Sekundenmittel, keine Garantie für die Dauer jedes Einzelbilds.

| Lauf | Minimum | Mittel | Maximum | Fremdlast |
| --- | ---: | ---: | ---: | --- |
| RingVorA vor der Gruppierung | 102,78 | 135,47 | 174,21 | Keine weitere Spielinstanz |
| RingNeuA nach der Gruppierung | 124,95 | 158,56 | 204,99 | Zweite Spielinstanz ab 18:17:32 Uhr |
| RingNeuA2 nach der Gruppierung | 61,78 | 104,30 | 157,40 | Zweite Spielinstanz ab 18:20:35 Uhr |

Beim ersten Kurvenbogen, in Messsekunde 17, fiel die Zahl der übergebenen Primitive von 1.825.992 auf 433.664. Die Zeichenaufrufe stiegen dort von 223 auf 305. Ein dritter Durchgang (RingNeuA3) meldete 311,36 bis 430,93 FPS, Mittel 363,88. Ab 18:51:49 lief eine weitere Instanz. Aufgrund der starken Streuung ist der Wert kein verlässliches Leistungsversprechen. Der zeitweise parallele Rechnerzugriff verhindert eine belastbare Aussage über die Größe des Geschwindigkeitsgewinns.
