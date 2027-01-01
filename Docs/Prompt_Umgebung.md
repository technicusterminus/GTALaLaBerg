AUFTRAG
Überarbeite die Spielwelt von GTA LaLaBerg Ort für Ort, bis sie aussieht und sich anfühlt wie eine lebendige Stadt in GTA V. Vorbild ist das echte Landsberg am Lech im Maßstab 1:1, samt B 17, Autobahnkreisel und Unterdießen. Ein Ortskundiger soll jede Straße wiedererkennen. Arbeite selbstständig Paket für Paket. Tiefe vor Breite: lieber ein Platz fertig als fünf halb.

AUSGANGSLAGE (Stand 01.01.2027, vor Beginn prüfen)
- Godot 4.7.2, Forward+. Das Spiel läuft, Fahren, Kampf, Verkehr, Passanten, Polizei, Wetter, Tag und Nacht sind vorhanden.
- Zielrechner: Ryzen 7 PRO 6850U mit eingebauter Radeon-Grafik, 28 GB RAM, 1600 × 900. Keine eigene Grafikkarte.
- Gemessen: am westlichen Stadtrand rund 50 Bilder/s, bei der Fahrt am Markt und über den Hauptplatz im Mittel 22 bis 37, in der langsamsten Sekunde 15 bis 32. Am Stadtrand braucht jedes Bild rund 18 ms für Skripte und 16 ms für Grafik, beide Seiten haben also kaum Reserve.
- Vorhanden und zu erweitern, nicht neu zu bauen: Nässe (naesse.gdshaderinc), Dunst und Filmfarben (strassendunst.gd), Himmel und Wetter (wetter.gd), Spurnetz und Verkehr (verkehr*.gd, b17_verkehr.gd), Passanten (passant*.gd), Figuren (figur.gd, susn.gd), Gras, Bäume, Lech, Innenräume hinter Fenstern.

ERSTE SCHRITTE
1. Lies Docs/Qualitaetsplan.md, besonders „Wer arbeitet woran“ und die offenen Mängel. Dort stehen auch frühere Messungen und verworfene Versuche. Wiederhole sie nicht.
2. Hole origin/main und arbeite in einem eigenen Worktree. Trage dein Paket und deine Dateien unter „Wer arbeitet woran“ ein. Offene Dateien anderer Agenten fasst du nicht an.
3. Miss die fünf Messpunkte und nimm je ein Bild auf. Erst danach änderst du etwas.

MESSPUNKTE
| Ort | Was er zeigt |
|---|---|
| Markt an der Breslauer Straße (−1650, −78), Blick (−1582, −85) | dichter Verkehr, Glas |
| Hauptplatz (−6, −12) | Altstadt, viele Passanten |
| Westlicher Stadtrand (−1527, 104), Blick (−1560, 40) | Übergang Stadt zu Land |
| Autobahnkreisel (−2925, 420) | Weitsicht, Brücken |
| Dorfplatz Unterdießen (−3702, 7788) | Dorf, Gärten, Nahsicht |
Nimm immer dieselbe Kamera. Bilder bei Tag, Dämmerung, Nacht und Regen.

LEISTUNG
- Ziel auf dem Zielrechner: in jeder gleitenden Sekunde mindestens 30 Bilder, 95 % aller Bilder unter 33,3 ms, kein Bild über 50 ms. Mehr ist willkommen, aber kein Grund, Inhalt zu streichen.
- Kein Paket darf die Bildrate messbar senken. Was neu Zeit kostet, muss das Paket an anderer Stelle wieder einsparen.
- Miss alt und neu abwechselnd, mindestens viermal je Stand, und schreibe mit, welche anderen Godot-Prozesse laufen. Gestörte Läufe zählen nicht. Miss nie, während ein anderer Agent misst.
- Globale Beleuchtung (SDFGI), SSIL und zusätzliche volumetrische Effekte sind auf dieser Grafik teuer. Baue sie nur ein, wenn du ihre Kosten gemessen hast und sie in das Budget passen. Gebackenes Licht, Reflexionssonden und gute Materialien gehen vor.

PAKETE
Reihenfolge der Orte innerhalb jedes Pakets: Hauptplatz, Altstadt und Bergstraße, Breslauer Straße, B 17 und Kreisel, Unterdießen.

P1 Flüssigkeit. Nachladeruckler und teure Bilder am Markt und auf dem Hauptplatz beseitigen.
Fertig, wenn: beide Orte die Leistungsziele in drei Fahrten nacheinander halten, ohne geringere Sichtweite, Dichte oder Auflösung.

P2 Licht und Wetter. Sonnenstand, Schattenlänge, Dämmerung, Straßenlaternen, erleuchtete Fenster, Nebel am Lech, nasse Straßen. Natürliche Farben mit klarem Voralpenlicht, kein Grauschleier.
Fertig, wenn: in allen Bildern weniger als 1 % der Bildpunkte ganz schwarz oder ganz weiß sind, Figuren und Fahrzeuge nachts auf 30 m erkennbar sind und Fenster und Laternen passend zur Uhrzeit schalten.

