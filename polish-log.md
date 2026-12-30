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


## 30. Dezember 2026 · Das erste Frühstück in der 102

Das neue Startkapitel liegt im eigenständigen Projekt `Lalaberg/`. Es gibt für die Küche keinen älteren Vergleichslauf. Die Karte im Projekt `Godot/` wurde dafür nicht verändert.

### Korrekturen aus den Spielproben

- Bini erreichte den Zettel von der Fensterseite des Tisches aus nicht. Alle freien Ränder des Tisches lösen jetzt dieselbe Aktion aus.
- Die Läufe der Treppe überschnitten sich im Kamerabild. Drei durchgehende Läufe mit jeweils 18 Stufen und eigenen Podesten trennen die Stockwerke. Beim Laden wird die Höhe aus der Strecke wiederhergestellt.
- Nach dem Dienstschluss fehlte der Interaktionspunkt für die Hauskasse. Die Gutschrift erfolgt jetzt erst am Tisch. Der gespeicherte Schlusszustand verhindert eine zweite Einzahlung.
- Das Einrasten des Aufzugs blieb beim Weggehen hängen. Der Korb fährt nun selbständig bis ans Ziel. Beim manuellen Ziehen stoppt er weiter beim Loslassen.
- Nach dem gemeinsamen Frühstück blieb die Kamera am Tisch. Sie folgt Tobi wieder, sobald er den Platz verlässt. Bei der anderen Entscheidung sieht man Oda bei Zenta einschlafen.
- Bei der ersten Echtzeitprobe wurde das simulierte Drücken und Loslassen der Schultertaste noch im selben Bild verarbeitet. Die Probe wartet jetzt auf das erste Bild und sendet getrennte Eingaben.

### Abnahme des Auftakts

Godot 4.7.2, Compatibility, 1280 × 720, stummer Testdesktop ohne Mausfang. Die Eingabeprobe lief auf einem eigenen Spielstand. Der letzte Durchlauf mit `--morgenprobe` lief in Echtzeit mit 46 bestandenen Prüfungen einschließlich zehn Bildaufnahmen. Das Protokoll enthielt keine Fehler oder Warnungen.

| Geprüfter Ablauf | Ergebnis |
| --- | --- |
| Start um 06:12 Uhr, Eingabe | Vier Tiere, freier Mauszeiger, simulierter Wechsel per Schultertaste zu Susn und zurück per Tastatur. |
| Widerspruch | Tobi erreicht Pia, Bini schreibt am Tisch, Susn versetzt die Pfanne. |
| Speiseaufzug | Zwischenhalt, Einrasten, Ziel im dritten Stock, Rückfahrt zum EG, Schlüssel und Plombe geprüft. |
| Hofschlüssel und Wahl | Basti erreicht Zenta. Beim Lesen im Küchenbuch steht der Countdown still. Vor dem Einstieg kann Tobi zum Haus zurück. |
| Frühstück | Laden auf der Treppe mit Tablett, drei Stockwerke, zweites Gedeck, 38 €, Einladung nach erneutem Laden, Aufstehen und Rückweg. |
| Frühfahrt | Einstieg, bewegter Bus, Oda bei Zenta, Dienstschluss, einmalig 12 € in die Hauskasse, nach dem Laden 50 €. |
| Verpasste Abfahrt und Neustart | Zum Prüfen der Frist wurde die Uhr kurz vor 06:18 Uhr gestellt. Der normale Takt entscheidet für das Frühstück. Bestätigter Neustart bringt 38 € und 06:12 Uhr zurück. |

Im zweisekündigen Messfenster in der Küche wurden bei einer Begrenzung auf 90 Bilder/s 90 Bilder/s gezählt. Das ist keine Messung der gesamten Strecke. Der Test war stumm, die Geräusche wurden nicht abgehört. Für den Gamepadwechsel wurden Eingabeereignisse simuliert. Die Fahrt zeigt die Abfahrt, dann den Besuch bei Zenta und den Dienstschluss. Die Räume sind getrennte Kulissen mit Kamerawechseln.


## Linie 26 · Verbindung Moosrain–Westwerk–Eisenried

Basis 133cbc3. Die Änderungen betreffen den Prototyp in `Lalaberg/`. Die ältere maßstäbliche Stadt unter `Godot/` bleibt ein separates Projekt.

Die alte Probe endete mit einer versetzten Figur am Haus. Nach 8,3 Sekunden wechselte die Uhr auf 08:26 Uhr. Vorlage sind die Halte aus der erfundenen Welt in der Story-Bible. Der Weg ist vor der Abnahme an folgenden Kriterien zu prüfen.

