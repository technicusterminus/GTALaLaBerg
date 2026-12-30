# Lalaberg · Besenrein

## Das erste Frühstück

Der spielbare Auftakt beginnt um 06:12 Uhr in der Bürgermeister-Dr.-Hartmann-Straße 102. Vier erwachsene Tiere teilen sich die ehemalige Kantinenwohnung. Im Übergabebogen steht bereits „unbewohnt“. Mit einem Widerspruch von Zenta aus dem dritten Stock könnt ihr die Übergabe aussetzen.

Mit **Besenrein.cmd** unter Windows starten oder in Godot 4.7.2 die Datei `Lalaberg/project.godot` öffnen und **F5** drücken. Die Startszene ist `res://auftakt/morgen.tscn`. Der eigenständige Prototyp braucht keine Stadtdaten aus dem parallelen Projekt `Godot/`. Die Maus bleibt frei.

| Aktion | Tastatur | Gamepad |
|---|---|---|
| Gehen | WASD oder Pfeile | Linker Stick |
| Tobi, Basti, Bini, Susn | 1, 2, 3, 4 oder Tab | LB und RB |
| Am Ziel handeln | E oder Leertaste | A |
| Korb hoch oder runter | E halten und zum Bremsen loslassen | RT hoch, LT runter |
| Aufzug bis zum Ziel einrasten | F | X |
| Küchenbuch und Pause | B oder Esc | Y |
| Neuen Morgen beginnen | N, dann Enter | Menü, dann A |

1. Geh als Tobi zu Pia. Wechsle zu Bini und schreibe am Tisch die Nummer auf. Susn übernimmt den Herd links hinten.
2. Nimm Tobi am Aufzug rechts hinten. Schick das Blatt hoch, warte auf drei Klopfzeichen und hol es wieder herunter. Gib es Pia. Basti trägt den Schlüssel durch die rechte Tür. Halte im Treppenhaus die Vorwärtstaste bis in die obere Küche und bring Zenta den Schlüssel an den Tisch.
3. Wechsle zu Tobi. Ab 06:16 läuft die Uhr für zwei Minuten in Echtzeit. Nimm das Tablett am Tisch und geh hinauf oder verlasse die Küche links und steige an der vorderen Bustür ein. Der Weg zur Haltestelle allein bindet dich noch nicht.
4. Zieh oben den Stuhl heran. Tobi setzt sich zu Zenta, die Kasse bleibt bei 38 €. Mit einer Bewegung steht er auf. Steigst du stattdessen in den Bus, siehst du nach der Abfahrt kurz Oda bei Zenta. Nach dem Zeitsprung zum Dienstschluss legst du am Küchentisch 12 € in die Dose. Jetzt sind es 50 €. Eine spielbare Strecke nach Eisenried ist in diesem Auftakt nicht enthalten.
5. Lies Zentas Antwort mit **B**. Willst du den anderen Weg probieren, beginne mit **N** und **Enter** von vorn. Verpasst du den Werkbus, fährt die Vertretung und Tobi trägt selbst das Frühstück.

Die Datei `user://besenrein_102.json` enthält den zuletzt erreichten Stand. Ein bestätigter Neustart ersetzt nur diesen Spielstand. Die versteckte Prüfung nutzt eigene Dateien. Bei Raumwechseln wechselt die Kamera direkt. Die übrigen Kapitel der [Story-Bible](../story-bible.md) sind Entwürfe.

## Fahrprobe am Werkring

Der Riedl 26 steht am Güterufer im Westwerk bereit. Die Straße ist eine geschlossene Schleife von rund 951 Metern. Für einen Eindruck vom Fahrwerk zuerst bis 50 km/h beschleunigen, dann vor dem ersten Bogen kurz einlenken und die Handbremse antippen. Beim Loslassen gegenlenken.

Unter Windows startet **Werkring.cmd** die bisherige Fahrprobe. Im Editor `werkring.tscn` öffnen und F6 drücken.

| Taste | Funktion |
| --- | --- |
| W oder Pfeil aufwärts | Gas geben. Beim Rückwärtsfahren zuerst anhalten. |
| S oder Pfeil abwärts | Bremsen. Im Stand etwa eine Drittelsekunde weiter halten, um rückwärts zu fahren. |
| A / D oder Pfeile links / rechts | Lenken |
| Leertaste | Handbremse hinten. Kurz ziehen, loslassen und gegenlenken. |
| C halten | Nach hinten schauen |
| V | Zwischen drei Kameraabständen wechseln |
| H | Instrumente aus- und einblenden |
| R | Wagen am Start aufstellen |
| Alt + F4 oder F8 im Editor | Fahrt beenden |

Die Kamera folgt dem Wagen. Auf dem Ring gibt es noch keinen Ausstieg und kein gewertetes Rennen. Werksgebäude und Ufer sind Kulisse.

## Verdeckte Spielprüfung unter Windows

Vom Stamm des Repositorys mit dem Pfad zur Godot-Programmdatei in der Umgebungsvariable GODOT ausführen.

```powershell
python Tools/teste_godot_verdeckt.py "$env:GODOT" --audio-driver Dummy --path Lalaberg --resolution 1280x720 --fixed-fps 60 --log-file "$env:TEMP/102.log" -- --morgenprobe "--bilder=$env:TEMP/"
```

Die Prüfung verwendet echte Spielaktionen, speichert Bilder und meldet `MORGEN ENDE` samt Fehlerzahl. Die festgesetzte Simulationszeit dient dem reproduzierbaren Ablauf.