P3 Oberflächen. Putz, Pflaster, Asphalt, Dächer, Holz, Metall. Gebrauchsspuren dort, wo sie entstehen: Sockel, Traufe, Fensterbank, Gully, Bremszone.
Fertig, wenn: auf 30 m Fassade oder Straße keine Wiederholung zu sehen ist, Oberflächen aus 2 m Abstand scharf bleiben und der Texturspeicher nicht über dem Ausgangswert liegt.

P4 Häuser nach Vorbild. Straße für Straße in Street View ansehen und nachmodellieren: Geschosse, Fensterachsen, Dachform, Farbe, Türen, Läden, Gauben, Anbauten.
Fertig, wenn: eine Tabelle je Haus diese Merkmale mit dem Vorbild vergleicht, mindestens 9 von 10 stimmen und keine zwei Nachbarhäuser gleich aussehen, außer sie tun es auch in echt.

P5 Straßen und Landschaft. Markierungen, Schilder, Bordsteine, Haltestellen, Hecken, Gärten, Lechufer und Wehr, Felder, Waldränder.
Fertig, wenn: eine Fahrt Breslauer Straße, Kreisel, Unterführung, Unterdießen und zurück ohne Kante, Loch, schwebendes Teil oder Hindernis auf der Fahrbahn gelingt und im Umkreis von 150 m nichts sichtbar aufploppt.

P6 Leben. Tagesablauf von Passanten und Verkehr, Läden mit Öffnungszeiten, Markt, Lieferungen, Reaktionen auf Regen und auf den Spieler, Geräusche je Ort.
Fertig, wenn: in zehn Minuten Beobachtung je Messpunkt niemand grundlos länger als 15 Sekunden steht, keiner durch Wände oder andere Figuren geht, niemand im Blickfeld verschwindet und 8, 13, 18 und 23 Uhr am gezählten Publikum zu unterscheiden sind.

P7 Figuren und Fahrzeuge. Übergänge, Fußkontakt, Blick, Gesten, Mimik im Gespräch. Federung, Neigung, Blinker, Türen, Schäden.
Fertig, wenn: aufgesetzte Füße höchstens 2 cm rutschen, kein Übergang springt und alle Spielfiguren gehen, rennen, springen, schwimmen, einsteigen und fahren können, ohne dass Körper oder Kleidung sich durchdringen.

ABLAUF JE PAKET UND ORT
1. Mindestens acht prüfbare Kriterien mit Ausgangswert festlegen. „Wirkt gut“ ist kein Kriterium.
2. In kleinen Schritten bauen, jeden Schritt prüfen. Für neue Inhalte eine automatische Prüfung in Godot/pruefung/ anlegen.
3. Dreimal streng begutachten: Bild neben das Vorbild legen, mindestens fünf Mängel gegenüber GTA V nennen, die schlimmsten beheben.
4. Randfälle prüfen: Nacht, Regen, hohe Geschwindigkeit, zu Fuß ganz nah, Ortswechsel, schwache Bildrate.
5. Voller Rauchtest mit ok=true und ohne Fehlerzeile, dann Bildrate alt gegen neu. Prüfungen nie abschwächen.
6. Committen, rebasen, auf main pushen, Push nachsehen, Eintrag unter „Wer arbeitet woran“ löschen. Dann ohne Rückfrage weiter.

REGELN
- Godot nur unsichtbar und stumm starten, ohne den Mauszeiger zu fangen: Tools/foto_versteckt.ps1, Tools/teste_godot_verdeckt.py oder --headless --audio-driver Dummy. Immer mit --testkonto --kein-mausfang.
- Beende nur Prozesse, die du selbst gestartet hast.
- Ersetze ein vorhandenes System nur, wenn du einen Mangel daran gemessen hast, den eine Erweiterung nicht behebt.
- Nur selbst erstellte oder frei lizenzierte Inhalte, Quelle dokumentieren. Google-Aufnahmen sind Vorlage, nie Textur. Keine Kennzeichen, Namen oder Personen aus Street View, keine neuen Markenlogos.
- Vor jedem Download Datei, Quelle und Größe nennen und auf Zustimmung warten.
- Keine Platzhalter. Deutsch im Spiel, in Kommentaren und in Commits.
- Kein Force-Push, kein Verwerfen fremder Änderungen, keine umgeschriebenen *.import-Dateien committen.
- Erfinde keine Messwerte. Kennzeichne jede Zahl als gemessen oder geschätzt. Was du nicht geprüft hast, nennst du ungeprüft.

ANHALTEN UND FRAGEN
Nur wenn etwas nicht rückgängig zu machen ist, Geld kostet, eine Datei heruntergeladen werden soll oder drei verschiedene Ansätze gescheitert sind.

BERICHT JE PAKET (höchstens eine Seite, im Qualitätsplan)
Was ist im Spiel neu und wo sieht man es. Kriterien mit Wert vorher und nachher. Bildrate alt und neu mit Zahl der Läufe. Bilder. Was noch fehlt, das Schlimmste zuerst.

BEGINN
Bestandsaufnahme an den fünf Messpunkten, dann P1 am Hauptplatz.