1. Ohne Szenenwechsel durch die Tür auf die Hausseite gehen und wieder eintreten.
2. Geparktes Auto betreten, beschleunigen, bremsen und gefahrlos aussteigen.
3. Am Werkbus vor 06:18 Uhr einsteigen, Spielzeit der Wartezeit zurechnen.
4. Über 6 km bis zum Schichttor fahren. Keine Abkürzung durch Versetzen des Busses oder der Uhr.
5. Richtungswechsel, mindestens vier Zwischenhalte mit Türbedienung auf der Hinfahrt.
6. Fahrt pausieren und nach dem Laden am selben Streckenmeter fortsetzen.
7. In Eisenried aussteigen und die Zeituhr zu Fuß erreichen.
8. Wenden und im selben Fahrzeug zurückfahren. 12 € erst zu Hause und einmalig verbuchen.
9. Frühstücksalternative, Einladung und verpasste Abfahrt bleiben erreichbar.
10. Freier Mauszeiger und Ton aus bei allen Testläufen.

### Abnahme in Godot 4.7.2

| Nr. | Nachweis aus der Morgenprobe |
|---|---|
| 1 | Tobi geht durch die Tür zum Wagen. Vor dem Einstieg in den Bus geht er zurück in die Küche und wieder zur Haltestelle. Erdgeschoss und Gehweg benutzen dieselbe Weltposition an der Schwelle. |
| 2 | Der Riedl erreicht im Bild 40 km/h. Ausstieg in Fahrt gesperrt, nach dem Bremsen möglich. An 8.482 Positionen auf der Hinfahrt und den fünf Straßen über die Laa wurden Pkw-Platz und Boden geprüft. Kein Treffer gegen ein Hindernis und keine Lücke unter der Spur. |
| 3 | Tobi ist vor 06:18 Uhr an Bord. Warten im normalen Takt bis zum Abfahrtszeichen geprüft. |
| 4 | Hinfahrt 6.264,96 m in 403,28 s Spielzeit. Die Prüfung kontrolliert in jedem Physiktakt, auch während der Bildaufnahmen, maximal 1/60 s Zeitfortschritt und höchstens 55 cm Weg. Beide Fahrten ohne Überschreitung. |
| 5 | Je vier Zwischenhalte mit Stillstand höchstens 2 cm von der Sollmarke, Einstieg, belegtem Sitz und geschlossenen Türen zur Weiterfahrt. Gas und Bremse von Hand geprüft. |
| 6 | Das Küchenbuch pausiert die Fahrt. Abweichung von Uhr und Streckenmeter beim Laden unter 0,001 s und 0,001 m. |
| 7 | Ausstieg in Eisenried, Fußweg zum Schichttor, Bestätigung an der Zeituhr bei 38 € in der Kasse. |
| 8 | Rückfahrt mit Wendeschleife 6.632,12 m in 439,77 s. Erst am Tisch 50 €, auch nach dem Laden und erneutem Benutzen. |
| 9 | Alternativweg mit Frühstück, zweitem Gedeck, Zentas Einladung und Neustart bestanden. Nur für den separaten Test der verpassten Abfahrt wurde die Uhr knapp vor die Frist gesetzt. |
| 10 | Separater Windows-Desktop, Dummy-Audiotreiber, freie Maus und Testkonto. Die Morgenprobe meldet 95 Prüfungen ohne Fehler, die Fahrprobe am Werkring 18 ohne Fehler. Der Rauchtest der separaten Stadt meldet ebenfalls ok=true. |

Nach den Sichtprüfungen stehen die Wartehäuschen neben dem Einstieg. Der Steg der Glastür verdeckt den Fensterblick nicht mehr. Die Verfolgerkamera lässt das Heck des Riedl über der Anzeige frei und die Fußkamera schwenkt vor dem Türrahmen zur Straße.

Grenzen der Probe. Die festen Simulationsschritte sind keine Messung der Bildrate in Echtzeit. Der Ton blieb stumm. Fritzi lenkt auf einer festen Route. Begegnungsverkehr und Regionalbahn laufen während der Linienfahrt. Die freie Fahrt hat noch keinen allgemeinen Stadtverkehr. Die Probe prüft den Straßenquerschnitt in Stichproben und fährt den Riedl vor der 102, sie fährt nicht jede Querstraße mit dem Pkw ab. Treppenhaus und obere Küche haben weiter eigene Kamerawechsel.
