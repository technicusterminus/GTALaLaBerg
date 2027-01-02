# Qualitätsplan

Maßstab ist GTA V: Spielgefühl, Dichte, Bildqualität. GTA ist Maßstab, nicht Quelle.
Ein Paket ist erst fertig, wenn jedes Kriterium mit Messwert, Testausgabe oder Bild belegt ist.

## Kampfheli und Spielkaserne · 02.01.2027

Ausgang auf 6e0d7d8. Sonderfahrzeug kennt Rettungs- und Schulheli, nur der Panzer darf feuern. Im Spiel fehlt eine benannte Kaserne. Der neue fiktive Hof soll wie ein entdeckbarer Fahrzeugstandort zu Fuß erreichbar sein.

1. Fester gekennzeichneter, ebener Landeplatz in der vorhandenen Welt mit freiem Anflug und offenem Eingang.
2. Eigenständiges Modell, Haupt- und Heckrotor drehen um ihre Achsen. Fahrwerk liegt auf.
3. Einsteigen über die reguläre Fahrzeugtaste ohne Schlüssel oder Flugprüfung.
4. Abheben über drei Meter, aktives Sinken, Landung und sicherer Ausstieg.
5. Nur die Kampfvariante feuert im Flug mit Pilot. Nachladen verhindert doppelte Salven.
6. Richtung folgt dem Visier. Schüsse starten außerhalb der Fahrzeugkollision und treffen ein Testziel.
7. Keine Schüsse bei Sperre, leerem Sitz oder ausgefallenem Antrieb. Klinik und Schulheli behalten ihre Freigaben.
8. Begehbarer Weg vom Tor zum Fahrzeug, keine dauernden Wegabfragen im Stadtbetrieb.
9. Gesamtprüfung verdeckt und stumm ohne Mausfang, Bilder des Hofs und im Flug. Neue Werkzeuge erst nach einem reproduzierbaren Test am Spielstand einsetzen.
10. Bildprüfung am Tor. Kein Gras auf Zufahrt oder Vorfeld, beidseitige Randbepflanzung bleibt bestehen.

Westhof, erster Durchgang. 18/18 Einzelprüfungen im Fahrzeugtest und im vollständigen Rauchtest. 657 positive Logzeilen, exit=0, ok=true, keine ERROR-Zeile. Die Bildschirmprobe im klassischen Stadtprojekt zeigt Einstieg ohne Freischaltung, Steigflug um 20,73 m, Visier und Schuss, Landung bis auf 1,55 cm und erfolgreichen Ausstieg. Im automatischen Zielversuch genau ein Treffer. Die erste Wegabfrage hatte zu früh stattgefunden. Nach Synchronisation der Navigationsregion führt der Dienstweg mit mindestens 10,40 m Abstand um die Landestelle. Im Torbild noch Halme im Beton. Messungen und Herkunft der Werkzeuge siehe [Weltwerkzeuge](Weltwerkzeuge.md). Die Langzeitbildrate und die übrigen Quartiere sind nicht abgenommen.

Zweiter Durchgang. 19/19 Westhof-Prüfungen einschließlich der Verteilung von Gras, Blumen, Bodendeckern, Unkraut und Laub. Pro Sorte fünf Punkte auf dem Beton ausgeschlossen und zwei Randpunkte beibehalten. In der klassischen Startkopie waren Zufahrt und Vorfeld im Torbild frei. Der Hofdienst ging in 30 Physikschritten 0,619 m. Die Rotorprobe meldete die H-Fläche frei und die Tordurchfahrt zu eng. Im Flugtest mit einem Kaltstart ohne vorberechnete Pakete lag der angezeigte Einzelwert bei 12 FPS. Das ist keine Streckenmessung. Der Neubau aller 30 Bodenpakete ergab gleiche Quelldaten, Wanddaten, Bodenraster, 1.447 Kollisionsformen und 2.342 sichtbare Netzflächen. Daher wurde nur das zugehörige Verzeichnis aktualisiert. Der nächste Start im Rauchtest bestätigte 30 Boden- und 30 Wandpakete. Gesamtergebnis mit 250 Sekunden Frist, exit=0, ok=true, 658 positive Logzeilen und keine ERROR-Zeile.

## Autoscheiben und Wandkontakt · 02.01.2027

Stand 6e0d7d8. Bei einem normalen Pkw endet die Karosseriebox in auto.gd 0,90 m über der Radmitte. Der bisherige Schuss prüft nur diese Box, Reifen und Blech. Die Fahrzeugphysik muss steile Hindernisse von fahrbaren Anstiegen unterscheiden. Vorbild ist ein sichtbarer Schaden je Fenster und ein Aufprall, der den Wagen am Boden hält.

1. Ein Treffer oberhalb der Box entfernt genau eine zuvor vorhandene Scheibe.
2. Gegenüberliegendes Glas bleibt beim ersten Treffer intakt und ist durch die Öffnung erreichbar.
3. Identisches Nachbarfahrzeug und dessen Material bleiben unverändert.
4. Wand vor dem Fenster blockiert den Schuss, Reifen und Blech behalten eigene Treffer.
5. Getroffene geparkte Wagen wechseln nur einmal in die Einzelphysik, auch bei Folgetreffern.
6. Fahrerwechsel und Umlackieren behalten den Glasschaden. Die Werkstatt kann ihn beheben.
7. Glasbruch verschwindet nach kurzer Zeit aus der Szene. Keine dauernden Zusatzabfragen ohne Schuss.
8. Pkw frontal und schräg unter Gas an einer senkrechten Testwand bleiben unter einer Radlänge zusätzlicher Höhe.
9. Freies Lenken und Rückwärtsfahren weg vom Hindernis bleiben möglich.
10. Ein Anstieg und ein niedriger Bordstein bleiben befahrbar. Rauchtest ohne Fehlerzeile.
11. Nur ein Folgetreffer auf eine tatsächlich besetzte Stelle hinter einer offenen Scheibe verletzt den Insassen. Ein fahrerloser Wagen kommt zum Stehen.

Geprüft in der klassischen Stadt. 19 von 19 Glasproben einschließlich Zielpunkt, einzelner Scheiben, Tür, Fahrerwechsel, Folgetreffer und Ausrollen (0,81 m). Einzelprüfung mit elf Modellvarianten. Nach einer Sekunde keine Splitter mehr. Im Bildtest blieb der Fahrer beim Glasbruch bei 100, nach einem gezielten Folgeschuss bei 0. Zehn Fahrproben bestanden. Höhengewinn frontal und rückwärts höchstens 0 mm, schräg 2 mm. Rückzug mindestens 2,44 m. Anstieg 2,13 m, Bordstein 14 cm, Sprung 1,23 m. Der zweite Gesamtlauf meldete Fehler bei der Erzeugung von Meshes im fensterlosen Testbetrieb. Unveränderter dritter Lauf mit 639 positiven Logzeilen, exit=0, ok=true, ohne ERROR. Ursache des sporadischen Rendererfehlers offen. Die Bildrate im fensterlosen Test ist kein Nachweis der Fahrleistung.

## Nachladeruckler am Markt und auf dem Platz · 01.01.2027

Ausgangspunkt 3814335. Der bisherige Fahrtest erreicht am Markt 22 und am Platz 16 Bilder in der langsamsten Sekunde. Eine leere Sektorliste beim längsten Bild belegt noch keine Ursache. Für die Abnahme zählt die Zeit zwischen zwei ausgegebenen Bildern. Ziel wie bei einer flüssigen Stadtfahrt in GTA V ist ein gleichmäßiger Bildaufbau bei voller Umgebung.

1. Unveränderte Querfahrt mit 72 km/h, Seed 4713 und je fünf Sekunden Vorlauf, Zeitmessung ohne Bilder.
2. REWE höchstens 33,33 ms pro Bild und mindestens 30 Bilder in jeder gleitenden Sekunde.
3. Am Hauptplatz gelten dieselben Grenzen. Für beide P95, P99 und die Zahl der zu langsamen Bilder ausweisen.
4. 1.600 × 900 in Forward+, Skala 1,00, unveränderte Materialien, Sichtweiten, Schatten, Animationen und Verkehr.
5. Fensterglas mit Kontrolltafel hinter der Kamera prüfen. Mindestens 10 % veränderte Bildpunkte im Messfeld.
6. Fünf Ansichten der unveränderten Strecke separat aufnehmen. Keine Bodenfehler und keine Skriptfehler.
7. REWE im Stand abwechselnd alt, neu, alt, neu. Eigene Läufe einzeln, fremde Last protokollieren.
8. Stumm auf getrenntem Desktop ohne Mausfang und mit Testkonto prüfen. Rauchtest vor Commit mit 250 Sekunden Grenze, Exit 0, ok=true, keine Fehler.
9. Drei getrennte Ansatzpunkte prüfen. Nur Änderungen mit unverändertem Funktionsumfang übernehmen.

### Änderungen und Prüfungen

- Bei der ersten Zeitmessung des Ausgangsstands am Markt 24,2 FPS, Minimum 16, P95/P99 62,5/77,6 ms, längstes Bild 92,6 ms. Auf dem Platz 24,7 FPS, Minimum 19, P95/P99 55,6/68,1 ms, längstes Bild 69,3 ms. In drei Stichproben lief nur der eigene Godot-Prozess. Vor dem Start liefen sechs andere Prozesse.
- Eine getrennte Diagnosekopie zeigte einzelne teure Bilder bei Passanten und Kameraführung. Der erste Messversuch mit umschlossenen Methoden erzeugte eine Rekursion bei der Bahn und wurde abgebrochen. In der zweiten Kopie machte die Zeitmessung in den Quelldateien den Bodencache ungültig. Beide Versuche sind von der Abnahme ausgeschlossen. In den regulären Läufen waren je 30 Boden- und Wandpakete verfügbar.
- Fußgänger erhalten wie zuvor bis zu 30 detaillierte Modelle. Eine entfernte Person gibt ihres erst ab, wenn in diesem Bild ein Ersatz aufgebaut werden kann. Die Altstadt bereitet die 20 Routen einschließlich der drei Begleitungen einzeln vor. Je Gehroute braucht die Hindernisprüfung nur noch eine Berechnung des Startpunkts für die Ausschlussliste. Die beiden Bergseiten folgen einzeln. Der Fahrtest nach diesem ersten Umbau erreichte 17,0 und 11,4 FPS bei bis zu vier weiteren Godot-Prozessen in den Stichproben.
- Der Start kann zwei Frisuren mit je drei Varianten sowie die Rollstuhlvorlage vorbereiten. Beim Überspringen laden dieselben Funktionen die benötigten Teile nach. Die Kamera nutzt bei reinen Laubnetzen die vorhandene Hülle. Sie prüft neue Knoten in Blöcken zu 16 bis zur Zeitgrenze, ohne Restaufträge zu löschen.
- Hallen, Bänke, Papierkörbe und Zäune entstehen direkt in ihren endgültigen Feldern. Bei Hallen prüft das Spiel die Zeit nach 64 Teilen sowie zwischen Feldern. Die 12.836 Hallenteile behalten Position, Sichtweite und Material. Die 20 Einzelprüfungen in `fahrnetze.gd` bestanden mit Grafiktreiber und ohne. Sie prüfen unter anderem das Entladen, die Farbzuordnung, den Aufbau über mehrere Bilder und die Besucherfolge auf einem ebenen Testboden.
- Die Hofsuche benutzt für Boden und Wand denselben Abfragestrahl je Sektor und zwölf vorberechnete Richtungen. Schon vor der ersten Abfrage scheiden 8.719 von 12.348 Rasterpunkten aus, an denen die vorhandene Belegungsregel bei keinem Wandabstand etwas erzeugt. Gegenprobe mit dem alten Vollraster ergibt 3.629 Kandidaten an identischen Koordinaten in gleicher Reihenfolge.
- Ein separater Test mit dem experimentellen Zeichenmodus `--render-thread separate` erzeugte Fehler bei Texturaktualisierungen. Versuch beendet und verworfen. Die Renderereinstellung des Projekts bleibt unverändert.

### Stand am REWE

Je zwölf Sekundenwerte mit `--fpsmessung`, 1.600 × 900 in Forward+, identischer Ort (−1649,9 / −77,55) und Blickpunkt (−1582 / −85). Eigene Tests nacheinander. Die Stichproben zählen die anderen Godot-Prozesse einschließlich Hilfsprozessen, ohne die individuelle Grafiklast zu kennen.

| Lauf | FPS Ø | Spanne | Weitere Prozesse in zwei Stichproben |
| --- | ---: | ---: | --- |
| alt 1 | 13,75 | 11–18 | 4 / 4 |
| neu 1 | 24,83 | 22–28 | 3 / 3 |
| alt 2 | 14,75 | 10–19 | 6 / 6 |
| neu 2 | 30,83 | 26–36 | 2 / 0 |

Die unterschiedlichen Bedingungen erlauben keine Aussage über einen isolierten Leistungsgewinn. Auch der höchste Mittelwert unterschreitet in einzelnen Sekunden das Ziel. Die erste Fahrt auf beiden Abschnitten der neuen Fassung unter Nebenlast (4 / 4 / 5 weitere Prozesse) lag bei 13,3 FPS am REWE und 14,0 am Hauptplatz.

### Messfahrten mit aktiver Umgebung

Die ersten beiden Fahrten verwenden denselben Stand der Straßen. Danach kam der Autobahnkreisel aus main hinzu. Der zweite Vergleich prüft auf dieser Basis die Hofauswahl mit zwei Wiederholungen. Der Test bewegt das Fahrzeug auf einem Kamerapfad. Er prüft die Anzeige beim Fahren, die Fahrphysik bleibt dabei eingefroren.

| Stand | Ort | Ø FPS | Minimum 1 s | P95 ms | P99 ms | Maximum ms | Über 33,33 ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 3814335 | REWE | 30,2 | 23 | 47,5 | 55,9 | 61,1 | 205/499 |
| 3814335 | Hauptplatz | 27,9 | 18 | 55,8 | 67,5 | 81,0 | 81/168 |
| 3814335 mit erstem Umbau | REWE | 29,4 | 19 | 49,6 | 60,3 | 63,2 | 223/487 |
| 3814335 mit erstem Umbau | Hauptplatz | 30,6 | 24 | 46,7 | 58,5 | 60,5 | 64/184 |
| a6202c7 mit erstem Umbau | REWE | 29,3 | 15 | 54,8 | 74,5 | 86,4 | 191/485 |
| a6202c7 mit erstem Umbau | Hauptplatz | 31,9 | 26 | 47,0 | 56,0 | 60,8 | 59/192 |
| a6202c7 mit Hofauswahl | REWE | 35,2 | 27 | 39,6 | 47,6 | 57,7 | 127/581 |
| a6202c7 mit Hofauswahl | Hauptplatz | 33,2 | 27 | 42,0 | 46,2 | 51,0 | 52/200 |
| Wiederholung mit Hofauswahl | REWE | 22,4 | 15 | 61,6 | 69,1 | 78,6 | 315/371 |
| Wiederholung mit Hofauswahl | Hauptplatz | 31,8 | 23 | 46,2 | 52,1 | 58,8 | 66/192 |
| Kontrollfahrt mit Hofauswahl | REWE | 36,3 | 24 | 38,5 | 46,8 | 57,9 | 111/600 |
| Kontrollfahrt mit Hofauswahl | Hauptplatz | 36,9 | 32 | 34,9 | 42,9 | 49,8 | 15/222 |

Bei den vier Fahrten bis einschließlich Hofauswahl zeigten die Prozessstichproben während der gewerteten Abschnitte nur den eigenen Godot-Prozess. Die Systemlast schwankte. Die Ergebnisse lassen sich keiner einzelnen Maßnahme sicher zuordnen. In allen vier Läufen blieben die Bodentreffer vollständig und die Skala bei 1,00. Der Test verfehlte jeweils die Zeitvorgabe und meldete Exit 1. In der ersten Fahrt mit Hofauswahl liegen 179 von 781 Bildern über der Grenze. Die längsten Bilder liegen bei x = −1680,0 am Markt und x = −21,3 auf dem Platz. In beiden Momenten enthielt die Liste der Sektoren im Aufbau keinen Eintrag. Verspätete Detailarbeiten bleiben möglich.

Bei der Wiederholung erreichte der REWE 22,4 FPS im Schnitt und 15 in der schwächsten Sekunde. Am Hauptplatz waren es 31,8 FPS und 23 in der schwächsten Sekunde. Beim REWE lief während der Wiederholung eine weitere Godot-Instanz. Die anschließende Kontrollfahrt startete ohne weitere Instanz. Sie erreichte am REWE 36,3 FPS im Schnitt und mindestens 24 pro Sekunde, am Hauptplatz 36,9 FPS und mindestens 32 pro Sekunde. Auf dem Platz brauchten dennoch 15 von 222 Bildern länger als 33,33 ms, beim REWE 111 von 600. Beide Fahrten liefen ohne Boden- oder Skriptfehler mit voller Auflösung.

Reflexionsprobe vor Übernahme des Kreisels mit 5.580 von 5.700 veränderten Pixeln und freier Maus bestanden. Die Fotoaufnahmen liefen separat mit demselben Kamerapfad wie vorher. Am REWE während des Fotolaufs 18,8 FPS, am Platz 33,4 FPS. Andere Godot-Prozesse in den Stichproben 1 / 1 / 0. Die Bilder zeigen die Marktfront und die Straße, den Brunnen sowie den Blick zum Schmalzturm. Bei der Fahrt schneidet die vorgegebene Linie den Brunnenbereich. Die Bilder belegen keine kollisionsfreie Strecke. Auf der Breslauer Straße fallen weiterhin harte Gehwegenden auf. Am Markt fehlen im neuen Einzelbild kleine Gegenstände an der Bordkante. Der Zeitpunkt, zu dem diese vollständig geladen sind, wurde nicht gemessen. Grafikeinstellungen, Fenster, Geometrievorlagen und Entfernungsgrenzen bleiben unverändert.

Rauchtest auf dem getrennten Desktop mit Testkonto und stummer Ausgabe am 01.01.2027, Zeitgrenze 250 s, 481 Prüfungen bestanden, Exit 0, ok=true, kein ERROR. Die dort gemeldeten 63 FPS stammen aus einem Test ohne Bildausgabe. **Status offen.** Auch nach dem Verteilen der Besucher, dem direkten Aufbau der Sichtfelder und der Vorauswahl der Hofpunkte ist die Grenze von 33,33 ms pro Bild nicht durchgehend eingehalten. Für eine Zuordnung der verbleibenden Spitzen sind zeitgleiche Einzelbildmessungen von Grafik, Physik und laufenden Detailaufträgen nötig.

## Bildzeit auf der Breslauer Straße · 01.01.2027

Ausgang 3ed6ec3 mit 36,7 FPS am REWE, aber nur 24 in der langsamsten Sekunde. Längstes Bild 65,7 ms bei x = −1649,9 und z = −77,6. Der Hauptplatz erreichte im selben Lauf 36,9 FPS und 32 in der langsamsten Sekunde bei bis zu 49,6 ms. Messziel für diese Runde ist das Maximum der Bildzeit. Drei Ansätze gezielt prüfen und unbrauchbare Varianten verwerfen.

1. Unveränderte Querfahrt mit Seed 4713, 20 m/s und fünf Sekunden Vorlauf pro Abschnitt, ohne Bildexport messen.
2. REWE mindestens 30 FPS in jedem gleitenden Sekundenfenster, kein Bild über 33,33 ms.
3. Hauptplatz dieselben Grenzen, P95 und P99 je Abschnitt protokollieren.
4. 1.600 × 900 in Forward+, Skala 1,00 und unveränderte Sichtweite, Schatten und Kantenglättung.
5. Verkehr, Passanten, Animationen und Kollisionen erhalten, keine Bodenfehler.
6. Fensterspiegelungen unverändert, Farbtafel hinter der Kamera ändert mindestens 10 % der Messfläche.
7. Getrennte Aufnahmen aus denselben Perspektiven von Markt, Anfahrt und Platz.
8. Am REWE vier Standläufe mit je zwölf Werten in der Reihenfolge alt, neu, alt, neu. Fremdlast dokumentieren.
9. Stummer Hintergrundbetrieb ohne Mausfang, Rauchtest mit 250 Sekunden Grenze und ohne ERROR.

Erster Lauf mit 3ed6ec3 und Nebenlast (laufende Bildausgabe mit Standardeinstellungen). REWE 26,9 FPS, Minimum 17, P95/P99 59,6/74,5 ms, Spitze 120,0 ms. Hauptplatz 25,5 FPS, Minimum 19, P95/P99 61,0/88,6 ms, Spitze 90,7 ms. Für die Schlussmessung auf beiden Seiten den zwischenzeitlichen Verkehrsstand a38115a übernommen. Die Bildpaare stammen vom ursprünglichen Startpunkt 3ed6ec3 und der Schlussfassung.

- Diagnose in einer getrennten Kopie mit Zeitmessung um die Physikschritte, die einzelnen Ladeabschnitte und die Bildausgabe. Diese Läufe zählen nicht als Abnahme. Während der Anfahrt mehrfach über 20 ms **vor** den eigentlichen Straßendetails. Eingangslagen direkt in ein 8-m-Raster schreiben, 2 m Abstand und 3,5 m Höhenfenster nach wie vor exakt prüfen. Die unabhängige Kontrolle am fertigen Netz bleibt im Rauchtest.
- Baumarten beim Nachladen außerhalb der Sichtweite einzeln aufstellen, jeweils mit unveränderten Stammformen und Gruppen für Nah- und Fernkronen. Im ersten Profil 11,6 und 14,3 ms für zwei Aufträge. In der Gegenprobe höchstens 4,6 ms pro Abschnitt. Bänke, Zäune, Pflanzen, Schilder und Gullys nicht mehr im letzten Physikschritt eines Auftrags bündeln.
- Gemeinsame Eckpunkte erst nach Berechnung der Normalen indizieren. Die sieben Radmodelle behalten 32.274 Dreiecksecken bei 12.798 gespeicherten Eckpunkten. Hallen und Sichtgruppen arbeiten mit den einzelnen Instanzdaten, ohne den kompletten Grafikpuffer zurückzulesen. Beim Hallenaufbau lag die teuerste gemessene Gruppe am REWE vor der Umstellung bei 10,4 ms und danach bei 4,0 ms. Am Hauptplatz waren es 55,9 und 7,8 ms. Die Werte einzelner Ladeabschnitte sind Beobachtungen aus zwei Diagnoseläufen mit variabler Nebenlast.

Standmessung an der REWE-Anfahrt mit `--fpsmessung --zeit=13 --fpsort=-1649.9,-77.55,-1582,-85`, jeweils zwölf Messungen. Alle vier Läufe luden 30 Boden- und 30 Wandpakete.

| Reihenfolge | FPS Ø | Spanne | GPU Ø ms | weitere Godot-Prozesse vor Start / Stichproben |
| --- | ---: | ---: | ---: | --- |
| alt 1 | 35,92 | 33–38 | 22,57 | 1 / 0, 0 |
| neu 1 | 28,17 | 24–34 | 24,21 | 0 / 6, 2 |
| alt 2 | 33,58 | 30–38 | 23,49 | 2 / 0, 0 |
| neu 2 | 37,00 | 34–39 | 24,15 | 0 / 8, 0 |

Die Testläufe dieser Prüfung liefen nacheinander. Die Prozesszahlen sind Momentaufnahmen über den gesamten Lauf einschließlich Laden. Sie geben weder die genaue gleichzeitige Grafiklast noch die Ursache einzelner Ausreißer an. Die beiden Standpaare ergeben 34,75 FPS alt und 32,58 FPS neu. Kein reproduzierbarer Gewinn im Stand.

Vergleich auf Basis a38115a, ohne Screenshots und ohne zusätzliche Diagnoseaufrufe. Je Abschnitt fünf Sekunden Vorlauf, dann 72 km/h mit Verkehr, Fußgängern und Nachladen. 1.600 × 900 in Forward+, Skala 1,00. Beide Fahrten ohne Bodenfehler und ohne ERROR. Stichproben zusätzlicher Godot-Prozesse im Lauf alt 1/1/0, neu 1/1.

| Fahrt | Abschnitt | FPS Ø | Min. 1 s | P95 ms | P99 ms | längstes Bild ms | über 33,33 ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| alt | REWE | 28,7 | 18 | 52,7 | 69,9 | 84,7 | 212/477 (44,4 %) |
| neu | REWE | 30,4 | 21 | 44,2 | 52,7 | 70,5 | 226/504 (44,8 %) |
| alt | Hauptplatz | 27,8 | 20 | 51,9 | 70,8 | 84,0 | 92/169 (54,4 %) |
| neu | Hauptplatz | 31,9 | 23 | 43,7 | 56,1 | 57,2 | 70/191 (36,6 %) |

**Offen.** Beide Fahrten enden wie vorgesehen mit `stabil=false` und Exit 1. Im Vergleich wird das langsamste Prozent der Bilder an beiden Orten schneller. Am Markt ist der Anteil der Überschreitungen praktisch unverändert. Dort liegt das langsamste Bild jetzt bei (−1666,92 / 26,80 / −73,63). Die übrigen Spitzen betreffen unter anderem den Bildaufbau und die Straßenbepflanzung. Die eingefrorene Karosserie folgt dem Kamerapfad des Fahrtests, es handelt sich um eine Prüfung der Darstellung mit aktiver Umgebung, keine Messung der eigenen Fahrphysik.

Schlussfahrt nach Einbindung der B-17-Unterführung aus 91b6883. REWE 31,5 FPS, Minimum 18, P95/P99 41,1/67,2 ms, Maximum 91,4 ms, 168/525 über Budget. Hauptplatz 24,8 FPS, Minimum 14, P95/P99 66,4/92,8 ms, Maximum 126,9 ms, 92/150 über Budget. Zwei weitere Godot-Läufe während der Stichproben.

Bei der ersten vollständigen Prüfung haben zwei neue Bildprüfungen im Betrieb ohne Grafiktreiber keine brauchbaren Positionen aus dem MultiMesh geliefert. An die Sichtfelder gehen daher die ursprünglichen Fassadenlagen direkt. Das Türraster wird unabhängig von der Ausgabe geprüft. Die zusätzliche Kontrolle am tatsächlich erzeugten Netz läuft mit Grafiktreiber. Alle elf Einzelprüfungen bestanden separat mit und ohne Grafiktreiber.

Erneute Fahrt mit dieser Korrektur. REWE 33,1 FPS, Minimum 22, P95/P99 44,2/61,8 ms, Maximum 75,7 ms, 156/547 über Budget. Hauptplatz 29,9 FPS, Minimum 16, P95/P99 57,0/69,0 ms, Maximum 105,5 ms, 68/180 über Budget. Stichproben weiterer Godot-Prozesse 2 und 0. Skala 1,00, keine Bodenfehler.

Die elf Prüfungen in `pruefung/fahrnetze.gd` prüfen unter anderem die sieben einzelnen Radmodelle, Form, Farben und Sichtweiten nach der Feldaufteilung, drei tatsächlich verschiedene Einhängebilder, das Entladen nach der ersten Gruppe und Eingangsschutz über eine Zellgrenze hinweg. Bei unveränderter Auflösung liegen fünf Bildpaare sowie zwei Nahansichten des Glases lokal vor. Die Kontrolltafel hinter der Kamera veränderte 5.642 von 5.700 Bildpunkten im geprüften Ausschnitt. Stumm, eigener Desktop, Testkonto, kein Mausfang. Vollständiger Rauchtest mit 250 Sekunden Grenze bestanden, 472 Prüfungen, Exit 0, `ok=true`, kein ERROR. Die angezeigten 11 FPS im letzten Schritt des Rauchtests stammen aus dem Test ohne Bildausgabe und sind keine Messung der Fahrgrafik.

## Fahrleistung mit Fensterglas · 01.01.2027

Ausgangsstand 0d9ecb6 im klassischen Spiel auf dem Ryzen 7 PRO 6850U mit Radeon PRO Graphics. Die letzte Zwischenmessung unter Fremdlast lag am REWE bei 22,3 und am Hauptplatz bei 16,9 Bildern/s. Vor dem Umbau gelten die folgenden Kriterien.

1. Unveränderte Strecke, Seed 4713 und Fahrtempo 20 m/s mit je fünf Sekunden Vorlauf im realen Fahrmodus. Aufnahme und Messung getrennt.
2. Am REWE mindestens 30 Bilder/s, auch im langsamsten gleitenden Sekundenfenster. P95 und Maximum höchstens 33,33 ms.
3. Am Hauptplatz gelten die gleichen Grenzwerte. Jeder Abschnitt muss eigenständig bestehen.
4. 1.600 × 900 in Forward+ und Skala 1,00. Keine Reduktion bei Schärfe, Schatten, Kantenglättung, Sichtweite oder Effekten.
5. Die Straßenaufnahme der Fensterscheiben bleibt erhalten. Der Farbwechsel hinter der Kamera muss im Marktglas nachweisbar bleiben, ebenso die Auslage.
6. Unveränderte Belebung und Kollision. Kein Bodenfehler und keine Script- oder Grafikfehler. Keine parallelen eigenen Messungen.
7. Bilder vom Markt, von der Breslauer Straße, vom Hauptplatz und vom Turm mit demselben Kamerapfad wie vorher.
8. Standmessungen mit --fpsmessung im Wechsel alt, neu, alt, neu, jeweils zwölf Werte mit dokumentierter Fremdlast.
9. Verdeckter Rauchtest binnen 250 s, exit=0 und ok=true ohne ERROR. Fremde Prozesse und Änderungen bleiben unberührt.

**Zwischenergebnis · 30 FPS offen.** Die Fensteraufnahme, ihre Stärke und ihr Aktualisierungsabstand, die Bildskala, Vegetationsdichte und Schatten bleiben unverändert. Normale Hausblöcke laufen auch im Stadttorsektor ohne Ausschnitte. Nur Netze mit Kontakt zum Schutzbereich am Schmalzturm bzw. Bayertor behalten die volle Torberechnung. In der Fernstufe sind diese Gruppen schon durch die Blockauswahl ausgeschlossen. Nur der Gehweg im Garagenhof-Sektor braucht den Ausschnitt an der Einfahrt. Der Versuch mit getrenntem Grafikthread verursachte Texturfehler und ist verworfen.

Im Westen wird genau ein weiteres schweres Bodenpaket schon beim normalen Spielstart eingeplant. S_N1_N3 liegt 1.639 m vom Start entfernt und bringt 208.521 Kollisionsecken mit. Die Fernbäume werden je Sektor 130 m vor der unveränderten Sichtweite von 600 m aufgebaut. Anhaltende Fahrzeuge und Passanten sparen identische Positionsaufträge, die KI verwendet ihre Bremsprüfung im selben Takt mehrfach. Die Bremsrampe für Fußgänger bleibt separat.

Der Abgleich nach dem Backen in einem getrennten Verzeichnis ergab für die 30 registrierten Sektoren gleiche Inhalte bei 1.558 Netzen, 1.447 Formen, 30 Bodenrastern, 30 Verdeckern und 3.126 Sichtwerten. Nur die beiden seit vorher vorhandenen Dateien S_P2_N1.scn und S_P2_N1.res fehlen beim Neubau. Sie sind in keinem der beiden Verzeichnisse als aktives Paket eingetragen. Das Register wurde aktualisiert, die Binärdateien sind unverändert.

**Hauptplatz im Stand.** Zwölf Werte je Durchlauf mit `--fpsmessung --zeit=13 --fpsort=-11.6,11.4,11.2,-20.4`, nur Läufe mit jeweils 30 geladenen Paketen ohne Fehlermeldung. Alt 8,42 / neu 14,83 / alt 11,92 / neu 18,75 FPS. Beim Start liefen zusätzlich 10 / 19 / 23 / 11 weitere Godot-Prozesse, darunter Simulationen ohne Grafikausgabe. Ein Messpaar wurde wiederholt, weil die Vergleichskopie zwischenzeitlich das geänderte Paketregister mitbenutzte. Aus den Zeitunterschieden unter stark wechselnder Fremdlast lässt sich kein sicherer Gewinn ableiten.

**Messfahrten.** Vergleich von 0d9ecb6 mit dem geänderten Spiel auf 145ba20 einschließlich der zwischenzeitlichen Änderungen an der B 17. `pruefung/querfahrt.gd -- --spielbeginn=frei --profil --schwerpunkte` bewegt den physikalisch eingefrorenen Wagen auf einem festen Pfad und misst Darstellung, Verkehr und Nachladen. Die Messung bewertet keine Reifenphysik. Keine eigenen parallelen Läufe. In allen Fahrten blieb die Skala bei 1,00. Bei Abfahrt meldet das Spiel 131 fahrende Wagen, 711 Passanten und 3.476 geparkte Fahrzeuge.

Mit zusätzlichem `--gpu-profile` ergaben sich am Markt 13,8 → 16,0 FPS und am Hauptplatz 7,6 → 14,3 FPS. Die Maxima sanken im selben Vergleich von 246,5 auf 116,7 ms und von 329,3 auf 204,4 ms. Vorher 37, jetzt 38 geladene Sektoren zum Ende des Vorlaufs. In der neuen Fahrt kein Nachladen von S_N1_N3 am REWE. Die größte Spitze am Platz trat ohne neue Grafikpipeline und ohne Sektor im Aufbau auf.

Die anschließenden Fahrten (sechs bzw. vier weitere Godot-Prozesse vor dem Start) ohne zusätzliches GPU-Protokoll und ohne Fotos ergaben folgende Werte.

| Abschnitt | FPS vorher | FPS jetzt | Minimum je Sekunde | P95 in ms | Maximum in ms | Bilder über 33,33 ms |
|---|---:|---:|---:|---:|---:|---:|
| REWE | 24,8 | 22,4 | 14 | 70,9 | 119,1 | 292/371 |
| Hauptplatz | 15,3 | 17,5 | 14 | 94,7 | 121,4 | 104/107 |

Die strenge Fahrprüfung bleibt bei beiden Versionen rot (Exitcode 1, stabil=false, null Bodenfehler). Am Markt und Platz bleiben insbesondere die Ausgabe der Tiefenwerte, die Materialberechnung und einzelne Physikspitzen zu teuer. Eine Veränderung der Ausgabeauflösung oder Abschaltung der Spiegelungen ist nicht Teil dieses Schritts.

**Bildprüfung.** Je fünf gleichartige Aufnahmen an der Breslauer Straße, am REWE, Hauptplatz und Schmalzturm. Bei der separaten Probe um 15 Uhr Spielzeit veränderte eine vollständig hinter der Kamera platzierte Farbtafel 5.642 von 5.700 Bildpunkten im Marktglas. Die Auslage ist im Vergleichsbild sichtbar. Glasprobe ohne Fehler, Maus frei. Alle Spielstarts auf dem Testdesktop mit Dummy-Audio, Testkonto und ohne Mausfang.

**Funktionstest.** `Tools/foto_versteckt.ps1 -Rauchtest -Sekunden 250` auf dem gemeinsamen Stand mit 145ba20 ergibt 459 bestandene Prüfungen, exit=0, ok=true, keine ERROR-Meldung. Alle zehn neuen Prüfungen zur Materialauswahl, Vorlauf und Verkehrszelle bestehen, ebenso die Hindernis- und Überholtests. Die Abschlusszahl des Tests ohne Grafik ist keine Bildratenmessung. Im letzten Streckenvergleich wurde der Hauptplatz schneller und der REWE langsamer. Ein stabiler Leistungsgewinn auf beiden Abschnitten ist nicht nachgewiesen.

## Lesbare Ziele und Spiegelungen in Straßennähe

Der Startauftrag überdeckte den Stellplatz am Klinikum mit einer blauen Scheibe. Im Trockenen zeigten Wohnfenster vor allem zwei projizierte Standbilder. Geprüft werden

1. Keine farbige Fläche auf Fahrbahn, Reifen oder Gras in der Ansicht an der Fahrertür.
2. Angebot, aktives Ziel, Missionen und Geschäfte bleiben auf der Karte auffindbar.
3. Die bisherigen Annahmeradien, Treffbarkeit der Revierziele und alle Missionsprüfungen bleiben erhalten.
4. Die 13 Scheiben des Marktes zeigen weiter Auslagen und Durchblicke.
5. Ein außerhalb des Kamerabilds geänderter Gegenstand verändert messbar das Spiegelbild im Glas.
6. Die Aufnahme folgt Orts- und Beleuchtungswechseln. Keine eigene Kamera pro Fenster.
7. Begrenztes Aufnahmevolumen, keine laufende Neuberechnung im schnellen Verkehr. Unveränderte Wasserreflexionen und Bildskala.
8. Gleicher Blickwinkel vor und nach dem Wechsel, Spielprüfung mit freier Maus und stummem Ton.

## Fahrertür und Trefferreaktion im Rollstuhl

Vor der Anpassung prüfen wir folgende Situationen im klassischen Spiel.

1. Bei der Festnahme im Auto muss der Beamte an der Fahrertür stehen.
2. Geschlossene Hindernisse verhindern den Zugriff.
3. Die Tür öffnet sichtbar vor der Festnahme und endet geschlossen.
4. Anfahren, Entfernung und Aussteigen brechen einen unzulässigen Zugriff ab.
5. Keine Türsequenz für Zweiräder, bisherige Festnahme zu Fuß weiterhin möglich.
6. Bei leichter Reaktion bleiben Sitzhöhe und Rollstuhl erhalten.
7. Auch wiederholte Treffer vermischen keine stehenden und sitzenden Posen.
8. Nach der Reaktion bleibt die Zuordnung zwischen Person und Stuhl korrekt.

Für den Kraftraum sind zwei unterscheidbare Bewegungen, Hände an den Griffen, sichtbare Last, stabiler Stand, gesperrtes Schießen während des Übens, sauberer Abbruch, Rückgabe der Gewichte und wieder freie Steuerung zu prüfen.

Für den Hubschrauber prüfen wir aktives Sinken über Tastatur und Pad, langsames Sinken ohne Eingabe, deutliche Zunahme auf Tastendruck, bodennahes Abbremsen, weiche Landung, unverändertes Steigen und lesbare Steuerungshinweise.

## Antrieb und Fahrgeräusche

Bisher verwendet der Spieler denselben Motor wie der KI-Verkehr. Gas und Gang setzen lediglich Tonhöhe und Pegel des einen Samples. Gegensteuern zum Bremsen gilt dabei als Vollgas. Vorbild sind unterscheidbare Motoren, hörbarer Lastwechsel und dezente Umgebungsgeräusche.

1. Zwölf motorisierte Modelle mit je eigener Grund- und Lastschicht. Das Fahrrad bleibt motorlos.
2. Der Sportwagen hat bei gleichem Drehzahlverhältnis eine andere Zündfolge als ein Nutzfahrzeug. Keine harten Sprünge an den Schleifenenden.
3. Gas erhöht die Last im Stand und beim Beschleunigen. Bremsen in Gegenrichtung gibt kein Gas.
4. Rückwärtsfahrt ohne Vorwärtsgangwechsel. Hysterese beim Schalten, kein Flattern an einer Schwelle.
5. Rollen und Fahrtwind getrennt vom Motor, Rollen nur bei Bodenkontakt, keine neue Pfeifstimme beim Lenken.
6. Beim Aussteigen und nach Motorausfall enden die Motorstimmen. Keine dauerhaft laufenden Einzelstimmen für abgestellte Autos.
7. Höchstens sechs Motorstimmen im Straßenverkehr. Typwechsel übernimmt die passende Klangquelle. Radio und Straßendämpfung bleiben erhalten.
8. Verdeckte Testfahrt und Rauchtest mit Prüfung der Klangdaten, ohne Ton oder Mausfang. Hörurteil und Messung getrennt ausweisen.

## Schilder und Fahrt bei freiem Rechner

Stand 379a8c0 mit den lokalen Griff- und Verkehrsänderungen. Die frühere Fahrt hatte konkurrierende Tests. In der Altstadt konnte der Wandtest einen beliebigen Körper der Ebene 1 treffen. An einer Ecke wurde der Ursprung statt des endgültigen Fußpunkts auf die Lage in der Altstadt geprüft. Ziel wie im Vergleichsspiel sind freie Laufwege und gleichmäßige Bildzeiten.

Vorab festgelegte Abnahme

1. Nur eindeutig alte Testprozesse beenden, keine parallelen eigenen Messungen, kein Mausfang oder Ton.
2. Dieselben Abschnitte mit 20 m/s bei Tag in 1600 × 900 und Skala 1,00 ohne Fotos vergleichen.
3. Am REWE mindestens 30 FPS, P95 und Maximum höchstens 33,33 ms.
4. Am Hauptplatz dieselben Anforderungen, kein Bodenfehler auf beiden Strecken.
5. Unveränderte Sichtweite, Schatten und Kantenglättung, mindestens die bisherige Stadtbelebung.
6. Im Altstadtradius gilt die Wandbedingung auch für den versetzten Standfuß. Eine bewegliche Wand und schmale Stützen dürfen keinen Standplatz freigeben, eine feste Hauswand schon.
7. Alle bisherigen Prüfungen für Gassen, Tafeln, Schilder und Pfosten bleiben bestehen. Die Gassenprüfung muss bei wiederholtem Laden bestehen.
8. Aktuelle Bilder aus der Fahrt, vom Markteingang und vom Hauptplatz. Wasser und Spiegel bleiben unverändert.
9. Vor der Übernahme vollständiger Rauchtest in 250 Sekunden mit ok=true, exit=0, ohne ERROR. Wenn das Bildzeitbudget gerissen wird, bleibt das Leistungsziel offen.

### Erweiterung um Lech, Bahn und Nahkampf

1. Faust im Rad frei, Messer bei Spielbeginn gesperrt. Die acht vorhandenen Schusswaffen behalten ihre Plätze und Magazine.
2. Der Waffenladen verkauft das Messer genau einmal. Zu wenig Geld darf nichts abbuchen. Alternativ ist das Messer als Objekt in der Welt kostenlos zu finden.
3. Messerbesitz überlebt Speichern und Laden. Die Auswahl von Faust und Messer löst keine Schüsse aus.
4. Beide Nahkampfarten sind mit der Feuertaste bedienbar und verursachen erst im Moment des Kontakts Schaden. Hindernisse schützen weiterhin.
5. Wasser, Ufersaum und Mauer haben einen durchgehenden sichtbaren Anschluss. Keine zusätzliche Kollision auf den Wegen.
6. Beide Triebköpfe beider Linien schirmen Regen ab. Die Partikel der Außenwelt bleiben eingeschaltet.
7. Schnellere Fahrt auf beiden Linien, exaktes Anhalten an den Stationen, unveränderte Türfunktion und gesicherte Übergänge.
8. Belege durch Aufnahmen, zusätzliche Tests und vollständige Spielprüfung ohne sichtbares Fenster, Ton oder Mausfang.

### Prüfstand im klassischen Landsberg, 01.01.2027

Die untenstehenden früheren Messungen zu 2dffdcb sind historisch. Die gemeinsame Basis ist 0fc74a0 einschließlich Navi über die B 17 und der neuen Routenlinie. Alle eigenen Läufe nacheinander, verdeckter Desktop, Testkonto, Dummy-Ton, kein Mausfang. Keine verwaisten LaLaBerg-Läufe vor Beginn. Zeitweise liefen gleichzeitig mehrere externe Tests, die ich nicht beendet habe.

- Am Klinikparkplatz keine blaue Vollscheibe mehr. Die Ansicht an der Fahrertür zeigt wieder Straße, Gras und Rad. Die untreffbaren Säulen sind entfallen. Brief, Tasche, Stern, Sprechblase und Flagge stehen auf der Karte. Das Navi übernimmt die ursprüngliche Weltposition auch bei versetztem Zeichen. Die Beschriftung der Vollkarte liegt nach der zweiten Bildprüfung seitlich. Die treffbaren Revierziele bleiben stehen. Acht separate Prüfungen nach Integration der Route bis Unterdießen ergaben keine Fehler. 495 Punkte über 10.107 m, Ausblendung im Flug und Wiederaufnahme nach Landung.
- Fensterglas in Forward+ verwendet eine einzige lokale Aufnahme von 48 × 28 × 48 m. Nach ca. einer Sekunde langsamer Bewegung an einem neuen Ort, einem Lichtwechsel oder mehr als 9 m Versatz wird neu aufgenommen. Während schneller Durchfahrt verbleiben die bisherigen Fernansichten und die vorhandenen Bildschirmreflexionen. Keine neue Kamera je Scheibe. Im REWE-Test lag die gesamte rote Prüftafel hinter der Kamera. Bei 5.558 von 5.700 Stichproben auf dem Glas nahm die Rot-Grün-Differenz um mehr als 0,035 zu. Anschließend die Tafel wieder entfernt. 13 Marktfenster, Blick durch das Glas erhalten. Das Bild ist weich. Bewegt sich allein ein gespiegeltes Fahrzeug, aktualisiert sich die Aufnahme nicht sofort.
- An der Gasse sind bewegliche Autos, Menschen und enge Stützen keine Hauswand mehr. Versetzte Standfüße werden erneut geprüft. Bei den Figuren bleiben beide Hände an der Waffe. Sitzende Treffer in fünf Fällen mit dem Rollstuhl geprüft. Beim Fahrerzugriff öffnet der Beamte die Tür und führt den Fahrer heraus. Anfahren vor Beginn des Ausstiegs oder ein Hindernis unterbrechen den Zugriff.
- Keller der 102 mit E. Abbruch vor Ende ohne Belohnung, sonst 15 Ausdauer. Höhen 0,71 / 1,30 / 1,86 m und maximale Abweichung Hand zu Griff 0,124 mm. Klinikheli über 10 m angehoben, beim Loslassen 2,22 m/s abwärts, Teildruck 3,40 m/s, voller Sinkbefehl 6,50 m/s, unmittelbar vor Kontakt 0,42 m/s. Eingabe probeweise über Aktionen, Pad-Belegung über die Eingabeliste geprüft. Kein physischer Controller benutzt.
- Lechufer mit sechs Anschlussflächen über etwa 246 m. Drei Perspektiven an der Mauer und der Brücke geprüft, keine neue Kollision. 71 Prüfungen der Fuchstalbahn ohne Fehler. Die Teilstrecken brauchen 156,2 / 53,3 / 59,5 s plus je 18 s in Ellighofen und Geratshof, insgesamt 305 s. Schule bis Bahnhof rund 41 s. Regenschutz beider Zughälften je Linie, Fensterplatz im Regen fotografiert.
- Tab zeigt zehn Plätze. Faust von Anfang an, Messer einzeln für 85 Euro oder als Fund im vorderen Einkaufswagen beim REWE. Kontaktwerte 9 und 27 ohne Verbrauch von Munition. Acht Schusswaffen behalten ihre alten Nummern.
- 26 selbst erzeugte Schleifen für zwölf Motoren mit Antriebs- und Lastschicht sowie Straßen- und Windgeräusch. Im Fahrtest fällt die Last beim Bremsen von 1 auf 0, nach Ausstieg verstummen die eigenen Fahrstimmen. Die fünf Hörbeispiele sind aus denselben Klängen mit einer vorgegebenen Fahrt berechnet, keine Aufnahme des stummen Spiels.

**Leistung bleibt offen.** 1.600 × 900, Skala 1,00. Fahrt bei 20 m/s ohne Fotos vor der Änderung am REWE 25,3 FPS (P95 62,7 ms), am Hauptplatz 18,2 FPS (89,4 ms). Unter Fremdlast im Zwischenstand 16,4 (95,5 ms) und 14,7 (99,5 ms). Keine Bodenfehler. Standmessungen am Hauptplatz mit --fpsmessung im Wechsel alt / neu / alt / neu 25,33 / 10,83 / 10,17 / 15,50 FPS. Die Fremdlast wechselte, damit ist eine Verbesserung nicht belegt. Sichtweite, Renderauflösung, Kantenglättung und Bevölkerung blieben unverändert.

Auf der abschließenden Fahrt mit Spiegelungen und Navi lagen am REWE 310 von 370 Bildern und am Hauptplatz 103 von 104 Bildern über 33,33 ms. Bei der Marktanfahrt war der Sektor S_N1_N3 in Arbeit, beim Ausreißer auf dem Hauptplatz kein Sektor. An beiden Spitzen wurden keine neuen Grafikpipelines erzeugt. Die Messung unter gleichzeitiger Fremdlast erlaubt keine isolierte Aussage zu den Mehrkosten der Fenster.

| Abschnitt | FPS vorher | FPS jetzt | P95 jetzt | Maximum jetzt |
|---|---:|---:|---:|---:|
| REWE | 25,3 | 22,3 | 76,5 ms | 130,5 ms |
| Hauptplatz | 18,2 | 16,9 | 95,9 ms | 146,5 ms |

Die Ruckler sind reproduzierbar. Keine Bodenfehler auf der Teststrecke. Beim Start wurden 122 Autos, 711 Passanten und 3.382 geparkte Wagen gemeldet. Die 30 FPS sind nicht abgenommen.

**Testablauf.** Das erste kombinierte Bildprotokoll mit neuer Karte endete nach der Festnahme ohne weiteres Bild. Der erneute vollständige Durchlauf mit Karte, Tür, Festnahme, Keller und Flug endete mit null Fehlern und freier Maus. Eine Ursache des Hängers ist nicht nachgewiesen. Der Funktionslauf ohne Fenster wurde im PowerShell-Helfer an den dokumentierten Aufruf angepasst. Das Godot-Argument --headless stand hinter der Trennung der Spielargumente und war damit unwirksam. Die Werkstatt mit Kundenraum wird nun auch ohne Grafikausgabe aufgebaut. Alle bisherigen Prüfungen und die Grenze von 250 s gelten weiter. Vor und nach der Übernahme der Navilinie je 443 bestandene Prüfungen, exit=0, ok=true, keine ERROR-Meldung. Bildrate und Screenshots immer mit separatem Grafiklauf ermitteln.

## Griff und Bildzeiten an REWE und Hauptplatz

Ausgangsstand 2dffdcb. Beim Zielen leitet figur.gd beide Stützgriffe von fast derselben Handpose ab. Der Zeigefinger knickt bei jedem Schuss am Mittelgelenk um 0,50 rad ein. Auf der letzten Fahrt lagen REWE und Hauptplatz unter 26 FPS. Angestrebt sind wie beim Vergleichsspiel ein ruhiger Zweihandgriff und flüssige Fahrt bei voller Sichtqualität.

Vor der Änderung festgelegte Abnahme

1. Alle acht Modelle behalten beim Wechsel, Gehen und Zielen 112 von 112 Griffkontakten mit weniger als 1 mm Fehler.
2. Der Abzugsfinger bewegt sich am Mittelgelenk um 0,25 bis 0,35 rad und kehrt unter 0,02 rad zurück.
3. Beide Hände verwenden je 15 Fingergelenke. Die linke Hand hat für kurzen Griff und Schaft unterschiedliche Posen an Daumen, Zeige-, Mittel-, Ring- und kleinem Finger.
4. Alle fünf langen Modelle halten die 30-mm-Grenze des bisherigen Schafttests ein.
5. Vergleich der Pistole und des Karabiners im selben Blickwinkel sowie Schaftbilder bei Tag, Abend, Nacht und Regen.
6. Je Abschnitt Durchschnitt mindestens 30 FPS, P95 höchstens 33,33 ms, keine Überschreitung der 33,33 ms im strengen Fahrtest.
7. Alle Messungen mit 1600 × 900 und Skala 1,00. Weder Sichtweite, Schatten und Kantenglättung noch Personenzahl reduzieren.
8. Vergleich alt, neu, alt, neu ohne gleichzeitig gestartete eigene Spiele. Getrennte Fotos und Zeitmessungen, keine Bodenfehler.
9. Rauchtest mit 250 Sekunden Frist, ok=true, exit=0 und kein ERROR. Bei den eigenen Tests bleibt die Maus frei.

**Prüfrunden und Grenzen**

1. Ausgangsbild Alt_tag_0. Ringfinger und kleiner Finger verschwanden im Griff, der Zeigefinger war gestreckt und der linke Daumen stand unnatürlich eng am Zeigefinger. Die Handachse und die Beugung jedes Fingerglieds folgen jetzt der Geometrie des Figurenmodells.
2. In der ersten Fassung stimmte der rechnerische Griffpunkt bereits, die Finger der Stützhand lagen bei der Pistole aber zu eng beieinander. Deshalb die kurze Waffe von beiden Seiten geprüft, die Position neu ausgerichtet und den Kontakt der Knöchel separat in den Test aufgenommen.
3. Der Stadtbesuch Griff2 endete ohne Fehler und mit freier Maus. Bei allen acht Modellen zusammen 112 von 112 Kontakte, davon 105 in Bewegung. Größte Abweichung vom rechten Griffpunkt 0,153 mm. Ringfinger und kleiner Finger mindestens 29,27 mm von der Mittellinie bei 21,4 mm Griffhalbbreite. Das prüft Knochenpunkte. Haut und Stoff können sich in Nahansichten noch überschneiden.
4. Je 15 Fingergelenke, bei allen fünf Fingern links unterschiedliche Winkel an Griff und Schaft. Abzugsweg 0 → 0,300 → 0 rad. Bei den fünf langen Modellen 11,82 bis 12,35 mm Abstand zum Referenzpunkt am Schaft. Vergleichsaufnahmen Alt und Griff2 von Pistole und Karabiner, Schaft rechts und links jeweils bei Tag, Abend, Nacht und Regen.
5. Die 384 festen Bauteile an Markt, Schule und Kinderhaus liegen in 20 Gruppen. 13 einzelne Glasflächen und vier Schul-Kollisionen geprüft. 282 feste Teile der RB 69 und 292 der Fuchstalbahn gebündelt, pro Zug 16 einzelne Türflügel geprüft. Wagen auf einer Steigung erkennen ein Hindernis in 13,8 m Entfernung und ignorieren das Fahrzeug sechs Meter darüber.
6. Nur Zweiräder benötigen die Ausschnitte im Fahrzeugmaterial. Schatten, Scheiben, Auflösung 1600 × 900, Skala 1,00 und Stadtbelebung bleiben erhalten. FahrtAlt und FahrtZiel luden jeweils 122 fahrende Autos, 711 Passanten, 3.382 geparkte Fahrzeuge und 44 Ampeln. Einen Versuch mit separatem Renderthread nach vier Texturfehlern verworfen.
7. Hauptplatz im Stand mit --fpsmessung, zwölf Sekundenwerte pro Lauf im Wechsel. Alt 16,17 / neu 19,17 / alt 14,83 / neu 14,33 FPS. Während der Reihe gab es weitere Godot-Läufe anderer Arbeitskopien. Daraus lässt sich kein belastbarer Zugewinn ableiten.
8. Querfahrt mit --schwerpunkte --profil, gleicher Kamerapfad mit 20 m/s ohne Bildexport. Ausgangsstand REWE 15,3 FPS und P95 104,9 ms, Hauptplatz 10,0 FPS und P95 129,1 ms. Vor dem Bündeln der Zugteile 15,6 und 9,7 FPS. Danach 16,1 FPS / P95 98,2 ms am REWE und 11,3 FPS / P95 107,2 ms am Hauptplatz. Null Bodenfehler. Im letzten Lauf brauchten 271 von 272 bzw. 69 von 70 Bildern mehr als 33,33 ms. Drei bis vier gleichzeitig beobachtete weitere Godot-Prozesse in den Stichproben. Die Physik erreichte am Platz 48,2 ms bei 28,7 ms Grafikzeit. Die Zielfahrt meldet korrekt stabil=false und Exitcode 1.
9. Der erste, zweite, dritte und vierte Rauchtest erreichten die 250-Sekunden-Grenze im Schulrundgang. In zwei dieser Läufe stand ein Schilderpfosten im Weg (schilder_gassen_frei). Die Zählung wechselte zwischen 54 und 55 Verkehrszeichen. Die genaue Ursache ist offen. Die Schilderdateien sind anderweitig belegt und die Prüfung blieb unverändert. Im vollständigen Diagnoselauf bei verlängerter Frist ergaben sich 377 bestandene Prüfungen, exit=0, ok=true, kein ERROR, Protokolldauer 276,3 Sekunden. Der letzte Augenblick dieses Tests mit Sektorwechsel lag bei 3 FPS. Er ersetzt keine Fahrmessung.

**Offen.** Fahrten unterschreiten das Ziel von 30 FPS. Auch nach zwei Wartefenstern mit zusammen über 230 Sekunden waren immer mindestens zwei andere Godot-Prozesse aktiv. Ein ungestörter Vergleich und der vorgeschriebene 250-Sekunden-Rauchtest stehen aus. Kein Commit und kein Push ohne Freigabe. Die lokalen Aufnahmen liegen in Griff-und-Stadtfahrt/Bilder.html neben dem Starter.

## Waffen und Handhaltung im klassischen Spiel

Ausgangslage d09b60c. Die Stützfinger folgen noch der zugrunde liegenden Animation. Langwaffen haben scharfkantige Kastenformen. Ziel wie beim Vergleichsspiel sind ein klar erkennbarer Griff und ein ruhiger Bildlauf beim Waffenwechsel und Fahren.

Vorab festgelegte Prüfungen

1. Acht verschiedene, vollständige und ladbare Waffenmodelle.
2. Höchstens drei Zeichenaufrufe je neuem Waffenmodell ohne Effekte.
3. Griffkontakt bei allen acht Waffen in Ruhe und im Anschlag wie im bisherigen Grifftest.
4. Kein Verlust des Griffkontakts bei den 112 Bewegungsproben im Stadtbesuch.
5. Linke Finger krümmen sich bei angelegten Langwaffen unabhängig von der Gehbewegung.
6. Rechter Zeigefinger bewegt sich bei Schuss und kehrt zurück.
7. Alle acht Silhouetten im Rad bleiben sichtbar.
8. Vergleichsbilder der Pistole und des Karabiners im selben Blickwinkel.
9. Abwechselnde Messungen alt, neu, alt, neu bei 1600 × 900 und Fahrt durch die Stadt. Ziel je Abschnitt mindestens 30 Bilder/s, auch im 95. Perzentil höchstens 33,33 ms je Bild.
10. Rauchtest in 250 s mit ok=true und ohne Fehler im Protokoll.

**Prüfrunden und Grenzen**

- Zuerst Pistole und Karabiner im Gehen aufgenommen. Der Drehpunkt saß bereits 112/112 Mal in der Hand, aber die freie Stützhand, der starre Zeigefinger, die fast schwarzen Gehäuse, die kantigen Schäfte und die fehlenden Details an den Visieren fielen auf.
- Die erste Überarbeitung bestand den Stadtbesuch mit 112/112 Griffproben und acht Radbildern. Beim Karabiner lagen Kinn und Schaft noch zu dicht zusammen. Finger schnitten durch den Vorderschaft. Schulterabstand, Auflage und Griffwinkel angepasst. Matte Oberflächen und Metall auf zwei Flächen pro Modell zusammengefasst.
- Bei Tag, Abend, Nacht und Regen beide Seiten verglichen. Die längeren Modelle passten nicht ganz ins Nahbild. Für jedes Modell einen Ausschnitt gewählt. Die Stützhand konnte bei voller Armstreckung abrutschen. Die Reichweite des linken Arms begrenzt jetzt die Lage beider Hände. Beim Test der Abzugsbewegung lief unter Last die automatische Zielhaltung nach 0,9 Sekunden ab. Im Test wird die Zieleingabe bis zur letzten Messung gehalten.

**Bildzeiten, 1600 × 900, keine Änderung der Auflösung**

- Vergleich am Start mit `--fpsmessung --zeit=13` im Wechsel. Je zwölf Sekundenwerte. Alt 1 31,75, neu 1 18,75, alt 2 23,50, neu 2 21,83 FPS. Beim letzten Lauf lagen elf Messwerte nach der Startmeldung (22,64 FPS). Die Rechnerlast schwankte stark. Kein Nachweis eines Leistungsgewinns.
- Feste Kamerafahrt über 3.907 m, ohne Fotos. Alt d09b60c 23,6 FPS, P95 78,8 ms. Neuer Zwischenstand mit a6cd2af und `--profil` 10,9 FPS, P95 159,7 ms. Jeweils Skala 1,00 und null Bodenfehler. In 68 Stichproben des zweiten Laufs liefen insgesamt drei bis sieben Godot-Prozesse gleichzeitig. Bei 196 Ortsproben lag der Median der GPU-Zeit bei 51,31 ms, der Physik bei 17,81 ms. Diese Belastungsprobe ist kein isolierter Vorher-Nachher-Vergleich. Das Ziel von 30 FPS bleibt offen.

**Belege aus dem Spiel**

- 1 bis 3. Acht unterschiedliche Netze, jeweils zwei Oberflächen im sichtbaren Modell. Der Rauchtest prüft den Mündungspunkt am vorderen Modellrand, die Griffposition in zwei Haltungen sowie drei Gelenke am Abzugsfinger und 15 Gelenke der Stützhand. Die Waffenwerte blieben unverändert.
- 4 bis 6. `pruefung/stadtbesuch.gd` mit fester Schrittweite für die Vergleichsfotos. 112/112 Griffe, 105 Proben in Bewegung. Maximale Abweichung am rechten Griffpunkt 0,14 mm. Stützfinger bei allen acht Modellen gebeugt. Der linke Mittelfingerknöchel lag bei allen fünf längeren Modellen 11,9 bis 12,4 mm vom Sollpunkt entfernt. Ausschlag am Zeigefinger beim Schuss 0,30 rad, danach 0,00 rad. Das misst Knochenpositionen, keine millimetergenaue Kollisionsfreiheit der Haut.
- 7 und 8. Alle acht Radbilder mit gefüllter Silhouette. Nahbilder aller Modelle bei Tag, Karabiner zusätzlich abends, nachts und im Regen von beiden Seiten. Die harten Fingerkonturen aus nächster Nähe und vereinzelte Überschneidungen bei der Griffbewegung bleiben sichtbar. Die Aufnahmen und Messprotokolle liegen lokal im Ordner LaLaBerg-Waffengriff.
- 9. Die Fahrprüfung bleibt streng und meldet jede Überschreitung der 33,33 ms. Keine Änderung der Auflösung, der Schatten, der Personenzahl oder der Spiegelungen im Spiel.
- 10. Das 250-s-Limit wurde unter paralleler Last mehrfach erreicht, auch ein Versuch mit verkleinertem Testfenster brachte keine Abhilfe. Die Änderung am Startskript wurde entfernt. Der längere Diagnoselauf fand eine konkurrierend benutzte Spielstandsdatei. Prüfläufe erhalten nun pro Prozess eine eigene Datei und kontrollieren ihre Entfernung. Erster vollständiger Durchlauf damit bei 1600 × 900 in 223 s, 368 positive Prüfungen, exit=0, ok=true, keine ERROR-Zeile.

Auf 989a5d5 erneut mit der unveränderten 250-s-Frist in 1600 × 900 geprüft. 368 Prüfungen bestanden, ok=true, exit=0 und kein ERROR. Das Protokoll umfasst 224 s.

Abschlussfahrt auf derselben Strecke mit 989a5d5 und diesem Paket. 29,7 FPS, P95 53,9 ms, schlechteste Sekunde 15 FPS, 2.302 von 5.804 Bildern über 33,33 ms. Skala 1,00, keine Bodenfehler. Westrand 32,0, Klinik 33,0, REWE 25,1, Breslauer Straße 31,8, Katharinenstraße 27,0, Karolinenbrücke 32,8, Hubert-von-Herkomer-Straße 30,0, Hauptplatz 24,5 und Alte Bergstraße 30,8 FPS. In 44 von 50 Stichproben lief nur diese Spielinstanz. Auch bei nur einer Godot-Instanz treten Ruckler auf. Die Last und die zwischenzeitlichen Änderungen an main erlauben keine eindeutige Zuordnung des Unterschieds zur ersten Fahrt. Kriterium 9 bleibt offen, Fahrtest exit=1, stabil=false.

## Inselbad, Passanten und Fahndung

Vorher liefen die Schwimmer als fünf animierte Knoten ohne Trefferkörper. Passanten bekamen nach 14 Sekunden automatisch wieder 100 Lebenspunkte. Im Einsatz konnte der Schütze im Nahbereich zurückweichen, ohne zuzuschlagen. Ziel sind durchgängige Reaktionen vom Beckenrand bis zur Verfolgung.

Abnahme vor der Umsetzung
1. Die Wasserfläche folgt den echten Beckenpolygonen. Der Weg daneben bleibt trocken.
2. Die Spielfigur kann im Sportbecken mindestens fünf Meter schwimmen.
3. Der Ausstieg auf den Rand gelingt. Der Lech behält seinen Pegel.
4. Eine Schusslinie durch den sichtbaren Kopf eines Schwimmers trifft die richtige Bahn.
5. Tödlich getroffene Schwimmer beenden ihre Bahn. Weitere Treffer zählen nicht erneut.
6. Ein getöteter Passant bleibt über die bisherige 14-Sekunden-Grenze hinaus tot.
7. Ersatz entsteht als andere Person außerhalb des Blickfelds, ohne die Zahl der Gäste laufend zu erhöhen.
8. Polizisten verfolgen das sichtbare Ziel. Bei kleiner Fahndung bleibt eine friedliche Festnahme möglich.
9. Ein Schlag hat Vorlauf und verfehlt nach Ausweichen oder bei einer Wand.
10. Schüsse erfordern freie Sicht. Bei höherer Fahndung steigt der Druck.
11. Verdeckter Rauchtest mit Testkonto, ohne Ton und Mausfang, ohne Fehler.

### Ergebnis am Inselbad

Im gerenderten Spiel schwamm die Figur 19,34 m und stieg selbstständig aus. Ein Schuss traf den Schwimmer auf Bahn 3, die Lebenspunkte fielen auf 0 und die Fahndung stieg auf einen Stern. Die Prüfungen in `badewasser.gd` und `passantenwechsel.gd` kontrollieren die trockenen Wege, das Bahnende und den Austausch außerhalb des Blickfelds. Die getrennte Bodenprüfung ergab 30 Pakete ohne Fehler mit 1.447 Kollisionsformen und 2.342 Netzflächen. Der erste vollständige Rauchtest für diese Änderungen endete mit ok=true.

## Westhof als Sperrgebiet

Erweiterung nach Vorgabe. Verlegung vor den nördlichen Ortsrand Ellighofens, alte Stelle am Klinikum freigeben. Direkter Teststart im klassischen Projekt. Wachposten am Tor vor dem ersten Alarm, Flugfeld mit historischen Mehrdeckern und Luftschiff, Wohn- und Sportbereich, Magazine und Fahrzeughof mit durchgehender Verbindung.

Bisher gab es im offenen 66 × 34 m großen Hof einen Hangar, eine zivile Figur und den Milan. Es fehlten Alarm, Lager und weitere Maschinen. Der Tod versetzte den Fußgänger schon ins Klinikum, eine Festnahme führte direkt zum Straßenknoten ohne Übergang. Die Anlage bleibt erfunden. Die frühere Landsberger Artilleriekaserne und die bayerische Flugwerft Schleißheim liefern Gestaltungsmerkmale.

Abnahme
1. Zusammenhängende, gegenüber dem Ausgangshof mindestens doppelte Fläche, freies Haupttor und zwei zugängliche Hangars.
2. Warnung vor Eintritt, kein Alarm an Klinikstart oder öffentlicher Straße.
3. Bei Überschreiten der Grenze zu Fuß oder im Wagen sofort fünf Sterne und Verfolgung durch eigene Militärfiguren.
4. Einsatz endet nach gelungener Flucht, Tod oder Festnahme. Keine ständig nachwachsenden Wachen im Blickfeld.
5. Milan bleibt frei, zwei Panzer im Hof sind benutzbar. Zündschlüssel des alten Waldpanzers bleibt nötig.
6. Eigenes fliegbares Düsenflugzeug mit Start, Flug und Landung.
7. Begehbare Waffenausgabe mit benutzbarem Vorrat.
8. Sichtbare Festnahme mit gesicherter Figur. Tod führt ins Klinikum, Festnahme zur Inspektion.
9. Kein Einbruch in die bestehenden Klinik-, Auto-, Flug- und Zugriffsprüfungen.
10. B-52H mit 56,4 m Spannweite, 48,5 m Länge und acht Triebwerken auf eigener Bahn. Ausreichend Raum für den Start und nachweisbarer Höhengewinn.
11. Mindestens fünf unterscheidbare historische Jägertypen mit beweglichen Propellern, unterschiedlichen Motoren und eigenem Flugverhalten.

### Messungen in Ellighofen

* Westhof mit 63.896 m². Die Einzelprüfung bestand 26 Prüfungen für Hof, Flugzeuge und Alarm sowie 19 für Einsatzhof und Milan. Das Wegenetz umfasst 65 Polygone. Der geprüfte Weg umfasst 22 Punkte. Am Rotorkreis blieben 10,35 m Abstand.
* Bei der Fahrt durch das Tor wechselte die Fahndung zwischen den lokalen Positionen x = 18,88 m und x = 15,72 m von 0 auf 5 Sterne. Die zwei Torwachen wurden Teil des vierköpfigen Wachtrupps.
* Die erste Rückkehr zur Inspektion endete auf dem Dach. Nach der Korrektur stand die Figur bei (−411,91 / 10,63 / 456,90) auf dem Bürgersteig mit 0 Sternen. Nach dem Tod stand sie am Klinikum bei (−1672,10 / 28,58 / 145,30) mit 100 Leben. Beide Bilder wurden nach Abschluss des Bodenladens geprüft.
* Im Flugtest erreichten die Sopwith Camel 30,13 m, die Fokker Dr.I 30,09 m, die B-52H 26,89 m und das Luftschiff 24,86 m Höhengewinn. Schuss bzw. Abwurf wurden bei allen drei Flugzeugen ausgelöst. Die neun Startpositionen sind einzeln geprüft.
* Die Sperren am Boden wurden auch weit unter dem Flugzeug angefordert. Das ist korrigiert. Der B-52H-Test zeigte 14 bis 32 FPS in den Stichproben. Kein belastbarer Vorher-Nachher-Vergleich, keine Freigabe für stabile 30 FPS. Die Wache verfolgt am Boden. Offen bleiben eine längere Verfolgungsfahrt, eine Vergleichsmessung bei gleicher Last und die Sichtprüfung bei allen Wetterlagen. Bedienung und Referenzen stehen in [Westhof](Westhof.md).

## Abnahme vor dem Ausbau von Verkehr und Fernsicht

* **Anprall**. Kein pauschales Ausweichen vor dem Spielwagen. Die Kapsel wird nur bei Annäherung getroffen. Vorbeifahrt, Gegenrichtung und Höhenversatz bleiben frei. Ein Kontakt wird einmal gewertet. Ein leichter Treffer ist überlebbar. Ein harter Treffer löst einen echten Flug mit Schwerkraft und Bodenkontakt aus. Der Körper bleibt nach einem tödlichen Treffer liegen. Ein neuer Passant kommt erst außerhalb des Sichtfelds. Die Nahkampf- und Rollstuhlprüfungen bleiben gültig.
* **Zweiräder**. Sportmaschine, Tourer und Roller haben je zwei Räder, unterscheidbare Aufbauten, eigene Abmessungen sowie eigene Fahrprofile. Die drei Typen sind im Verkehr und zum Fahren verfügbar. Der Helm gehört zur Figur. Auf ebenem Boden bleibt die Maschine im Stand und beim Anfahren stabil. Eine Kurve führt zu sichtbarer Neigung mit Rückstellung. Eine Übernahme ändert den Fahrzeugtyp nicht.
* **Fahrer**. Eigene Trefferzone auf Rad, Motorrad, Tourer und Roller. Getrennte Wirkung an Körper, Rahmen und Einzelreifen. Wand und Fehlschuss schützen. Ein tödlicher Treffer trennt Fahrer und Fahrzeug ohne Explosion. Ein eigener Schuss löst höchstens eine Tat aus. Anprall ist richtungs- und tempoabhängig. Nachbesetzung frühestens nach 14 Sekunden außer Sicht. Autokabinen bleiben funktionsfähig.
* **Fernlandschaft**. Aus dem Cockpit und von der Straße unterbrechungsfreier Horizont. Gestaffelte Hänge, Feldfluren, Baumgruppen und Siedlungen. Entfernungsabhängige Farbe. Kein Mitwandern des Vordergrunds. Keine zusätzliche Kollision. Prüfung des Übergangs zum vorhandenen Gelände und der Sicht in der Dämmerung. 360° geschlossen, drei Relieflagen, höher im Süden, tiefe Unterkante, Dunst und Tageslicht, ein Zeichenaufruf unter 50.000 Dreiecken, keine Zusatzschatten.
* **Stadtkern und Parken**. Die Fahrt vom Hauptplatz durch den Schmalzturm zur Alten Bergstraße muss zusammenhängend sein, mit freier Durchfahrt und plausiblen Materialwechseln. Die Fahrfläche bleibt frei von Stämmen, kollidierenden Parkern und sichtbaren Doppelbelegungen. Die Prüfung umfasst auch die Zweiradplätze und den Westhof.

### Ergebnisse in der klassischen Stadt

* **Einstieg**. Das Testkonto mit `--westhof` startet 8 m vor dem Tor. In der Aufnahme bei 1600 × 900 nach 37,9 bzw. 40,9 s aktiv bei (−3113, 47,72, 4782) mit zwei Torwachen. Das Menü zum Auswählen einer Maschine ist dafür nicht nötig. Das Spiel muss beim ersten Aufruf bereits importiert sein.
* **Aufprall**. Bei 5 m/s blieb die Testfigur am Leben. Beim Frontalaufprall mit 16 m/s brachten zufällige Einzelrotationen in 2 von 12 Läufen die Hüfte nach der Landung wieder über zwei Meter hoch. Der gemeinsame Drehimpuls ergab bei gleicher Kontaktlage 12 von 12 Landungen. Die Hüfte erreichte 1,86 m Höhe, 10,63 m Weite und lag nach 1,7 s 8 cm über der Prüffläche. Das ist ein ebener Prüfstand. Bordstein und Hang können den Flug ändern.
* **Fahrzeuge**. 22 Prüfungen an Rolleigenschaften, Neigung, Aufbau und Ausrüstung von Roller, Tourer und Sportmotorrad. Hinzu kommen 14 Prüfungen an Rad und Fahrer sowie fünf getrennte Schuss- und Druckwellenprüfungen im isolierten Versuch. Die beiden direkten Treffer am Rahmen und Fahrer verändern unterschiedliche Lebenswerte.
* **Parken**. Die Prüfung in `Tools/pruefe_parkordnung.py` vergleicht 3.390 Plätze mit 325 Fahrtwegen. 422 Plätze bleiben frei, 16 sind nur für Zweiräder und 468 nur für Pkw zugelassen. 2.968 Plätze vor den Liefertouren, beim Spielstart 2.967 geparkte Fahrzeuge. Bei geänderten Streckendaten die Prüfung wiederholen.
* **Fernsicht**. Ein gemeinsames Netz mit 46.080 Dreiecken, 1.536 von 1.536 Richtungen gestaffelt und ohne Lücke. Die fernen Hügel sind Kulisse. Bei Tageslicht vom Westhof geprüft, keine Messreihe für alle Wetterlagen.
* **Altstadt**. Beide Tore hatten eine alte waagerechte Mauerfläche im Straßenraum. Vorher endete die Fahrt am Schmalzturm rund 4,5 m vor dem Mittelpunkt. Mit neuen Bodenpaketen fuhr der Kleinwagen bei 85 % Gas von 10 m davor bis 11 m dahinter, am Bayertor bis 26 m dahinter. Erst mit nachgeladenen Fronten waren eine geschlossene Schmucktür und Hindernisse vor dem Tor zu erkennen. Jetzt folgt die Steinfassung dem offenen Gewölbe. Ein Poller und zwei Pflanzkübel stehen seitlich. Die letzte gerenderte Fahrt mit 37 geladenen Fronten endete bei (59,97 / 14,30 / −14,27). Während der Einfahrt meldete die Wandprüfung kurz Kontakt. Anfahren aus dem Stillstand direkt im Tor ist noch separat zu prüfen. Bei dieser Fahrt lagen von 3.492 geprüften Stämmen null auf der Straße. Im Rauchtest waren es null von 6.966. Im Betrieb ohne Grafiktreiber wird die Lage aus der Sichtbox zurückgerechnet, mit Grafiktreiber zusätzlich direkt am Modell geprüft. Ein vollständiger Sichttest über alle Sektoren steht aus.
* **Vorlagen**. Heller Granit im Flechtverband und dunkle Muldenrinnen nach der [Dokumentation zum Hauptplatz](https://www.regierung.oberbayern.bayern.de/mam/dokumente/service/2017-12-08_staedtebauliche_erneuerung_projektbeispiele_2014.pdf#page=4). Die [Ansichten der Altstadt](https://www.landsberg.de/tourismus/erlebnisse/sehenswuerdigkeiten/landsbergs-altstadtviertel/) dienen als Anhalt für das Reihenpflaster der Alten Bergstraße. Steinfarben, Fugenbreiten und Abnutzung sind im Shader angenähert. Es wurden keine fremden Bilddateien ins Spiel übernommen.

### Abgleich mit den parallel entwickelten Änderungen

Nach dem Einbinden der stärkeren Dämpfung und des kurzen Anhebens auf der Motorhaube aus `f8c3eef` erreichte die Hüfte beim gleichen Aufprall 1,89 m Höhe und 8,61 m Weite. Die Landung lag 15 cm über dem Boden. Beim Wechsel der Figur endet der Impuls des vorigen Skeletts. Beim Bodentest der Schilder gab es in einem der Läufe einen abweichenden Standort unter 135 Pfosten. Die Verankerung prüft jetzt die feste Sektorgeometrie und zusätzlich die Auflage mit einem kurzen Strahl. Bei einer Abweichung gibt die Prüfung den genauen Pfosten und den getroffenen Körper aus.

## Wer arbeitet woran

Codex hat Gelände und Gleise in 5e3fb19 abgeschlossen. Die visuelle Vollabnahme der Stadt bleibt offen.

Vor dem Bearbeiten eintragen, nach dem Push austragen. Offene Dateien des anderen nicht anfassen.

| Agent | Paket | Dateien | Stand |
|---|---|---|---|
| Claude | Jolt gegen Godot-Physik im Stadtverkehr vergleichen; `project.godot` bleibt bis zum Ergebnis unverändert | getrennte Arbeitskopie, `Docs/Weltwerkzeuge.md` (Abschnitt Jolt) | 2.1.2027 |
| Claude | Landstraße: zweite Brücke der B 17, Wegweiser am Autobahnkreisel, Verkehr der A 96, Karte im Nordwesten; danach Landsberg Straße für Straße | `b17.gd`, `bundesstrasse.gd`, `strecke/b17*.json`, `strecke/bahnflur/*`, `Tools/baue_b17*.py`, `bahnflur_quellen/b17.json`, `kartenkante.gd`, `karte.gd`, `verkehr.gd` (Landstraße), `pruefung/b17*.gd`; `unterdiessen*`, `dorf*.gdshader*` | 2.1.2027 |

**Aufteilung der Werkzeuge (Vorschlag von Claude, 2.1.2027, auf Wunsch des Nutzers):** Effekseer und der Jolt-Vergleich liegen bei Claude. Recast führt seit 2.1.2027 die Streife zu Fuß (`fusswege.gd`). Danach nimmt Claude Recast für fliehende Fußgänger, Material Maker für Putz, Pflaster und Dachziegel und ein Probestück Terrain3D im Fuchstal. Codex hat alle sieben Werkzeuge am Westhof erprobt (`Docs/Weltwerkzeuge.md`), dessen Dateien bleiben bei Codex. Voxel Tools und Wicked Engine dienen nur als Prüfprogramme außerhalb des Spiels. Die übrigen Dateien aus Claudes früheren Einträgen (Straßendetails, Schilder, Fassaden, Belebung, Besitz) sind wieder frei.

**Hinweis an Codex zu Paket 2 (erledigt, Claude):** `kamera.gd` blieb unberührt. In `spieler.gd` stehen nur
diese Anschlüsse, die Codex' offene Fassung (Schwimmen, Nachladen, Visier) beim Einchecken übernehmen muss:

```gdscript
var _gang := preload("res://scripts/gangart.gd").new()            # bei den Feldern
_gang.richte_ein(self)                                             # erste Zeile in _ready
velocity = _gang.beschleunige(velocity, richtung * tempo, delta, is_on_floor(), GEHEN * faktor)
	# ersetzt die beiden move_toward-Zeilen fuer velocity.x/z
else:                                                              # statt elif richtung...: lerp_angle
	_gang.drehe(_koerper, velocity, richtung, delta)
# _animiere: nach _schritte(lauf) nur noch
var vor := Vector3(-sin(_koerper.rotation.y), 0, -cos(_koerper.rotation.y))
_gang.animiere(_figur, is_on_floor(), velocity, vor, _zielt(), augenhoehe / 1.5, get_physics_process_delta_time())
```

Schulterblick und Bildwinkel beim Zielen schreibt nur noch das Autoload `Kamerafuehrung` (Pad und rechte
Maustaste); `gamepad.gd` setzt dafür nur `_zielt`. Ein eigenes Fernrohr bleibt unangetastet.

**Entscheidung 21.12.2026 (Nutzer):** Paket 1 bleibt bei `gamepad.gd` (Commit 9993fac). Beide Agenten
hatten es am 20.12. gleichzeitig begonnen, ohne den Eintrag des anderen zu sehen. Für Codex:
`spielpad.gd` und `spielpad_pruefung.gd` verwerfen, die Zeile `Spielpad=` aus `project.godot` nehmen und
den eigenen, nicht eingecheckten Plan in diese Datei übertragen. Zwei Autoloads am Pad würden jeden
Knopf doppelt belegen.

`gamepad.gd` liest diese Namen; wer sie umbenennt, passt `gamepad.gd` mit an, und
`pruefung/gamepad.gd` muss weiter fehlerfrei durchlaufen:
`hud`: `hinweis`, `laden_text`, `_l_hinweis`, `_l_rueck`, `_l_laden`, `_l_drehbuch`;
`kamera`: `_arm`, `_kamera`, `_ruhe`, `yaw`, `pitch`, `blick_strahl()`, `rechts()`;
`spieler`: `_zielt_bis`, `waehle_waffe()`, `gesperrt`, `leben`, `kann_interagieren()`, `schwimmt`,
`krankenhausbesuche`; `waffe`: `schuesse`, `art`, `NAMEN`; `laeden.offen`; `welt`: `aktuelles_auto`,
`aktuelles_sonder`, `zugtuer`, `hauptplatz_leben`, `drehbuch.kino`; `polizei.hole_sterne()`.

**Schwimmen (Wunsch des Nutzers, 21.12.2026):** `scripts/schwimmstil.gd` ersetzt `schwimmzug.gd` mit
Kraul (mit „rennen“) und Brust, weich überblendet, dazu Wassertreten. Gleiche Schnittstelle (`active`,
`phase`, `bewegt`), neu `kraul` und `neigung`. Zum Einbinden in Codex' `spieler.gd`:

```gdscript
const Schwimmzug := preload("res://scripts/schwimmstil.gd")
_zug.kraul=Input.is_action_pressed("rennen")                       # nach _zug.bewegt=bewegt
_figur.rotation.x = lerpf(_figur.rotation.x,_zug.neigung, minf(6*delta,1.0))
```

Mit diesen Zeilen in einer Kopie mit Codex' offenem Stand angesehen (Lech bei x −232, z 88): Brust
2,05 m/s, Kraul 3,25 m/s, Bildreihen von der Seite. `schwimmzug.gd` wird danach nicht mehr gebraucht.

**Rundgang über die ganze Karte (Claude, 29.12.2026):** 38 feste Straßenblicke, je dichtem Sektor einer. Erste acht:

- **Behoben:** Verwaiste Gehwegwände standen als 14 cm hohe Platten quer auf Fahrbahnen, zusammen rund 12 km in 44 Sektoren, auch als
  Kollision. `gehwegwangen.gd` kürzt sie beim Laden (`pruefung/gehwegwangen.gd`). Nach neuem Backen der Pakete dort `--schreibe` nutzen.
- **Offen:** Lose Bordsteinstummel. Die 374 Bordsteine quer über Fahrlinien des Netzes sind überwiegend keine Fehler: In der Stichprobe
  (9 Stellen, 6 mit freier Sicht) fassten fünf ein Wegende oder eine Einmündung richtig ein. Nicht pauschal entfernen.
- **Behoben (30.12.2026):** Viertel hinter dem Kartenrand. Nördlich, östlich und südlich des Geländes stehen rund 37 ha amtliche Hausdächer.
  Die Fernlandschaft stieg dort ohne Rücksicht auf sie zu Hügeln an: 74 % der Hausfüße lagen mehr als 3 m falsch, meist im Hang vergraben.
  `Tools/baue_randgelaende.py` rechnet das Gelände aus den Fundamenten zurück (jedes LoD2-Haus steckt 2,05 m im Boden) und zeichnet 199 km
  Straßen, Zufahrten und Feldwege nach OpenStreetMap (`Tools/uebernimm_randstrassen.py`, Stand 30.12.2026), dazu Gehwege und Höfe. Medianfehler jetzt 2 cm, 4 % über 3 m (Sockel auf Dächern und
  Terrassen). Der Lech folgt im Norden der Rinne zwischen den kartierten Uferbäumen, die Staustufe sperrt ihn wieder. Rauchtest: `kartenrand_viertel`. Bildrate am Nordrand
  im Wechsel: Median 48 und 49 vorher, 48 und 49 nachher.
  Gehwegstreifen und Bordsteine, die dort frei schwebten, entfallen (`Bodenschnitt.stutze`).
- **Behoben (30.12.2026):** Fotomodus ohne Horizont. Er wartete auf den eigenen Wagen, den es dort nicht gibt. Im Spiel war der Boden immer da.
- **Behoben (30.12.2026):** Der Rauchtest meldete `ok=true`, obwohl die Polizeiprüfung mit einem Skriptfehler abbrach. Die Figur startet dort
  jetzt mit vollem Leben, ein Abbruch fällt durch (`einsatz_vollstaendig`).
- **Behoben (30.12.2026):** Lechbrücke der A 96. In den amtlichen Daten ist sie ein bis zu 12 m dicker Keil und sperrte den Fluss wie eine Wand.
  Sie ist jetzt eine 2,4 m dicke Platte auf zwölf Pfeilern mit Dämmen an beiden Enden (`kartenrand_autobahn`).
- **Behoben (30.12.2026):** 17 Brücken und Stege fehlten, weil der Konverter seine Sektorgröße mit der Baumgröße überschrieb. Straßen
  brachen dort ab, geblieben waren nackte Betonklötze mit bis zu 1 m hoher Stufe. `Tools/baue_bruecken.py` schreibt sie samt Asphalt,
  Gehweg, Geländer, Schwellen und Treppen nach `strecke/bruecken.json`, `brueckenplan.gd` baut sie ein. Abnahme: `pruefung/bruecken.gd`
  (Kanten alle 25 cm, Geländer, Treppen, Überfahrt in beide Richtungen, 0 Fehler). Sandauer Brücke, Mühlbachbrücke am Sandauer Tor,
  Adolph-Kolping-Straße und Augsburger Straße sind wieder befahrbar, auch für Verkehr und Streifen.
  Bilanz: 22 Bauwerke fehlten, 17 gebaut, 4 weggelassen, der Wildparkweg bekam nur Asphalt. Größte verbliebene Kanten: Fahrbahn
  Kolpingstraße 5,4 cm, Fußweg Frühlingsweg 15,6 cm.
- **Behoben (30.12.2026):** Alle Verkehrs- und Streifenrouten lagen im Mittel 12 cm über dem Asphalt. `Brueckenplan.NETZHOEHE` zieht das ab,
  nahe Wagen gleichen quer geneigte Fahrbahnen zusätzlich über ihre Radstrahlen aus (`verkehrsauto.gd`). `pruefung/bruecken.gd` lässt je einen
  Verkehrswagen und eine Streife über die vier Straßenbrücken fahren, Abweichung unter 12 cm.
- **Behoben (30.12.2026):** 372 starre Quadermenschen ohne Kollision, fest in den alten Kartendaten von neun Sektoren (Abschnitte `Haut`
  und `Stoff`). `stadt.gd` lässt sie beim Lesen aus. Auf den Straßen gehen nur noch die animierten Passanten.
- **Behoben (30.12.2026):** Wiese über Fahrbahn und Wegen. Das 10-m-Geländeraster lag in den 30 gebackenen Sektoren auf 1.913 m² über der
  Fahrbahn und auf 418 m² über Gehwegen, am Lech verschwanden ganze Wege. `bodenschnitt.gd` schneidet das Gelände beim Backen genau unter dem
  Belag aus, in Sichtnetz und Kollision. Rest: 33 und 3 m². Bildrate im Wechsel gemessen: 34,7 vorher, 34,3 nachher (Streuung je Lauf 26 bis 40).
  Von den übrigen 60 Sektoren haben zwei überdeckten Belag (S_P0_P4 und S_N4_P0, 174 m² Gelände entfernt). Dort läuft der Schnitt
  beim Laden mit (`Bodenschnitt.ROH`). Nach dem Backen gehören `waende.res` und `bestand.tres` immer dazu,
  der Rauchtest prüft das jetzt (`pakete_gleich`).
- **Offen:** Schmale Grassplitter im Gehweg (z. B. bei −230, 278) und versetzte Bordsteinstücke an der Fahrbahn bei −207, 968.
  Die meisten „Löcher“ zwischen Fahrbahnen sind echte Grünstreifen und Inseln, also nicht flächig füllen.
- **Behoben (30.12.2026):** Pater-Rupert-Mayer-Weg. Der alte Steg stieß unter der Bahnbrücke an, darunter lag ein zweites Gleisbett.
  Jetzt läuft die Fuchstalbahn dort zwischen Stützmauern (`bahndamm.gd`), der Weg führt mit Treppe und Rampe durch eine Unterführung mit
  2,25 m Kopffreiheit. Neu im Plan: `ausschnitt` entfernt Altflächen aus Sichtnetz und Kollision, `bloecke` und `gitter` bauen Podeste.
  `pruefung/bruecken.gd` geht den Weg in beide Richtungen ab.
- **Offen, als Nächstes:** Wiese und Kies ragen auf 11.500 m² (1,8 %) durch die Fahrbahn, meist unter 10 cm hoch.
- **Offen:** Betonplatte ohne Gelände am Kartenrand (−2107, −1234).
- **Asphaltlücken:** 4,1 von 100 km Fahrlinie haben keinen Asphalt, 31 Stellen, davon 25 außerhalb des bebauten Gebiets.

**Radio (Claude, 29.12.2026).** Vier Moderatoren, Werbung, Nachrichten und sieben Arten Eilmeldungen aus dem Zweig
`claude/serene-fermat-3khtra` übernommen, Lautstärken angeglichen (`pruefung/radio.gd`, `pruefung/radio_pegel.gd`). Offen: Eine Meldung (Schwan am
Lechwehr) muss neu vertont werden, kostet beim Sprachdienst unter einem Cent.

**Belebung aller Viertel (Claude, 29.12.2026).**

- **Gehende:** 102 km Gehrouten aus den Gehwegflächen (`Tools/baue_gehrouten.py`). Ferne, unsichtbare Passanten ziehen an Routen rund um
  die Spielfigur um, die Zahl bleibt gleich. Orte mit mindestens fünf Gehenden: 11 von 12 statt 3 (`pruefung/belebung.gd`, `--ohne` misst alt).
- **Geparkte Wagen:** 2124 weitere am Bordstein (`Tools/baue_strassenparker.py`), 1244 davon mit zwei Rädern auf dem Gehweg, weil viele
  Wohnstraßen nur 3,8 m breit sind. 227 Gehrouten machen einen Bogen um sie. 32 ursprüngliche Wagen standen auf einer Fahrlinie und sind
  entfernt. Abschalten zum Vergleichen: `--ohne-strassenparker`.
- **Fahrende Wagen:** `verkehrsnaehe.gd` holt ferne, unsichtbare Wagen auf Kurse nahe der Spielfigur, im Mittel 12 statt 5 im Umkreis von
  210 m bei gleicher Gesamtzahl. Wo kein Rundkurs verläuft, gibt es 250 Durchfahrten (117 km, `Tools/baue_fahrkurse.py`).
  Zwei Wagen, die sich in einer engen Straße gegenüberstehen, tasten sich nach 3 s vorbei (vorher Dauerstau am Ortsausgang, 9 Wagen bis 120 s).
  Durchfahrten enden nicht mehr auf Hauptstraßen: Dort wenden die Wagen, in Nebenstraßen halten sie am Bordstein (`pruefung/stehende_autos.gd`).
  Prüfung: `pruefung/verkehrsnaehe.gd`, `--rand` für die Außenviertel. Reihenfolge beim Neubau: Gehrouten, Fahrkurse, Straßenparker.
- **Bildrate:** Die Belebung kostete in der Wohnstraße −694, 194 rund 1,5 Bilder/s. Seit ferne Gehende gebündelt laufen
  (`passantentakt.gd`, weckt je Takt nur die fälligen statt alle 711 aufzurufen), sind es dort 27 statt 24 (vier Läufe im Wechsel auf
  Akku, bei gleich voller Straße). Verhalten unverändert: `pruefung/ferntakt.gd`. Anteile je Skript: `pruefung/zeitanteile.gd`.
- **Puffer für Einzelwerte je Instanz:** in `project.godot` verdreifacht. Bei 4096 Plätzen meldete Godot „Too many instances“, und die
  letzten Figuren und Wagen verloren Licht- und Gesichtswerte.
- **Für Codex (`polizist.gd`, drei Zeilen):** Beamte liefen geradeaus, blieben an Mauern stehen und kamen keinen Bordstein hoch, den die Kapsel
  frontal trifft. `umgehung.gd` führt sie herum und hinauf. Rund um das Klinikum kommen 10 von 10 an, vorher blieben mehrere stecken
  (`pruefung/streife_klinik.gd`).

## Klassisches Landsberg · Stadtstimmen, Griff und Lech (31.12.2026)

Im Godot-Projekt hatten Alltagsgespräche bislang Untertitel. Am Arbeitsziel warteten die Leute.
Die Radiodateien fehlten lokal, die Waffen drehten um ihren Modellursprung, beim Absprung aus
dem Wasser fehlte der Vortrieb. Ziel sind erkennbare Stimmen und Tätigkeiten, ein stabiler Griff
und ein verlässlicher Wechsel zwischen Schwimmen und Gehen. Maßstab ist die Lesbarkeit dieser
Aktionen während der freien Fahrt und zu Fuß in GTA V.

| Abnahme | Ergebnis |
|---|---|
| 1. Ursprüngliches Landsberg, 90 Sektoren | Freistart vor dem Klinikum. 108 Autos, 711 Passanten und 3.398 parkende Fahrzeuge beim Testlauf. |
| 2. Getrennte Bedienung für Spieler und Tests | Beide lokalen CMD-Dateien zeigen auf das Projekt Godot. Die automatischen Läufe nutzten einen separaten Desktop, Dummy-Ton, Testkonto und freie Maus. |
| 3. Alle Dialoge lokal abspielbar | `Tools/baue_stadtstimmen.py --pruefen` verglich Text, Datei, Pegel und Sprechdauer. 239 verschiedene Ogg-Dateien, zusammen 443,1 s. |
| 4. Frage und Antwort | `stadtbesuch.gd` löst E aus. Auf „Servus!“ folgt „Grüß dich! Ich muss noch schnell zum Einkaufen.“ Der Passant darf vor der zweiten Antwort entladen werden. |
| 5. Reichweite und Priorität | Bei 1 m spielt der direkt angesprochene Gast, bei 46 m bleibt er still. Die Reichweite beträgt 21 m, maximal 16 Aufnahmen bleiben im Speicher. |
| 6. Ende des Tons | Zuhören und Abbruch stoppen die Stimme. Der Tonspieler pausiert mit der Spielwelt. Keine akustische Beurteilung über Lautsprecher. |
| 7. Arbeit, Mittag, Nachmittag, Heimkehr | 349 Personen mit vier Tagesprofilen auf den bestehenden Gehwegen im Rauchtest. `stadtbesuch.gd` prüft mit einem Testpassanten die Schichtgrenzen, bewegten Stift, Unterbrechung für einen Dialog und Heimkehr. |
| 8. Freie Fahrt | F an einem fremden geparkten Wagen öffnet die Tür, übergibt das Fahrzeug und löst einen Fahndungsstern aus. Anfahren und Aussteigen sind geprüft. |
| 9. Radio | 78 lokale Aufnahmen mit der Quelle abgeglichen. In `pruefung/radio.gd` vier passende Ansagen, 100 Übergänge ohne Wiederholung oder Stille, im zweiten Lauf 45 Wortbeiträge. |
| 10. Handkontakt | `stadtbesuch.gd` prüft acht Modelle, gesenkt und angelegt, je sieben gerenderte Bilder. 112/112 unter 1 mm, maximal 0,233 mm Abstand zum Griffpunkt der rechten Hand. Bei 105 Bildern betrug das Schritttempo mehr als 0,5 m/s. Für die linke Hand liegen Seitenansichten von Pistole und Karabiner vor. |
| 11. Lech | `schwimmen.gd` mit 17 erfolgreichen Prüfungen. 1,94 m vorwärts beim Sprung, Ausstieg an beiden getesteten Ufern, auf dem Teststeg auch ohne Anlauf. Eine niedrige Decke blockiert das Hochziehen. |
| 12. Gesichter | Die vier Startprofile binden ihre menschlichen Gesichts-, Augen- und Haarmaterialien ein. Mimik und Lidschlag bleiben aktiv. |

**Testverfahren.** Nach Zeitüberschreitungen beim Wechsel vom Klinikum zum Hauptplatz arbeitet der verdeckte Rauchtest mit dem Zeitbudget des Fotomodus für den Aufbau der Straßen. Die Serienprüfung beginnt mit leerem Wiederholungsspeicher für das Radio, da die Fahrzeugprüfungen zuvor bereits den Standardsender einschalten. Ein Versuch mit mehr Physikschritten je Bild störte die zeitabhängigen Prüfungen von Kasse und Streife und wurde verworfen. Simulationsfrequenz, Fristen, Prüffälle und das eigentliche Spiel bleiben gleich.

**Gesamtlauf.** Auf 4d23742 mit Schildern und Freileitungen meldete der Test nach 245 Sekunden `ok=true` ohne ERROR. 352 Zeilen mit `LALABERG_PRUEFUNG`, insgesamt 481 Erfolgszeilen. Beim anschließenden Beenden lief die 250-Sekunden-Frist des Helfers aus, Exit 1. Bei unverändertem Spielstand und 370 Sekunden Frist meldete der Test nach 277,3 Sekunden erneut `ok=true` und 481 Erfolgszeilen ohne ERROR. Der Prozess beendete sich regulär mit Exit 0. Die Schlusswerte von 2 und 4 Bildern/s stammen aus dem letzten Sektorwechsel unter Last.

**Leistung offen.** Am Klinikum, 1280 × 720, Forward+, je zwölf Sekundenwerte aus `--fpsmessung`.
Vorher 7,33, nachher 8,50, vorher 16,67, nachher 22,00 Bilder/s. Die vier Läufe erfolgten
nacheinander vor dem letzten Umbau von Griff und Ufer. Unterschiedliche Last durch Nachladen
und andere Prozesse lässt keinen belastbaren Geschwindigkeitsgewinn erkennen. 60 Bilder/s
sind nicht belegt.

**Grenzen.** Arbeitsziele liegen auf den vorhandenen Routen, ohne garantierten Zutritt zu
einer bestimmten Wohnung oder Firma. Die Sprachvarianten beruhen auf derselben synthetischen
Grundstimme. Die Ufer wurden punktuell geprüft. Die Finger haben keine Einzelkollision. Bei extremen Zielwinkeln verwendet die Stützhand die ursprüngliche Animation. Die fiktive Ortschaft Eisenried und die
Tierfiguren gehören zur separaten Besenrein-Fassung. Diese Änderungen gelten für die Menschen
und die Sektorkarte unter `Godot/`.

## Überblick

| Nr. | Paket | Status |
|---|---|---|
| 1 | Gamepad | erfüllt, offene Mängel unten |
| 2 | Bewegung und Kamera | erfüllt, offene Mängel unten |
| 3 | Kampf | Teil A (Claude): Waffenrad, Nahkampf, Deckung erfüllt. Teil B (Waffengefühl, Polizei) bei Codex |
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
| 1.6 | Zielhilfe: Ziel bis 10° neben der Bildmitte ist nach höchstens 0,35 s auf unter 1° anvisiert; hinter einer Wand rastet nichts ein | Einrasten aus −10/−5/+5/+10°: 130/151/172/181 ms; mit allen 444 Passanten 115 ms (Ziel in 37 m); hinter der Wand kein Ziel; Suche 0,44 ms, beim Feinzielen zehnmal je Sekunde | ja |
| 1.7 | Vibration bei Schuss, Treffer und Aufprall, abschaltbar | drei Auslöser lösen aus, abschaltbar; gemessen ist der Befehl ans Pad, nicht das Rütteln selbst; der Schuss wird im Test gezählt, weil ohne Mausfang nicht geschossen wird; versetzter Wagen rüttelt nicht | ja |
| 1.8 | Symbole wechseln spätestens im übernächsten Bild nach der ersten Eingabe des anderen Geräts, mit Xbox- und PlayStation-Zeichen | Y→F→Y innerhalb von 2 Bildern; PlayStation: Dreieck, R2 | ja |
| 1.9 | Menü, Steuerungsseite, Karte mit Zielpunkt, Laden und Filmentscheidung sind ohne Maus und Tastatur vollständig bedienbar | alle Schritte einzeln geprüft, Zielpunkt 0,00 px daneben, Kauf 5000→3500 €, Prolog mit 23 Mal A in 5,2 s, Speichern über das Menü, Ladebild „A zum Loslegen“ | ja |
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

**Grenzfälle (geprüft).** Tod und Festnahme mit gehaltenem LT und RT beenden das Zielen (Arm 0, Sichtfeld
70, rechte Taste los); erst erneutes LT zielt wieder. Pause bei gehaltenem LT: nichts bleibt hängen.
Eingerastetes Ziel verschwindet: kein Fehler. Schwimmen: kein Zielen (nur mit Codex' Wasserstand prüfbar,
dort bestanden). Versetzter Wagen: keine Vibration.
Nicht geprüft: Hang, Treppe, enge Gasse, Sektorwechsel während der Fahrt; das Zielfernrohr des
Präzisionsgewehrs mit LT (braucht den Mausfang, den der Test absichtlich nicht nutzt).

**Offene Mängel gegenüber GTA V.**

- Kein Waffenrad: LB und Steuerkreuz links schalten nur der Reihe nach (Paket 3).
- Belegung nicht frei wählbar.
- Die Prüfungen gehören in den Rauchtest; `welt_rauchtest.gd` ist zurzeit bei Codex offen.
- Ladebild: „A zum Loslegen“ ist Text, kein gezeichnetes Symbol.
- Kein echtes Pad zur Hand: Wie es sich anfühlt, muss ein Mensch prüfen.
- Fadenkreuz: `gamepad.gd` zeichnet nur, solange `hud.gd` kein `_visier` hat (Codex baut eines).
- Bilder nur am Klinikum, bei Tag sowie bei Nacht mit Regen; ein Abendbild fehlt.

## 2 Bewegung und Kamera

Dateien: `scripts/gangart.gd` (Gewicht, Drehen, Schrittclips, Sprungpose, Bodenhaftung),
`scripts/kamerafuehrung.gd` (Autoload: Federarm weich, Baumkronen, Ausblenden der Figur, Zielen mit Maus
und Pad, Sprintweite, Flussbett-Auftrag), `scripts/flussbett.gd` (Grund unter dem Wasser, im Arbeitsfaden
gerechnet), Prüfung `pruefung/bewegung.gd`, Eichung `pruefung/schrittmass.gd`.

Kriterien vor dem Code festgelegt, Nachweis mit `pruefung/bewegung.gd` (verdeckt, Maus nie gefangen).
Vorher = Stand 540cc46.

| Nr | Kriterium | vorher | nachher |
|---|---|---|---|
| 2.1 | Anfahren: 90 % Gehtempo nach 0,2–0,45 s, Sprint nach 0,5–0,95 s | 0,10 / 0,17 s | 0,32 / 0,68 s |
| 2.2 | Anhalten aus dem Sprint in 0,3–0,75 s | 0,15 s | 0,38 s |
| 2.3 | Kehrtwende im Sprint: 50 % Gegentempo nach 0,3–0,8 s, Körper höchstens 25° je Bild | 0,25 s, 36° | 0,70 s, 12° |
| 2.4 | Schritt passt zum Boden: Abspieltempo × Eigentempo des Clips = Tempo ±15 % (langsam, Lauf, Sprint) | Gehclip bei 4,5 m/s, Jogclip im Sprint (gerechnet 0,30 / 0,33 / 0,62) | 1,00 / 1,00 / 1,00, Clips Walk / Run / Sprint |
| 2.5 | In der Luft Sprungpose statt eingefrorenem Schritt | Walk | Jump_Start, Jump |
| 2.6 | Steile Gasse (19 %) und Hangtreppe auf und ab: ≥98 % der Bilder am Boden, kein Sturzschaden | Treppe ab 92 % | alle 100 % |
| 2.7 | Kamera fährt nach einem Hindernis weich aus, höchstens 8 m/s | 4,36 m in einem Bild | 6,0 m/s |
| 2.8 | Unter einem Baum in keiner von 8 Blickrichtungen Laub über dem Bild | 4 von 8 | 0 von 8 |
| 2.9 | Rechte Maustaste: Anschlag, Schulter 0,55 m, Bildwinkel 50°; danach zurück | nichts | erfüllt |
| 2.10 | Im Sprint weitet sich das Bild auf 73–78°, danach wieder 70° | 70° | 74,6° / 70° |
| 2.11 | Unter dem Wasser liegt ein Grund (kein leerer Hintergrund in den Blicken unter der Oberfläche) | leer | 8 Flussbetten, 0 leere Blicke |
| 2.12 | Bildrate nicht schlechter, alt/neu/alt/neu | – | Median neu 55 / 55,5, alt 56 / 55 |

Gamepad-Prüfung danach weiter fehler=0, Rauchtest ok=true ohne ERROR. Vorher-Nachher-Bilder in der
Sitzung; die Kamera stand vorher in der Treppe im Kopf der Figur.

Eigentempo der Clips (Fuß am Boden, `schrittmass.gd`): Walk 1,07 m/s, Jog 5,3 m/s, Sprint etwa 6,2 m/s
(streut stark, die direkte Gleitmessung im Sprint ist zu ungenau).

### Offene Mängel Paket 2

- Ducken und Schleichen fehlen (Clips Crouch_Fwd/Crouch_Idle sind da); Überklettern fehlt ganz (kein Clip).
- Unter Wasser keine Eintrübung; das Flussbett hat keine Kollision.
- Mausempfindlichkeit im Anschlag nicht verringert (`kamera.gd`, Konstante).
- Hängt das Laub bis auf Kopfhöhe, rückt die Kamera auf 1,3 m heran, statt das Laub auszublenden; das
  bräuchte ein Ausblenden in `kronenlaub.gdshader` (Codex offen).
- Kamera hebt sich bergab nicht von selbst; auf Treppen rückt sie nah heran und die Figur blendet aus.
- Nicht in der Kopie mit Codex' offenem Stand geprüft (dort fehlen die Anschlüsse in `spieler.gd`).

## 3 Kampf, Teil A (Claude)

Teil B (Waffengefühl, Treffer, Ballistik, Polizei) liegt bei Codex: `waffe.gd`, `polizei.gd`, `polizist.gd`,
`hud.gd` und seine offenen `geschoss.gd`/`einsatz.gd` sind dort in Arbeit. Teil A baut nur in neuen Dateien.

### Waffenrad (`scripts/waffenrad.gd`, Autoload; Prüfung `pruefung/kampf.gd`)

Tab oder LB halten (0,22 s) öffnet das Rad, die Zeit läuft mit 0,3. Maus oder rechter Stick zeigt,
Loslassen nimmt. Tab kurz tippen holt die vorige Waffe, LB kurz tippen schaltet weiter. Die Bilder
sind die echten Waffenmodelle als weiße Silhouetten, einmal nach dem Laden gerendert.

| Nr | Kriterium | vorher | nachher |
|---|---|---|---|
| 3.1 | Kurz tippen öffnet nicht; Halten öffnet mit Zeitlupe 0,3 | kein Rad | erfüllt |
| 3.2 | Maus wählt die Waffe in Zeigerichtung, die Kamera bekommt keine Mausbewegung | – | Platz 1, 0 Bewegungen bei der Kamera (ohne Rad 1) |
| 3.3 | Loslassen nimmt die Waffe, Zeit wieder 1,0 | – | erfüllt |
| 3.4 | Tab tippen: vorige Waffe | – | erfüllt |
| 3.5 | Nicht gekaufte Waffe: gezeigt mit „im Laden erhältlich“, nicht genommen | – | erfüllt |
| 3.6 | Pad: LB tippen schaltet weiter, LB halten plus Stick wählt, Kamera steht | nur Weiterschalten | erfüllt |
| 3.7 | Pause schließt das Rad, Zeit 1,0; im Wagen öffnet es nicht | – | erfüllt |
| 3.8 | Alle Waffen mit Bild aus dem Modell | – | 4 von 4 |

Fehler beim Bau gefunden: Das Rendern der Waffenmodelle während des Ladens hängte zweimal den Ladevorgang
auf. Jetzt entstehen die Bilder erst 2 s nach dem fertigen Laden.

Gamepad-Prüfung danach: alle Punkte ok außer `zielsuche_kosten` (1053–1253 µs, Grenze 1000). Die Gegenprobe
ohne Waffenrad ergab 2773 µs: Codex lief mit zwei Godot-Prozessen parallel, die Zeitmessung war gestört.
Nachmessen, wenn der Rechner frei ist.

### Nahkampf (`scripts/nahkampf.gd`, Autoload)

C schlägt, am Pad B, wenn jemand in Schlagweite steht (sonst lädt B wie bisher nach). Bis zu drei Schläge in
Folge: Gerade, Haken, harter Schlag, der umwirft. Die Figur sucht das nächste Gegenüber im Blick (2,4 m, ±75°),
dreht sich sofort hin und macht einen halben Schritt heran; getroffen wird im Moment des Schlags.
Dumpfer Schlagton, selbst erzeugt. In Deckung und bei offenem Waffenrad gesperrt.

| Nr | Kriterium | vorher | nachher |
|---|---|---|---|
| 3.9 | Taste startet den Schlag im nächsten Bild, Ziel erkannt | kein Nahkampf | Punch_Jab, Passant |
| 3.10 | Körper dreht zum Ziel, auch wenn er wegschaut | – | 0° Abweichung |
| 3.11 | Dreierfolge mit Nachdrücken, 3 Treffer, ≥ 40 Schaden | – | Jab, Cross, Cross; 100 → 56 |
| 3.12 | Der dritte Schlag wirft um | – | Sturz (Death-Clip, Flugbahn) |
| 3.13 | Heranschritt: aus über 1,5 m beim Treffen unter 1,35 m | – | 1,65 → 0,95 m |
| 3.14 | Ohne Ziel: Schlag in die Luft, kein Treffer, danach normale Gangart | – | erfüllt |
| 3.15 | Pad B: mit Ziel Schlag, ohne Ziel Nachladen | B nur Nachladen | erfüllt |

### Deckung (`scripts/deckung.gd`, Autoload)

Q (am Pad RB) sucht die nächste Wand im Blick (4,5 m, sieben Richtungen), die Figur läuft hin. Ist die Wand
höher als 1,45 m, bleibt sie stehen, sonst geht sie in die Hocke (Crouch_Idle/Crouch_Fwd). Bewegung nur an der
Wand entlang, Abstand 0,42 m gehalten, an der Ecke ist Schluss. Zielen richtet auf, danach zurück in die Pose.
Q, Springen, Wasser, Einsteigen, Umsetzen (Laden, Krankenhaus) oder eine verschwundene Wand beenden die Deckung.
Die Eingriffe laufen über `gangart.gd` (pose, bremse, wand, kante, druck, zug, blick), `spieler.gd` bleibt
unverändert.

| Nr | Kriterium | hoch | niedrig |
|---|---|---|---|
| 3.16 | In Deckung unter 1,5 s | 0,75 s | 0,69 s |
| 3.17 | Abstand zur Wand 0,2–0,65 m | 0,41 m | 0,41 m |
| 3.18 | Pose passt zur Wandhöhe | Idle | Crouch_Idle |
| 3.19 | Seitlich ≥ 0,5 m, Abstand schwankt nicht | 1,24 m, 0,41–0,42 | 1,20 m, 0,41–0,42, Crouch_Fwd |
| 3.20 | 4 s weiter gegen die Ecke: bleibt an der Wand | erfüllt | erfüllt |
| 3.21 | Zielen richtet auf, danach zurück | erfüllt | erfüllt |
| 3.22 | Q verlässt, Umsetzen verlässt | erfüllt | erfüllt |
| 3.23 | Weg zur Wand blockiert: keine Deckung mitten im Raum | erfüllt | erfüllt |

### Fernrohr

`kamerafuehrung.gd`: Im Anschlag mit dem Präzisionsgewehr (Bildwinkel unter 45°) sitzt die Kamera im Kopf und
die eigene Figur ist ganz ausgeblendet. Vorher stand der Hinterkopf mitten im Fernrohrbild. Geprüft mit dem
Pad (LT): Bildwinkel 13°, Kamera 0,00 m vom Kopf, Figur zu 100 % ausgeblendet; nach dem Loslassen 70°, Arm 4,5 m,
Figur sichtbar (vorher konnte der Winkel nach dem Fernrohr auf 13° stehen bleiben).

Waffenrad mit Codex' sieben Waffen: Die Bilder füllten nur 39–45 % ihrer Breite (Ausschnitt mit der falschen Achse
gerechnet) und ragten bei sieben Feldern in die Nachbarfelder. Jetzt füllt jedes Modell über 70 % seines Bildes,
die Breite richtet sich nach dem Bogen des Feldes.

### Bildrate Paket 3 Teil A

Alt (ef4838d6, ohne Nahkampf und Deckung) gegen neu im Wechsel, Median der Messpunkte: neu 43,5 / alt 43 /
neu 41 / alt 40,5 fps. Kein messbarer Verlust; Nahkampf und Deckung kosten nichts, solange sie nicht laufen.

### Offene Mängel Paket 3 Teil A

- **Für Codex (`verkehr.gd`):** Die 1303 geparkten Autos haben keine Kollision. Man läuft durch sie hindurch, und
  sie taugen nicht als Deckung, obwohl sie in GTA V die häufigste Deckung sind. Vorschlag: je Parkgruppe ein
  StaticBody3D mit einer BoxShape3D je Wagen (aus `einzelbox`), nur im Umkreis der Nahsicht.
- **Für Codex (`polizist.gd`):** Polizisten nehmen im Nahkampf keinen Schaden (`verletze` setzt nur das Stolpern).
  Passanten zeigen seit 3303e16 Trefferclip und Sturz; der dritte Schlag löst den Sturz aus (geprüft).
- Gamepad-Zielsuche mit 737 statt 444 Passanten: 1029 µs, nach Umbau (billiger Abstand zuerst, Blickstrahl einmal
  je Suche) 754 µs.
- Keine Wandanimation mit dem Rücken zur Mauer (fehlt in der Bibliothek); in hoher Deckung steht die Figur seitlich.
- Kein Wechsel um die Ecke und kein Sprung von Deckung zu Deckung.
- Kein Ausweichen oder Blocken im Nahkampf, kein schwerer Schlag beim Halten.
- Meldungen des HUD scheinen unter dem Rad durch; das Rad zeigt keine Munition.
- **Für Codex (`hud.gd`):** Im Fernrohr steht der Hinweis „einsteigen“ eines nahen Wagens mitten im Zielbild.

## 4 Fahren (Claude)

Prüfung `pruefung/fahren.gd`: Fahrdynamik auf einer ebenen Messfläche 700 m über der Stadt (kein Gefälle, kein
Verkehr), Kleinwagen des Spielers, dazu ein Sportwagen. Vorher = 942a933c^ (origin/main vor Paket 4).

| Nr | Kriterium (GTA V als Maßstab) | vorher | nachher |
|---|---|---|---|
| 4.1 | 0–100 km/h Kleinwagen 6–11 s | nie (Ende bei 72 km/h) | 8,5 s |
| 4.2 | 0–100 km/h Sportwagen 3,5–6 s | 7,2 s | 4,5 s |
| 4.3 | Bremsweg aus 50 km/h 10–16 m | 10,2 m | 11,7 m |
| 4.4 | Bremsweg aus 100 km/h 35–55 m, dreht < 8° | 22,8 m aus 72 km/h | 45,7 m, 0° |
| 4.5 | Nase taucht beim Bremsen 1,5–5° | 0,9° | 2,0° |
| 4.6 | Nase hebt sich beim Anfahren ≥ 0,6° | 0,3° | 0,7° |
| 4.7 | Aufbau neigt sich in der Kurve 2–6° | 0,4° (bei 1,8 g) | 3,8° (bei 1,3 g) |
| 4.8 | Wendekreis-Radius ≤ 6,5 m | 6,5 m | 5,5 m |
| 4.9 | Handbremse: Schlupfwinkel ≥ 20°, Gierrate ≥ 60°/s | 11°, 70°/s | 38°, 106°/s |
| 4.10 | Nach dem Lösen fängt sich der Wagen (< 10° nach 2,5 s) | 0° | 0° |
| 4.11 | Reifen quietschen beim Rutschen | nein | ja |
| 4.12 | Reifenspuren beim Rutschen | keine | 120 Streifen |
| 4.13 | Geradeaus ruhig: kein Quietschen, keine Spuren | erfüllt | erfüllt |
| 4.14 | Kein Überschlag bei Volleinschlag aus 100 km/h (< 25°) | 1° | 5° |
| 4.15 | Bildwinkel 70° im Stand, ≥ 78° bei 100 km/h | 70 / 70 | 70 / 79 |
| 4.16 | Kamera bei 100 km/h ≥ 8 % weiter weg | 7,4 → 7,9 m | 7,5 → 9,1 m |
| 4.17 | Kamera nach der Kurve hinter dem Wagen ≤ 1 s | 0,83 s | 0,85 s |
| 4.18 | Im Rutschen schaut die Kamera eher in Fahrtrichtung als auf die Nase | 29° / 22° | 11° / 28° |
| 4.19 | Aufprall 50 km/h an der Mauer: Delle, Schaden, kein Durchfahren | erfüllt (−18) | erfüllt (−36) |
| 4.20 | Echte Straße (Westgerade, 663 m): 0–80 km/h < 8 s | – | 6,5 s, Spitze 126 km/h |
| 4.21 | Echte Straße: ohne Lenken < 3,5 m Abweichung, kein Abheben | – | 0,4 m, 0 s in der Luft |
| 4.22 | Echte Straße: Vollbremsung aus 126 km/h höchstens 1,35 × Physikweg | – | 72,6 m (Physik 77,8 m) |
| 4.23 | Steile Straße (12 %): bergauf anfahren | – | 0,9 m Höhe in 2,5 s |
| 4.24 | Steile Straße: ohne Gas bleibt der Wagen stehen | rollte 4,9 m in 3 s | 0,22 m |

Ursachen und Umbau:
- **Höchsttempo:** Die pauschale lineare Dämpfung des Wagens addierte sich zur Projektvorgabe und bremste bei
  20 m/s mit 3 m/s². Ersetzt durch Luftwiderstand (½ ρ cw·A v²) und Rollwiderstand.
- **Gewichtsverlagerung und Haftung:** Der Schwerpunkt lag 15 cm über der Straße, die Reifen hielten 2 g. Jetzt
  liegt der Schwerpunkt gut 0,4 m hoch und die Reifen halten rund 1 g. Die Physik nickt und wankt dadurch selbst,
  ohne aufgesetzte Animation.
- **Handbremse:** Sie bremst nur hinten und nimmt den Hinterrädern 55 % Seitenhalt.
- **Spuren:** `reifenspur.gd` (Autoload), ein MultiMesh mit 1200 Streifen im Ring; die Spuren verblassen in 4 min.
- **Quietschen:** Selbst erzeugter Ton aus `fahrtechnik.gd`, laut nach Schlupf und Querwinkel der Räder.
- **Haltebremse:** Ohne Gas und unter 1,2 m/s hält der Wagen am Hang, wie mit der Berganfahrhilfe.
- **Kamera:** `kamerafuehrung.gd` weitet im Wagen den Bildwinkel bis +12° und verlängert den Arm um bis zu 18 %.

**Bildrate:** Gemessen am 21.12. abends zusammen mit Paket 5, ohne fremde Godot-Prozesse. Verglichen wurde der Stand vor
Paket 4 (f4d2c5fb, Passanten von 87a70f4f) mit dem neuen Stand, abwechselnd: neu 32 / alt 35 / neu 33 / alt 27 fps
(Mediane). Ein Verlust ist nicht messbar.

## 5 Menschen, Teil A: Reaktionen auf den Spieler (Claude)

Prüfung `pruefung/menschen.gd` in der echten Stadt (Passanten auf ihren Routen, Filmszenen werden abgewartet).
Vorher = 0376edc7.

| Nr | Kriterium (GTA V als Maßstab) | vorher | nachher |
|---|---|---|---|
| 5.1 | Zielt man auf jemanden (8 m), bleibt er stehen und hebt die Hände (≤ 0,8 s) | nie | 0,27 s |
| 5.2 | Der Bedrohte dreht sich zum Spieler (< 35°) | geht weiter | 0° |
| 5.3 | Waffe runter: er flieht und rennt dem Spieler nie entgegen. Am Ende seines Weges duckt er sich | keine Reaktion | Panik, kauert am Wegende |
| 5.4 | Der Bedrohte ruft die Polizei (Fahndungspunkte steigen) | 0 → 0 | 0 → 1 |
| 5.5 | Wer 2,5 m schräg daneben steht, wird angesehen (Kopf < 25° zum Spieler) | 64° | 0° |
| 5.6 | Aus 15 m schaut der Kopf wieder geradeaus (< 15°) | 1° | 0° |
| 5.7 | Im Rennen umgerannt: Er stolpert und schimpft | nichts | stolpert, „Hast du keine Augen im Kopf?“ |
| 5.8 | Im Gehen gestreift: Er tritt zur Seite und sagt etwas, ohne zu stolpern | nichts | „Tschuldigung …“ |
| 5.9 | Ein Schlag in 6–14 m Entfernung: Zeugen fliehen (≤ 1,5 s) | nie | sofort, einer ruft um Hilfe |
| 5.10 | Ruhiges Gehen durch belebte Straßen: niemand flieht oder stolpert | erfüllt | erfüllt |
| 5.11 | Sprüche: ≥ 14 verschiedene, nie zweimal hintereinander derselbe | – | 32, keine Wiederholung |
| 5.12 | Rechenzeit der Reaktionen < 120 µs je Bild | – | 72 µs (Spitze 186 µs) |

Umbau:
- **Erkennung:** `reaktionen.gd` (Autoload) sucht die Passanten im Umkreis von 30 m, verteilt auf 32 Takte. Rempler
  und Blicke werden jeden Takt nur im Umkreis von 10,5 m geprüft. Das Visier ist die Bildmitte mit Sichtlinie.
- **Körpersprache:** `koerpersprache.gd` legt sich über die laufende Animation. Für die erhobenen Hände richtet es
  Ober- und Unterarme im Skelettraum aus. Hals und Kopf folgen dem Blickziel, höchstens 75° zur Seite.
- **Passanten** (`passant.gd`): neu sind `bedrohe`, `angerempelt`, `schaue_an`, `wird_zeuge` und `sage`. Untertitel
  und Mund laufen mit. Jede Verletzung meldet Gewalt an die Zeugen. Führt der Fluchtweg zurück zur Gefahr, kauert
  die Figur, statt ihr entgegenzulaufen.
- **Polizei:** Die neue Tat „Passant bedroht“ hat das Gewicht 1.

Bildrate: siehe Paket 4. Die Messung umfasst beide Pakete (neu 32/33, alt 35/27 fps), ein Verlust ist nicht messbar.
Im Rauchtest scheiterte nach dem Rebase auf 87a70f4f einmal die Festnahme. Die Wiederholung lief mit ok=true durch.

Offene Mängel gegenüber GTA V:
- Spieler und Passanten durchdringen sich beim Rempeln (keine Körperkollision).
- Die erhobenen Hände kommen ohne Handgelenk- und Fingerhaltung.
- Bedrohte fliehen nur entlang ihrer Route, nicht frei über Plätze.
- Für Hände hoch und Kauern gibt es keine eigene Stimme, nur Untertitel.

## Unterdießen nach Street View (Claude, seit 1.1.2027)

Auftrag des Nutzers: den Ort echt nachbauen, mit Autos, Parkern und Passanten. Aufbau und Werkzeuge stehen
in `Docs/Unterdiessen.md`.

| Nr | Kriterium | Nachweis |
|---|---|---|
| 1 | Jeder amtliche Baukörper im Ort hat Dachüberstand, Fenster und Türen; das alte Klotzhaus ist ausgeblendet | `dorf_zellen`, `dorf_haus_baut` |
| 2 | Kein Bauteil liegt außerhalb seiner Zelle oder Höhe | Abbruch in `baue_unterdiessen.py` |
| 3 | Mindestens 40 Häuser tragen Putz, Läden, Schalung und Dach nach Street View | Ausgabe des Generators |
| 4 | Fahrbahnen haben einen scharfen Rand mit Granitzeile, Zufahrten einen eigenen Belag, der Bach ein Bett | `dorf_boden`, Bilder |
| 5 | Zäune und Hecken stehen nie auf Straße, Zufahrt, Bach oder in einem Haus | Abfrage der Abstandskarte je 0,5 m |
| 6 | Wagen fahren durch den Ort und bleiben auf der Fahrbahn | `pruefung/unterdiessen_leben.gd` |
| 7 | Passanten gehen im Ort, Parker stehen auf dem Boden | `pruefung/unterdiessen_leben.gd` |
| 8 | Laternen leuchten nachts und beleuchten die Straße | Nachtbild |
| 9 | Bildrate im Ort höchstens 1,5 ms langsamer als ohne die neuen Häuser | Wechselmessung: Fahrt durch den Ort 8,5 statt 6,8 ms, Übersicht 8,1 statt 6,7 ms, beide 60 Bilder/s. Verglichen mit dem leeren Ort, nicht mit den alten Klötzen; knapp verfehlt |

**Landstraße, Teil 1 (B 17 an der Stadtkante).** Die Bundesstraße endete bei Z 2180 vor einem bis zu 8 m hohen
Erdwall und begann erst 600 m weiter wieder. Jetzt führt sie durch: Einschnitt mit höchstens 4,0 % Steigung,
unter der Waldwegbrücke (4,31 m frei) hindurch und weiter zur Anschlussstelle.
`pruefung/landstrasse.gd` tastet beide Fahrspuren alle 2 m ab: kein Loch, kein Hindernis, größte Stufe 11 cm.

**Landstraße, Teil 2 (Unterführung).** Am Gleis der Fuchstalbahn lag die B 17 ebenerdig hinter Halbschranken. Jetzt taucht sie wie in
Wirklichkeit unter Bahn und Schongauer Straße durch ([B 17](B17.md#unterführung)). `pruefung/unterfuehrung.gd`, alles erfüllt:

| Nr | Kriterium | Ergebnis |
|---|---|---|
| 1 | Fahrbahn auf 560 m frei, kein Gelände darüber | 700 Strahlen, 0 Fehler |
| 2 | Lichte Höhe mindestens 4,5 m | 4,58 m |
| 3 | Gelände, Deckel und Nähte ohne Loch | 48 750 Strahlen, 0 Löcher |
| 4 | Oben bleibt alles eben | größte Stufe neben dem Gleis 1 cm |
| 5 | Wagen oben und unten bremsen nicht füreinander, auf gleicher Ebene schon | erfüllt |
| 6 | Ein Zug fährt über den Spieler hinweg | kein Schub, kein Schaden |
| 7 | Eigener Wagen fährt in beiden Richtungen mit 24 m/s durch | höchstens 1,2 m neben der Ideallinie, immer am Boden |
| 8 | Keine Schranke mehr an der B 17 | 9 statt 10 Übergänge |

**Landstraße, Teil 3 (Autobahnkreisel).** Die Breslauer Straße endete an der Kartenkante. Jetzt führt sie als St 2054 zum Kreisel an der
A 96 und von dort als B 17 wieder nach Süden ([Autobahnkreisel](Autobahnkreisel.md)). `pruefung/kreisel.gd`, alles erfüllt:

| Nr | Kriterium | Ergebnis |
|---|---|---|
| 1 | Alle 19 Straßenzüge liegen frei, kein Gelände und keine Kappe in der Spur | Raster aus 5 Strahlen alle 8 m, 0 Fehler |
| 2 | Lichte Höhe unter jeder Brücke mindestens 4,4 m | 5,07 m |
| 3 | Stadtkante an St 2054 und B 17 ohne Stufe | höchstens 5 cm |
| 4 | Stadt- und Flurkante ohne Loch und Klippe | 0 Löcher, höchstens 19 cm |
| 5 | Breslauer Straße – Kreisel – B 17 in beiden Richtungen | immer auf dem Asphalt, ohne Anstoß |
| 6 | Alle vier Autobahnrampen, beide Richtungsfahrbahnen und LL 9 | immer auf dem Asphalt, bis 32 m/s |
| 7 | Übergänge zwischen den Zügen ohne Lücke | höchstens 6 cm |
| 8 | Kein Wagen wendet mehr an der Kartenkante | Randfahrt umrundet den Ring in 129 s ohne Halt |

Offen: Rasen im Ort ist flach, Hecken wirken aus der Nähe glatt, Kirche und Schloss sind nur grob.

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

## Bekannte Fehler außerhalb der Pakete

- `stadt.gd`, `_process`: sporadisch `ERROR: Invalid Task ID` bei `wait_for_task_completion(_ladejobs[id])`
  (Rauchtest 21.12.2026, 1 von 5 Läufen). Vermutung: Ein Sektor bekommt unter derselben ID nacheinander
  `_lese` und `_bereite_boden` (Zeilen 270 und 953); der zweite Eintrag überschreibt den ersten, eine
  Aufgabe wird nie oder doppelt abgewartet. Datei liegt bei Codex.

## 10 Leistung

`--fpsmessung`, Median aus 12 Werten: 19.12.2026 47–50,5 Bilder/s. Ziel: stabile 60.
20.12.2026 im Wechsel: neu 39, alt 25, neu 28, alt 22,5. Auch der alte Stand liegt heute weit unter dem
Vortag; Ursache offen (Rechnerlast oder Commit 8931a3e).

## Vorrangiger Bildfehler an den Böschungen

Im Bild bei (-399,24,905) liegen graue Dreiecke aus Ground_222 in der Wiese. Der Abschnitt Rail wird wie eine Straße gezeichnet. Die RB 69 endet bei z=216,884. Das Vergleichsziel sind durchgehende Vegetation und lesbare Gleiskörper ohne sichtbare Dreiecksgrenzen wie bei GTA V.

Abnahme vor Änderungen
1. Alle 90 Sektoren auf graue Geländeabschnitte zählen und räumlich prüfen.
2. Gleicher Kamerastand wie die Meldung, keine hellen Dreiecke rechts am Hang bei (402,316) und (411,251) auf 660 × 371.
3. Kein durchgehendes graues Asphaltband an der südlichen Bahnstrecke.
4. Beide Gelände-Shader behandeln die graue Rasterklasse und Wiese ohne harten Materialwechsel.
5. Gepflasterte Plätze und Straßen behalten ihre Materialklasse.
6. Keine Änderung der Kollision durch die Materialkorrektur.
7. Keine offene Höhennaht ab 4 mm an den erkannten T-Stößen im Spielpaket.
8. Tageslicht, Abend, Nacht und Regen am gleichen Standpunkt, jeweils nah und fern.
9. Verdeckter Rauchtest erfolgreich ohne Fehler.
10. Bildrate alt, neu, alt, neu ohne paralleles Spiel. Status bleibt bis zum Nachweis offen.

### Prüfergebnis Gelände, erster Schritt

- Alle 90 Sektoren geprüft. 40 enthalten Ground_222. Die beiden Shader bilden gemeinsame Übergänge mit Ground_221. Die Klassen Road und Plaza bleiben erhalten. Die Materialwahl greift nicht in die Kollision ein.
- 2.269 Dreiecke an Höhennähten mit gleichzeitiger Zuordnung der Kollisionsflächen in 37 Sektoren nachbearbeitet. An der südlichen Trasse zusätzlich 540 Dreiecke von Gelände, Gleis und Wegen ersetzt. Die südliche Gleisachse stammt aus den Schnittpunkten der Rail-Flächen im Abstand von zwei Metern. 940 gemessene Querschnitte, 15 interpoliert. Die Höhe der Einschnittsohle und der Steg sind angenähert.
- In der Windows-Spielkopie im Blick (-399, 24, 905) sind die beiden hellen Dreiecke verschwunden. Zweite Runde gegen den doppelten Gehweg und versunkene Schienen, dritte gegen facettierte Hangbeleuchtung. Tag, Abend, Nacht und Regen aus zwei Positionen aufgenommen. Der Steg, exponierte Ränder und die Höhenübergänge am Trassenende brauchen weitere Sichtkontrollen.
- 318.276 Geländedreiecke nach dem Umbau. Bei der Suche nach T-Stößen mit Höhenabweichung ab 4 mm kein Treffer. 6.050 einzeln gezählte Randsegmente einschließlich Außengrenzen, Gewässer und Einschnitte noch nicht einzeln beurteilt. Im Fuchstal der Windows-Version kein Höhenunterschied an den 324 Kachelgrenzen.
- Bodenpakete neu erzeugt. Rauchtest im getrennten Arbeitsbaum mit 82 Prüfzeilen und 36 FPS am Testende erfolgreich, einschließlich gleisprofil und gleisboeschung. Kein ERROR. Leistungsabnahme offen. Die erste Messung hatte fehlende Texturimporte, die nächste einen Ladefehler, die isolierte Wechselmessung wurde wegen Überschneidung mit einem anderen Godot-Prozess verworfen.

## Startauswahl für das Windows-Paket und den Hauptzweig

Vor dem Umbau bot die Windows-Version zwölf Profile an. Im Hauptzweig startete der Spieler als Mann. Das Spiel soll wie bei der Figurenwahl in GTA V die gewählte Figur tatsächlich spielbar machen.

Vor dem Umbau festgelegte Abnahme
1. Genau vier Namen in der Reihenfolge Susn, Tobi, Bini, Basti.
2. Neuer Spielstand startet mit Susn in der Vorschau.
3. Links von Susn folgt Basti, rechts von Basti folgt Susn.
4. Weibliches und männliches Erwachsenenmodell sowie zwei Kinderprofile sind verfügbar.
5. Die Kinder unterscheiden sich in Kleidung und Größe.
6. Höhe der Kollisionsform und Kamerahöhe folgen der Auswahl.
7. Eingabetaste beendet die Pause und übernimmt die Figur.
8. Die zuletzt bestätigte Figur ist beim nächsten Aufruf wieder vorausgewählt.
9. Spieltests ohne Figurenwahl bleiben automatisierbar.
10. Die Vorschau funktioniert mit Steuerkreuz und Bestätigungstaste des Gamepads.

### Prüfergebnis der Startauswahl

- 1 bis 4. In der Startszene und im Rauchtest sind Susn (Frau_jung), Tobi (Mann_jung), Bini und Basti (Kind) in dieser Reihenfolge erreichbar. Mit leerem Testkonto wird Susn angezeigt. Links führt zu Basti, rechts zurück zu Susn.
- 5 und 6. Eigene Farbvarianten am gemeinsamen Kindermodell. Die Kollisionshöhen betragen in der Reihenfolge des Menüs 1,71 / 1,80 / 1,19 / 1,33 m, die Kamerahöhen 1,50 / 1,50 / 1,0115 / 1,1305 m. Die Beckenbewegung wurde an die Skelettgrößen angepasst.
- 7 und 8. Basti mit A bestätigt, Bewegung der Spielwelt wieder aktiv, Modell Kind. Beim zweiten Öffnen war Basti vorausgewählt. Bini mit Enter bestätigt. Die Testkonten schreiben keine dauerhafte Datei. Ein Neustart mit echtem Spielstand wurde nicht geprüft.
- 9 und 10. Die Startprüfung mit --figurentest und simulierten Tasten meldete für Paket und Hauptzweig AUSWAHL OK true. Steuerkreuz und Taste A wurden als Eingabeereignisse geprüft. Kein physischer Controller angeschlossen. Der Rauchtest ohne Auswahl beim Start meldete 89 positive Prüfungen, exit=0 und ok=true ohne ERROR. Davon prüfen sieben die Auswahl.
- Sichtkontrolle über drei Stände. Das Menü wurde zentriert, schwebende Kinder und die überlagernde Missionsmarke wurden korrigiert. Ausrüstung und HUD bleiben während der Auswahl unsichtbar. Zwei eigenständige Kindergesichter und die Prüfung aller Fahrzeuganimationen fehlen noch.

### Wechselmessung am Startpunkt nach beiden Schritten

Jeweils zwölf Sekundenwerte mit --fpsmessung. Alt 1 bei 52,83 FPS (47–59), neu 1 bei 55,50 (53–58), alt 2 bei 56,08 (54–59), neu 2 bei 53,92 (49–56). Mittelwerte über beide Läufe 54,46 vor und 54,71 nach dem Umbau. Alt 1 meldete beim Laden vor der Messung einmal Invalid Task ID, die drei übrigen Protokolle enthalten keine Fehler. Die Schwankungen übersteigen den Unterschied der Mittelwerte. Die 60-FPS-Abnahme bleibt offen. Der Test umfasst weder die Auswahl selbst noch die komplette Fahrt.

## Stadtmaterial und Susn

Änderungen von Codex im eigenen Arbeitsbaum. Die Bewegungsdateien blieben unangetastet.

Vorher zeigen die Fotos eine schwebende Häuserzeile in der Johann-Arnold-Straße, kahle Sockel und fast einfarbige Bordkanten. Das Ziel sind örtlich passende Gebrauchsspuren, abgestufte Grünflächen und eine unverwechselbare Spielfigur.

1. Dieselben fünf Blickpunkte vor und nach dem Eingriff fotografieren.
2. Je zwei Entfernungen bei Tag, Abend, Nacht und Regen prüfen.
3. Auf einen Meter an die Fassade heran, Putz und Abflussstreifen ohne Übermalen der Fenster.
4. Unterschiedliche Körnung und Gebrauchsspuren an Asphalt und hellen Gehwegen in beiden Materialsystemen.
5. Unterschiedliche Laubtöne und lichteres Unterholz bei gleicher Pflanzendichte.
6. Sichtbare Lücke unter der Häuserzeile schließen und Kollisionsfläche erzeugen.
7. Susn in beiden Spielständen zierlicher mit eigener Mimik, Körperhöhe unter 1,65 m.
8. Auswahl, Bestätigung und Wechsel zu den drei anderen Figuren weiterhin funktionsfähig.
9. Rauchtest ohne Fehler und Messung alt, neu, alt, neu.

### Erster Stand der Materialüberarbeitung

- Bilder an fünf identischen Standorten, darunter Johann-Arnold-Straße und Bahneinschnitt, zwei davon mit vier Wetter- und Lichtständen. Ein Blick ist teilweise von Blättern verdeckt. Die Vegetation an der Schiene, der Zickzackrand am Gehweg, leere Fundamentflächen, fehlende Verschmutzung bei der Ferndarstellung und die grobe Blattsilhouette halten dem Vergleich mit GTA V noch nicht stand.
- Asphalt mit vereinzelten Haarrissen und Abrieb, helles Pflaster und Kalksteinfugen aus der Weltposition. Der bestehende Wandputz bekommt vor den Fenstern zusätzliche Fließspuren. Die Zahl der Pflanzpunkte bleibt unverändert. Mehr Variation bei Büschen, Streublumen und Kronen. 813 Abschnitte mit sichtbarem Sockel und Dreieckskollision in der Johann-Arnold-Straße.
- Susn nutzt eine eigene Kopie des Gesichts mit weicherer Kinnlinie und Wangenfarbe. Modellmaß etwa 1,62 m, Kamerahöhe 1,41 m. Auswahl und Wechsel der vier Profile per Tastatur und simuliertem Steuerkreuz geprüft.
- Rauchtest mit 91 positiven Prüfungen einschließlich bordstein_kalk und susn_statur, exit=0, ok=true, null ERROR. Warnungen am Rettungshubschrauber bleiben. Die letzten 2 FPS im Rauchtest fielen mit dem mehrfachen Modellwechsel zusammen und sind keine Messung der Fahrt.
- Erste Wechselmessung am Startpunkt mit jeweils zwölf Werten. Alt 54,83, neu 42,00, alt 50,75, neu 41,67 FPS. Nach der Änderung fehlten alle vorbereiteten Pakete. Boden und Wände für 30 Sektoren neu erzeugt. Die nachfolgende Vergleichsmessung überschnitt sich mit einem fremden Godot-Prozess und wurde verworfen. Die Leistungsabnahme ist offen.

## Zweiter Schritt – Stand, Blick und Schrittwechsel

Codex hat den Bewegungsschritt und die Korrektur der flimmernden Bordsteinfugen im getrennten Arbeitsbaum geprüft. Ausgangspunkt sind 0,25 Sekunden Überblendung für alle Aktionen und ein Sprung auf die feste Personenphase bei jedem Wechsel zum Gehen. Passanten ohne Gesprächspartner folgen nur einer Sinusbewegung.

Vor dem Umbau festgelegte Abnahme
1. Beim Anlaufen aus Idle soll der Gang in höchstens 0,18 s eingeblendet werden.
2. Walk und Run behalten beim Wechsel die laufende Schrittphase mit maximal 0,02 Abweichung.
3. Der auslaufende Schritt blendet in 0,18 bis 0,24 s in den Stand über.
4. Eine Figur im Nahbereich verlagert im Stand das Gewicht mit maximal 0,045 rad Rumpfneigung.
5. Die Gewichtsverlagerung klingt beim Losgehen in 0,6 s auf weniger als 5 Prozent ab.
6. Ein kurzer Blick zum Spieler gilt nur bis 5 m im vorderen Sichtfeld.
7. Kein dauerndes Anstarren. Blickdauer maximal 1,4 s, danach mindestens drei Sekunden Pause.
8. Gespräche haben Vorrang. Sitzen, Treffer und Liegen lösen keinen Kontaktblick aus.
9. Unveränderte Zahl an Passanten und vollständiger Rauchtest.

### Prüfergebnis der Bewegung

- 1 bis 3. Im Rauchtest wurden Übergangsdauern 0,16 und 0,22 s sowie die Schrittphase 0,37 beim Wechsel von Walk nach Run innerhalb der Toleranz bestätigt. Das ist keine Messung des genauen Fußkontakts.
- 4 und 5. Der automatische Test über 60 Stand- und 36 Gehschritte bei 60 Hz erfüllt beide Grenzen. Im separaten Szenentest vor der 102 sank der Betrag der Rumpfneigung von 0,0363 rad im Stand auf 0,0062 beim Gehen und 0,0007 beim Rennen.
- 6 bis 8. Blickwinkel und Entfernung im Rauchtest bestätigt. Beim Testnachbarn 0,650 Sekunden Kontakt, 5,276 Sekunden Pause, anschließend Blickziel null. Ein zugewiesener Gesprächspartner hat im Code Vorrang. Sitzen, Liegen und Treffer bleiben für eine gesonderte Szenenprüfung offen.
- 9. 418 Passanten wie im ersten Lauf. Rauchtest exit=0, ok=true, 95 Prüfungen und kein ERROR. Windows-Test HALTUNG true, AUSWAHL OK true. Der erste Paketstart blieb nach drei Sektoren stehen, beide weiteren Starts kamen mit je 35 geladenen Sektoren ins Spiel. Ursache nicht abschließend geklärt.
- Die Leistung ist nicht freigegeben. Nach dem Neubau war zunächst ein anderer Lauf aktiv, anschließend gab es in zwei getrennten Versuchen während der Messung einen weiteren Godot-Prozess. Diese Ergebnisse sind ungeeignet für eine Leistungszusage.


## Abschnitt 0 – Übernahme des lokalen Plans vom 20.12. (Archiv)

Die alte Belegung und die alternative Pad-Implementierung sind aufgehoben. Maßgeblich sind gamepad.gd und die Tabelle oben. Die folgenden Befunde und Prüfungen stammen aus der alten Arbeitskopie.

### Ursprünglicher Gamepad-Versuch
Befund vor Änderung. welt.gd::_eingaben registriert Tasten und Maus. In Godot/scripts keine Treffer für JOY_, joypad oder joy_axis. spieler.gd verwendet get_vector und Feuer mit Mausfang. auto.gd liest Achsen für Gas und Lenkung. kamera.gd reagiert auf Mausbewegung. karte.gd pausiert und hat vier Schaltflächen ohne anfänglichen Fokus. kino.gd und laeden.gd lesen Tastencodes. Vergleichsziel ist durchgängige Bedienung samt kontextabhängiger Hinweise, analogem Fahren, Zielunterstützung und Rückmeldung.

Abnahme vor Implementierung
1. Beide Sticks bleiben bis einschließlich 0,18 Auslenkung ruhig. Vollanschlag ergibt Betrag 1, Diagonalen höchstens 1.
2. Links laufen und rechts drehen über jeweils beide Achsen. Auslenkung 0,6 ergibt weniger Weg als 1,0. 30 und 60 Hz ergeben nach 1 s höchstens 1 Grad Differenz.
3. Sprint, Sprung, Interaktion, Waffenwechsel, Nachladen und Einsteigen jeweils genau einmal pro Druck. Keine klemmenden Aktionen nach Loslassen.
4. RT und LT sind im Wagen getrennt dosierbar. Halbgas liegt zwischen 0,35 und 0,65. Lenkung, Handbremse, Radio, Ansicht, Ausstieg erreichbar. Kein Schuss beim Gasgeben.
5. Menü ohne Maus öffnen, alle vier Einträge erreichen, bestätigen und abbrechen. Karte und Pause blockieren Spielaktionen.
6. Dialog fortsetzen, drei Entscheidungen und Kauf mit Bestätigung erreichbar. Lokale Figuren- und Jobauswahl ohne Tastatur bedienen.
7. Zielhilfe nur mit LT zu Fuß, maximal 6 Grad und 45 m, verdeckte Ziele überspringen, manuelle Eingabe hat Vorrang.
8. Schuss und erlittener Treffer erzeugen getrennte, auf 250 ms begrenzte Vibrationen. Nur das aktive Pad erhält Rückmeldung.
9. Tastatur und Pad wechseln die Hinweise binnen zwei Bildern. Drift unter Totzone wechselt sie nicht.
10. Trennen, Fokusverlust und Wechsel zu Fahrzeug oder Menü lösen alle gehaltenen Aktionen. Tastatur weiterhin nutzbar.
11. Drei Bildprüfrunden mit nahen und fernen Ansichten bei Tag, Abend, Nacht, Regen. Hang, Treppe, Gasse, Wasser, Tempo, Sektorwechsel, Laden, Tod und Festnahme prüfen.
12. Rauchtest mit zusätzlichen Prüfungen ohne ERROR, FPS alt/neu/alt/neu ohne parallele Spielprozesse. Keine messbare Verschlechterung, Ziel mindestens 60 FPS.

Messwerte vor Beginn offen. Ein Nutzer-Spiel war aktiv. Physische Geräteprüfung und Bilder fehlen. Risiken gegenüber GTA V sind fehlende Totzonen, fehlender Fokus, fehlende Zielhilfe, fehlendes Feedback und reine Tastaturangaben.

### Weitere Pakete
Jeweils offen, Messwerte fehlen. Vor dem ersten Eingriff die Abnahme auf mindestens acht konkrete Prüfungen erweitern. Die beschriebenen Prüfziele sind zugleich die noch unbelegten Mängel.

| Paket | Nachweis im Arbeitsbaum | Vergleichsziel und erste Abnahme |
|---|---|---|
| 2 Bewegung | spieler.gd liest Bewegungsvektor, kamera.gd nutzt SpringArm3D | kontrolliertes Bremsen, Schleichen und Klettern. 20 Hindernisse ohne Kameradurchtritt |
| 3 Kampf | waffe.gd feuern, Magazin, spieler.gd Anschlag | Deckung und flankierende Gegner. 20 Wände aus 1,5 m in <0,4 s |
| 4 Fahren | auto.gd Gas, Handbremse, Kartenrand | Trägheit, Folgen von Schäden und Garage. Bremsweg über zehn Läufe vergleichen |
| 5 Menschen | passant.gd Figurenwechsel, Gespräche | Passanten mit Alltag und Reaktionen. 20 Begegnungen protokollieren |
| 6 Straßen | moebel.gd stellt Modelle, bordkanten.gd | ortstypische Details. 20 Straßenzüge ohne Hindernisse auf der Fahrbahn |
| 7 Licht | wetter.gd Nebel, stadtoberflaeche.gdshaderinc Putz und Dach | gleichmäßige Übergänge. Gleiche zehn Orte bei vier Lichtlagen |
| 8 Innenräume | innenraeume.gd Märkte und Kirche, neuere lokale 102 mit drei Ebenen | Wohnräume, Lokal, Bank, Wache. Je zehn Durchgänge ohne Feststecken |
| 9 Missionen | drehbuch.gd und kino.gd Entscheidungen | vorbereiteter Überfall, Figurenwechsel, Handy. Zwei Varianten vom Start bis zur Flucht |
| 10 Leistung | welt.gd::_fps_messung erfasst zwölf Sekundenwerte nach 25 s | 60 Bilder/s, auch Frametimes auf kompletter West-Ost-Fahrt messen |

### Offene Ortskorrekturen
Johann-Arnold-Straße hat lokale Sockeldaten, Sichtprüfung ausstehend. Die Strecke Erpfting – Ellighofen – Geratshof – Unterdießen ist vorbereitet. 12 amtliche Gebäudekacheln geprüft, 2924 Gebäudeteile verarbeitet. Laufzeitintegration, Fahrprüfung, Quellen und Lizenzabnahme offen. Nicht als spielbar ausgeben.

### Vorarbeit im getrennten Windows-Spielordner – Geratshof
Codex bearbeitet dort fuchstal.gd, fuchstal.gdshader, dorf.gdshader, strecke/fuchstal und die Einbindung in der Kopie. Kein Eingriff in die Vergleichsmessungen im Repository. Vorher endete das befahrbare Gelände bei x −2155, z 1972. Die südlichen Kacheln sind in daten/sektoren.json nicht enthalten. Vorher deshalb kein Ortsbild möglich.
Prüfziele vor Laufzeiteinbau
1. Alle 12 Gebäudedateien gegen die amtliche Prüfsumme prüfen.
2. Erpftinger Straße am bisherigen Rand mit weniger als 15 cm Höhensprung.
3. Gelände an beiden Pistenenden und auf der Mitte per Kollision erreichbar.
4. Über 99 Prozent der kartierten Bahnlänge ohne Hindernisse.
5. Mindestens 100 m auf der Graspiste steuerbar fahren.
6. Direktstart ohne Änderung des regulären Spielstarts, darin zu Fuß und im Auto spielen.
7. Kirche und Rathaus Unterdießen am vermessenen Standort, beide in der Spielwelt sichtbar.
8. An mindestens fünf Übergängen ohne Absturz durch die Sektorgrenze fahren.
9. Quellenhinweise, Rechteprüfung und eigene Messung der Leistung vor Freigabe.
Die Kirche Zu den Heiligen Engeln bleibt getrennt vom alten unbestätigten Entwurf. Die zwölf Spitzen nach der Dokumentation Straße der Moderne, Turm, Vorplatz und Materialität sind noch zu vergleichen.

## Rückführung Teil 1 – Lech (Codex, offen)
Stand 4cf78d6 enthält Schwimmstil und Flussbett. In spieler.gd fehlt die Wasserbewegung. Vorbild ist ein nahtloser Übergang zwischen Ufer, Schwimmen und Landgang.
Schwellen für pruefung/schwimmen.gd, je 60 Physikschritte nach dem Eintauchen, Strecke durch verstrichene Zeit
1. Lech bei −232/88 hat einen endlichen Pegel.
2. Am Klinikstart kein Wasser.
3. Innerhalb einer Sekunde im Wasser Schwimmzustand aktiv.
4. Oberflächenabstand 0,80 bis 1,05 m.
5. Leerlauf unter 0,1 m/s horizontal.
6. Brust 1,95 bis 2,15 m/s.
7. Kraul 3,15 bis 3,35 m/s.
8. Sprint setzt Kraul, Loslassen setzt Brust innerhalb von 1 s.
9. Waffe im Wasser verborgen, keine Schüsse bei Feuer.
10. Nach Rückkehr an Land Schwimmzustand aus und Waffe sichtbar innerhalb von 1 s.
11. Gangart bleibt an Land aktiv, nur ein Gamepad-Autoload.

## Ergänzungen des Nutzers – nach Abschnitt 0, noch offen
- Fahren. Fahrschule mit eigenen Übungen für Slalom, punktgenaues Bremsen, Rückwärtsparken, Wende, Ausweichen und kontrolliertes Abfangen. Zeit, Kegelkontakte und Abstand zum Ziel getrennt auswerten. Direkt wiederholen und Bestwerte behalten.
- Geratshof bei Unterdießen. Die bisherige Windows-Fassung startet am Flugfeld mit einem Hubschrauber. Steuerbare Flächenflugzeuge bereitstellen und danach eine Flugschule für Startlauf, Höhenhaltung, Torflug, Steilkurven und Ziellandung mit Zeit und Fehlerpunkten. Eigene Kurse in der Landschaft des Fuchstals.
- Fallschirm. Absprung aus dem Fluggerät, Freifall, Öffnung, Lenken, Abfangen und Aufsetzen. Ziellandung als eigene Übung. Landung im Lech muss ins Schwimmen übergehen.
- Innenräume. Schulen, Häuser und Kirchen vom Gehweg aus ohne Knopfdruck, Teleport oder Ladebild betreten. Durchblick in beide Richtungen prüfen.
- Menschen. Tagespläne und Begegnungen als gesicherten Entwurf auf den zusammengeführten Stand übertragen. Sitzende oder arbeitende Figuren am Ziel, keine langen Wartezeiten mitten auf dem Gehweg. Untertitel bei Laub prüfen.

Vorherlauf 6d5f769, lechalt2.log. 10 von 11 Bedingungen fehlen, nur Gangart und einzelner Gamepad-Autoload vorhanden. S_N1_P0 enthält am Messpunkt ein Wasserdreieck, dessen Höhen zwischen −3,15 und −3,00 m liegen.

### Übernahme Schwimmen – erneute Prüfung mit Waffenrad 0304ed7
Verdeckter Lauf mit Testkonto und --spielbeginn=frei über Tools/teste_godot_verdeckt.py, --script res://pruefung/schwimmen.gd, lechneu3.log. Vorher fehlt der Anschluss im Spieler. Das Vorherbild zeigt nur die Messstelle. Ein Absprung ist darauf nicht zu sehen.

| Kriterium | Vorher | Mit Anschluss |
|---|---|---|
| 1 Lech | fehlt | −3,101 m |
| 2 Klinik | fehlt | trocken |
| 3 Eintauchen | fehlt | nach 60 Schritten aktiv |
| 4 Abstand | fehlt | 0,872 m |
| 5 Wassertreten | fehlt | 0,00 m/s |
| 6 Brust | fehlt | 2,016 m/s |
| 7 Kraul | fehlt | 3,196 m/s |
| 8 Stilwechsel | fehlt | Kraul aktiv und nach Loslassen wieder aus |
| 9 Waffe | fehlt | verborgen, direkter Schuss abgelehnt, 0 Schüsse |
| 10 Land nach Versetzen | fehlt | Boden und Waffe nach 60 Schritten |
| 11 Gangart und Gamepad | vorhanden | beide erhalten, kein zweiter Pad-Autoload |
| Zusatztest Landgang über Bewegung | ohne Schwimmen unmöglich | 2 von 2, Ostufer z 88 und Westufer z 120 |

Sichtprüfung am Tag, Standbilder lechneu2ufer, lechneu2brust, lechneu2kraul, lechneu2ost, lechneu2west.
- Wassertreten zeigt zu viel Oberkörper. Hintergrund weitgehend frei von Wellenbrechung.
- Beim Brustschwimmen fehlt die verdrängte Bugwelle, beim Kraulen fehlt Gischt an den Händen.
- Shader hat bewegte Wellen, kaum sichtbare Schaumspuren. Noch keine physikalische Drift. Für eine spätere Strömung die Eigengeschwindigkeit relativ zum Wasser separat messen.
- Westufer mit harter Kante und Baum im Wasser. Am Ostufer stehen Füße stellenweise über der Böschung.
- Einstieg am Ufer nutzt noch die Sprungbewegung. Handkontakt, flache Ausstiege und Kinderproportionen offen.
Offen bleiben Abend, Nacht, Regen, Sektorwechsel im Wasser, Pause, Film, Tod, Festnahme und Rückkehr nach Laden. Das ist eine Funktionsübernahme, keine vollständige Abnahme.

Rauchtest auf 0304ed7 mit Schwimmen, exit=0, ok=true, 97 Prüfungen, kein ERROR, Momentaufnahme 36 FPS. Leistung bleibt offen. Erste Serie 43,00/36,58 FPS, zweite Serie nach Waffenrad 38,42/43,17 FPS. Beide verworfen wegen Überlappungen mit später gestarteten Fremdprozessen. Keine Leistungszusage.

### Nachtrag zu de39310 – Leistung bleibt offen
Dritter Versuch mit 15 Sekunden freiem Desktop vor jedem Einzelstart, dann Prüfung auf weitere Godot-Prozesse nach jedem Lauf. In uferfpsalt1 und uferfpsneu1 je zwölf Stichproben, Mittel 43,08 und 45,08 FPS. Beim zweiten alten Stand wieder Überlappung (45,58, verworfen). Kein vierter Wert, keine belastbare Aussage. Der erste Versuch verglich vor dem Waffenrad, der zweite nach gleichem Waffenrad in beiden Fassungen, der dritte zusätzlich mit Ruhezeit. Weitere Godot-Starts durch andere Projekte sind von dieser Arbeitskopie aus nicht gesperrt. Fremde Prozesse bleiben unberührt. Für die Vollabnahme brauchen wir ein exklusives Messfenster.
Als nächstes in Abschnitt 0 die übrigen offenen Änderungen weiter getrennt übernehmen. Der Hauptordner steht noch auf 8931a3e mit der gesicherten Arbeit. Der Windows-Download wurde nicht ersetzt.

### Ortsreihenfolge des Nutzers
1. Flugplatz Geratshof bei Unterdießen samt Südstrecke. Vorhandener Hubschrauber im Windows-Paket, Flugzeuge und Flugschule fehlen im Hauptzweig.
2. BGM 102, Reiheneckhaus mit Eingang Richtung REWE, Garten zur anderen Seite, Katze links am Schuppen.
3. Begehbares Klinikum vom Vorplatz zur Anmeldung.
4. Euromaster Holzhauser Straße 12 von der Annahme bis in die Halle.
5. Schulen mit durchgehenden Eingängen und Fluren.
6. Kirchen mit Kirchenschiff und Turmzugang. Keine Versetzung in einen separaten Innenraum.

## Rückführung nach dem Schwimmen und Flugschule
Ausgang ac767f3. Im Hauptordner 111 Nutzdateien abweichend, davon 62 alte Bodenpakete. Geratshof nur im Windows-Spiel mit Heli. In main kein Flugplatz. GTA V ist Referenz für durchgängiges Fahren, Fliegen, Aussteigen und gewertete Kurse. Eigene Modelle und Übungen.
Prüfplan je Rückführung mit Rauchtest und Zusatzprüfungen, vorher fehlende Funktionen als FEHLT zählen.
1. Zwei verschiedene Motorprofile, beim Test aus Daten verglichen.
2. Vier unabhängig geführte Reifendrücke und vier Trefferzustände je Testwagen.
3. Mindestens ein übernehmbarer Parkplatz, keine doppelte Übergabe.
4. Tür nach dem Einstieg in unter 2 s wieder geschlossen.
5. Mindestens sieben verschiedene Auswahlen, für jede positives Magazin.
6. Nachladen füllt ein leeres Magazin wieder und blockiert Schüsse bis zum Ende.
7. Keine zweite Eingabesteuerung, Gangart und Schwimmen weiterhin aktiv.
8. Innenräume nur mit Ausstieg und unverändertem Rückweg.
9. Keine verringerte Zahl von 97 bestehenden Rauchproben.
10. Alle 90 Sektoren bleiben verfügbar, keine neue Fehlermeldung im Rauchlauf.
11. Mindestens 100 Zeitpläne ohne Umleitung von Paaren, Umkehr ohne Ortswechsel.
12. Vier Tagesprofile, bei Regen höheres Tempo und anderer Gesprächseinstieg.
13. Gleiche Prüfungen weiterhin mit Gamepad, Kamerafuehrung und Waffenrad.

Flugplatz, geplante Messung mit pruefung/flugplatz.gd, je Eintrag vorher nicht vorhanden. Vorbild sind Trainingsflüge mit direkter Rückmeldung.
1. Südstrecke lädt die Startkachel mit endlicher Bodenhöhe.
2. Mindestens zwei unterschiedliche Flugzeuge am Flugplatz.
3. Einstieg und Ausstieg am Boden, Maschine ohne Schlüssel benutzbar.
4. Kein senkrechtes Abheben im Stand bei 2 s Höhenruder.
5. Start durch Beschleunigen und Ziehen, mindestens 5 m Höhe.
6. Kurvenflug ändert den Kurs um mindestens 10 Grad.
7. Mindestens drei bewertete Übungen, Fehlversuche wiederholbar.
8. Tore nur in Reihenfolge, ein Vorbeiflug außerhalb des Radius zählt nicht.
9. Rückkehr zum Boden bei geringer Geschwindigkeit, kein Versinken.
10. Absprung führt in Freifall, Öffnung verringert Sinkgeschwindigkeit messbar.
11. Steuerung des Schirms ändert die horizontale Flugrichtung.
12. Nach der Landung geht die Figur wieder zu Fuß, keine bleibende Eingabesperre.
13. Bilder, Fehlerprotokoll, Rauchtest und Messfahrten getrennt dokumentieren.

## Codex – Stadtalltag (Funktionsübernahme)
Dateien Godot/scripts/{stadtalltag,passant,hauptplatz_leben,welt,welt_rauchtest}.gd und dieser Plan.
Ist laut passant.gd zufällige Pausen, hauptplatz_leben.gd kennt Ortsdialoge und Paare, ohne Tagesziele. Vorbild GTA V sind kontextbezogene Begegnungen im laufenden Straßenleben.
Abnahme vor Baubeginn
1. Mindestens 100 normale Fußgänger mit Zeitplan, keine Sonderrollen umleiten.
2. Mindestens vier verschiedene Tagesprofile mit zeitversetzten Aufbrüchen.
3. Morgens und nachts verschiedene Ziele, Mittagspause und Rückweg messbar.
4. Bei Zielwechsel kein Positionssprung, Umkehr auf derselben Kante.
5. Halt am Ziel auf 0,1 m genau, nach Terminwechsel wieder loslaufen.
6. Begegnungen nur in Sichtweite und mit Antwort, kein Eingriff in Flucht oder laufende Gespräche.
7. Bei Regen andere Dialoge und schnelleres Gehen, keine Änderung der Grundgeschwindigkeit.
8. Gemeinsamer Zwischenhalt mit anschließender Fortsetzung, keine Trennung der vorhandenen Paare durch Tagesziele.
9. Rauchtest ok ohne ERROR, gleiche Personenzahl, Vergleich alt/neu/alt/neu, Fotos bei vier Licht- bzw. Wetterlagen.

Stand nach Rückführung. Funktionsschritte 3303e16, f371e59, b98e27a und edc37da. Jeder mit eigenem verdecktem Rauchtest ohne ERROR. Beide früheren Pad-Dateien und schwimmzug.gd entfallen. Bodenpakete aus main behalten, 90 Rohnetze bytegleich. 349 Passanten mit vier Tagesprofilen, Umkehr, Pause, Rückweg und Regen geprüft. Rauchtest rueck5b, 112 Prüfungen, exit=0, ok=true. Endwerte der fünf Rauchtests 26, 53, 41, 31, 43 FPS, keine Messreihe. Offene Abnahme unter anderem Türenzeit, direkte Innenräume ohne Raumwechsel, Langzeitverhalten der Passanten, Fahrleistungsvergleich. Separater sauberer Hauptzweig wegen laufender Archivierung im iCloud-Ordner. Dort liegen die gesicherten Originale noch unverändert.

## Flugschule Geratshof und Lechufer am 21.12.2026

Prüfstand 9db7fb2 mit der Dokumentation d23e59f. Vorher fehlte in main die südliche Erweiterung. Im bisherigen Windows-Ordner führte der Direktstart in einen Hubschrauber ohne Kurse. Die Spielprobe mit zwei eigenen Maschinen und drei bewerteten Aufgaben ist bestanden. Die vollständige Abnahme des Stadtspiels bleibt offen.

### Funktionsnachweise

Godot 4.7.2 auf separatem Desktop mit Dummy-Audio, Testkonto und gesperrtem Mausfang. Die Flüge laufen über die echte Welt und die Eingabeaktionen. In den Prüfungen werden keine Wertungen vorgegeben.

- Kriterien 1–4. In `pruefung/flugplatz.gd` mit `--geratshof --alle-kurse` liegt die Starthöhe bei 52,053 Spielmetern. Zwei Maschinen, Ausstieg, Wiedereinstieg und Umstieg auf Lechblau erfolgreich. Zwei Sekunden Höhenruder im Stand ergeben 0,00 m.
- Kriterien 5–8. Start 35,14 m über Grund, Kursänderung 14,96 Grad. Der erste Anflug trifft ein Tor vor dem Absprung. Beim zweiten Flug 3/3 und 8/8 in Folge, 955 und 884 Punkte. Die Richtungs- und Abstandsprüfung schließt Vorbeiflug und rückwärtiges Kreuzen aus.
- Kriterium 9. 5,28 m Zielabweichung bei 3,61 m/s Aufsetzgeschwindigkeit, danach Stillstand, 788 Punkte. Für die automatisierte Landung nach 45 Physikschritten bremsen.
- Kriterien 10–12. Freifall 10,60 m/s, unter dem Schirm 3,60 m/s, Lenkeingabe 0,691 rad. Fußkontakt, Interaktion und Rückkehr per R erfolgreich.
- Lech. Vorher fehlte an der östlichen Mauer der Anschluss. Westlich stand ein Baum im Wasser. Der Lauf `pruefung/schwimmen.gd --lichtreihe` prüft jetzt beide Ausstiege zwingend. 2/2 am Boden mit freier Steuerung. Vier Licht- bzw. Wetterlagen, zwei Distanzen je Seite, 16 Aufnahmen. Ufermaske aus 8.088 Wasserdreiecken, detaillierter Ausbau lokal an der Karolinenbrücke.
- Bild- und Spielkontrolle. Zuerst überlagerte Anzeigen korrigiert, den Ausstieg aus dem Flügelbereich versetzt und beim Test den Wechsel der Eingabebelegung abgewartet. Dann Bodenhaftung beim Rotieren gelöst, Landepunkt und Gleitverhalten nachgemessen. Anschließend aus dem freien Feld eine erkennbare Grasbahn mit 42 Reitern, Mahd, Windsack und Infostand gemacht. Am Lech wurden helle Kanten, gleichmäßige Halme und fehlende Plattenfugen erneut bearbeitet.

### Verbleibende Grenzen

Der Schub folgt einem vereinfachten Flugmodell. Hindernisse neben der Piste sind nicht als vollständige Flugzeugkollision simuliert. Die südlichen Felder wirken aus der Luft stellenweise eben und die Fernsicht endet an den geladenen Kacheln. Das Navi leitet jenseits des Straßennetzes per Luftlinie. Die Steuerung am physischen Gamepad, ein ganzer Überlandflug bis nach Landsberg, Tod und Festnahme während des Falls sowie vergleichbare Langzeitmessungen im Flug sind nicht abgenommen. Die Westkante hat stellenweise noch kantige Böschungen, die Wiese wird nachts sehr dunkel. Die Vergleichsbilder der Ufer decken die ausgebauten Abschnitte ab.

### Messreihe

`--fpsmessung`, Windows, Godot 4.7.2, Forward+, AMD Radeon PRO Graphics. Am festen Startpunkt je 12 Sekundenwerte. Ein früher Versuch mit parallelem Fremdtest wurde verworfen. Vier erneute Einzelläufe in Folge, bei keinem davon ein weiterer aktiver Spielprozess zu Beginn oder Ende.

| Lauf | Werte in Bildern/s | Mittel |
| --- | --- | --- |
| Alt 1 | 43 41 46 42 34 31 37 45 44 46 41 36 | 40,50 |
| Neu 1 | 43 45 46 49 40 45 34 44 46 44 42 39 | 43,08 |
| Alt 2 | 44 47 40 49 42 42 39 42 33 41 44 46 | 42,42 |
| Neu 2 | 40 38 43 38 46 43 42 39 48 39 46 42 | 42,00 |

Vorher 41,46, nachher 42,54 Bilder/s. Die Streuung ist größer als die Differenz. Das 60-FPS-Ziel ist offen. Der Windows-Ordner enthält die geprüften Skripte und ein separates Startskript für Geratshof. Die ZIP-Datei mit 4.376 Einträgen wurde vollständig rückgelesen.

Rauchtest über `Tools/foto_versteckt.ps1 -Rauchtest -Sekunden 250` erfolgreich. 121 Prüfungen, darunter neun neue für Flug und Lech, exit=0, ok=true, keine ERROR-Zeile. Der einzelne Endwert betrug 38 FPS.

## Fuchstal, weitere Lechufer und drei Spielfehler

Ist vor dem Eingriff auf f4d2c5f. fuchstal.gd lädt innerhalb 990 m Kacheln mit einem 51 × 51 Netz, Abriss über 1.120 m. Der Feldshader verwendet eine einzige Richtung mit einer ab 170 m unsichtbaren Furche. Die Ufermaske färbt das Flachwasser, lechsaum.gd ergänzt nur die Karolinenbrücke. verkehr.gd stellt Parkhüllen erst in Kameranähe auf Ebene 16. nahkampf.gd sucht in der Gruppe verletzbar und ruft verletze auf. Im HUD wird der Hinweis unabhängig vom Visier gesetzt. Die gemeldeten Ausfälle sind im Spiel zu prüfen. Vorbild sind unterscheidbare landwirtschaftliche Flächen bis zum Horizont, natürliche Ufer, als Deckung nutzbare Fahrzeuge und freie Sicht durch die Optik.

Abnahme vor Änderungen
1. Gleiche feste Kameraorte und Vergleichsbilder am Flugplatz, in der Feldflur und am Stadtrand.
2. Mindestens sechs unterscheidbare Feldtypen und vier Bearbeitungsrichtungen. An Kachelgrenzen zusammengehörige Schläge behalten die Richtung.
3. Bewirtschaftungsspuren bis mindestens 300 m, keine Furchen auf der Piste, auf Straßen oder Wohngebieten.
4. Über 1.120 m zusätzliche sichtbare Landschaft ohne neue Fernkollisionen. Direkte Rückkehr zum Flugplatz und alle drei Flugübungen weiterhin spielbar.
5. Mindestens vier weitere Uferabschnitte außerhalb des Brückenumfelds. Keine Schilfinseln in Flussmitte und keine neue Sperre am Schwimmausstieg.
6. Beide Uferausstiege und Gehen nach dem Schwimmen bestehen weiterhin, Aufnahmen bei Tag, Abend, Nacht und Regen.
7. Alle belegten Parkplätze haben eine passende physische Hülle. Figur und Deckung erkennen sie, Übernahme entfernt die Hülle. Parkhöhen bleiben auf dem Boden.
8. Mindestens ein echter Nahkampftreffer mindert das Leben eines aktiven Polizisten, außerhalb der Reichweite bleibt das Leben unverändert.
9. Nahe am Fahrzeug ist der Einstiegshinweis im Fernrohr ausgeblendet und nach dem Absetzen wieder da.
10. Verdeckter Rauchtest ohne ERROR, Bilder und FPS alt/neu/alt/neu dokumentieren, keine fremden Dateien übernehmen.
11. Den gemeldeten Weg an der Böschung bei (-370,1880) mit exakt demselben Kameraort nachprüfen. Schmale Uferpfade ohne überbreite doppelte Bürgersteige und ohne vorstehende Fragmente, Kollision an der sichtbaren Oberfläche.
### Prüfstand am 21.12.2026

- Vergleich zu 1–4 mit `pruefung/landschaft.gd` an Piste, Dorf, Feldern, Nordrand und Wald. Die erste Runde zeigte den Kartenabriss am Horizont, vorzeitig verschwindende Furchen, einheitliche Dächer, wenig Schatten und fehlende Feldränder. Zweite Runde mit 176 Fernkacheln und 49.624 Kronen an den ursprünglichen Waldpunkten, außerhalb des Rasters eine rein optische Kulisse. An allen fünf Kameras keine doppelte oder fehlende Fläche im Wechsel. 624 Schläge, 207 Richtungen, 10 Kulturen. Shaderstaffelung nach Pixelgröße, die Graspiste ist ausgespart. 3.273 Obstbäume, 15.928 Heckengruppen und 446 Strohrollen. Eigene Fruchtfolge und Hofgestaltung, keine Erhebung aktueller Anpflanzungen.
- Freiflug, Absprung, Schirmsteuerung, sichere Landung, Rückkehr zur Bahn und alle drei Übungen bestanden. Landung 788, weitere Kurse 955 und 884 Punkte. Die Kameraaufnahmen laufen mit festem Zeitschritt und sind keine Leistungsmessung.
- Zu 5 und 6 entstanden 6.961 m Ufersaum in 13 Sektoren mit 26.254 Steinen, 6.503 Seggen, 3.220 Röhrichtgruppen und 824 Weiden. Ufer mit geschütztem Abstand zu Bauwerken und Wegen. Tag, Abend, Nacht und Regen aus der Nähe und Ferne am Nordbogen, Waldsaum, Kieshang und über den Feldern. `pruefung/schwimmen.gd` meldete 2 von 2 Ausstiegen, Gehen an Land, Brustschwimmen 2,02 m/s und Kraulen 3,20 m/s.
- Zu 7 prüfte `pruefung/parktest.gd` zuvor 106 von 1.303 physischen Hüllen, anschließend 1.303 von 1.303 mit passender Lage. Beim Anlaufen 0,347 m Abstand zur Karosserie, in Deckung 0,414 m. Die Trefferfläche wechselt 1,80 → 1,17 → 1,80 m. Beim Übernehmen 1.302 verbleibende Hüllen und gelöste Deckung. Die Hüllen vereinfachen die Karosserie pro Modell zu einem Quader.
- Zu 8 und 9 meldete `pruefung/alltagstest.gd` vorher drei Fehler, anschließend null. Ein Schlag in Reichweite senkt das Leben von 100 auf 87, auf 8 m bleibt es bei 100. Weder Schlag noch Festnahme reichen durch das Hindernis. Ungestörter Zugriff führt weiterhin zur Festnahme. Mit Maus und Pad verschwindet der Einstiegshinweis beim Zoomen und erscheint nach dem Absetzen wieder. `pruefung/kampf.gd` bestand alle 41 Einzelproben.
- Zu 11 am Kieshang lagen die 2 m breiten Wege bis zu 33 cm unter der Wiese. Der Import hatte zu beiden Seiten jeweils 1,80 m Gehweg samt Bordstein ergänzt. Runde 1 beseitigte die Gehwegplatten, zeigte aber dreieckige Einkerbungen im Asphalt. Runde 2 vereinigte die Flächen, rundete die Knicke und schloss zwölf kleine Löcher im Ausschnitt. Runde 3 korrigierte die Profilpunkte am Nordufer und behielt die gemeinsame Kante am Sektorwechsel. Zwei weitere Bildkontrollen zeigten 16 verschnittene Pflasterdreiecke an der Insel, eine Überschneidung mit der Bucht und zwei jeweils 15 cm tiefe Geländenähte. Pflaster in den Wiesengrund integriert, die beiden Kanten in Bild und Kollision auf dieselbe Höhe gezogen. Die Bucht erfordert eine Abweichung vom Import um maximal 5,55 m Richtung Land, der kleinste Abstand zum Wasser beträgt 0,91 m.
- Im Stand mit 30 aktualisierten Bodenpaketen liegen 3.966 neue Belagsdreiecke in sieben Sektoren. Die 3.729 Dreiecke mit mindestens 0,02 m² Grundfläche wurden im Spiel jeweils am Schwerpunkt geprüft. Null Abweichungen über 1,5 cm, größter gemessener Betrag 0,033 mm. Die 1.574 Proben im Sektor des gemeldeten Bildes sind darin enthalten. Boden und Fernansicht wurden auf verschiedenen Wegen geprüft. Beim sofortigen Kamerasprung fehlte auf dem ersten Inselfoto das Nachbarwasser, deshalb wartet die Prüfkamera auf beide Ufer. Es gibt keine Garantie für lückenloses Nachladen bei Teleportation.
- Offene Qualitätsgrenzen gegenüber GTA V bleiben grobe Uferkonturen, teils abrupte Wechsel der Baumkronen, ebene Feldtexturen im Tiefflug, wiederkehrende Flicken auf Wegen und die vereinfachten Autohüllen. Die sieben bearbeiteten Uferbereiche sind keine Vollabnahme aller 90 Stadtsektoren.

### Prüfergebnis und Leistung

Der verdeckte, stumme Rauchtest mit 250 Sekunden Frist bestand auf dem integrierten Stand mit 31e1f8d. 128 erfolgreiche Prüfzeilen, Exitcode 0, ok=true, keine ERROR-Zeile. Die sieben neuen Proben heißen `ferne_ohne_kollision`, `feldkarten`, `uferpfade_mit_boden`, `lechwald`, `polizei_nahkampf`, `parkhuellen` und `fernrohr_frei`. Die bisherigen Rotor-Warnungen beim Aufbau des Rettungshubschraubers bestehen fort.

Die Leistungsabnahme zu 10 bleibt offen. Der Endwert im Rauchtest war 29 FPS bei weiterer Last. Die ersten drei Vorherläufe mit `--fpsmessung` hatten je zwölf Werte, die Mittelwerte von 29,7, 21,6 und 21,3 FPS sind durch zwischenzeitlich gestartete externe Grafiktests verfälscht. Auch mit zusätzlichem Leerlauf vor dem Start und fortlaufender Prozesskontrolle kam im vierten Versuch ein weiterer Lauf hinzu. Keine gültige Folge alt/neu/alt/neu, kein belastbarer Leistungsunterschied. Die Bilder mit festem Zeitschritt sind hiervon getrennt.

Der Fotolauf beendete zunächst die Welt direkt im Render-Rückruf. Zwei Durchläufe endeten nach dem letzten Bild mit 0xc0000005. Beim sofortigen Entladen liefen noch Aufträge für Höfe und Straßenmöbel. Die Prüfkamera wartet nun nach der Messung auf die Umgebung und auf 48 ruhige Bilder. Nach spätestens 900 Bildern meldet sie offene Aufträge als Testfehler. Wiederholung im Windows-Spielordner mit 3.729 Proben, Fehler=0, Exitcode 0, kein ERROR.

## Parallelauftrag Karte und Waffenrad

Reserviert am 21.12.2026 nach dem Ufertest. Die Gamepad-Prüfung karte_ziel meldet an der Vollkarte eine ungültige Markierung. Das Waffenrad zeigt bislang keine Munition und lässt die Hinweise des HUD durchscheinen. Vorbild sind zuverlässig gesetzte Navigationsziele und eine beim Wechsel lesbare Munitionsreserve.

Abnahme vor Änderungen
1. Die vorhandene Prüfung karte_ziel bleibt unverändert und besteht.
2. Positionen von Stadt und südlicher Erweiterung lassen sich in beide Richtungen mit weniger als einem Pixel Fehler umrechnen.
3. Der Zeiger setzt mit dem Gamepad bis an alle vier Ecken und nach Größenänderung ein gültiges Ziel. X löscht es. Außerhalb darf ein Klick die Markierung nicht ändern.
4. Eine Markierung per Maus stimmt am selben Bildpunkt mit dem Gamepad überein.
5. Bei aktivem Waffenrad ist der aktuelle Munitionsstand der ausgewählten verfügbaren Waffe sichtbar.
6. Waffenauswahl und Magazine verwenden dieselben Werte wie das Spiel, auch nach einem Wechsel.
7. Keine fiktive Munition an gesperrten Waffen, keine störenden überlagerten Hinweise auf den Radsegmenten.
8. Vorhandene Kampfprüfungen einschließlich Zeitlupe, Gamepad und Pause bleiben unverändert und bestehen.
9. Verdeckter Rauchtest und Fotos nach dem Einbau. Keine Änderung der parallel bearbeiteten Fahrphysik.

## Fahrschule und Innenräume

Vor dem Einbau hat die Flugschule ein eigenes Punktesystem, der PKW nur die technische Fahrprüfung unter `pruefung/fahren.gd`. Eine spielbare Fahrschule fehlt. Der Maßstab sind wiederholbare Geschicklichkeitsaufgaben mit erkennbaren Fehlern und eigener Wertung. Die erste Runde umfasst Slalom und Zielbremsung.

1. Im normalen PKW und über einen eigenen Startaufruf erreichbar. Kein dauerhafter Aufbau des Parcours in der Stadt.
2. Echter Wagen mit der vorhandenen Fahrphysik und Lenkung. Keine Eingriffe in die parallele Fahrzeugtechnik.
3. Der Slalom prüft mehrere Tore in Reihenfolge und Fahrtrichtung. Abkürzen gilt nicht als Erfolg.
4. Eine Kegelberührung zählt einmal je Kegel und wird in der Wertung berücksichtigt.
5. Die Bremsübung erfordert Anfahrt mit Tempo und einen tatsächlichen Stillstand in der Zielzone.
6. Zeit, Abstand und Fehler werden für den Durchlauf getrennt erfasst.
7. Wiederholen setzt die Übung zurück. Bestwerte gelangen nicht aus dem Testkonto ins Spielerprofil.
8. Die Rückkehr beendet die Übung und gibt den Wagen sowie die normale Spielsteuerung frei.
9. Verdeckter Fahrtest, Bilder und Rauchtest mit zusätzlichen Funktionsprüfungen.

### Bauaufnahme für einen offenen Eingang der 102

Das vorhandene Haus und Mariä Himmelfahrt versetzen den Spieler per E in separate Räume. Am Klinikum, bei Euromaster und in den Schulen fehlen belegte durchgehende Innenwege. Der Grundriss der 102 misst im Kollisionsnetz von S_N4_N1 rund 5,379 × 11,46 m. Mittelpunkt X/Z (−1605,127, −46,065), Drehung um Y +1,88843 rad. Lokales +Z zeigt Richtung REWE. Die Tür liegt bei (−1600,036, 27,425, −48,927). Zwei Kollisionswände in der Tür, Sockel, Putz und Türblatt sowie der geschlossene Treppenkern verhindern einen freien Durchgang. Dieses Aufmaß belegt noch keinen offenen Eingang.

### Ergebnisse des Parallelauftrags am 21.12.2026

**Karte und Waffenrad**

- Zu 1–4 bestand der vorhandene Gamepad-Teil 2 alle 38 Prüfungen. Bei der vorher ungültigen Randmarkierung liegt das Ziel jetzt 0,12 Pixel neben dem Zeiger. Die 169 Prüfungen von `pruefung/kartenziele.gd` decken Ecken, Größenwechsel, Maus und Pad, Löschen sowie Ziele im Süden ab. Größte Abweichung 0,1381 Pixel bei 1280 × 720, 0,1757 bei 1600 × 900 und 0,3021 bei 900 × 1600. Eingaben simuliert. Ein physisches Gamepad wurde nicht geprüft.
- Zu 5–8 bestand `pruefung/radanzeige.gd` 17 Proben einschließlich gesperrtem Platz, sieben Magazinständen, Kontrast, Wechsel und Nachladen. Beim Test der Maschinenpistole sprang die Anzeige von 44/45 über „Lädt …“ auf 45/45, beim Schließen ging der Zeitfaktor auf 1,0. Die erste isolierte Messung war durch den Missionsstart blockiert, deshalb deaktiviert ausschließlich der Prüftreiber das automatische Drehbuch. 41 weitere Proben in `pruefung/kampf.gd` ohne Fehler.

**Fahrschule**

- Zu 1–4 startet `pruefung/fahrschule.gd` mit dem Spielerwagen über `--fahrschule`. Der Prüftreiber musste Auto erst nach dem Kontostart auflösen. Das erste gerade Durchfahren zählt als verpasstes Tor und ein Kegel mit zwei Sekunden Zuschlag. Rückwärtsfahrt zählt nicht. F6 setzt die Werte zurück. Alle sechs Tore mit Gas und Lenkung in 18,80 s bei null Kegeltreffern.
- Zu 5–7 folgt mit F7 die Messstelle bei 60 m mit 46,36 km/h. Zielbremsung in 10,27 s mit 6,49 cm Abweichung, Wertung 10,33 s. Getrennte Bestwerte im Speicher unter Testkonto. Der echte Spielstand blieb unberührt. Das Schreiben persönlicher Rekorde ist im Testkonto gesperrt.
- Zu 8–9 bringt G den Wagen nach dem Einfedern auf 0,55 m an die Ausgangsposition zurück und gibt Steuerung und Sektorverwaltung frei. F7 aus dem freien Spiel startet erneut. Der erste Bildvergleich zeigte einen links abgeschnittenen Kurskasten. Nach der Korrektur testen drei Bilder zusätzlich die Zentrierung und die vollständig sichtbare Textfläche. Zweiter Fahrtlauf mit 18 bestandenen Prüfungen, Exitcode 0. Die Resultate beider Fahrten mit festem Zeitschritt (60 und 30) stimmen überein. Das sind keine Messwerte zur Bildrate.

Die Übungsstrecke ist ein temporärer Spielparcours. Separate Pad-Tasten zur Kurswahl, Einparkprüfung, Ausweichübung, sichtbarer Fahrlehrer und eine komplette Prüfserie bei wechselndem Licht und Wetter sind offen. Die drei Spielszenen belegen weder eine vollständige Stadtprüfung noch den Abschluss von Paket 1, 3 oder 4. Die unabhängige Messreihe zur Leistung bleibt aus den oben beschriebenen Gründen offen.

Zu 9 beider Abschnitte bestanden alle 132 Prüfungen im finalen verdeckten Rauchtest mit 250 Sekunden Frist. Exitcode 0, ok=true, kein ERROR, einschließlich `karte_atlasrand`, `rad_magazin`, `fahrschule_richtung` und `fahrschule_bremsen`. Die bereits bekannten Rotor-Warnungen bleiben. 48 FPS im letzten Bild. Aus den Endwerten 29 und 48 lässt sich kein Leistungsgewinn ableiten. Im lokalen Windows-Paket wurden 4.398 Einträge auf Lesbarkeit und alle Skripte und Prüfungen auf Übereinstimmung mit der Arbeitskopie geprüft.

## Offene 102 und Fortsetzung in der Stadt

Vor dem Einbau erzeugt innenraeume.gd die Etagen 6, 8, 9 und 10 auf Höhe 155 m. Die Tür vor dem REWE führt per E dorthin. Im Sektor schließen LoD2-Wand und Sockel beide Stirnseiten und der Geländeboden überdeckt den Keller. reihenhaus.gd sperrt den Treppenlauf mit einem festen Quader. Vergleichsziel ist ein durchgehender Weg mit derselben Figur, richtiger Blickachse und sichtbarer Straße. Grundriss und Inneneinrichtung sind ein eigener Entwurf innerhalb des eingemessenen Umrisses, keine Kenntnis privater Innenräume.

Abnahme vor Änderungen
1. Haus am Standort in S_N4_N1, Außenmaß 5,38 × 11,46 m, Haustür auf +Z (REWE), Gartentür gegenüber. Hausnummer und Garten bleiben erhalten.
2. Front bis Garten und zurück mit normalen Laufaktionen ohne E, Sprung, Ebenenwechsel per Skript oder Positionssprung über 0,25 m pro Physikschritt.
3. Ohne Sprung aus dem Erdgeschoss ins Obergeschoss und zurück gehen. Mindestens 2,7 m Höhengewinn, keine massive Sperre im Treppenkern.
4. Über dieselbe physische Treppenachse den Keller erreichen und wieder verlassen. Trainingsbereich und verschlossene Kammer bleiben nutzbar.
5. Mindestens 1,0 m lichte Breite an beiden Außentüren. Kollision an angrenzenden Wänden. Keine Öffnung zum Nachbarn.
6. Küche, Essplatz, Wohnzimmer, Bad und Schlafzimmer mit Möbeln und nutzbarem Durchgang. Vier Tiere und Erholung bleiben erreichbar.
7. Keine Fernraum-Umschaltung, Nahkamera am Haus, Außenkamera danach. Haus lädt mit dem Sektor und verdoppelt sich nach einem erneuten Laden nicht.
8. Vorher und Nachher am selben Standort, Innenaufnahmen, verschiedene Lichtlagen, Prüfung der Türschwellen und der echten Laufwege. Vergleich der Bildrate im Wechsel.
9. Bestehende Rauchtestfälle für Tiere, Eingang und Rückkehr mit der tatsächlichen Laufstrecke ausführen und um beide Treppenläufe und einen Wandtest erweitern. Keine fremden Dateien ins Paket.

Folgearbeiten nach der Hausprüfung sind Stadtzugänge, Begegnungen, Deckungswechsel sowie Material- und Pflanzenvielfalt. Bei Bauwerken sind vor dem Einbau Außenkante, Boden, Zugangsachse und Durchgängigkeit einzeln zu prüfen.

### Prüfstand Haus 102

- 1 und 5. Der bearbeitete Ausschnitt von S_N4_N1 enthält beide Stirnseiten und die Wiese unter dem Haus. Hausnummer, Giebel, Dach, Katze, Nachbarwand und Nachbargarten bleiben. Je 1,21 m zwischen den Türpfosten. Strahlprüfungen durch Küchenfenster, Wohnzimmerfenster und Trennwand treffen. In der geladenen Szene genau eine 102. Der Kaltstart mit 30 Boden- und 30 Wandpaketen funktioniert.
- 2, 3 und 4. In hausfinal ging dieselbe Figur ab dem Ausgangspunkt vor der REWE-Tür ohne E und ohne Sprung durch das Wohnzimmer in den Garten und zurück. Nach dem Rückweg 2,35 cm Abstand zum Start, danach Obergeschoss bei +2,880 m und Keller bei −2,879 m mit je einem Hin- und Rückweg. 16 Stufen je Lauf, 18 cm Steigung und 26 cm Auftritt. Geneigte Laufflächen für die Kapsel. 1.619 Physikschritte mit maximal 7,05 cm Versatz. Beim ersten Durchgang blockierte das TV-Möbel den Kellerzugang seitlich. Die verkürzte Zeile lässt den Zugang frei.
- 6 und 7. Fotos von Diele, Essplatz, Wohnzimmer, Badzugang, Schlafzimmer und Trainingsraum. Vier Tiere, Begrüßung und Angebote für Training, Schrank und Magazine im Ortsraum abgefragt. Schrank öffnet mechanisch. Kamera geht beim Betreten mit und stellt draußen den ursprünglichen Nahbereich wieder her. Ein erneuter Kaltstart und drei Ansichten der Spielfigur belegt. Ein längeres Entladen und Wiederkehren, Todesfall, Festnahme und ein gespeicherter Spielstand im Treppenlauf sind noch nicht gesondert geprüft.
- 8. Zwölf Vorheransichten an Front, Garten und Hausreihe, 25 aktuelle Aufnahmen mit Tag, Abend, Nacht, Regen und Spielerperspektive. Erste Bildprüfung mit den falschen Türseiten, Fenster verdeckt, Holzdecke statt Putz, unruhiger Fassadennaht und Kollisionsengstelle am Keller. Zweite Runde mit angeschlagenen Türen, klarer Verglasung, weißer Deckenunterseite und kleinerem TV-Möbel. Dritte Runde mit überarbeiteter Gesimsleiste und Putzmaterial aus der Siedlung. Offen bleiben die rechteckigen Möbel, die vereinfachte Lauframpe unter den sichtbaren Stufen, keine Handbewegung am Türgriff, der grobe Faltenwurf am Rücken der Figur und eine recht gleichmäßige Ausleuchtung bei Nacht. Das entspricht noch keiner Vollabnahme im Vergleich zu GTA V.

- Die erste Rauchprüfung auf 977b847 mit dem Haus bestand alle 144 Proben ohne ERROR, Exitcode 0, ok=true. Der letzte Wert war 21 FPS. Messlauf vor dem Umbau mit zwölf Stichproben im Mittel 24,08 FPS. Die folgenden drei Startkontrollen meldeten 12, 17 und 17 weitere Prozesse von Godot samt Konsolen. Keine parallele Leistungsmessung gestartet. Eine Aussage zu stabilen 60 FPS und zum Leistungsunterschied ist so nicht möglich.

- 9. Gemeinsamer Stand auf d45996e mit Haltebremse erneut mit 250 s Frist geprüft. 144 Proben, ok=true, Exitcode 0, kein ERROR. Letztes Bild 13 FPS. Die bekannten Rotorwarnungen bestehen. Lokales Windows-Archiv mit 4.401 Einträgen, alle Spiellogik-, Prüf- und Bodenpaketdateien abgeglichen.

## Öffentliche Eingänge in der Stadt

Aufmaß am Stadtmesh für den Anschluss nach der 102. Der Windfang am Klinikum enthält eine bis 1,64 m hohe Schuppenfläche und dahinter die LoD2-Wand. An der Platanenschule liegt der gedeckte Verbindungsgang nahe der Sektorgrenze auf einem geschlossenen Baukörper. Der bisherige Punkt der Stadtpfarrkirche ist eine Platzfläche, kein vermessener Türpunkt. An der Holzhauser Straße trennen vier Wanddreiecke, eine vorgelagerte Glasfläche und ein durchgehendes Fassadenbrett den Windfang der Werkstatt vom Verkaufsraum. Der erste Umbau betrifft den Kundenbereich von Euromaster. Die Halle selbst bleibt den Mitarbeitern vorbehalten. Vergleichsziel ist ein zu Fuß betretbares Geschäft mit direkter Dienstleistung am eigenen Wagen.

Abnahme vor Änderungen
1. Außenansicht, Markenblende, Vordach und alle vier Servicetore bleiben erhalten.
2. Eingangsseite an den vier tatsächlich gemessenen Wanddreiecken öffnen. Seiten, Dach und Nachbarn bleiben erhalten. Glas mit mindestens 1,1 m freiem Durchgang.
3. Aus dem Hof ohne E und ohne Sprung über den Windfang an den Tresen gelangen und an denselben Startpunkt zurückgehen.
4. Vom Weg in die Annahme aus sind Tresen, Reifenregal, Licht und bedienende Person sichtbar. Keine leere Kulisse hinter der Scheibe.
5. Die Seite zum Werkstattbereich und der Tresen sind fest. Die Kamera kann im Kundenraum folgen.
6. Nur der im Hof abgestellte, beschädigte Spielerwagen bekommt Reifenservice. Kein Eingriff an fernen Fahrzeugen oder fahrenden Autos.
7. Reifenservice behebt die Löcher und stellt Druck und Form an den Rädern wieder her. Motor- und Karosserieschäden bleiben unverändert.
8. Vorherbild, Nachherbild, Gehprüfung, Prüfungen zur Wirkung und zu den Grenzen des Service und Rauchtest mit erweitertem Umfang.

Zusatz nach der Regenprobe am Tresen. Die bisher kamerazentrierten Tropfen fallen durch geschlossene Dächer. Prüfen, dass 9. weder in der Annahme noch im Wohnzimmer der 102 Regenstreifen zu sehen sind, 10. auf dem Hof weiter Regen fällt und 11. die Schutzvolumen sich mit dem jeweiligen Sektor entladen und keine Spielerkollision erzeugen.

### Prüfstand Kundenraum und Wetter

1. Im Vergleich annVorHof zu annNeu3Hof bleiben Eingangsseite, Markenschilder, Vordach und die vier Tore erhalten. Im ersten Durchgang ragte das Partnerschild über den Pfosten, der Bildausschnitt am Tresen schnitt das Regal und die Beratung stand oft hinter dem Monitor. Korrekturen am Schild, Blickwinkel und Aufenthaltsbereich. Drei verschiedene Felgen ergänzen die zuvor leere Wand an den Sitzplätzen.
2. Vier Wanddreiecke am Vorsprung ersetzt, Fassadenbrett getrennt und Kollisionspaket für S_N3_N1 samt Wänden und Verzeichnis neu gebacken. Zwischen den Pfosten bleiben 1,246 m, die Tür fährt 1,34 m zur Seite. Aus 30 gebackenen Sektoren nur die betroffenen Dateien übernommen.
3. Der Weg vom Hof bis zum Tresen und zurück in annNeu3 endet 1,17 cm vom Start entfernt. Größter Versatz 6,63 cm je Physikschritt, kein Sprung und kein Wechsel in einen eigenen Raum. Die Tür schließt und sperrt wieder.
4. Schlussaufnahmen Annahme und Tresen, Hof und Innenraum bei Tag, Abend, Nacht und Regen. Die Figur begrüßt den Kunden, läuft hinter dem Tresen und wendet sich ihm zu. Thekenangebot im Spiel abgefragt.
5. Die beiden Strahlen treffen den Tresen bei z = −4,370 m und die Rückwand bei −7,300 m. Die Kamera schaltet von 0,50 m auf 0,075 m Nahgrenze und wieder zurück.
6. Druck auf allen vier Rädern nach Beschädigung 0,68. Bei falschem Standort und bei 2 m/s weiterhin 0,68. Der letzte benutzte Wagen wird beim Einsteigen hinterlegt. In der Probe wird er am Testkonto für die Interaktion am Tresen zugewiesen. Die vollständige Anfahrt samt Aussteigen ist nicht Teil dieser Probe.
7. Die normale Tresenaktion im Stand stellt viermal 1,00, den ursprünglichen Radius, die Radform und den Seitenzug 0 wieder her. Bereits reparierter Wagen bleibt intakt. Motor 57 und Karosserie 83 in der Rauchprüfung unverändert.
8. annNeu3 mit 15 bestandenen Prüfungen, Exitcode 0. Rauchtest mit Frist 250 s, 150 Prüfungen einschließlich sechs neuer Nachweise, Exitcode 0, ok=true, kein ERROR. Letzter Bildwert 25 FPS, keine Messfahrt. Weitere Godot-Prozesse waren weiterhin gleichzeitig aktiv. Die Leistungsabnahme bleibt offen.
9 bis 11. Die zweite Runde zeigte Tropfen vor Regal und Tresen sowie im Wohnzimmer. In der dritten Runde trockene Innenräume, nasser Hof und Regen vor der Terrasse bei Stärke 1. Die Schutzflächen sind Teil der geladenen Gebäudeknoten und betreffen nur Partikel. Das Entladen beider Sektoren unter Regen ist noch nicht mit einer Reiseprobe belegt.

Im Vergleich zu GTA V bleiben der eintönige Fliesenboden, einfache Sitzmöbel, fehlende Handgriffe, das kurze Verhaltensmuster der Beratung und der sofortige Reifenwechsel ohne Montageanimation sichtbar. Der Kundenraum ist frei gestaltet, die dahinterliegende Halle geschlossen. Kein Nachweis zu Tod oder Festnahme am Tresen. Die Dienstleistung ist spielbar, die umfassende Abnahme bleibt offen.

Als Nächstes den Zugang der Platanenschule am gedeckten Gang in S_N3_N2 und den Wechsel über die benachbarte Sektorgrenze prüfen. Bisher erzeugt platanenschule.gd Dach, Gang und Freianlagen. Danach weitere Schulen, Kirchen und Klinikum, anschließend Begegnungen, Deckungswechsel sowie Materialien und Vegetation.

## Platanenschule vom Schulhof aus

Ausgangslage am 21.12.2026 auf 7d17555. In platanenschule.gd entstehen Runddach, Lichtaufsatz, überdachter Gang und Freianlagen. Der Gebäudekörper in den Sektordaten ist geschlossen, innenraeume.gd kennt keinen Schulflur. Ziel wie bei einem durchgehend zugänglichen Spielort in GTA V ist ein nahtloser Lauf mit Sichtbezug zum Hof. Der äußere Baukörper folgt den Spieldaten. Der Grundriss ist ein eigener Spielentwurf.

Vor dem Umbau festgelegte Abnahme
1. Gleiche Hofansicht im Bestand und nach dem Einbau, Runddach, Verbindungsgang und Nachbarn erhalten.
2. Tatsächlicher Wanddurchbruch, mindestens 1,50 m lichte Eingangsbreite, Tür öffnet und schließt bei Annäherung bzw. Weggehen.
3. Spielfigur gelangt vom Hof ins Erdgeschoss und wieder hinaus ohne E, Sprung, Ortswechsel oder Versatz über 25 cm pro Physikschritt. Rückkehr innerhalb 20 cm.
4. Zwei unterscheidbare Klassenräume mit mindestens 12 Sitzplätzen, Tafel, Lehrerplatz, Licht und Lernmaterial. Von jedem Flur durch eine echte Tür bis zu einem Platz gehen.
5. Mindestens 2 m freier Hauptflur mit Orientierungsschildern, Garderobe oder Schließfächern und benutzbaren Durchgängen.
6. Treppe mit Podest, Geländern und 15 bis 19 cm Steigung über mindestens 3 m Höhe. Aufstieg und Abstieg mit den normalen Bewegungsaktionen.
7. Keine Restwand im Eingang und keine ungesicherten Absturzkanten an der Treppe. Wand, Brüstung, Tisch und beide Geschosse mit Strahltests prüfen.
8. Innenkamera schaltet beim Eintritt um und beim Verlassen zurück. Beleuchtung bei Tag, Abend, Nacht und Regen prüfen. Tropfen bleiben draußen.
9. Spielwelt und Sektorwechsel prüfen, neue Proben im vollständigen Rauchtest. Vorher und nachher in derselben Umgebung auf Leistung prüfen, Fremdläufe nicht überlagern.
10. Vorher-Nachher-Bilder mit gleichen Blickwinkeln und echte Aufnahmen aus der Verfolgungskamera. Nutzbare und noch nicht begehbare Teile benennen.

### Nachweise zum Schulflügel am 21.12.2026

1. Im Sektor S_N3_N2 sind die 15,98 m lange Hofseite und die 27,96 m lange Seite zum Sportfeld neu aufgebaut. Sechzehn sichtbare und sechzehn kollidierende Dreiecke aus Wand und Sockel ersetzt. Der Rundbau, sein Dach, die Sportfläche und das Verbindungsstück bleiben unverändert. Drei Blickwinkel im Bestand und nachher in vier Wetter- und Lichtlagen.
2. Automatisch öffnende zweiflügelige Schiebetür, rund 2,39 m zwischen den Rahmen. Der gepflasterte Weg ist 2,55 m breit. Er umgeht die vorhandene Stammmitte und schließt am alten seitlichen Weg an. Im Test sind beide Sperren offen und bei Rückkehr wieder geschlossen.
3. Gehtest ab der anderen Seite der Sektorgrenze durch alle vier Klassenräume zur Leseecke und wieder zurück. 5874 Physikschritte mit maximal 6,82 cm Versatz, 2,31 cm vom Ausgangspunkt entfernt. Der Test betätigt nur Bewegungsaktionen. Zwei Bewegungsrichtungen über die Grenze z = −500 m, beide Sektoren bleiben im Speicher.
4. Je 8,80 × 8,40 m, 18 Plätze in 1a und 1b, 12 Plätze in 2a und 2b. Eigene Tafelbilder und Materialien für den Lech, Flächen, Farbkreis und Stadtgeschichte. Vier tatsächliche Laufziele und vier Tischplatten auf 0,74 m geprüft. Die einzelnen Sitzplätze sind keine interaktiven Stühle.
5. Breite im Flur zwischen Schließfächern und Fußleiste mindestens 2,36 m, Garderobenbank, Aushänge, Ausstellung und Schilder zur Bücherei. Der erste Lauf zeigte Bewuchs im Flur und auf dem Weg sowie hohe Schränke vor den Hofscheiben. Flächen aus der Bewuchsverteilung genommen und an der Fensterfront halbhohe Regale gesetzt.
6. Zwei Läufe mit je zehn Tritten, 17,1 cm Steigung und 30 cm Auftritt. Tatsächlich erreichte Höhen 1,71 m am Podest und 3,42 m oben. Dritte Runde mit überarbeiteter Treppenbeleuchtung und Hinweisschildern. Die doppelte Bank am oberen Austritt versperrte den Weg. Bank nur noch unten, eigener Prüfstrahl am oberen Austritt und vierter vollständiger Bild- und Wegtest bestanden.
7. Wand, Fenster, Brüstung, Treppenende, Podest und Geschossplatten geprüft. Kollision auf geneigten Laufplatten unter den modellierten Stufen. Schulmöbel mit zusammengefassten Körpern. Für den veränderten Grasfilter nochmals alle 30 Bodenpakete gebacken. Kaltstart mit 30 Boden- und 30 Wandpaketen geprüft.
8. Innere Kameralänge 1,47 m, nach Rückkehr 4,50 m, Regenschutz nur für Partikel. Spielbilder bei Tageslicht, Abend, Nacht und Regen, davon fünf Perspektiven direkt im Gehtest. Die Beleuchtung auf dem Podest ist nach der Korrektur auch bei Nacht sichtbar.
9. Spielprüfung plRund mit 32 bestandenen Proben einschließlich Aufnahmen. Abschließender Rauchtest plAbnahme mit 250 s Frist, Exitcode 0, 176 bestandene Prüfungen, davon 26 schulbezogen, ok=true, kein ERROR. Letzter Bildwert 32 FPS. Die bekannten Warnungen am Rettungshubschrauber bleiben. Bildrate mit --fpsmessung im Stand am Stadtstart, nicht als Messung im Gebäude. Beim ersten neuen Lauf begann ein weiterer Godot-Prozess 1,483 s nach dem letzten Messwert und noch vor der Abschlusskontrolle. alt1 43,83 FPS · neu1 33,67 FPS · alt2 offen · neu2 offen. Bei Belegung des Rechners wurde gewartet. Die zweite Paarung bleibt offen. Nach Startkontrolle, Wiederholung im 20-Sekunden-Takt und abschließendem Warten auf ein freies Zeitfenster begannen bei den erneuten Läufen des Altstands jeweils andere Godot-Tests vor dem letzten Messwert. Diese Messungen sind verworfen. Ein Rückgang um 10,16 FPS im ersten Vergleich ist ein Warnsignal. Ob er durch den Umbau verursacht wird, ist mit einem Paar nicht belegt. Keine Abnahme der Leistung.
10. Lokale Galerie mit 52 Spielbildern einschließlich zwölf Vergleichspaaren. Windows-Archiv mit 4.410 geprüften Einträgen. Der Grundriss hinter den vermessenen Fassaden ist für das Spiel entworfen. Zugänglich ist der zweigeschossige Flügel zum Sportplatz. Die Rundhalle und der geschlossene Verbindungsgang bleiben außen.

Gegenüber dem angestrebten Detailgrad sind vor allem die einheitliche Beleuchtung, kantige Sitzmöbel und Kleidung in der Garderobe, statische Unterrichtsräume, fehlende Sitzanimationen und fehlender Pausenbetrieb offen. Die Bank am Treppenaustritt, durchwachsende Halme, Zustellung der Fenster und das dunkle Podest wurden im Verlauf der Prüfung korrigiert. Wiederkehr nach Entladung, Speichern im Treppenlauf, Tod und Festnahme in den Klassen sind nicht eigens geprüft. Für die gesamte Stadt bleibt die Abnahme von 60 FPS offen. Nächste Schritte betreffen weitere öffentliche Eingänge und Alltagssituationen.

## Haus 102 – Rückkehr und Keller (21.12.2026)

Maßstab ist die verlässlich nutzbare eigene Wohnung mit dauerhaft freigeschalteter Ausstattung. Im Stand 87a70f4 hält der letzte Winkel beim Verlassen des 26-m-Bereichs, der Schrank gibt den Durchgang vor dem Verschieben frei, die Hantelscheibe ragt in den Laufweg, die Entdeckung ist flüchtig und eine zweite Sektormeldung kann die Einrichtung verdoppeln. Für die Abnahme gelten vor Baubeginn folgende Kriterien.

1. Vom Kellerpodest zur Schrankfront mit normalen Laufaktionen, ohne Sprung, Schrittweite unter 25 cm.
2. Geschlossener Schrank und erster Teil der Öffnung sperren den Durchgang, spätestens nach 0,75 s ist er passierbar.
3. In die Kammer laufen und über die normale Interaktion tatsächlich Magazine auffüllen.
4. Über 1,75 km entfernt sind Möbel und Sektor unsichtbar und beide Haustüren geschlossen und gesperrt. Bei Wiederkehr ist genau eine 102 aktiv.
5. Speichern auf der Treppe bei 1,1–1,9 m Höhe und Laden im isolierten Konto erhält die Entdeckung. Regulärer Spielstart bleibt unverändert.
6. Auch bei wiederholter Sektormeldung genau eine Einrichtung mit vier Tieren und offener entdeckter Kammer.
7. Tod im Haus führt mit 100 Leben und ohne Sterne zum Klinikum, Besuche +1 und korrekte Kosten.
8. Festnahme im Haus durch einen Beamten führt ohne Sterne zur Inspektion, Festnahmen +1 und korrekte Kosten.
9. Nach beiden Ereignissen auf normalem Weg wieder durch die Haustür, Kamera außen über 0,4 m und innen unter 0,1 m Nahgrenze.
10. Vollständiger Rauchtest mit zusätzlichen Hausprüfungen, keine Fehler. Getrennte Bildratenmessung alt/neu/alt/neu.
11. Bei der seitlichen Nahaufnahme am Schrank darf die Spielfigur keine durchscheinende Haut haben. Alle sichtbaren Körperteile haben Transparenz 0, bei der Kamera im Kopf 1. Eine zweite aktive Kamera darf die Ausblendung der inaktiven Schulterkamera nicht übernehmen.

Ergebnisse der Laufprobe mit echtem Testkonto, verdecktem Fenster, stummer Ausgabe und freier Maus. Stand nach Übernahme von aba5aa0. Die 30 vorgegebenen Zeitschritte je Sekunde bei der Laufprobe sind kein Leistungswert.

- 1 bis 3. HEIM Kellertreppe, Hantel, Zu, Führung, Offen und Vorrat bestanden. Der größte gemessene Schritt bis zum Schrank betrug 0,0676 m. In der 7. Physikrunde sperrt das Blatt bei x=1,19 m, nach 45 Runden ist der Strahl bei x=0,01 m Blattposition frei. Durchgelaufen und alle sieben Magazine aus leerem Zustand bis zur jeweiligen Ausbaustufe gefüllt (12, 45, 9, 1, 5, 24, 6).
- 4 und 6. Vor dem Ortswechsel war die Haustür tatsächlich offen. 2.005,85 m entfernt waren Sektor und Möbel ausgeblendet, Außenflügel im Rahmen und beide Sperren aktiv. Nach Rückkehr selbe Sektorinstanz. Der Sektor bleibt mit gültigem Bodenpaket im Speicher. Zusätzlich nur das Haus entfernt, wieder aufgebaut und die Meldung wiederholt. Ein Haus, vier Tiere, Kammer offen und Strahl frei.
- 5. JSON bei 1,504 m Treppenhöhe geschrieben, leeres Konto geprüft, danach über den Ladepfad wieder eingelesen. Fund und 800 € erhalten. Es wird keine neue Startposition gespeichert. Kein Kaltstart mit dem echten Benutzerkonto.
- 7 bis 9. Schaden in der Diele führte zum Klinikum (100 Leben, 800 auf 600 €). Tatsächlicher Polizeigriff in der Diele führte zur Inspektion (600 auf 440 €). Beide Male keine Fahndung, Bodenkontakt, Kamera 0,5/4,5 m außen und 0,075/1,47 m innen. Für den Rückweg jeweils vor das Haus gesetzt, den Eingang selbst mit Laufaktionen durchquert.
- 11. Der erste seitliche Blick am Schrank zeigte das Kopfinnere durch die Haare. Das Modell war korrekt, die inaktive Kamera schaltete die Figur auf Teiltransparenz. Nach der Korrektur neun deckende Geometrieteile am identischen Fotopunkt. Im engsten Abstand wird die Figur vollständig ausgeblendet, an der Schwelle verhindern 15 cm Abstand zwischen beiden Umschaltpunkten ein Flackern.

Vier vollständige Durchgänge der Heimkehrprobe mit 17, 17, 18 und 18 erfolgreichen Prüfungen. Die festen Blicke auf Eingang, Keller und Schrank wurden bei Tag, Abend, Nacht und Regen wiederholt. Runde eins korrigierte die Hantel über dem gangbaren Bereich, die vorzeitig deaktivierte Kollision und den eingefrorenen Türzustand. Runde zwei ersetzte die frei schwebende Ablage, die einförmige Hantelreihe und die dunkle Rückwand. Runde drei korrigierte die Kameradarstellung. Die Schlussrunde prüfte zusätzlich die erweiterten Magazine.

Gegenüber dem Vergleichsziel bleiben einfache Materialoberflächen, kaum Kontaktschatten unter Möbeln, das abrupte Verschwinden der Figur bei extremer Nähe, fehlende Handanimation am Schrank und der unbelebte Keller sichtbar. Der Grundriss bleibt ein Spielentwurf.

10. Vollständiger verdeckter Rauchtest auf 005f7b1. Exit 0, 183 erfolgreiche Prüfungen einschließlich sieben neuer Hausproben, ok=true, keine ERROR-Meldung, 45 FPS im letzten Messpunkt. Drei bestehende Warnungen zu den Bauteilen des Rettungshubschraubers in der Bildprobe.

Die ersten Messfenster waren durch Fremdläufe blockiert. Nach Abschluss dieser Läufe vier störungsfreie, abwechselnde Messungen mit --fpsmessung gegen die gleichen Spieldaten von aba5aa0 (005f7b1 änderte ausschließlich den Plan). Je 12 Werte ab Sekunde 25. Alt 33,25 / neu 32,50 / alt 34,50 / neu 33,50 FPS. Das Mittel sank von 33,88 auf 33,00, die Bereiche überlappen sich (26–37 und 29–37 FPS). Die zwei Paare klären nicht, ob die kleine Differenz reproduzierbar ist. Kein Nachweis stabiler 60 FPS. Deswegen werden anschließend die wiederholten Teile der 102 gebündelt und erneut verglichen.

## Sicht und Kollision bei der Wiederkehr in Haus 102 und Platanenschule

Vor dem Einbau auf 5cacc07. Die 102 stellt viele gleiche Einzelteile als separate Knoten dar. Der gesamte Hofstreifen bis 1,3 m vor der Platanenschule löst die Innenkamera aus. Der Schulbau wird bei jeder Sektormeldung erneut erzeugt, die Klassenmöbel wechseln mit der Entfernung der aktiven Kamera ihre Kollision. Ziel sind durchgehend betretbare Innenräume mit gleichbleibender Einrichtung und freier Sicht.

1. Mindestens 50 Einzelinstanzen in der 102 einsparen, gleiche Maße, Materialien und Anordnung. Eingang und Kraftraum bei vier Wetter- und Lichtlagen vergleichen.
2. Alle 18 Wiederkehrproben der 102 einschließlich Strahlen, Kameratest und vergrößerten Magazinen weiterhin erfolgreich.
3. Identische Schule nach wiederholter Sektormeldung, genau eine direkte Instanz im Sektor.
4. Bei (11, 0, 0,9) vor dem Fenster Außenkamera, auf gleicher Höhe am Eingang Innenkamera. Außenarm 4,5 m, innen 1,47 m.
5. Tiefer im Schulhaus auf beiden Etagen Innenkamera, an der Außenwand und oberhalb der Dachgrenze kein falscher Wechsel.
6. Bei ruhender Figur im Klassenzimmer und über 90 m entfernter Kamera bleibt der Schultisch mit 0,74 m Höhe kollidierbar. In der Ferne bei Abwesenheit ruhen die Möbel.
7. Vom Hof über die Sektorgrenze durch den Eingang und vier Klassen, beide Treppenläufe und zurück unter 25 cm pro Schritt. Tür danach geschlossen und gesperrt.
8. Neue Proben im vollständigen Rauchtest. Bilder innen und außen bei Tag, Abend, Nacht und Regen. Erneute abwechselnde FPS-Messung mit dem unveränderten Ausgangsstand des Hauspakets.

Abnahme am 21.12.2026

- 1 bis 2. Die Spielfigur durchlief die 102 im fünften und sechsten Prüflauf mit 19/19 und 21/21 erfolgreichen Proben. 366 gleichartige, unbewegliche Teile werden als 44 Gruppen gezeichnet. Das sind 322 separate Netzinstanzen weniger, keine Aussage über die Zahl sichtbarer Objekte in einem konkreten Bild. Kollisionskörper, Flügel, Schrank und Tiere bleiben eigenständig. Am Kraftraum vor und nach der Bündelung je 22.600 Bildpunkte je Lichtlage geprüft. Mittlere absolute Abweichung je Farbkanal zwischen 0,227 und 0,261 von 255. Am Eingang fiel nachts ein großer Helligkeitsunterschied auf. Deshalb hat das Vordach eine eigene warme Leuchte erhalten. Sichtbar bei Nacht, tagsüber aus, eigener Test.
- 3 bis 5. Im langen Schullauf 37 erfolgreiche Proben einschließlich Aufnahmen. Nach zweiter Sektormeldung weiterhin exakt ein Schulhaus. Abfrage vor dem Fenster außen, am Tor innen, im Obergeschoss innen, über dem Dach außen. Federarm am Tor und beim Eintritt 1,47 m, nach Rückweg 4,50 m. Die Fensterprobe prüft die Bereichsgrenze direkt, der Kameratest im Lauf gilt dem Tor und dem Hof.
- 6. Abwesenheit schaltet die Einrichtung aus. Bei aktiver Figur in der Klasse und Kamerastand 94 m vor der Gebäudemitte ist die Tischplatte weiter auf 0,740002 m physisch vorhanden.
- 7. Vom Hof durch die Schiebetür in vier Klassen, die Leseecke, über das Zwischenpodest auf 1,711 m ins Obergeschoss auf 3,421 m, dann zurück. Über 5.874 Physikschritte maximal 6,82 cm je Schritt und 2,31 cm Abweichung bei der Rückkehr. Beide Schiebetüren geschlossen und gesperrt. 40 neue Aufnahmen, darunter feste Perspektiven bei Tag, Abend, Nacht und Regen.
- 8. Neue Messreihe am Spielstart beim Klinikum, gleiche Quelle für alt wie im ersten Vergleich. Je zwölf Sekundenwerte pro Lauf, abwechselnd alt 32,83, neu 43,25, alt 44,42, neu 45,83 FPS. Alt im Mittel 38,63 und neu 44,54 FPS. Erhebliche Streuung schon zwischen den alten Läufen bei unterschiedlicher Verkehrsszene und Dreieckszahl. Daraus lässt sich kein sicherer Gewinn ableiten. Neu 28–50 FPS, einer von 24 Werten unter 30. Das ist keine Messfahrt durch die Stadt. Stabile 60 FPS bleiben offen. Vollständiger verdeckter Rauchtest mit 190 erfolgreichen Prüfungen, Exit 0, ok=true, keine ERROR-Meldung, 47 FPS am Schluss. Unter anderem haus_kamera_haut, haus_serien, haus_vordach, schule_eindeutig, schule_hofkamera und schule_fernkamera bestanden.

Noch offen bleiben die gesonderte Rückkehr nach Klinik und Festnahme aus der Schule, die Ausgestaltung des Schultags und weitere Gebäude. Die Aufnahmen zeigen weiterhin starre Garderoben, wiederholte Bodenplatten, unbesetzte Klassen, fehlende Sitzanimationen und eine gleichmäßige Beleuchtung. Für den nächsten Durchgang die übrigen Schulzugänge auf durchgehende Wege prüfen, dann Kirchen und Klinikum. Die Kundenannahme bei Euromaster ist bereits begehbar.

## Rückkehr zur Schule und die Initiative „Ruhe jetzt!“ am 28.12.2026

Ausgangslage 7d5a793. Der bestehende Schullauf geht über beide Etagen. Rückkehr nach einer Versetzung aus den Klassen fehlt. Die Verkehrshupe reagiert bisher nur bei blockierten KI-Wagen. Ziel ist eine eigene satirische Nebenbegegnung mit direkter Rückmeldung wie in einer belebten offenen Spielwelt. Die Demonstration ist frei erfunden. Es werden keine Inhalte anderer Spiele übernommen.

Abnahme vor Änderungen
1. Klinik und Festnahme aus der Schule über echte Spielereignisse prüfen. Am Ziel Bodenkontakt, keine Fahndung, korrekte Kosten, Außenkamera.
2. Nach beiden Ereignissen normal durch den Hofeingang zurücklaufen. Beide Schiebetüren wieder offen, eine Schule, vier Räume.
3. Die neue Gruppe aus mindestens drei Erwachsenen blockiert weder den Hofweg noch die Tür. Die bestehende Schulprüfung bleibt grün.
4. Eine einzelne Eingabe H oder linker Stickdruck hupt einmal im Wagen. Wiederholungsereignisse, Kartenansicht und Pause starten keine Runde.
5. Die Kundgebung reagiert nur vor Ort bei niedrigem Tempo. Wegfahren und Aussteigen brechen ab, Entfernen lässt keine Gruppe zurück.
6. Drei unterschiedliche Aufrufe, passende Reaktionen auf Treffer und Fehler, erneuter Versuch nach Fehler und Zeitablauf.
7. Richtige Antwortfolge bringt einmalig eine Gutschrift. Kein doppelter Betrag bei Wiederholung. Andere Aufträge bleiben erhalten.
8. Echte Bilder vom Ort, Ablauf und der Pointe. Geräusche im Spiel, Test ausschließlich stumm und ohne Mausfang.
9. Neue Tests im Rauchtest. Keine parallelen Messläufe. Vorher und nachher --fpsmessung im Wechsel.

## Freie Hocke, Schleichen und Polizeitreffer am 28.12.2026

Ausgangslage 7d5a793. Spieler.deckungshaltung verkleinert die Kapsel nur automatisch in Deckung. Freies Schleichen gibt es nicht. Polizist.verletze besitzt bereits Lebenspunkte und einen Ausfallzustand. Die direkte Schussverbindung im Spiel und ihre Rückmeldung sind gesondert nachzuweisen. Ziel sind klar erkennbare Haltungen und Reaktionen wie bei GTA V, ohne Blutdarstellung.

Abnahme Bewegung vor Änderungen
1. Freies Ducken und Aufstehen per Taste, je ein Wechsel pro Druck. Kein Umschalten im Menü.
2. Gamepad erlaubt beide Haltungen, ohne Hupen, Zielen oder die Deckung zu blockieren.
3. Sichtbar gebeugte Knie und tieferer Oberkörper. Füße bleiben auf gleicher Bodenhöhe, Kapselhöhe höchstens 70 Prozent.
4. Schleichen in der Hocke mit höchstens 2 m/s, kein Sprint und keine normalen Laufgeräusche.
5. Zusätzlich leises langsames Gehen im Stehen. Nach Loslassen normales Tempo.
6. Unter 1,4 m hoher Öffnung durchlaufen, Aufstehen blockiert, im Freien wieder möglich.
7. Kamera und Zielhöhe folgen der Hocke, Blick und Waffe nach dem Aufstehen wieder oben.
8. Nach Versetzen, Fahrzeugwechsel oder Schwimmen keine klebende Duckhaltung. Niedrige Deckung weiterhin funktionsfähig.
9. Spielbilder, Bewegungs- und Rauchtest mit freier Hocke und Stehhindernis.
10. Mit 0 beim Erkunden die Hände frei machen. Erneute Waffenwahl hebt das Wegstecken auf.
11. Alle vier Figuren können sich ducken. Die Sichtprüfung der Streifenwagen richtet sich nach der Höhe der jeweiligen Figur.

Abnahme Streife vor Änderungen
1. Eine normale Spielwaffe trifft eine aktive Streife über die reguläre Schussabfrage.
2. Eine undurchsichtige Wand schützt die Figur vor dem Direkttreffer.
3. Ein schwacher Treffer senkt die Lebenspunkte, unterbricht einen Griff und beendet die Verfolgung noch nicht.
4. Sichtbare Trefferreaktion ohne Metallfunken und Blut an der Figur.
5. Wiederholte Treffer beenden bei null Punkten die Verfolgung dieser Figur.
6. Keine weitere Kollision, Festnahme oder Treffer an der ausgefallenen Figur.
7. Die Fahndung reagiert, weitere aktive Beamte bleiben handlungsfähig.
8. Nachweis durch eigenen verdeckten Test und dauerhafte Prüfung im Rauchtest.

## Schnellfeuerpistole und Zielfernrohr am 28.12.2026

Ausgangslage 7d5a793. Sieben Waffen mit festen Nummern, Präzisionsgewehr auf Platz 5 mit einem festen Bildwinkel von 13°. Kein eigener Platz für eine Schnellfeuerpistole, die Maschinenpistole ist eine andere Spielfigurenausrüstung. Ziel wie bei der Referenz sind unterscheidbare Modelle, schnelle Auswahl und ein verstellbares Visier. Prüfmotiv sind unbewohnte Spielobjekte.

Abnahme vor Änderungen
1. Alle bisherigen sieben Plätze, Besitzbits und Magazine bleiben erhalten. Platz 8 erhält ein eigenes Modell und Magazin.
2. Kauf im Laden über das Spielkonto. Bereits gekaufte Waffen werden kein zweites Mal berechnet.
3. Taste 8, Gamepad-Wechsel und Waffenrad erlauben Auswahl und zeigen richtigen Namen und Füllstand.
4. Eine gehaltene Eingabe erzeugt mehrere Schüsse in einer Sekunde. Loslassen beendet die Serie.
5. Leeres Magazin löst Nachladen aus, währenddessen keine Schüsse, anschließend wieder voller Vorrat.
6. Taste 5 behält das Präzisionsgewehr. Im Fernrohr drei deutlich unterschiedliche Bildwinkel per Mausrad oder Pad, Normalstellung 13°.
7. Keine Hinweise mitten im Absehen. Beim Loslassen wieder freie Sicht und normales Blickfeld. Kein Zoomwechsel im Wagen.
8. Geräteeingaben im Spiel mit Testkonto und ohne Mausfang. Eigene Bildnachweise und Rauchprüfung. Keine Änderung der Geometrie, Helligkeit oder Auflösung der Spielwelt.

### Belege vom 28.12.2026

* Die Schulprüfung schulWieder bestand 34 von 34 Proben. Nach Klinik und Festnahme öffneten sich beide Türen. Beide Wege führten zu Fuß in den Klassenraum. Größter Schritt 6,52 cm. Die Hauptprüfung kontrolliert weiter beide Etagen.
* ru2 bestand zwei komplette Durchgänge mit H und Stickdruck. Drei Figuren, Tastenwiederholung und Menü ignoriert, falsche Antwort und Fristüberschreitung mit Neustart, 73 € beim ersten Gewinn und unverändert 73 € nach der Wiederholung. Wegfahren, Aussteigen und Entladen geprüft. Bilder ruVorFlieder, ru2Strasse, ru2Einspruch und ru2Preis.
* schleichweg.gd (duck3) bestand 37 von 37 Proben. Geduckt 1,30 m/s, leise 1,60 m/s, normal 4,50 m/s. Tobi 1,17 m, Kamera 0,975 m. In 1,399 m Durchgangshöhe stehend gestoppt, geduckt 3,14 m gegangen, Aufstehen darunter gesperrt. Kein Höhenversatz am Fußpunkt. Die Kontrolle lief auch mit Susn, Bini und Basti, über Strg, Alt und L3, mit Menü, Versetzen und freigegebenem Mauszeiger. Bilder duck3Stand und duck3Hocke jeweils tags, abends, nachts und im Regen.
* streife.gd (streife2) bestand 12 von 12 Proben. Wand schützt. Lebenspunkte 100, 48, 0. Griff unterbrochen, Ausfallschritt, Fahndungspunkte 9 auf 13, zweite Figur bleibt aktiv. Kein weiterer Zugriff, keine Restkollision. Der erste Bildlauf hatte beim Schließen einen Prozessfehler. Nach dem Warten auf die laufenden Sektoranfragen Exit 0.
* sportstand.gd (sport1) bestand 35 von 35 Proben. Kauf für 540 und 950 €, Doppelkauf gesperrt. 8 Radbilder, Platz 8 per Taste, Steuerkreuz und Rad. 8 Schüsse in der ersten kurzen Serie, anschließend 20 bis zum automatischen Nachladen, volle 20 nach Ladeende. Sichtwinkel mit Maus und Gamepad 23°, 13°, 7°, Rückkehr auf 70°. Kein Hinweis im Zentrum. Bilder sport1Rad, sport1Normal, sport1Nah und sport1Weit.
* Rauchtest ruAbnahme1 mit 215 bestandenen Prüfungen, Exit 0, ok=true, ohne ERROR, Schlusswert 38 FPS. Die Sichtprüfung der Streifenwagen unterscheidet den Stand und die Hocke an einer 1,32-m-Mauer.
* --fpsmessung vor Erweiterung des Rads, zwölf Werte pro Lauf. 7fdc5e4 alt 25,67 / Zwischenstand 43,83 / alt 42,25 / Zwischenstand 39,50 FPS. Die Streuung ist zu hoch für eine Aussage über Leistungsgewinn. 60 FPS bleiben offen.
* Drei Prüfrunden. Zuerst fehlten Typen bei zwei Eingaben und eine sofortige Menüsperre. Dann waren Modellhöhe und Teststart ohne geladene Figurenwahl zu korrigieren. Schließlich Sichtprüfung, Griffunterbrechung und bestehende Hinweise mit dem erweiterten Rad und Zoom geprüft. Gegenüber dem Vergleich bleiben das kantige Streifenmodell, der einfache Wechsel in die Hocke, fehlende Fußanpassung an Stufen, eingeschränkte Reaktionen der Gruppe und zu geringe Bildrate. Fahrzeugwechsel, Schwimmen und alle Hanglagen wurden in Kombination mit der neuen Hocke noch nicht einzeln abgenommen. Die umfassende Abnahme bleibt offen.

## Herunterfallende Hülsen am 28.12.2026

Ausgangslage 7d5a793 und aktuelle Zwischenfassung. Waffe.feuern erzeugt Licht, Treffer und Ton, keine ausgeworfenen Hülsen. Ziel ist eine kurz sichtbare Reaktion auf die Eingabe mit räumlichem Klang und überschaubarem Aufwand wie in einer dichten offenen Spielwelt.

Abnahme vor Änderungen
1. Pro ausgelöstem Spielschuss genau eine Hülse bei Pistole, MP, Schnellfeuerpistole, Schrotflinte, Karabiner und Präzisionsgewehr.
2. Keine Hülse bei blockiertem Schuss oder Rakete. Beim Revolver fällt die vorhandene Zahl erst beim Nachladen heraus.
3. Der Ursprung folgt der Waffe und bleibt in der Hocke unten. Seitlicher Schwung und Rotation sichtbar, Schwerkraft ergibt einen fallenden Bogen.
4. Unterschiedliche Größen und Materialfarben, dunkle Öffnung und metallischer Rand. Spielbilder im Flug und am Boden.
5. Bodenprüfung gegen echte Geometrie, auch am Hang. Mindestens ein Abpraller auf hartem Boden, danach ruhige Endlage ohne Spielerkollision.
6. Kurzes räumliches Geräusch, gedämpftes Auftreffen auf Gras, kein Klingeln auf Wasser.
7. Begrenzter Vorrat, automatischer Abbau alter Hülsen und keine Physikarbeit nach dem Aufräumen. Serienfeuer mit Testkonto prüfen.
8. Neue Rauchprüfungen, getrennte Messungen, kein Mausfang.

## Volle Startausrüstung am 28.12.2026

Ausgangslage e9f4666. Konto._leer setzt nur das erste Besitzbit. Die restlichen Plätze sind bis zum Kauf gesperrt. Abweichend vom Kauf im bisherigen Spiel ist jetzt die sofortige freie Auswahl gewünscht.

Abnahme vor Änderungen
1. Alle acht Plätze direkt nach dem Start, auch im freien Spiel und mit Testkonto.
2. Bestehende Spielstände erhalten die fehlenden Plätze ohne Abzug und ohne Verlust anderer Daten.
3. Volle Magazine für alle acht Plätze beim Start, einschließlich MP und Schrotflinte.
4. Über 1–8 und das Rad wählbar. Kein grauer Platz im Startbild des Rads.
5. Die Figur kann mit 0 die Waffe wieder wegstecken.
6. Im Laden darf ein bereits freier Platz kein Geld kosten.
7. Bisherige Kaufprüfungen zusätzlich mit einem explizit leeren Testinventar weiter ausführen.
8. Stummes Bild des Rads mit allen acht Plätzen, ohne vorherigen Kauf, fehlerfreier Rauchtest.

## Ladenüberfälle im Spiel am 28.12.2026

Ausgangslage e9f4666. Innenräume 1, 4 und 5 haben jeweils eine Ladentheke. Im Markt kann man per E Lebensmittel kaufen. Im Waffen- und Modegeschäft öffnet sich die Warenauswahl. Ein spielbarer Kassenüberfall mit Fahndung fehlt. Ziel ist eine kurze optionale Spielaktion mit erkennbaren Konsequenzen.

Abnahme vor Änderungen
1. Alle drei Spielgeschäfte haben eine Kassenaktion, keine Aktion in Kirche, Schule, Wohnung, Werkstatt oder im Fahrzeug.
2. Am Eingang passiert nichts. Nur bei der Kasse startet ein neuer Druck auf B oder die obere Gamepad-Taste.
3. Zwei Sekunden halten. Fortschritt und Kassenschublade reagieren, Loslassen oder Weggehen bricht vorzeitig ohne Auszahlung ab.
4. Normale Einkäufe bleiben möglich. Während des Überfalls und der Sperrzeit keine parallelen Käufe. Der Ausgang bleibt frei.
5. Jeder Erfolg bringt einmal Spielgeld. Halten, sofortiger zweiter Versuch und Wiedereintritt bringen keine zweite Gutschrift.
6. Ein Alarm erhöht die Fahndung auf mindestens zwei Sterne. Eine höhere Fahndung bleibt bestehen.
7. Verschiedene Kassen haben getrennte Sperrzeiten. Nach der Sperrzeit ist die Kasse nutzbar. Keine Zeit läuft bei Pause.
8. Wechsel in Klinik oder Inspektion beendet laufende Aktionen. Rückkehr ohne offene Schublade und ohne alte Eingabe.
9. Bildprobe im Spiel, Prüfungen in der Rauchprobe, bei inaktiver Szene keine laufenden Physikabfragen.

## Spielcode BINI am 28.12.2026

Ausgangslage e9f4666 mit Kassenänderung. Konto.gutschrift speichert Spielgeld, es gibt keine Erkennung getippter Codes. N schaltet in Wetter._unhandled_input den Regen, B gehört zur neuen Kasse. Ziel ist eine direkte Eingabe im laufenden Spiel wie bei klassischen Spielcodes, mit eigener Rückmeldung und ohne Menüwechsel.

Abnahme vor Änderungen
1. Die vier Buchstaben B I N I lösen sofort ohne Eingabetaste genau +10.000.000 € aus. Vorhandenes Guthaben bleibt erhalten.
2. Groß- und Kleinschreibung sind gleichwertig. Ein zweites vollständiges Wort gibt genau eine weitere Gutschrift.
3. Loslassen, Tastenwiederholung, Tippfehler und abgebrochene Folgen geben kein Geld. Ein neues B erlaubt sofortigen Neustart.
4. Tasteneingabe im Spiel zu Fuß und im Fahrzeug. Eingaben aus Pause, Karte, Waffenrad und Zwischenszenen zählen nicht.
5. N in BINI ändert das Wetter nicht. Das einzelne N schaltet Regen weiterhin um.
6. Kurzes B an der Kasse löst keinen Überfall aus. Halten bleibt möglich.
7. Kontostand mit Tausenderpunkten und Bestätigung im Spielbild. Reguläres Speichern mit Kontoprüfung.
8. Testkonto, freier Mauszeiger, Rauchtest mit expliziter Prüfung der Gutschrift, keine dauernden Abfragen ohne Eingabe.

## Nahkampf mit freien Händen am 28.12.2026

Ausgangslage e9f4666. Die Schläge in nahkampf.gd richten sich über C und die rechte Gamepad-Taste an Passanten und Streifen. Spieler._ziele_und_feuere positioniert im selben Bild weiter die Waffe in der Hand. Ziel ist eine eindeutige sichtbare Aktion je Eingabe.

Abnahme vor Änderungen
1. C startet zu Fuß die vorhandene Animation. Bei einem Gegenüber erkennt auch die rechte Gamepad-Taste das Ziel.
2. Beide Hände bleiben während der Schlagfolge frei.
3. Schießen während des Schlags kostet keine Munition und erzeugt keine Hülse.
4. Eine gezogene Waffe ist nach dem Schlag wieder sichtbar. Weggesteckte bleiben verborgen.
5. Kein Wechsel in die Fernrohransicht während eines Schlags.
6. Dieselbe Regel beim Abbruch oder Wechsel der Ausrüstung. Schwimmen behält Vorrang.
7. Ein tatsächlicher Kontakt im Spiel senkt die Punkte des Gegenübers. Ein Schlag ins Leere trifft niemanden.
8. Testkonto mit freiem Mauszeiger und eigene Prüfung im Rauchtest. Keine neue dauerhafte Physik.


### Prüfung am 28.12.2026

* sport2 bestand 48 von 48 Proben. Kontostand 0 €, acht Plätze mit Munition vor dem ersten Kauf. Besitzmaske eines alten Standes von 513 auf 767, fremde Bits erhalten. Test mit begrenztem Inventar prüft die Kaufregeln weiter. Bilder sport1Rad und sport2Rad.
* huelse3 bestand 23 von 23 Proben. Präzisionsgewehr auf der Weststraße, Drehung, vier Kontakte und drei Klangereignisse, stabile Endlage, höherer und tieferer Auswurfpunkt. Die fünf weiteren Modelle warfen je eine Hülse aus. Beim Revolver erst zwei Hülsen beim Nachladen. 48 Teile maximal, dann Abbau bis null. Beim zweiten Lauf bestand die Zeitprüfung des Revolvers nicht, weil der Test mit einem anderen Rundungsweg als die Spieluhr arbeitete. Nach einheitlicher Berechnung stimmten beide. Bilder huelse3Flug und huelse3Boden.
* laden2 bestand 43 von 43 Proben. In der ersten Runde war das Modegeschäft am Pflaster unerreichbar. Türhöhe von 0,50 auf 8,76 m angepasst. Abbruch, Kauf, Tastatur, Gamepad-Ereignisse, drei getrennte Auszahlungen (220, 145, 95 €), höhere Fahndung, Pause und Sperre, Rückkehr und Festnahme geprüft. Bilder laden2Kasse1, laden2Kasse4, laden2Kasse5 und laden2Alarm.
* bini3 bestand 27 von 27 Proben. BINI ergab 10.000.000 €, im Wagen 20.000.000 €, an der Kasse 30.000.000 € ohne Überfall. N allein schaltet den Regen. BINI tut es nicht. Der erste Lauf öffnete das Rad noch während der Kartenbelegung. Der Test wartet jetzt auf den Wechsel und prüft das tatsächlich offene Rad. Kein Bonus in Pause, Karte, Rad, Film, nach Zeitablauf oder bei Tippfehler. Bei drei eingespielten Treffern an Tobi 72, 44 und 16 Lebenspunkte, dann 100 im Klinikum und 500 € Behandlung. Tastatur und simuliertes Pad lösten Nahkampf aus, erste Kontaktprobe 100 auf 91, keine gleichzeitige Schussabgabe. Hände beim Wechsel und nach dem Wegstecken leer. Kein Treffer ohne Gegenüber.
* Ein Zwischenstand enthielt in der gemeinsam geladenen Rauchprüfung den Variablennamen frei doppelt. Nach Korrektur startet der direkte Windows-Aufruf wieder. Lokaler Start mit Testkonto lud 37 Sektoren in 17,297 s und meldete Figur und Auto am Klinikum.
* Grenzen der Prüfung. Die Kassenräume werden weiterhin separat geladen. Keine gespeicherte Kassensperre über den Neustart. Keine eigene sichtbare Verwundung der Spielfigur durch Schusstreffer. Geräusche nur über Auslösung geprüft, keine Hörprobe. Kein physisches Gamepad, keine vollständige Prüfung aller Hänge, Gras- und Wasserflächen oder aller Übergänge. Die umfassende Abnahme bleibt offen.
* huRauch1 am 28.12.2026 mit 241 bestandenen LALABERG_PRUEFUNG-Zeilen, Exit 0, ok=true, kein ERROR. Schlusswert 24 FPS. BINI im getrennten Testspielstand gespeichert und wieder abgebucht.
* --fpsmessung im Wechsel e9f4666 17,58 und neu 32,00 FPS (je 12 Messpunkte). Ein weiterer Alt-Lauf überschnitt sich mit einer fremden Messung, auch die Wiederholung (23,83) mit einem fremden Rauchtest. Während des manuellen Spiels keine weitere Vergleichsmessung. Damit keine Leistungsfreigabe. Das Wegstecken der Waffe im Nahkampf wurde nach der ersten Messung nicht separat gemessen.

## Kartenprüfung und gemeinsame Spielrunde

Ausgangslage am 28.12.2026 auf e9f4666. Das Projekt lädt szenen/welt.tscn, öffnet figurenwahl.gd und verwaltet Konto, Gamepad und Waffenrad als Autoloads. Karte und Figurenauswahl arbeiten auch während der Pause. Es gibt bisher keinen gemeinsamen Start und Rückweg für Minispiele. Vor einem Platzbau müssen Koordinaten und Trägerflächen geprüft sein. Vergleichsziel ist eine kurze spielbare Sportpartie in der laufenden Stadt. Eigene Regeln und Gestaltung.

Abnahme vor Änderungen
1. Fundamente, geparkte Wagen und Fahrverkehr getrennt untersuchen. Lage, Trägerfläche, Kennung, Höhe und Ursache dokumentieren. Beweis vor Korrektur. Sichtprüfung an Brücke, Gefälle und in mehreren Abschnitten.
2. Keine Dublette eines vorhandenen Platzes. Belegte Platzkoordinaten, beide Körbe und Zugangsfläche ermitteln.
3. Der Einstieg aus der Figurenwahl und der Aufruf vor Ort nutzen dieselbe Auswahl, Regelanzeige und Partie.
4. Eine Runde läuft bei angehaltener Welt. Keine zweite Welt, kein Durchreichen von Tasten, keine bleibende Änderung an Figur, Auto, Mission, Konto und Kamera.
5. Ausstieg, Abbruch, Pause, Neustart, Highscore und Rückkehr zur richtigen Oberfläche prüfen, auch bei erneutem Aufruf. Fehlende Profildaten tolerieren.
6. Tastatur und zugewiesene Geräte getrennt prüfen. Trennung eines Pads pausiert. Wiederverbinden darf keine fremde Figur bewegen. Einzelheiten in Minispielgeraete.md.
7. Zwei Körbe mit einmaliger Durchquerung von oben, Ring, Brett, Abprall, Ballwechsel, Regel für Aus, kontrollierte Ballverluste und sichtbarer Spielstand.
8. Wurf halten und loslassen, Timing, Druck, Abstand und Bewegung prüfen. Lauf, Ballführung und Abwehr sichtbar. Kein Sprung der KI zur Spielfigur.
9. Einzelpartie gegen KI auf drei Stufen bis 11, Sieg, Niederlage, Rückkehr und erneuter Beginn. Anschließend erst den lokalen Wettbewerb und den 2-gegen-2-Koop abnehmen.
10. Erste Phase vor weiteren Minispielen belegen. Eigene Leistungsmessung, Maus frei, Testkonto, verdeckte Bilder und Rauchtest.

Reihenfolge der weiteren Abnahme nach den Platzspielen
* Spielhalle und vier eigenständige Automaten mit Rückkehr und lokalen Bestenlisten.
* Sechs eigene Spielscheine, virtuelle Ziehung mit kostenloser Teilnahme und genau einmaliger, neustartfester Buchung.
* Baumarkt, zwei Burgerlokale, Orange Octopus und interaktive Küche.
* Alle genannten Punkte bis zu Messungen und Spieltests offen. Kein echtes Geld.

## 6 Straßen, Teil A: Innenstadt nach Fotos (Claude, 28.12.2026)

Maßstab waren Fotos vom Hauptplatz, der Ludwig- und Bergstraße und dem Schmalzturm (Wikimedia Commons, nur angesehen,
nichts übernommen).

- **Anstriche:** Creme, Ocker, Blassgrün, Lachs, Graublau, Altrosa, Weiß, Hellgrau, selten Ziegelrot, Flieder, Oliv.
  `Tools/farbschluessel.py` verteilt sie flächengerecht; vorher fielen sechs Grundfarben auf dasselbe Grün.
- **Entfallen:** gemaltes Quadermauerwerk, Bretterverschalung an Wohnhäusern (22 % auf 3 %), Felssockel der Vorstadt,
  Schmutzfahnen an gepflegten Häusern.
- **Materialkarten** (`Tools/baue_innenstadttexturen.py`, 2048 px auf 2,4 bis 3 m): Kornputz, Segmentbogen, Granitreihen.
- **Dächer und Schmalzturm:** Orangebraun statt Karminrot; Turm aus Kalktuff mit Ziegelpartien.
- **Bildrate** (abwechselnd, zwei fremde Godot-Läufe liefen mit, beim letzten alten Lauf keiner):
  neu 30, alt 32, neu 34, alt 29 Bilder/s im Median. Kein messbarer Verlust.

**Offen:** Verkehrs- und Straßennamensschilder, Gullys, Kanaldeckel,
Papierkörbe, Verteilerkästen, Kisten, Kabel; die Hindernisprüfung über 20 Straßenzüge.

## Hauptplatz und Altstadt – erste Begehung geprüft
Vor dem Umbau lag der Modekauf auf einem grünen Marker und der Kassenraum über der Welt. Ziel ist ein erkennbarer Laden am Platz und ungestörter Blick entlang verschiedener Fassaden.
1. Am früheren Modepunkt weder Leuchtsäule noch kaufbares Freiluftangebot.
2. Sichtbar beschrifteter Zugang vom öffentlichen Weg ohne Tastendruck.
3. Durchgang in beide Richtungen mit laufender Figur ohne Versetzen.
4. Keine Kaufaktion durch die Außenwand oder vor dem Laden.
5. An der Kasse kaufen und rauben, einmal abrechnen, Rückkehr zur Straße.
6. Andere Läden und laufende Aufträge behalten ihre Bedienung.
7. Keine Durchdringung des Schaufensters oder der Rückwand auf Höhe der Spielfigur.
8. Sichtschutz gegen Wanddurchdringung im Kameratest an den Altstadtfassaden.
9. Putz, Fenstereinfassungen, Schaufenster und Materialwechsel bei identischem Blick prüfen.
10. Vorher und nachher tagsüber, abends, bei Regen und nachts untersuchen. Leistung separat und ohne Parallelmessung ausweisen.

## Streetball – Bildprüfung
Im ersten Duell verdeckt die Krone rechts ein Drittel des Bildes. Die Registrierprobe erkennt keinen von vier Trikotaufdrucken. Ball und Abwehr verlieren bei tiefen Pässen den Angriffskorb, weil die Kamera nach dem Vorzeichen der Ballposition wechselt.
1. Jeder Spielkörper erhält das farbige, nummerierte Mannschaftstrikot.
2. Vier echte Skelette über 3600 Bilder. Keine ungültige Transformation, Maßfehler unter 0,002.
3. Abweichung der Ober- und Unterarmlänge vom Ruhezustand unter 1 mm.
4. Greifabstand Handgelenk zu Ballmitte im kontrollierten Wurfansatz ab 0,2 s höchstens 36 cm.
5. Dasselbe beim oberen Dribbelkontakt höchstens 32 cm.
6. Sicht auf Köpfe, Füße, Ball und Angriffskorb auch bei Freiflug und Pass in beiden Richtungen.
7. Keine stehen gebliebene Stadtfigur mitten auf dem Platz. Sichtbarkeit bei Rückkehr wie zuvor.
8. Markierung des Zugangs auf Karte M und Miniatur, Anwahl landet am Tor.
9. Die 51 bisherigen Ablaufprüfungen einschließlich beider Rückkehrwege bestehen weiterhin.

### Ergebnis der Bildprüfung am 28.12.2026

Der frühere Test `pose1` zeigte nach 500 Schritten eine Abweichung der Knochenskalierung von 0,28813 und nach 1.500 Schritten eine Längenabweichung am Arm von 88,24 mm. Beim globalen Setzen der Pose wurden Skalierungsfehler der Eltern an die Kinder weitergegeben. Der nächste Animationsschritt ersetzte nur die Drehung. Jetzt setzen Brust, Arme und Hände ausschließlich normierte lokale Drehungen. Ein eigener Test prüft die vier Modelle über 3.600 Schritte bei 60 Hz. Das ist eine Simulationszeit von einer Minute und keine Bildratenmessung.

| Kriterium | Beleg |
|---|---|
| 1 | `stoffe1` erkannte 0 von 4 Trikots. `stoffe3` erkennt 4 von 4 nach Wechsel zum tatsächlich sichtbaren Material. |
| 2 | `pose4` meldet keine ungültige Transformation. Größter Maßfehler an den Armen 0,0000012461, an der Kugel 0,0000004381. |
| 3 | Größte Längenabweichung eines Armsegments 0,00021 mm. |
| 4 | Bei 490 Wurfproben betrug der größte Abstand vom näheren Handgelenk zur Ballmitte 30,48 cm. |
| 5 | Im oberen Dribbelkontakt höchstens 28,39 cm. Eine exakte Berührung jedes Fingers ist damit nicht belegt. |
| 6 | 0 Bildausschnittfehler für Ball, Angriffskorb, Fußpunkt und Kopfhöhe aller vier Figuren über 3.600 Schritte. Zusätzlich echte Bilder in `feld5` bei Tag, Abend, Nacht und Regen geprüft. |
| 7 | `Figur_ausgeblendet` und `Figur_wieder_da` in `feld5` bestanden. |
| 8 | `Ziel_am_Tor` und `Foto_Karte` bestanden. Die große Karte und die Miniatur verwenden denselben Zugang. |
| 9 | `feld5` meldet 60 von 60 Prüfungen, einschließlich der Rückkehr zur Figurenauswahl und ins laufende Spiel. Konto, Figur, Ort, Lebenspunkte, Magazin, Kamerainstanz, Anzeige und Zeit blieben erhalten. |

**Prüfrunden**

1. In `feld1` verdeckte eine Krone das rechte Drittel. Nach dem Wechsel zur anderen Längsseite zeigte `feld2` noch Grashalme im Belag und flimmernde Zaunmaschen. Die Spielfläche schließt Bewuchs aus und die Maschen werden nach Pixelgröße gefiltert.
2. Trikots fehlten, Arme verzogen sich mit der Zeit und die Ballnähte flimmerten. Nach Korrektur des Materials, der Gelenke und der Kugeloberfläche liefen die Einzelprüfungen durch. `feld3` deckte ein zu frühes Laden vor dem Spielkonto auf.
3. `feld4` bestand 59 von 60 Prüfungen. Bei einem Block schwenkte der Blick zum anderen Korb. Erst tatsächlicher Ballbesitz ändert nun die Angriffsrichtung. Die Wiederholung `feld5` enthält den geblockten Wurf und einen Pass. Der Rauchtest prüft zusätzlich 600 Schritte mit beiden Figuren am echten Platz.

Die Spielbilder stammen aus verdeckten Testläufen mit stummem Ton und freier Maus. 46 von 46 simulierten Geräteprüfungen bestanden. Eine Partie mit zwei echten Controllern und eine Hörprüfung stehen aus. Die Griffstellung der zweiten Hand, der Übergang vom Sprung in die Landung und die individuelle Reaktion der Finger erreichen den angestrebten Detailgrad noch nicht.

### Begleitende Wege und Stadt

- `mode2` bestand 54 von 54 Prüfungen. Die Figur ging 5,60 m bis in den Laden und 5,83 m zurück. Der größte Schritt maß 7,56 cm. Am Hauptplatz entfällt die grüne Kaufmarke. [Modehaus](Modehaus.md)
- Die [Altstadtkamera](Altstadtkamera.md) lag beim Drehen zuvor an 33 von 33 Fronten hinter der Wand. In `altkamera2` und `altkamera3` lagen 0 von 33 hinter der Wand und 0 von 66 geprüften Ecken in der Wand. Alle 33 Körperkollisionen blieben erhalten. Die vollständige Wetterserie für jede Ladenfront ist offen.
- `anfahrten2` prüfte neun Fahrten an vier Orten, darunter acht Autos und ein Rad. `klinik1` meldete 12 von 12 Prüfungen der Leiter, 4,37 s Aufstieg und maximal 3,23 cm je Schritt. [Anfahrten](Startverkehr.md) und [Dachleiter](Dachleiter.md)
- `bahn2` meldete 42 von 42 Prüfungen der fiktiven Sonderfahrt über 7.922,5 m. Der Test beschleunigte die Fahrzeit. [Fuchstalbahn](Fuchstalbahn.md)
- 90 Sektoren untersucht, 355 Laufzeitproben in `boden2`, bei 220 geprüften Rädern geparkter Fahrzeuge höchstens 6,08 cm Abstand. Das Zweirad Park/1035 wurde ausgerichtet. Die erhöhten Fahrbahnen an der Augsburger Straße bleiben ein offener Befund der Linien 13, 26 und 62. [Bodenkontakt](Bodenkontakt.md)

### Gemeinsame Prüfung nach dem Einbinden der Innenstadt

Die drei neuen Innenstadttexturen von `77cad1c` wurden lokal importiert. Das geänderte Stadtmaterial machte das Verzeichnis der Bodenpakete ungültig. Im ersten Durchlauf `sportRauch1` lud das Spiel deshalb 0 Boden- und 0 Wandpakete. `Tools/backe_bodenpakete.gd` erstellte alle 30 Paare und das Wandverzeichnis erneut. Der entpackte Vergleich aller 61 Dateien war nach Abzug der erzeugten Knotenkennungen und lokalen Namen identisch. Nur das Quellenverzeichnis musste übernommen werden. Der zweite Durchlauf auf Grundlage von `777cf8d` meldete 30 Boden- und 30 Wandpakete.

`sportRauch1` deckte außerdem auf, dass der Wandschutz die Nahgrenze auf 50 cm zurückstellte, obwohl die Platanenschule 7,5 cm verlangt. Der Schutz verwendet jetzt die vom jeweiligen Raum vorgegebene Grenze. Die Armlänge der Kamera blieb am Tor und im Gebäude bei 1,47 m. Beide unveränderten Schulprüfungen bestanden im erneuten Lauf.

`Tools/foto_versteckt.ps1 -Rauchtest -Sekunden 250` ergab im Lauf `sportRauch2` mit Godot 4.7.2 auf dem Testdesktop `exit=0`, `ok=true`, 254 bestandene Prüfungen, kein `ERROR` und kein `ok=false`. Darin bestanden 54 Regelprüfungen, 46 Eingabeprüfungen und 600 zusätzliche Schritte zur Stabilität von Ball und Armen. Drei Warnungen zur Szenenzuordnung von Rumpf, Rotor und Heckrotor des Hubschraubers bleiben bestehen. Die 43 FPS am Testende sind eine Momentaufnahme.

### Leistung

Erste Vergleichsreihe vor Übernahme der neuen Innenstadtmaterialien gegen `5212057`. Je zwölf Werte aus `--fpsmessung`. Mittelwerte im Wechsel 20,67 / 25,17 / 22,58 / 21,25 FPS. Eigene Läufe nacheinander. In der zweiten Hälfte liefen weitere Godot-Prozesse auf dem Rechner. Der Vergleich eignet sich deshalb nur zur Orientierung.

Zweite Reihe nach dem Einbinden der neuen Materialien, mit identischen Stadt- und Importdaten und getrennten Programmständen. Messung der offenen Welt auf dem Testdesktop mit `--fpsmessung`, jeweils 12 Sekundenwerte. Die ältere Version von `777cf8d` lud 0 vorbereitete Pakete, die neue 30 je Art. Die Tests messen das gesamte Paket einschließlich des neuen Verkehrs und der Kamera. Die Bildrate während einer Basketballpartie wurde nicht separat gemessen.

| Lauf | Mittel in FPS | Median in FPS | Minimum bis Maximum in FPS |
|---|---:|---:|---:|
| SpielAlt1 | 29,00 | 27,5 | 24 bis 34 |
| SpielNeu1 | 21,42 | 21,5 | 13 bis 31 |
| SpielAlt2 | 29,17 | 29,5 | 21 bis 39 |
| SpielNeu2 | 35,33 | 35,0 | 33 bis 38 |

Alle vier eigenen Prozesse liefen nacheinander. Vor jedem Start wurde auf das Ende laufender Godot-Prozesse gewartet. Fremde Prozesse starteten zwischendurch erneut. Über je 24 Messwerte sank das arithmetische Mittel von 29,08 auf 28,38 FPS. Der Median stieg von 28,5 auf 32,0 FPS. Die Streuung ist größer als der Unterschied. Weder Leistungsneutralität noch stabile 30 oder 60 FPS sind nachgewiesen. Die Leistung bleibt offen.

Die erneute integrierte Platzprüfung `feld6` nach dem Einbinden der Stadtmaterialien bestand alle 60 Prüfungen und lieferte 18 Bilder. Der letzte Wurf blieb diesmal frei. Zusammen mit dem geblockten Wurf aus `feld5` sind beide Abläufe dokumentiert.

Nach der Korrektur der Nahgrenze erreichte der Lauf `altkamera4` 34 Fassaden. Die Figur stieß an allen 34 an. Keine Wand zwischen Kamera und Figur, kein seitlicher Durchtritt und keine angeschnittene Bildecke. Bei der Rückkehr aus dem Schulgebäude stellte die Kamera den vorgesehenen Abstand von 4,50 m wieder her.

## Klinikum vom Vorplatz bis zur Anmeldung – 28.12.2026

Ausgang auf 5919a60. Am Portal (Klinikum.EINGANG, Drehung 0,322 rad) sperren ein Quader aus dunklem Glas von 7,2 × 2,9 × 2,8 m und eine durchgehende Fensterscheibe die Sicht. Die Sektordaten enthalten hier zusätzlich Schuppen- und Wandflächen. Es fehlt eine durchgehende spielbare Rezeption. Ziel ist ein ohne Ladewechsel zugänglicher öffentlicher Raum wie bei begehbaren Geschäften in GTA V. Der Innenausbau bleibt eine Spielinterpretation am vermessenen Eingang.

Abnahme vor Änderungen
1. Standort und Drehrichtung der bestehenden Fassade, Obergeschoss, Schriftzug und Dachleiter bleiben erhalten. Vorher und nachher dieselben Blickachsen.
2. Nur die tatsächlich verdeckenden Dreiecke am Eingang entfernen. Kollisions- und Sichtmodell zusammen prüfen, keine Öffnung zum leeren Gebäudekörper.
3. Zwei selbsttätige Türflügel öffnen bei Annäherung von beiden Seiten, lichte Breite mindestens 2,2 m. Kein Schließen auf der Figur.
4. Vom Vorplatz bis vor den Empfang und zurück zu Fuß ohne E, Sprung, Ortswechsel oder Versetzen, zehn Durchgänge, kein Positionsschritt über 15 cm bei 60 Physikschritten je Sekunde.
5. Mindestens 1,5 m breiter Hauptweg, feste seitliche Scheiben, Rückwand und Tresen, kein Durchlaufen oder Feststecken. Bestehende Außenwege bleiben benutzbar.
6. Erkennbare Anmeldung mit Personal, Warteplätzen, Orientierungsschildern, beleuchtetem Inneren und lesbarem Ausgang. Rückblick zum Vorplatz bei Tag, Abend, Nacht und Regen.
7. Nahgrenze innen unter 10 cm, nach Verlassen 50 cm bei freier Sicht. Kamera folgt bei der Rückkehr ohne Sprung.
8. Nach erneuter Sektormeldung weiterhin genau ein Empfang. Keine Änderung von Kontostand, Fahndung, Lebenspunkten oder gewählter Figur durch den Besuch.
9. Bestehende Dachleiter, Streetball und Außenbetrieb bleiben verfügbar. Neue Klinikeingangsprüfung im vollständigen Rauchtest. Keine Fehler oder fehlgeschlagenen Prüfungen im Protokoll.
10. Bildrate verdeckt ohne Ton und Mausfang im Wechsel mit 5919a60 vergleichen. Laufende Prüfungen nicht überlagern und Einschränkungen festhalten.

### Ergebnis des Wegtests am Klinikum

Belege aus `klinVor` (18/18, 16 Fotos) und `klin5` (159/159, 18 Fotos). Der Test lief in Godot 4.7.2 mit Vulkan, Testkonto, freier Maus und stumm auf dem getrennten Desktop. Er setzt die Figur einmal auf den Vorplatz und benutzt anschließend nur die Bewegungsaktionen. Wiederholung und Tasten stehen in [Godot/README.md](../Godot/README.md).

1. Unverändertes Portal bei (−1613,6 / 28,73 / 122,0) und Drehung 0,322 rad. Feste Ansichten aus vier Richtungen mit identischen Koordinaten vor und nach dem Umbau. Die Bilder zeigen auch den Altbestand hinter der früheren dunklen Front.
2. Die 16 Eckpunkte des eingeschlossenen Anbaus in S_N4_P0 gehören zu sechs Dach- und 16 Wanddreiecken. Aus der Kollision entfallen dieselben 22 von 31.663 Dreiecken. Die bestehende höhere Rückwand und die beiden Galerien bleiben erhalten. Die neu berechneten 30 Bodenpakete und Wanddaten ergaben 61 gleiche Inhalte nach Bereinigung von laufenden Namen und Kennungen. Das Verzeichnis wurde aktualisiert. Der Eingang liegt außerhalb dieser Pakete.
3. Zwei bewegliche Kollisionskörper. In allen 20 Durchgängen mindestens 2,48 m Öffnung. Die Figur blieb 96 Physikschritte, also 1,6 Sekunden, in der Schwelle stehen. Die freie Breite blieb dabei erhalten. Beide Flügel schlossen nach jeder Passage wieder vollständig.
4. Zehn Hin- und Rückwege in 3.094 gemessenen Bewegungsschritten bei 60 Hz. Größter Schritt 7,63 cm, größte seitliche Abweichung 6,23 mm. Kein Versetzen, Sprung, Raumwechsel oder Tastendruck zum Öffnen.
5. Die 288 Bodenstrahlen entlang dreier Gehlinien trafen lückenlos. Größter Höhenunterschied zwischen Nachbarproben 1,42 cm. Die Strahlen auf Seitenscheiben, Seitenwände, Personal, Rückwand und Tresen trafen. Der Weg zum Tresen war auf vier Höhen über mindestens 1,50 m Breite frei.
6. Anmeldung, Schild zum Ausgang, Empfangskraft, Wartesitze, Leuchten und Kollisionen geladen. Der sitzende Gast hat sein Becken auf 54,8 cm über dem fertigen Boden. Tag, Abend, Nacht und Regen aus den Blickrichtungen Vorplatz, Portal, Anmeldung und Ausgang. Zusätzlich Aufnahmen der tatsächlichen Spielkamera an der Schwelle und am Empfang.
7. Kameragrenze an der Anmeldung 7,5 cm, zurück auf dem Platz 50 cm. In 1.967 gerenderten Bildern keine Wand zwischen Figur und Kamera. Die größte Änderung zwischen Bildern betrug 36,02 cm hinein und 35,10 cm zurück. Im Physikschritt höchstens 23,04 cm.
8. Nach erneuter Sektormeldung weiterhin dieselbe einzelne Halle. Geld, Fahndung, Leben, Kleidung, Figur, Szeneninstanz, Kamera und Besuchszustand stimmten am Ende mit dem Ausgangszustand überein.
9. Der verdeckte Rauchtest über `Tools/foto_versteckt.ps1 -Rauchtest -Sekunden 250` bestand in `klinikRauch` alle 261 Prüfungen mit `exit=0`, `ok=true`, ohne ERROR und ohne Fehlprobe. Sieben neue Prüfungen am Eingang, die Dachleiter, Streetball und die Schulübergänge sind grün. Die drei bekannten Warnungen am Hubschraubermodell bleiben. Die 47 FPS am Ende sind ein Einzelwert.
10. Ergebnisse der vier Läufe im Abschnitt „Messung zur Klinik“.

**Korrekturen anhand der Bilder und Laufdaten**

- `klin1` zeigte die zu tief im Stuhl sitzende Figur, einen grellen Lichtfleck unter dem Vordach und einen harten 3,03-m-Wechsel des Kameraabstands. Die Sitzhöhe folgt jetzt nach jeder Animation dem Becken. Lichtquellen und Abstandsübergang sind versetzt. Der erste Wandstrahl begann in der Empfangskraft und die ersten Bodenstrahlen im geschlossenen Türblatt. Die Personalprobe bleibt erhalten. Die Wand wird zusätzlich über und neben der Person gemessen, der Boden bei offener Tür.
- `klin2` zeigte trotz ruhigem Bild noch 1,47 m Sprung am Federarm zwischen Physikschritten. Der geführte Abstand wird am Portal nur einmal geglättet. Hindernisse und Höchstgeschwindigkeit bleiben wirksam. Die Empfangskraft stand im Bild genau hinter dem Kopf des Spielers und steht nun seitlich am Tresen. `klin3` bestand 57/57 Einzelprüfungen.
- Im ersten Dauertest `klin4` erreichte die Figur alle 20 Ziele. Bei sechs Querungen standen Gesprächspartner im Zugang und die Kamera wich abrupt aus. Die Begegnung findet nun zwischen Tür und Handlauf neben dem Mittelgang statt. Die Rollstuhlgruppe startet auf der anderen Seite der Rampe. Ein gerichtetes Licht unter dem Vordach verbessert die Sicht bei Nacht. Der Wiederholungslauf `klin5` hatte keinen Fehlversuch.

Die Lage folgt der vorhandenen Außenfassade. Die Rezeption ist frei gestaltet. Die Stationen sind noch nicht zugänglich. Die Empfangskraft bietet keine Behandlung an. Einige Personen bleiben im Gegenlicht des Vorplatzes dunkel, die Tür reagiert auf die Spielfigur und der Abholvorgang des Krankentransports hat hier keine eigene vollständige Wiederholungsprüfung erhalten.

### Messung zur Klinik

Je zwölf Sekundenwerte über den eingebauten Modus `--fpsmessung` im Wechsel, ohne gleichzeitige eigene Spieltests. Der Ausgangsstand war 5919a60 mit denselben lokalen Importdaten. Die Messung gilt für den Vergleich am Spielstart in der offenen Stadt. Der Gehtest selbst läuft mit festem Zeitschritt und liefert keinen Leistungsnachweis.

| Lauf | Mittel in FPS | Median in FPS | Minimum bis Maximum in FPS |
|---|---:|---:|---:|
| EmpfangAlt1 | 33,67 | 34 | 29 bis 39 |
| EmpfangNeu1 | 42,33 | 42,5 | 37 bis 46 |
| EmpfangAlt2 | 42,42 | 42 | 41 bis 45 |
| EmpfangNeu2 | 42,67 | 42,5 | 40 bis 47 |

Über 24 Werte je Stand stieg das Mittel von 38,04 auf 42,50 FPS. Der erste alte Lauf war deutlich langsamer als der zweite. Im zweiten Paar ist der Unterschied mit 0,25 FPS gering. Es ist kein Einbruch im Messbereich erkennbar. Daraus folgt weder eine gesicherte allgemeine Beschleunigung noch eine stadtweite Freigabe für 60 FPS.

Der öffentliche Weg vom Vorplatz zur Anmeldung ist damit geprüft. Als nächster Zugang ist die Katharinenschule offen. In `katharinenschule.gd` baut `_eingang` am Hof noch eine durchgehende Metallplatte mit drei Glasflächen. Der Kirchenzugang mit Turm und die Werkstatthalle von Euromaster sind ebenfalls noch offen.

## Katharinenschule vom Hof zum Lernraum – 28.12.2026

Ausgang auf 3ed554d. Der Altbau an der Waldheimer Straße in S_N2_P2 hat in `katharinenschule.gd` vor der amtlichen Außenwand ein geschlossenes Metallbrett und drei dunkle Glasquader. `innenraeume.gd` kennt bislang nur die Platanenschule. Ziel wie bei durchgehenden Spielorten in GTA V ist ein zu Fuß betretbarer Flügel mit Bezug zum Hof. Die Ausstattung und der Grundriss hinter dem vermessenen Portal sind ein eigener Entwurf für das Spiel.

Abnahme vor Änderungen
1. Gleiche Blickwinkel vom Hof vor und nach dem Einbau. Dachgauben, Uhr, Stützen, Ziegeldach und Sportplatz bleiben erhalten.
2. Tatsächlicher Wanddurchgang im sichtbaren und festen Stadtmodell, mindestens 1,80 m lichte Breite, beide Seiten und Sturz geschlossen. Nur die betroffene Fassadenfläche ändern.
3. Zwei selbsttätige Türflügel von innen und außen, offen bei mindestens 1,5 s Stillstand auf der Schwelle, nach dem Verlassen wieder geschlossen.
4. Vom Hof durch das Foyer in einen eingerichteten Lernraum und zurück ohne E, Sprung, Orts- oder Figurenwechsel. Zehn Rundgänge, höchstens 15 cm je Physikschritt, Rückkehr innerhalb 25 cm.
5. Mindestens 1,5 m freie Gehbreite auf dem Hauptweg, Boden ohne Lücken oder Sprungkante, feste Seitenscheiben, Wände und Mobiliar.
6. Eigene Gestaltung des Altbaus mit erkennbarer Schulnutzung, mindestens zwölf Arbeitsplätzen, Tafel, Garderobe, Wegweisung und beleuchtetem Innenraum.
7. Begleitkamera bleibt frei, Nahgrenze unter 10 cm im Gebäude und 50 cm zurück auf dem Hof. Wetter bleibt außen. Prüfung bei Tag, Abend, Nacht und Regen, auch aus der Spielkamera.
8. Nach erneuter Sektormeldung weiterhin genau ein Zugang. Geld, Leben, Kleidung und Fahndung beim Verlassen unverändert.
9. Neue Proben im vollständigen verdeckten Rauchtest, ohne ERROR oder negative Einzelprobe. Alle bisherigen Prüfungen erhalten.
10. Bildrate bei identischen Einstellungen im Wechsel alt, neu, alt, neu ohne parallele Spieltests messen. Einschränkungen offen angeben.

Zusatzprüfung direkt vor der Katharinenschule. Die erste Vergleichsreihe ergab 47,63 FPS alt und 44,92 FPS neu. Vor der Abnahme die Zeichenlast des Altbaus verringern, ohne die sichtbare Ausstattung zu reduzieren. Nochmals alt, neu, alt, neu am selben Hofpunkt messen. Die 56 Scheiben an den vier Gauben, zwölf Stundenmarken, sechs Leuchten, die Sicht durch die Türen und alle Bewegungsprüfungen müssen bleiben.

### Befunde und Nachprüfung am Schulhof

- Vorher war selbst der obere Teil der Tür unter dem Vordach kaum sichtbar. In der früheren Öffnung lag der Sockel 33,2 cm über dem neuen Boden. Beim Herangehen traf man erst Gras, dann eine undurchsichtige Scheibe und dahinter die massive Wand. Weite und nahe Ansichten des alten Standes in `WaldVor` (26/26, 24 Bilder).
- In den ersten beiden Läufen verhinderten zwei mehrdeutige Typangaben den Aufbau. Nach der ersten Korrektur zeigten die Bilder bereits die fehlende Klasse, Grashalme im Foyer, einen hellen Fußbodenstreifen außen und den abgeschnittenen Ausgangsschriftzug. Rechenwerte explizit typisiert, Platte an die Türbreite angepasst, Bewuchs ausgespart und Schild höher gesetzt.
- `Wald3` bestand 68/68 Proben. Im seitlichen Bild stand trotzdem eine Birke zwischen den Tischen. Der Hofbord war bis zu 12,37 cm hoch und die dunklen Querstreifen auf dem Ziegeldach zu kräftig. Das Dach bekam feinere Fugen, der Zugang eine gepflasterte Querung mit beidseitigen Rampen. Der Generator für Wohnhöfe spart jetzt den Altbau aus.
- `Wald4` bestand 191/191 Proben. Die Birke blieb im Bild. Sie stammt aus der separaten Kronenliste der Stadt. Beide Bäume aus dem Gebäude stehen nun auf dem Grünstreifen am Sportplatz. Die Prüfung kontrolliert zusätzlich die tatsächlichen Stammkollisionen im Raum und an den beiden neuen Standorten.

- `Wald5` bestand 193/193 Proben. Im seitlichen Bild verlief eine Leuchte durch einen Holzbalken. Die Leuchten sind jetzt unter den drei Trägern montiert und beziehen ihre Lage vom selben Grundriss wie die Wandlampen.

- `Wald6` bestätigte die sechs Leuchten unter den Balken bei 194/194 Einzelproben. Die Bildratenmessung direkt am Hof zeigte dennoch eine Mehrlast. Die 56 Gaubenfenster und zwölf Stundenstriche verwenden jetzt je ein gemeinsames Netz. Die festen Innenwände und die Decke verdecken den dahinterliegenden Teil der Stadt. Im überdachten Zimmer werden die Einrichtungsgegenstände nicht mehr in die Schattenberechnung für die Sonne einbezogen. Wände, Dach und die Flügel bleiben Schattenwerfer.

Endlauf `Wald7` in Godot 4.7.2 mit Vulkan, Testkonto, getrennter Desktop, freie Maus und stumm. 196/196 Proben, 33 Spielbilder.

1. Unveränderter Uhrmittelpunkt, vier Gaubendächer und zwei Körbe im Sektor geprüft. Das Vordach und seine zwei Stützen sind auf den um 1,22 m höheren Bezugspunkt des fertigen Bodens gesetzt.
2. Fünf der alten Dreiecke wurden lokal geteilt. Die Sicht- und Kollisionsdaten übernehmen dieselben 21 Restdreiecke. Öffnung im Rohbau 5,68 × 3,16 m. Beide festen Seitenteile, Bestand links und rechts, Sturz und die Wand zur Klasse per Strahl geprüft. Nach zwei vollständigen Backläufen nur S_N2_P2, Wandpaket und Quellenverzeichnis ersetzt.
3. Kleinste gemessene Türöffnung 2,40 m, bei allen 20 Durchgängen freie Strahlen bei ±0,90 m. 96 Physikschritte Stillstand im Sensorbereich, danach 20/20 geschlossene Türen an den Zielen.
4. Zehn Hin- und Rückwege mit normalen Bewegungsaktionen, höchstens 7,65 cm pro Schritt und 10,19 cm Abweichung vom Start. Kein Sprung, keine Aktionstaste und kein Versetzen nach dem Aufstellen im Hof.
5. Bei 537 Bodenproben keine Lücke, höchste Differenz 3,12 cm am Anschluss zur Hofseite. Foyer und Klasse eben. Drei freie Linien in 1,50 m Breite bei vier Höhen. Vorder- und Seitenkante des ersten Tisches, Garderobenschrank und Raumgrenzen fest.
6. Zwölf Tische mit zwölf Stühlen, Tafel zum Lech, Aushänge, Garderobe, Wegweiser und vier Lichtquellen geprüft. Keine Stammkollision im Raum, beide versetzten Bäume außen wiedergefunden.
7. Nahgrenze 7,5 cm innen und 50 cm draußen. In 2757 Bildern kein Hindernis zwischen Figur und Kamera. Größter Bildschritt beim Hineingehen 33,26 cm, beim Hinausgehen 33,31 cm. Zwei Regenschutzbereiche, Bildvergleich bei Tag, Abend, Nacht und Regen. Der Zeitschritt ist für diese Prüfung fest eingestellt.
8. Nach erneuter Sektormeldung weiterhin genau derselbe Flur. Keine Änderung an Figur, Welt, Kamera, Kleidung, Leben, Fahndung, Geld und Besuchszustand am Ende der Rundgänge.
9. `Tools/foto_versteckt.ps1 -Rauchtest -Sekunden 250` bestand in `WaldRauch2` 269/269 Prüfungen, darunter acht neue zur Katharinenschule. Rückgabewert 0, `ok=true`, kein ERROR. Drei ältere Warnungen am Rettungshubschrauber bleiben. Direkt nach der Rückversetzung im letzten Rauchtest wurden 33 FPS gemeldet. Die folgenden Vergleichsreihen messen jeweils nach dem Vorlauf.
10. Vergleichswerte am Stadtstart und am Schulhof folgen unten.

### Bildrate am Stadtstart vor der letzten Optimierung

Je zwölf Sekundenwerte nach 25 Sekunden Vorlauf mit `--fpsmessung`, Vulkan, gleiche Importdaten und 30 geladene Boden- und Wandpakete. Nacheinander auf dem getrennten Desktop. Ausgangsstand 3ed554d. Zwischen den neuen Läufen wurde die Montage der sechs Leuchten im weit entfernten Klassenzimmer korrigiert.

| Lauf | Mittel in FPS | Median in FPS | Minimum bis Maximum in FPS |
|---|---:|---:|---:|
| HofAlt1 | 38,75 | 39,50 | 33 bis 43 |
| HofNeu1 | 41,00 | 41,00 | 37 bis 45 |
| HofAlt2 | 41,08 | 42,00 | 33 bis 44 |
| HofNeu2 | 42,00 | 43,00 | 38 bis 44 |

Über beide Paare im Mittel 39,92 FPS vorher und 41,50 FPS nachher. In diesem Abschnitt ist kein Einbruch erkennbar. Aus der Stichprobe ergibt sich keine gesicherte Beschleunigung. Die Messung gilt für den Spielstart am Klinikum. Die Bildrate im Klassenzimmer und stabile 60 FPS in der ganzen Stadt sind damit nicht nachgewiesen.

### Bildrate auf dem Schulhof

Zusatzmessung am Standort der Spielfigur, 8,20 m vor dem Eingang. Die Kamera blickt zum Schulhaus (Drehung −1,309, Neigung −0,07). 14 Uhr, trocken, kein erzwungener Zeitschritt. Der Messmodus läuft unverändert über `--fpsmessung`. Der Standort wurde mit einem separaten Testskript in beiden Ständen gleich eingestellt und vor dem ersten Messwert protokolliert.

| Lauf | Mittel in FPS | Median in FPS | Minimum bis Maximum in FPS |
|---|---:|---:|---:|
| AltbauAlt1 | 51,67 | 51,00 | 47 bis 57 |
| AltbauNeu1 | 50,17 | 50,00 | 48 bis 54 |
| AltbauAlt2 | 49,75 | 50,00 | 47 bis 51 |
| AltbauNeu2 | 52,92 | 53,00 | 48 bis 58 |

24 Werte je Stand, im Mittel 50,71 FPS vorher und 51,54 FPS nachher. In beiden Messpaaren wurden dieselben Pakete und Importdaten verwendet. Das erste Paar fiel um 1,50 FPS und das zweite stieg um 3,17 FPS. Die Streuung der Einzelwerte liegt bei 2,18 und 2,62 FPS. Im Mittel sank die Zahl der Zeichenaufrufe von 688 auf 680 und die Zahl der Dreiecke von 1,359 Mio. auf 1,347 Mio. Damit ist am Hof kein durchgehender Nachteil erkennbar. Die 60-FPS-Grenze bleibt offen. Der Wegtest prüft Bewegung und Sicht unabhängig davon mit fester Schrittweite.

Der Weg vom Hof bis zur Tafel und zurück ist abgenommen. Die Lernwerkstatt ist ein Spielentwurf. Die geschlossenen Obergeschosse, das fehlende Tageslicht durch Außenfenster im Lernraum und der fehlende Unterrichtsbetrieb bleiben Einschränkungen. Der nächste nahtlose Zugang ist Mariä Himmelfahrt. In `innenraeume.gd` führen dort noch Aktionstasten zum getrennten Kirchenraum und zum Turm. Die Werkstatthalle von Euromaster ist weiterhin nicht begehbar.

### Teil B: Fototexturen und Schmalzturm (Claude, 29.12.2026)

Vorlage: ein YouTube-Rundgang (City to Horizon) und Fotos auf Wikimedia Commons, beides nur angesehen.

- **Acht Aufnahmen von Poly Haven (CC0, https://polyhaven.com/license):** `leafy_grass`, `withered_grass`, `forest_leaves_02`,
  `ganges_river_pebbles`, `gravel_floor_02`, `bark_brown_02`, `pine_bark`, `roof_09`. Aufbereitung mit
  `Tools/baue_cc0texturen.py`; die 2K-Originale liegen nicht im Repo. `clean_asphalt` wurde geladen, aber nicht gebraucht.
- **Wo:** Wiesen, Hänge, Kies, Baumrinde und Falzziegeldächer. Zwei gedrehte Lagen verdecken die Kachel.
- **Schmalzturm:** Traufe auf 43,2 statt 35 m, Uhr, buntes Winkeldach, Glockenlaterne, Spitzhelm (`schmalzturm.gd`).
- **Lech:** graugrün statt türkis; Wasserbausteine als gebrochener Fels.
- **Bildrate** (abwechselnd, keine fremden Godot-Läufe), Median: neu 34, 44, 43; alt 45, 45, 41. Der erste neue Lauf
  fiel ab, vermutlich durch die frische Shader-Übersetzung. Danach kein messbarer Unterschied.
- **Rauchtest:** erst `hocke_sichtschutz` ok=false, im zweiten Lauf mit demselben Stand alles ok. Die Prüfung schwankt;
  Ursache nicht untersucht.

### Teil C: Hauptplatz und Alte Bergstraße (Claude, 29.12.2026)

- **Bergstraße:** Reihenpflaster, Rinne, Granitbord und Klinkergehwege. `Tools/baue_gassenkarte.py` leitet die Lage aus
  den Hausfluchten ab, gezeichnet wird in `innenstadtbelag.gdshaderinc`. Der Boden bleibt eben.
- **Hauptplatz:** größere Platten, gestreifte Kante, Kiesel und Granitstufe am Brunnen, Rinne vor der Westzeile.
- **Ausstattung** (`innenstadt.gd`): Poller, Steinkugeln, Geranienkübel, Parkstelen, Radbügel, Fahnen, Seilleuchten,
  Kletterrosen, Holzkästen, Gras am Hausfuß.
- **`pruefung/strassen.gd`:** 303 Stellen auf den Fahrbahnen, 0 Hindernisse, 0 schwebende Teile.
- **Rauchtest:** 398 Prüfungen bestanden, kein Skriptfehler, sowohl für 801deb5d als auch mit der neuen Figurenvergabe.
- **Figurenvergabe** (`passant.gd`): Sind alle 30 Figuren vergeben, tritt die fernste ihren Platz ab. `pruefung/figuren.gd`
  zählt an sechs Orten Silhouetten bis 20 m: vorher 2, jetzt 0. Zwischen 20 und 55 m können weiter welche stehen.
- **Bildrate:** Ausstattung im selben Lauf wechselnd ein und aus (`--fpsmessung --fpswechsel --fpsort=35,-21,-8,-22`):
  GPU 49,2 gegen 51,0 ms, Bild 77,4 gegen 79,8 ms. Kein messbarer Aufwand. Der neue Belag ist darin nicht erfasst.
  Einzelläufe schwankten unter fremder Last zwischen 6 und 28 Bildern je Sekunde und taugen nicht zum Vergleich.
- **`hocke_sichtschutz`** fiel einmal durch. Die Prüfung wartet jetzt auf freie Sicht und nennt das Hindernis im Log
  (`HOCKE verdeckt durch`). Vermutet werden Passanten auf dem Gehweg, belegt ist es noch nicht.

### Teil D: Straßendetails und Sichtfelder (Claude, 31.12.2026)

- **Straßendetails** (`strassendetail.gd`): Mülltonnen, Säcke, Kisten, Kartons und Verteilerkästen an den Hauswänden,
  Becher, Dosen, Papier und Laub am Bordstein. Kleine Teile lassen sich umwerfen.
- **Prüfung** (`pruefung/strassendetail.gd`, im Rauchtest): kein Teil auf der Fahrbahn, keines ohne Boden, keines näher als
  0,8 m an einer Tür. Der erste Lauf fand 33 Teile vor Türen. Die Teile warten jetzt auf `fassaden_fertig` und `laeden_fertig`.
- **Fehlende Teile am Sektorrand:** Godot misst die Sichtweite bis zur Mitte des Netzes. Bei Netzen über einen ganzen
  500-m-Sektor fehlten Türen, Gesimse, Zäune und Tonnen am Rand direkt vor der Spielfigur. `sichtfeld.gd` teilt sie in Felder.
- **Messwerkzeug:** `--fpsmessung --fpswechsel=Anfang1,Anfang2` schaltet Netze nach Namensanfang im selben Lauf an und aus
  und nennt Zeit und Zeichenaufrufe je Gruppe.
- **Rauchtest:** 446 Prüfungen bestanden, kein Skriptfehler. Im Lauf davor kam die Figur bei `steuerung_fuss_links` nicht vom
  Fleck. Die Ursache ist ungeklärt. Die Prüfung nennt bei einer Wiederholung das Hindernis.
- **Bildrate (offen):** Bei (−478, 470) je drei ungestörte Läufe: vorher 36,1, mit den neuen Teilen 34,5 Bilder je Sekunde,
  2.160 gegen 2.350 Zeichenaufrufe. Danach Rinnen und Fallrohre ohne eigenen Schatten und in Feldern von 250 m.
  Die Messung dieser Einsparung steht aus, weil andere Prüfungen den Rechner belegten. Vergleichsstand ist 5ddcf0a1.

### Teil E: Schilder, Gullys und Kanaldeckel (Claude, 31.12.2026)

- **Straßennamen** (`strassenschilder.gd`, `Tools/baue_strassenschilder.py`): 203 echte Namen aus OpenStreetMap an 240
  vorgesehenen Ecken, außerhalb der Altstadt am Pfosten, in der Altstadt an der Hauswand.
- **Verkehrszeichen:** Zeichen 205, 306, 267 und 357 an 164 vorgesehenen Stellen, aus dem Straßennetz abgeleitet. Der
  wirkliche Bestand ist nicht belegt.
- **Gullys und Deckel:** Gullys am Bordstein, Kanaldeckel in der Fahrbahn, je Feld von 45 m ein Netz.
- **Wo kein Platz ist, entfällt das Schild:** Fahrbahn, Türen, Fenster, Erker, Fallrohre und Ladengesimse bleiben frei.
- **Prüfung** (`pruefung/strassenschilder.gd`, im Rauchtest): Schilder neben der Fahrbahn, auf dem Boden, aus 6 m sichtbar,
  in Altstadtgassen nicht frei im Weg, Gullys und Deckel auf der Fahrbahn, Pfosten kippen beim Anfahren.
  Rauchtest: 454 Prüfungen bestanden, kein Skriptfehler.
- **Lücke im Straßennetz:** `netz.json` endet bei x = 94. Östlich davon (Neue Bergstraße, Bayertor, Schwaighof) fehlen
  deshalb Gullys und Kleinteile. Namen und Kreuzungen reichen auch dorthin.
- **Bildrate (offen):** Kosten der Schilder bisher nur unter Fremdlast gemessen und damit nicht verwertbar.

### Teil F: Freileitungen (Claude, 31.12.2026)

- **Holzmasten mit vier Drähten** (`freileitung.gd`, `Tools/baue_freileitungen.py`): 6 Strecken mit 44 Masten am Stadtrand,
  jeweils an einer echten Straße. Der Verlauf der Leitungen ist angenommen, nicht belegt. In der Stadt liegen Kabel im Boden.
- **Platzwahl:** höchstens 8 % Dachfläche in der Umgebung, kein Baum, kein Haus und keine Fahrbahn im Weg. Dächer, Fahrbahnen
  und Bäume kommen aus den Sektordateien des Spiels. Die LoD2-Liste kennt nicht alle Häuser, deshalb standen die ersten
  Strecken zwischen Bürobauten. Nach `konvertiere_sektoren.py` erneut ausführen.
- **Ferne Drähte** bleiben einen Bildpunkt breit und werden durchsichtig, damit sie nicht flimmern (`leitung.gdshader`).
- **Prüfung** (`pruefung/freileitung.gd`, im Rauchtest): Strecke im Westen vollständig, auch über die Sektorgrenze, Drähte an
  beiden Enden fest, mindestens 4,5 m über Boden und Straße, kein Mast auf der Fahrbahn.
- **Rauchtest:** 458 Prüfungen bestanden, kein Skriptfehler. Im Lauf davor blieb das Testauto bei `steuerung_auto_vor` nach dem
  Lenken fast stehen. Die Ursache ist ungeklärt, neue Teile stehen dort im Umkreis von 160 m keine. Die Prüfung nennt bei
  einer Wiederholung das Hindernis.
- **Bildrate (offen):** Für Schilder und Leitungen fehlt eine ungestörte Messung.
- **Aufgefallen:** kantige Büsche alter Bauart bei (−2050, 30), schwarze Bordsteinkante an den Feldwegen bei (−600, 1650).

### Teil G: Straßennetz im Osten (Claude, 31.12.2026)

- **Netz ergänzt** (`Tools/netz_osten.py`, `strecke/netz_osten.json`, `strassennetz.gd`): 18,7 km Straße mit 1.845 Knoten, von der
  Neuen und Alten Bergstraße über Hofgraben und Bayertor bis Schwaighof. Alle neuen Knoten sind vom Hauptplatz aus erreichbar
  und zurück. Laternen, Bäume, Gullys, Deckel, Kleinteile und Streifen nutzen dasselbe Netz.
- **Farbdosen** bleiben an ihren Plätzen: Sie werden nur aus den alten Knoten gewählt.
- **Neue Bergstraße frei:** Der Hangwegsteg lag mit Geländer quer auf der Fahrbahn. Jetzt Straßenbelag ohne Geländer.
  `pruefung/bruecken.gd` verlangt dort freien Durchgang.
- **Absturz beim Beenden:** Eine Flussbett-Berechnung lief weiter, während das Spiel abbaute. Fotolauf vorher 7 Abstürze in
  8 Läufen, nach der Änderung in `kamerafuehrung.gd` keiner in 2.
- **Bauteilauskunft:** `--foto --wasist "--ansicht=…"` nennt alle Bauteile am Zielpunkt einer Aufnahme.
- **Fehlt im Gelände:** der Einschnitt der Neuen Bergstraße. Sie steigt bei (140, 300) auf 26 m Länge um bis zu 46 %, statt
  gleichmäßig um etwa 7 %. Mit dem Einschnitt kann auch der Steg wieder darüberführen. Höhendaten liegen nicht im Projekt.
- **Bildrate** bei (302, −255), abwechselnd gemessen: neu 54 und 56, alt 53 Bilder/s. Ein alter Lauf mit 20 zählt nicht, die Grafikkarte
  war dabei anderweitig belegt (34 statt 14 ms). Kein messbarer Verlust.

### Teil H: Asphalt am Hang, Hallen und Stadtmauer (Claude, 31.12.2026)

- **Asphalt:** Der Pflasterkreis der Altstadt erfasste auch Neue Bergstraße, Hofgraben, Epfenhauser, Malteser- und Winklhoferstraße.
  Sie sind jetzt asphaltiert (`asphaltviertel` in `stadtoberflaeche.gdshaderinc`). Alte Bergstraße und Anger bleiben gepflastert.
- **Hallen** (`Tools/baue_hallendetail.py`, `strecke/hallendetail.json`, `hallendetail.gd`, `hallendetail.gdshader`): 1.806 Wände mit
  Betonsockel, Stützen, Dachkante, 203 Rolltoren, 141 Stahltüren und Fensterbändern. Gebäude und Höhen sind echt, die Lage der Tore nicht belegt.
- **Stadtmauer** (`stadtmauer.gdshaderinc`): Der 1,14 km lange Ring stand als Halle in Trapezblech da. Jetzt Ziegel, Tuff und Putzreste
  mit Rüstlöchern und Schießscharten, 14 Türme und eine Ziegelkrone. Schaufenster direkt hinter der Mauer entfallen.
- **Lichtbänder und Hallentore**, die der Export an die Stadtmauer gesetzt hatte, liegen jetzt unsichtbar im Mauerkern.

### Teil I: Unterbau für schwebende Häuser (Claude, 31.12.2026)

- **Befund:** An rund 115 Stellen hing die Hauswand über dem Gelände, am Hang bei (150, −360) bis 21,5 m. Das Gebäudemodell endet
  auf einer einheitlichen Höhe, das Gelände fällt darunter weg.
- **Lösung** (`Tools/baue_unterbau.py`, `strecke/unterbau.json`, `unterbau.gd`, `unterbau.gdshader`): 2.997 m Mauer aus Bruchstein mit
  Betonbalken, ab 7 m Höhe mit Strebepfeilern. Über Fahrbahnen endet sie 4,8 m darüber als Durchfahrt. Der Unterbau ist nicht belegt.
- **Bildrate** bei (110, −360), im selben Lauf im Wechsel ein- und ausgeblendet, weil fremde Tests den Rechner belegten: +0,3, −1,2 und −0,4 ms
  Grafikzeit. Die Leerkontrolle ohne Änderung schwankte um −0,1 bis −1,6 ms, zwei Einzelläufe ergaben +1,9 und −1,2 ms. Kein Verlust
  nachweisbar, Unterschiede unter etwa 1,5 ms erkennt diese Messung aber nicht. Asphalt und Mauershader sind darin nicht enthalten.
- **Bewusst offen:** 155 kurze Stücke (Erker, Vordächer) und 20 über Straßen ohne Platz für eine Durchfahrt.
- **Offen in Paket 6:** Abnutzung, Verkehrszeichen und fahrende Autos im Osten, Prüfung von 20 Straßenzügen.

## Besitz und Aufstieg (Claude, 29.12.2026)

Vergleich mit Vice City: Geld hatte bisher kaum einen Zweck. Jetzt gibt es sechs Objekte (`besitz.gd`, `strecke/besitz.json`).

| Objekt | Ort | Preis | Ertrag je Minute, voll ausgebaut |
|---|---|---|---|
| Wohnung am Hauptplatz | Südzeile Rosa | 2.500 € | – (Ausruhen, Startpunkt) |
| Eis & Espresso | Südzeile Ziegel | 3.000 € | 60 € |
| Backstube | Westzeile 06 | 4.000 € | 75 € |
| Kaffeerösterei | Hauptplatz 148 Nord | 4.500 € | 85 € |
| Paketdienst | Katharinenvorstadt, beim Halt des Lieferwagens | 7.000 € | 130 € |
| Taxizentrale | Bahnhof | 9.000 € | 170 € |

- **Bedienung:** Aufsteller vor dem Haus, E oder Steuerkreuz rechts kauft, startet Aufträge und leert die Kasse. Haussymbole
  auf Mini- und Vollkarte, gold zu kaufen, grün im Besitz. Während einer Fahndung gesperrt.
- **Aufträge:** drei je Geschäft, insgesamt 15, ausgeführt vom Drehbuch. Ertrag ab Kauf ein Viertel, je Auftrag ein Viertel mehr.
- **Wohnung:** heilt, füllt Magazine, stellt die Uhr 8 Stunden vor. Das nächste Spiel beginnt dort.
- **Prüfung** `pruefung/besitz.gd` (mit `--testkonto`): Kauf, Doppelkauf, zu wenig Geld, Kassengrenze, Speichern und Laden,
  alter Spielstand, drei Aufträge im Testmodus, Fristen gegen Entfernung, Fahndung, sechs Schilder mit Bodenkontakt und Platz
  für die Figur, Heimkehr, Ausruhen.
- **Festsitzende Streifen:** Im Rauchtest standen zwei Streifen 60 s in Sichtweite still, weil der Weg versperrt war. Jetzt
  steigt die Besatzung nach 5 s aus und nimmt zu Fuß fest, auch bei ein und zwei Sternen (`pruefung/streife_fest.gd`).
- **Offen:** Die Aufträge sind nur im Testmodus durchgelaufen, nicht von Hand gespielt. Keine Innenräume, keine Stimmen.
  Paketdienst und Taxizentrale haben am Haus noch kein passendes Ladenschild.


## Kartenabschluss und Schwimmbewegung – Abnahme vor dem Umbau

Nutzerpriorität vor dem Kirchenzugang. Im Stand c9d7b4f wartet die Figur am Abgrund auf die Rücksetzung unter −15 m. Das Auto prüft einen Bodenstrahl. `fuchstal.gd` kennt das Stadtrechteck und einzelne Landkacheln. `schwimmstil.gd` leitet Richtungen vom ersten Kind ab, verwendet die Systemzeit und setzt die Arme an beiden Kraulhälften unterschiedlich an. `spieler.gd` kippt das Modell um einen festen Punkt. Maßstab sind fließende vollständige Schwimmzüge, ein erkennbarer Wasserwiderstand und ein glaubhafter Landschaftsabschluss auch in der Distanz.

1. An allen vier Himmelsrichtungen und den äußeren Ecken bleibt der Stadtboden bis zum Umkehrpunkt unter den Füßen.
2. An der Südverbindung und jeder gemeinsamen Landkachel bleibt der Übergang passierbar. Der Flugplatz bleibt erreichbar.
3. Am Außenrand wird die Bewegung nach außen gebremst. Entlang des Rands und zurück bleibt sie steuerbar.
4. Anfahrt mit Fahrzeug und diagonaler Anlauf zu Fuß ohne Absturz oder Fernversetzung prüfen.
5. Mindestens zwei Außenränder in Bodennähe und aus erhöhter Perspektive vor und nach dem Ausbau fotografieren. Keinen sichtbaren Spalt am neuen Anschluss akzeptieren.
6. Beide Uferausstiege gelingen. Im Stand unter 0,1 m/s, Brust 1,95–2,15 m/s, Kraul 3,15–3,35 m/s. Waffe im Wasser gesperrt.
7. Mindestens zwei komplette Brust- und Kraulzyklen vermessen. Durchgehend endliche Gelenklagen, konstante Knochenlängen, kein Sprung am Zyklusende.
8. Sichtbarer Wechsel der Arme über Wasser beim Kraulen, gleichzeitiger Zug und Gleitphase bei Brust. Im Stand bleiben Mund und Nase über Wasser.
9. Stilwechsel, Stillstand, erneutes Eintauchen und Rückkehr an Land ohne stehen gebliebene Pose. Nah- und Fernaufnahmen bei Tag, Abend, Nacht und Regen prüfen.
10. Eigene Rauchprüfungen, Gesamtlauf mit ok=true ohne ERROR, abwechselnde FPS-Vergleiche mit demselben Testort und unveränderter Auflösung. Weitere Lücken getrennt nennen.

## Ausrollen nach dem Abspringen – Abnahme vor dem Umbau

Bei c9d7b4f trennt die Welt in `_aussteigen` den Fahrer. Das Fahrzeug schreibt danach eine feste Bremse von 9, lenkt zum Geradeauslauf und kehrt vor der Handbremssteuerung zurück. Der Vergleichsmaßstab ist ein herrenloses Fahrzeug, das mit Restschwung, Gefälle und Kollisionen reagiert.

1. Beim Verlassen mit 50 km/h bleibt nach einem Physiktakt mindestens 95 % des Tempos erhalten.
2. Auch bei weiterhin gedrücktem Gas liegt keine Antriebskraft an.
3. Das Tempo auf ebener Strecke fällt nach einer und nach drei Sekunden jeweils messbar.
4. Der Wagen kommt auf ebener Messfläche aus 50 km/h innerhalb von 65 m zum Stehen.
5. Nach dem Halt weniger als 10 cm Kriechen in zwei Sekunden, kein Zurückrollen.
6. Auch bei Rückwärtsfahrt bremsen und dabei die Fahrtrichtung erhalten.
7. Bergab längerer Auslauf als bergauf. In der Luft keine zusätzliche Bodenbremse.
8. Nach dem Wiedereinsteigen wieder lenken, Gas geben und bremsen können, ohne Restlenkung oder blockierende Handbremse.

## Bewaffnete Fußstreifen – Abnahme vor dem Umbau

Bei c9d7b4f verfolgen Beamte zu Fuß den Spieler und versuchen zuzugreifen. Sie tragen keine nutzbare Schusswaffe. Ziel sind erkennbare Eskalationsstufen und die Möglichkeit, in Deckung zu gehen.

1. Sichtbare Waffe an der Uniform oder Hand, in der Schusshaltung am Körper geführt.
2. Unterhalb von zwei Sternen bleibt es bei der Festnahme.
3. Bei Gefahr mindestens 0,5 s zum Reagieren vor dem ersten Schuss.
4. Ab zwei Sternen in Reichweite nachweislich Schüsse und sinkende Lebenspunkte bei freier Sicht.
5. Deckung durch eine Wand und ein geparktes Auto schützt den Spieler.
6. Trefferreaktion und ausgeschaltete Beamte unterbrechen das Feuer.
7. Keine selbstverstärkende Fahndung, kein Verbrauch von Spielermunition durch Polizeischüsse.
8. Aus nächster Nähe bleibt ein Zugriff möglich. Kein Beschuss nach Ende der Fahndung.

## Anprall an die Spielfigur – Abnahme vor dem Umbau

Bei c9d7b4f löst schon die Nähe im Umkreis von 3,2 m einen Anprall aus. Dieselbe Reaktion gilt für alle Geschwindigkeiten ab 12 km/h. Im Vergleich sollen Bewegungsrichtung, Stoßstärke und Landung nachvollziehbar sein.

1. Kein Treffer bei seitlicher Vorbeifahrt ohne Kontakt.
2. Wegfahrender Wagen oder ruhender Wagen verursacht keinen Schaden.
3. Langsamer Kontakt mit Körperreaktion und ohne hohen Flug.
4. Starkes Anfahren wirft die Figur messbar in Fahrtrichtung.
5. Höchstens eine Schadensmeldung pro durchgehendem Kontakt.
6. Bei freier Landefläche kommt die Figur wieder steuerbar auf dem Boden an.
7. Keine stehenbleibende Waffe am Aufprallort.
8. Streifenwagen behalten die bestehende Festnahmelogik. Kein Treffer durch einen Wagen auf einem anderen Stockwerk.
9. Ein KI-Wagen bremst vor einem rechtzeitig sichtbaren Fußgänger bis zum Stillstand. Bei einem späten Schritt in den Bremsweg löst derselbe Wagentyp mit aktiver Verkehrslogik einen Treffer aus.
10. Bei niedrigem Lebensstand ist der Wurf nach einem schweren Fahrzeugtreffer vor der einmaligen Rückkehr ins Klinikum sichtbar.

### Prüfprotokoll vom 29.12.2026 zur Spielfigur

Gemessen mit Godot 4.7.2 auf dem verdeckten Testdesktop ohne Ton und Mausfang. Die Aufnahmen zur Bestandsprüfung der Karte und der Schwimmbewegung stammen aus c9d7b4f. Die weiteren Vergleiche berücksichtigen die zwischenzeitliche Materialänderung b6d03f2. Die Spielprüfungen in `Godot/pruefung` laufen mit festem Zeitschritt, sie liefern keine Leistungswerte.

| Prüfrunde | Befund im Vergleich zur angestrebten Wirkung von GTA V | Nacharbeit |
|---|---|---|
| 1 | Grauer Abgrund hinter dem letzten Geländedreieck, abgeschnittener Lech, sichtbare Bäume ohne Boden | Gemeinsames Außenprofil, fortlaufendes Flussbett und gerichtetes Abbremsen. |
| 1 | Links und rechts vertauschte Arme, fast waagerechtes Schweben über dem Wasser und sprunghafte Posen | Gelenke des gewählten Körpers auslesen, geglättete Züge und eigene Körperlage je Stil. |
| 1 | Handbremse beim Aussteigen noch aktiv und keine klar erkennbare Reaktion bei geringem Anprall | Antrieb und Handbremse beim Aussteigen lösen. Bei geringem Tempo kurzer Ausfallschritt. |
| 2 | Regelmäßige dunkle Flecken in der Feldflur und Farbwechsel an der Naht | Unregelmäßige Bodenflecken, Fotomaterial der anschließenden Stadtwiese, Prüfung nach Behebung zweier Namenskonflikte im Shader. |
| 2 | Beim Schwimmen fehlte eine Spur, Füße lagen hoch und das Aufrichten am Ufer sprang | Lokale Wasserreaktion und gleitendes Aufrichten. |
| 2 | Beim ersten schweren Anprall trug die Motorhaube den Körper 37,1 m und der Spieler sprang zum Start zurück | Seitliches Abrutschen, nur vom verursachenden Fahrzeug lösen, Standfläche nahe der Landung suchen. |
| 3 | Bei echter Verkehrssteuerung konnte ein Auto im letzten Augenblick ohne Bremsweg stehen bleiben | Begrenzte Verzögerung bei Fußgängern. Der Mindestabstand zum Spielerauto, Ampeln und andere Verkehrshindernisse behalten Vorrang. |
| 3 | Ungeladene Gebäude hinter dem Beamten im Vergleichsfoto, auffällige Oberfläche der Pistole | Auf vollständige Umgebung warten, Sitz der Weste und Material der Pistole angepasst. |

**Schwimmen, Punkte 6–9.** `schwimmbild.gd` meldete vorher vier Fehler, nach beiden Korrekturen null. Bei Tobi ging die größte Gelenkbewegung je Prüfbild von 58,8 auf 22,8 cm bei Brust und von 42,7 auf 19,2 cm bei Kraul zurück. Die maximale Längenabweichung blieb unter 5,3 mm bei Tobi und 0,12 mm bei Bini. Je Figur zwei Brustzüge mit Gleitphase und sieben Armwechsel. Ruhetempo 0 m/s, Brust 2,06 m/s, Kraul 3,27 m/s. Atemhöhe im Stand 11,0 und 12,2 cm. Wechsel, Auftauchen, erneutes Eintauchen und Modellwechsel bestanden. Nah- und Fernaufnahmen bei vier Lichtlagen für Treten, Brust und Kraul. Die Wasserreaktion ist lokal, die Strömung bleibt unverändert.

**Ausrollen, Punkte 1–8.** `ausrollen.gd` auf der Messfahrbahn bei gehaltenem Gas und normalem Fahrerwechsel. Aus 50 km/h noch 13,886 m/s nach einem Takt, 11,93 nach einer Sekunde und 5,95 nach drei Sekunden. Antrieb 0. Stillstand nach 36,51 m in 4,93 s, 1,8 cm Drift in zwei Sekunden. Bei sechs Prozent Steigung 30,50 m, bergab 45,40 m, rückwärts aus 7 m/s 10,22 m. Nach Wiedereinstieg 4,24 m/s, nach Bremsen 2,33 m/s, Lenkwinkel 0. Im freien Fall blieben 13,88 m/s Vortrieb erhalten. Keine Prüfabweichung.

**Kartenrand, Punkte 1–5.** `kartenkante.gd` hat jeweils 32 Bilder geliefert. Die erste Erweiterung und die überarbeitete Fernlandschaft bestanden alle Bewegungsprüfungen. Süd, Ost und West zu Fuß sowie Nord schwimmend blieben mindestens 0,80 m vom Außenrand frei. Seitlich 5,29–7,09 m und rückwärts 3,79–9,30 m. Am Steuer 0,91 m Reserve und 6,70 m zurück. Zusätzliche mathematische Prüfungen an konvexen Ecken und offenen Anschlüssen im Rauchtest. Die Fernlandschaft ist Kulisse. Gerade Feldgrenzen und die geringe Dichte der fernen Baumgruppen fallen aus großer Höhe weiter auf. Die Einzelfahrten belegen keine vollständige Begehung der Außenkontur.

**Fußstreife, Punkte 1–8.** `polizeieinsatz.gd` hat bei beiden Durchläufen die 19 Prüfungen bestanden. Dieselbe Position vor dem Umbau ohne Treffer, danach von 100 auf 92 Lebenspunkte. Kein Treffer bei einem Stern, nach Fahndungsende, hinter der Mauer oder geduckt hinter dem geparkten Kleinwagen. Rückstoß, Waffe an der Hand, Hülse, unberührte Spielermunition, anfängliche Schonfrist, Unterbrechung und Zugriff geprüft. Abstand bei zwei Sternen nach 41 Takten 2,42 m. Der neue Beschuss betrifft den Spieler zu Fuß.

**Fahrzeugkontakt, Punkte 1–10.** `anprall.gd` meldete beim alten Stand fünf Abweichungen. Für die isolierte Kontaktmessung wird ein echter Verkehrswagen entlang einer festen Spur bewegt. Bei 2,8 m/s waren es 23,6 cm Ausfallschritt und unter 1 cm Höhe. Bei 16 m/s ein Treffer, 1,12 m Hub, 13,55 m maximale Vorwärtsbewegung und Wiederaufstehen bei 12,70 m vor dem Ausgangspunkt. Waffenanzeige und Weiterlaufen bestanden. Kein Schaden beim Vorbeifahren, im Stand, beim Entfernen, durch ein anderes Stockwerk und durch die Streife. Zusätzlich drei Fahrten mit aktiver Verkehrssteuerung bei 12 m/s. Früh sichtbar hielt der Wagen bei 3,56 m Mittendistanz. Beim späten Hineinlaufen ein Schaden, Kontakt bei 10,39 m/s, 10,58 m Bewegung in Fahrtrichtung. Bei fünf Lebenspunkten war der Wurf vor genau einer Rückkehr ins Krankenhaus sichtbar. Alle Prüfungen bestanden. Die Lage der Gliedmaßen folgt der vereinfachten Fahrzeughülle. Die Aufstehbewegung wechselt nach dem Liegen noch direkt in die stehende Pose.

## Start am Klinikum und freie Fahrbahnen – Kriterien vor dem Umbau

Bei 801deb5 enthält der Teststarter bereits `--spielbeginn=frei`, die Startlogik ignoriert das Argument und löst den Prolog aus. Die erzeugten, sechs Meter langen Zaunfelder haben keine Kollision. Nur ihr Mittelpunkt wird auf Asphalt geprüft. Ziel wie bei Vice City sind direkte Steuerung im freien Spiel und optisch klar befahrbare Straßen.

1. Der Startordner von `LaLaBerg testen.cmd` enthält dieselben Skripte und 90 Sektoren.
2. Nach dem Laden mindestens zwei Spielsekunden ohne Figurenauswahl, automatischen Titel und Film. Die Figur ist steuerbar, ohne Enter zu drücken.
3. Der reguläre Start behält Geschichte und Figurenwahl. Kein abgehakter Prolog im Testkonto.
4. Eine Straße am äußersten Zaunende wird auch dann erkannt, wenn die Mitte auf Rasen steht.
5. Ein Gehweg parallel zum Zaun bleibt frei. Ein benachbarter Garten bleibt zulässig.
6. Ein Brückendeck auf anderer Höhe verhindert keinen Garten am Boden. Beide Laufrichtungen liefern dasselbe Ergebnis.
7. Keine erzeugten Lattenzäune auf Asphalt oder Pflaster im geladenen Startsektor. Übrige Zäune bleiben sichtbar. Die zugehörigen Beete entstehen nur mit dem Zaun.
8. Vorher und nachher dieselben Blickpunkte am Klinikum verwenden. Freier Rückweg, Spielkonto und Maus prüfen.

## Fahrt nach Erpfting und zum Schulheli – Kriterien vor dem Umbau

Bei 801deb5 steht kein Flugplatztaxi am Start, `fuchstal.gd` platziert den Heli mit derselben Schlüsselsperre wie am Krankenhaus. Nutzerbericht über eine unpassierbare Bodenwelle zwischen Stadt und Erpfting. Ziel ist eine erkennbare, funktionierende Fahrt zum Flugplatz und eine regulär befahrbare eigene Anreise.

1. Taxi am Klinikum ohne Überlagerung mit Figur oder Startwagen, heller Lack, erkennbares Dachschild und Fahrer.
2. Fahrziel und Taste in der Nähe anzeigen, ohne Dialog beim Spielstart.
3. Über die normale Einstiegstaste als Fahrgast starten, keine Kosten und keine Diebstahlfahndung.
4. Eine Fahrt schließt zweite Eingaben aus, die Kamera begleitet Abfahrt und Ankunft.
5. Ankunft auf festem Boden beim Flugplatz zu Fuß, wieder steuerbar. Keine automatische Flugübung.
6. Präzisierung des Nutzers vor dem Umbau – Rettungsheli auf dem Klinikdach sofort offen. Am Flugplatz bleibt Falkenrot als Schulflugzeug frei, Lechblau und der Heli erst nach drei bestandenen Übungen öffnen. Bestehende Erfolge zählen.
7. Abheben über die normale Steuerung prüfen, Höhe protokollieren.
8. Strecke nach Erpfting über den betroffenen Geländewechsel aus beiden Richtungen prüfen. Vorher und nachher Höhe, Hindernis und Fahrweg vergleichen.

## Reifengeräusch – Kriterien vor dem Umbau

Bei 801deb5 kann schon die Abweichung des gelenkten Vorderrads vom Bewegungsvektor zweistimmiges Pfeifen auslösen. Ziel ist eine ruhige Alltagsfahrt mit hörbarem Haftungsverlust.
1. Stille bei Geradeausfahrt.
2. Stille bei normalem Einlenken.
3. Stille bei langsamen Rangierfahrten.
4. Keine Rutschgeräusche ohne Radkontakt.
5. Bei einem schnellen Drift darf ein leises, breitbandiges Reibgeräusch entstehen.
6. Kein dauerhaftes Tonpaar um 1 kHz.
7. Kein Nachlaufen nach dem Aussteigen und nach Ende des Rutschens.
8. Echte Fahrprobe auf dem Testkonto, Tonstatus und normale Physik prüfen.

## Zu Fuß an Geländenähten und Gebäuden

Bei 801deb5 verwirft der Spieler jede Korrektur bei einem seitlichen Kontakt. Der Schritt greift teilweise erneut über seine volle Länge. Ziel ist eine lückenlose Bewegung ohne freie Durchquerung einer Wand.
1. Niedrige Bordsteine ohne Sprung überwinden.
2. Schräg an einer geschlossenen Wand entlanglaufen.
3. Bei geradem Anlauf vor der Wand bleiben.
4. Eine niedrige Decke verhindert das Hinaufsteigen.
5. Über zwei angrenzende Bodenflächen hinweg weiterlaufen.
6. Nach dem Anhalten und Wenden wieder steuerbar sein.
7. Keine beschleunigte Doppelbewegung oder Versetzung durch ein Hindernis.
8. Mehrere Winkel und echte Bewegungssteuerung auf dem getrennten Konto prüfen.
9. Wenn der einzelne Bodenstrahl in die Fuge fällt, dürfen zwei tragende Platten mit einer schmalen Fuge weiter begehbar bleiben. Freie Absturzkante und fehlender Folgesektor müssen stoppen.
10. Vor einer Mauer am Ende des begehbaren Bodens mit 65° weiter seitlich laufen, ohne die Kante zu überschreiten.

### Messung am Klinikum und auf dem Vorfeld, 29.12.2026

- `freistart.gd` mit Testkonto und freiem Spiel, zuletzt Lauf StartTaxi. In 801deb5 war der automatische Prolog aktiv, jetzt bleibt er aus. Keine offene Figurenwahl, kein gespielter Auftrag, 1,91 m vor und wieder bis auf 7,5 cm zurück. 677 Bodenflächen geprüft, 123 Zaunfelder vorher, davon 13 auf Asphalt und 15 auf Pflaster. Ein Feld konnte beide Beläge schneiden. 97 verbleiben, je 301 Bodenpunkte, null Treffer auf den beiden Belägen. Sichtvergleich am Gehweg, der Einmündung und der Zufahrt in Zaeune30.png.
- `flugplatztaxi.gd`, Lauf Dach30. Keine Rotorfreigabe im Testkonto, regulärer Einstieg auf dem Dach per F, 14,01 m gestiegen, gelandet und ausgestiegen. Fahrer sichtbar, Taxistand 6,46 m vom Spielstart, Hinweis und Einstieg über F, erneute Eingabe während der Abfahrt ohne Abbruch. Nach Übergangsblende und Ausrollen auf dem Vorfeld wieder auf den Füßen, 0 Euro, 0 Sterne, 7,99 m bis Falkenrot, Einstieg gelungen. Maus blieb frei. Die Strecke wird für den Fahrgast abgekürzt. Für die Fahrt mit eigenem Auto gilt die separate Streckenprüfung.

### Bodenprobe im Auto

Auch `auto.gd` bremst bei einer einzigen leeren Bodenprobe. Zusätzlich zu den Kriterien der Fuß- und Fahrstreckenprüfung muss die Abfrage im Auto eine 15 mm breite Fuge zwischen tragfähigen Platten von einem unbebauten Abgrund unterscheiden. Auf durchgehendem Boden soll ein Strahl genügen. Die Begrenzung der Karte bleibt aktiv.

## Lalaberg als fiktive Stadt · Fahrprobe

Die Fahrprobe liegt mit dem Stadtbuch und den Prüfprotokollen in `a05ee68` vor. Ausgangspunkt ist ein bestehendes Spiel mit VehicleBody3D, realer Kartengrundlage, Firmennamen und eng gekoppelten Spielsystemen. Die neue fiktive Fassung erhält im selben Repository ein eigenständig startbares Godot-Projekt. Die ältere Stadt und die Spielstände bleiben erhalten. Bei der Fahrprobe zählen die vor dem Bau festgelegten Grenzwerte in der World Bible. Ziel ist eine schwere Limousine mit wahrnehmbarer Lastverlagerung und kontrollierbarem Haftungsverlust.

### Ergebnisse des letzten Stadtlaufs

- **Gleiten2.** Der frühe Test mit nur einer Bodenprobe konnte eine schmale Fuge als Loch interpretieren. Die Spielfigur prüft im Zweifelsfall beide Seiten und die tragfähige Richtung entlang einer Wand. Am Klinikbord von Z 117,114 m nach 119,419 m bei 8,04 cm Höhengewinn. Die 15-mm-Fuge beim ersten Strahl überwunden. Im Standversuch und im Sprint auf den 20-cm-Bord gestiegen. Höchstens 7,51 bzw. 14,18 cm waagerecht pro Takt und 8,49 cm senkrecht. Unter einer Decke kein Durchsteigen. Bei 25°, 45° und 65° mehr als 5,9 m längs der Wand, bei 90° kein seitlicher Versatz. Rückweg in allen Richtungen möglich. Bei 65° vor einer Wand ohne Boden dahinter 2,97 m seitlich, ohne Wand am Abgrund angehalten. Das Auto akzeptiert die Fuge, seine Sicherung lehnt den Abgrund ab. Keine Aussagen zu allen denkbaren Kollisionen der Stadt.
- **ErpNeu2.** Betonstufe über der Erpftinger Straße 75,67 cm vorher, 0,98 cm nachher. Maximaler Versatz der Sektorgrenze 6,24 cm vorher und 1,00 cm nachher. 129 von 129 Bodenproben vorhanden. Die größte Abweichung vom Mittel der jeweils 40 m entfernten Punkte auf drei Prüfabschnitten fiel von 84,92 cm auf 25,20 cm. Die beiden Stellen je zweimal 54 m passiert, 66,7–72,8 km/h Endtempo, vier Räder am Boden, keine Randbremse. Höhen und Fahrten statt Bildraten verglichen.
- **KlangNeu2.** Trotz Gas und Lenkeinschlag in 239 Takten nie Reibgeräusch bei Geradeausfahrt, Rangieren, Stadt- und Landstraßenkurve. Kein Ton bei abgehobenen Rädern, nach Korrektur des Drifts oder beim Aussteigen. 36,7° Drift mit Reibung bei −15 dB. Tonanteile bei 1040 und 1310 Hz im Reibsignal 0,06391 und 0,00290 Prozent. Technische Prüfung auf stummer Ausgabe.
- **Schule30.** Steigflug 958, Lechbogen 893, Ziellandung 788 Punkte. Nach zwei bestandenen Kursen blieben die weiteren Geräte gesperrt. Nach allen dreien regulärer Einstieg in Schulheli und Lechblau, erfolgreiche Wiederholung im Hochdecker. Bestehende Erfolge aus Bestwerten geprüft. Dieser Fortschritt ist vom Klinikheli getrennt.

- **ErpAlt2.** Im alten Stand war der neue Schalter für die Randbremse unbekannt. Die Vergleichsprobe berücksichtigt das und hat bei gleicher Anfahrt den Stillstand nach 24,76 m bestätigt. In der Gegenrichtung hoben alle vier Räder ab. Die Prüfung des neuen Stands verlangt weiterhin die Randbremse und durchgehenden Radkontakt im Messbereich.
- **Rauchtest KanteRauch29.** Der erste Durchgang erreichte nach 250 Sekunden das Zeitlimit in der Schulprüfung. Zwei fachliche Fehler waren bereits sichtbar. An der Spitze eines langgezogenen Belagsdreiecks reichte die Toleranz über das tatsächliche Dreieck hinaus. Deshalb zusätzlich den Abstand zur Zaunachse prüfen. Bei der Flugschule jetzt erst beide Sperrzustände vor dem Abschluss prüfen und anschließend mit gültigen Erfolgen den unveränderten Freiflugtest durchführen.

- **KanteTest30 und KanteTest31.** Der zweite Test wurde durch einen Sitzungsabbruch unterbrochen. Der nachfolgende Lauf bestätigt beide Flugzeugprüfungen und den Gartenzaun. Bei der Fahndung stand der Streifenwagen etwa 25 m entfernt. Die Figur wurde von der Fußstreife immer wieder beschossen, bis sie im Krankenhaus landete. Festnahme und Rückkehr zur Inspektion schlugen deshalb fehl. Bei zwei Sternen wechselt die Fußstreife nach drei Schüssen nun zum Zugriff, wenn die Figur zu Fuß stehen bleibt. Der freie Weg zum Ziel und die bisherige Griffdauer bleiben erforderlich. Die ursprünglichen Festnahmeprüfungen bleiben unverändert.
- **Werkring.** Die neue Fahrprobe besteht separat 18 Einzelprüfungen und zwölf Bildvergleiche. Der Prototyp enthält eine schwere Limousine, einen geschlossenen Werkring und die Verfolgerkamera. Steuerung, Messläufe und Einschränkungen stehen in `Lalaberg/README.md` und `polish-log.md`. Die FPS der neuen Szene sind kein Vergleichswert für die bisherige Stadt.

- **KanteRauch32.** Gesamtlauf mit 250 Sekunden Frist, Exit 0, ok=true, keine Fehler, Schlusswert 29 FPS. Der Schlusswert ist kein Streckenmittel. Die übernommene Erweiterung f1d7f35 enthält zusätzlich das Erkennen festgefahrener Streifen. Bei niedriger Fahndung kann die zweite Rolle jetzt nach fünf Sekunden Stillstand hinzukommen. Bei einem Stern verfolgt sie ohne Schusswaffengebrauch. Das freie Spiel am Klinikum und die Heimkehr der Geschichte bleiben getrennt.
- **KanteTest33.** Im gemeinsamen Stand sank das Leben im Fahndungslauf von 100 auf 92, 84 und 76, dann erfolgte der Zugriff zu Fuß. Strafe 53 Euro, Festnahme und Rückkehr zur Inspektion bestanden. Die neue Werkring-Fassung und die ältere Stadt sind getrennte Projekte. Die Abnahme aller Stadtteile, der Einzelbilder unter wechselndem Licht und ein von Fremdlast freier Leistungsvergleich über die gesamte Stadt bleiben offen.
- **KanteRauch33.** Gemeinsamer Stand nach f1d7f35. Exit 0, ok=true, keine Fehler. 18 FPS am letzten Messpunkt. Die beiden Rauchtests wurden mit wechselnder Fremdlast durchgeführt. Daraus lässt sich keine belastbare Änderung der Bildrate ableiten. Das Ziel von stabilen 60 FPS in der ganzen Stadt ist offen.

## Segelflugplatz Geratshof und Anbindung an die Fuchstalbahn (Claude, 31.12.2026)

Zwei Fassungen der Fuchstalbahn waren parallel entstanden. Die Bahn aus 5919a602 bleibt die Grundlage. Aus `claude/fuchstalbahn` kommen
der Halt Geratshof, der Segelflugbetrieb, die Bahnübergänge, das Vorspulen und das Messwerkzeug `Tools/messe_delta_gta5.py` dazu.
Der alte Zweig bleibt unverändert, darin liegt auch das aus Höhendaten gebaute Gelände entlang der Strecke.

| Kriterium | Nachweis |
|---|---|
| Vier Halte, Hin- und Rückfahrt, Vorspulen | `pruefung/fuchstalbahn.gd`: 63 Proben, 0 Fehler |
| Autos halten vor geschlossener Schranke und räumen das Gleis | `pruefung/segelflug.gd --nur=uebergang` |
| Windenstart, Platzrunde, Landung ohne Sprung | `pruefung/segelflug.gd --nur=platz`: höchster Punkt 384 m, höchstens 43° Schräglage |
| Flugschule unverändert | `pruefung/flugplatz.gd --geratshof`: 0 Fehler |

**Merken:** Jede Änderung an `rueckweg.gd` oder den anderen Dateien in `vorlagen.gd` entwertet alle gebackenen Bodenpakete und damit die
Wanddetails. Die Gleisfreihaltung beider Bahnen steht deshalb in `gleisbau.gd` (`auf_gleis`).

- **Behoben (31.12.2026):** Am Bahnhof Landsberg stand das Bahnsteigdach der RB 69 als massiver Block vor allen vier Türen. `rueckweg.gd` öffnete
  es nur bei Wänden über 11 m, seit der Geländekorrektur enden sie bei 10,99 m. Schwelle jetzt 10,5 m, Traufe, Stützen und Lampen 16 cm tiefer.
  Neu gebacken und übernommen: nur `S_N1_P0`, `waende.res` und die beiden `bestand.tres`. `pruefung/mitfahrt.gd`: 0 Fehler (bisher 1).
- **Behoben (31.12.2026):** `pruefung/mitfahrt.gd` lud seit fca25bac nicht mehr, weil `waffe.gd` das Autoload `Konto` nutzt, das beim Laden einer
  Prüfung mit `-s` noch fehlt. Prüfungen dürfen Zug, Figur und Waffe nicht per `preload` oder festem Typ einbinden.
- **Behoben (31.12.2026):** Die vier südlichen Übergänge haben Wegrampen über das Gleis und anschließende Wege (`bahndamm.gd`, `WEGE`).
- **Echtes Gelände (31.12.2026):** Östlich der Bahn (X -1355 bis -495, Z 2180 bis 7812) ersetzen Höhendaten die erfundenen Hügel, dazu kommen
  B 17, Feldwege, Wald (13 809 Bäume), Stausee, 101 Häuser und 271 Schläge. `Tools/baue_bahnflur.py`, `bahnflur.gd`, Prüfung `pruefung/bahnflur.gd`.
  Das Gelände wird im Hintergrund gerechnet, im Hauptthread bleiben je Abschnitt rund 12 bis 23 ms. Anteil an der Bildzeit außerhalb der Stadt rund 2 bis 3 ms.
- **B 17 befahrbar (31.12.2026):** Fahrbahn mit Markierung und Leitpfosten von der Schongauer Straße bis zum Südrand, 14 Wagen auf einem
  14 km langen Rundkurs, drei Stauursachen im Stadtverkehr behoben. [B 17](B17.md), Prüfung `pruefung/b17.gd`.
- **Polizei auf der B 17 (01.01.2027):** Verfolgung, Überholen, Sperre und Festnahme bis zum Südrand, dazu eine Dauerblockade an Kreuzungen
  behoben. [B 17](B17.md), Prüfung `pruefung/b17_polizei.gd`.
- **Navi bis Unterdießen (01.01.2027):** Route über B 17, LL 18 und die Ortsstraßen, LL 18 an den Ort angeschlossen, Andreaskreuze aus der
  Fahrspur gerückt. Die Linie steht auch auf Minikarte und großer Karte. [B 17](B17.md), Prüfung `pruefung/navi.gd`.
- **Offen:** Unterführung der LL 18 und Brücke der Isotex-Straße. Der Stausee ist eine flache Farbfläche.
  Brücken der B 17 und die Haushöhen fehlen in den Daten.
- **Schwankt:** `pruefung/bruecken.gd`, Verkehrswagen am Sandauer Tor: in drei Läufen einmal bestanden, zweimal 14 und 19 m vor dem Ziel aus der Zeit.
