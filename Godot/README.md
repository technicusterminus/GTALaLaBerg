# GTA LaLaBerg in Godot 4.5

Landsberg am Lech als begeh- und befahrbare Stadt mit einer Geschichte: dem
**Farbkrieg**. Dies ist die Godot-Umsetzung; die Quelldaten liegen in
`Content/SourceData` (Git LFS), die Geschichte in `Tools/drehbuch`.

## Starten

```bash
git lfs pull --include="Content/SourceData/**"
python3 Tools/konvertiere_sektoren.py      # braucht numpy, erzeugt Godot/daten
godot --headless --editor --path Godot --import
godot --path Godot                         # oder den Ordner Godot/ im Editor öffnen
```

Mit bereits erzeugten Stadtdaten den Konverter und den Import erneut ausführen, damit Godot
Fassaden-UVs, Stadttexturen, Pflanzen und Leitlinien lädt.

Die Hauptgeschichte beginnt von selbst: Du wachst im Klinikum auf.

## Steuerung

| Taste | Aktion |
|---|---|
| WASD / Pfeile | gehen bzw. fahren |
| Strg oder linker Stickdruck (L3) | ducken und aufstehen, in der Hocke mit WASD oder dem Stick schleichen |
| Alt oder Steuerkreuz ↓ halten | aufrecht leise gehen |
| 0 | Waffe wegstecken oder wieder hervorholen |
| C oder am Gamepad B / Kreis | Nahkampf zu Fuß. Am Gamepad ohne Gegenüber nachladen |
| H oder linker Stickdruck (L3) im Auto | hupen |
| Maus | Kamera; linke Maustaste schießt |
| Shift, Leertaste | rennen, springen (im Auto: Handbremse) |
| Leertaste beim Schwimmen | Richtung Ufer schauen und kurz drücken. Bis 2,25 m sucht die Figur nach einem freien Ausstieg. Im freien Wasser mit W vorwärts springen, mit Shift weiter. |
| 1 bis 8 | Pistole, MP, Schrotflinte, Werfer, Präzisionsgewehr, Karabiner, Revolver, Schnellfeuerpistole |
| Tab oder LB halten | Waffenrad öffnen, beim Loslassen Auswahl übernehmen |
| Rechte Maustaste oder LT | zielen, mit dem Präzisionsgewehr durchs Fernrohr schauen |
| Mausrad oder Steuerkreuz ↑ im Fernrohr | Zoom in drei Stufen verstellen |
| Linke Maustaste oder RT halten | im Spiel eine Serie abgeben, zum Beenden loslassen |
| F | ein- und aussteigen; ein KI-Auto zu nehmen ist Diebstahl |
| E | ansprechbare Passanten in Blickrichtung begrüßen, auch auf Stadtspaziergängen und in Wohnhöfen |
| R oder Mausrad im Wagen | Sender wechseln. Beim ersten Einschalten jedes Senders pro Spielsitzung läuft die Begrüßung. |
| ↑ ↓ Enter | im Laden wählen und kaufen |
| B oder Y / Dreieck halten | an der Kasse im Spiel einen Überfall starten |
| B I N I tippen | 10.000.000 € Spielgeld erhalten |
| Enter, Leertaste, Klick | im Film zur nächsten Zeile |
| 1 bis 3 | im Film eine Entscheidung treffen |
| Esc | Maus freigeben |

### Spielcode BINI

Tippe beim Spielen **B I N I** nacheinander. Du musst kein Menü öffnen
und nicht auf Enter drücken. Nach dem letzten I stehen 10.000.000 €
mehr auf dem Spielkonto. Der Bonus wird gespeichert. Er funktioniert
wiederholt, auch im Auto. Groß- und Kleinbuchstaben zählen gleich.
Lass zwischen zwei Buchstaben höchstens fünf Sekunden vergehen.
N allein schaltet den Regen weiterhin um.

### Ausrüstung und Geschäfte

Alle acht Plätze im Waffenrad sind ab Spielbeginn gefüllt. Das gilt auch
für ältere Spielstände. Der Laden zeigt bereits vorhandene Ausrüstung an
und zieht dafür kein Geld ab. Beim Schießen fliegen die leeren Hülsen
heraus, springen auf dem Boden auf und bleiben kurz liegen. Beim Revolver
fallen sie erst beim Nachladen heraus. Der Werfer hat keine Hülsen.

Mit E betrittst du den Markt, den Waffenladen am Bahnhof oder
„Lech & Leinen“ am Hauptplatz. Halte an der Kasse B oder die obere
Gamepad-Taste zwei Sekunden lang. Vorher loslassen oder weggehen
bricht den Überfall ab. Bei Erfolg gibt es Spielgeld und mindestens
zwei Fahndungssterne. Die Kasse dieses Geschäfts bleibt dann
100 Spielsekunden gesperrt. Du kannst jederzeit wieder hinausgehen.

### Auf leisen Sohlen

Eine niedrige Öffnung lässt sich in der Hocke durchqueren. Erst bei
genügend Platz richtet sich die Figur mit Strg oder L3 wieder auf.
Ein Sprung richtet sie ebenfalls nur bei freiem Platz auf.
In der Hocke bleiben Kamera und Zielhöhe unten. Aufrecht und geduckt
entfallen beim Schleichen die normalen Schrittgeräusche. Die Streifenwagen
prüfen die Sicht bis zur aktuellen Augenhöhe der Figur.

### Bürgerinitiative „Ruhe jetzt!“

Am Fliederweg stehen drei Leute mit Schildern. Halte in ihrer Nähe an,
hupe einmal zum Start und folge den Zurufen. Ein Versehen kostet nur
die laufende Runde. Die drei Runden ergeben zusammen eine einmalige
Prämie von 73 €. Wer aussteigt oder wegfährt, beendet die Begegnung.
Andere Aufträge laufen dabei weiter.

## Was drin ist

**Stadt.** 90 Sektoren, nach Entfernung nachgeladen, mit Kollision (`stadt.gd`).
Fassaden mit Fensterläden, Schaufenstern und gemauerten Sockeln. Am Hauptplatz, am Klinikum
und am Lech stehen eigene Pflanzungen. Die Wiesen und Baumkronen folgen den
Stadtsektoren. Über der Stadt fliegen Vogelschwärme und ein Passagierflugzeug.

**Hauptplatz.** Die Fassadenachsen folgen den amtlichen LoD2-Gebäuden. Rathaus 152,
die Nachbarhäuser und ausgewählte Ladenfronten orientieren sich an den Ortsfotos.
Der Giebel, der Stuck, die Fensterrahmen und die Portale des Rathauses sind modelliert.
Bei weniger gut dokumentierten Läden sind Name und Auslage frei gestaltet.
Die Fotos dienten als Vorlage für die Geometrie. [Stadt Landsberg](https://www.landsberg.de/tourismus/erlebnisse/sehenswuerdigkeiten/historisches-rathaus-hauptplatz/)
· [Schmalzturm und Platz von Uli Köhler](https://commons.wikimedia.org/wiki/File:Hauptplatz_mit_Schmalzturm_Landsberg_am_Lech.jpg)
· [Nordwestecke](https://commons.wikimedia.org/wiki/File:Hauptplatz_Landsberg_am_Lech_NW-Eck.jpg)

Am Hauptplatz führen eigene Wege zwischen Läden, Brunnen und Gassen. Wenn sich
Passanten begegnen, halten sie kurz an, drehen sich einander zu und antworten mit
Gesten, Mimik und Untertiteln. Nach Konvertierung und Import prüft
`godot --headless --path Godot -s res://pruefung/hauptplatz.gd` den Platzaufbau,
die E-Taste, Sichtschutz, Gesprächswechsel, Schaufensterbesuche und das Hinsetzen auf die Bänke.

**Wohnhof westlich des REWE.** An der Frieda-Weber-Straße folgen die Hausfronten den LoD2-Wandachsen. Hofpflaster, Fußwege und Gehölzsaum folgen dem DOP20. Haustüren, Vorhänge und Gartenzäune sind gestalterische Annäherungen. Mit `godot --headless --path Godot -s res://pruefung/frieda_weber.gd` lassen sich die Hausreihe und die Bodenübergänge an vier Teilstrecken bis zum Schulzugang überprüfen.

**Verkehr.** 70 KI-Autos auf Rundkursen, 214 Passanten, 1078 geparkte Autos
je Sektor als MultiMesh, 44 Ampeln mit Rot-Gelb und Räumzeit. KI-Autos bremsen vor Autos,
Rot, Kurven, dem Spieler und wartepflichtigen Kreuzungen (`verkehrsbremse.gd`).

**Kampf und Folgen.** Vier Paintball-Waffen, Farbkugeln mit Klecks und Wirkung im
Umkreis, Leben für Spieler, Passanten und Autos, Sturz- und Anprallschaden,
Krankenhaus mit Behandlungskosten. Die Polizei (`polizei.gd`) fahndet mit bis zu fünf
Sternen, schickt Streifen über den Straßengraphen, sucht, sperrt ab drei Sternen die
Straße und nimmt fest. Ab drei Sternen steigen aus einer Streife in der Nähe zwei Beamte
(`polizist.gd`) und laufen mit 5,5 m/s auf den Gesuchten zu (in Uniform: das Arbeiter-Modell, umgefärbt); wer erreicht wird, ist
festgenommen. Mit dem Wagen davonfahren geht, Paintball-Treffer werfen sie kurz aus dem Tritt.

**Sonderfahrzeuge.** `sonderfahrzeug.gd`: ein Panzer (W/S fahren, A/D drehen, der Turm
folgt dem Blick, Maus links feuert alle drei Sekunden eine Großkaliber-Farbkugel) und ein
Hubschrauber (Leertaste steigen, W/S fliegen, A/D drehen). Beide stehen in der Stadt und
werden mit F bestiegen; Aussteigen nur am Boden.

**Überholen.** Steht ein Hindernis (stehendes Auto oder der Spieler im Wagen) länger als zwei
Sekunden vor einem KI-Auto, die Gegenspur ist 45 m weit frei und keine rote Ampel in Sicht, schert
das Auto aus, fährt 25 % schneller vorbei und ordnet sich wieder ein (`verkehrsauto.gd`,
`verkehrsbremse.gd`).

**Wirtschaft.** Aufträge in sechs Arten (Lieferung, Taxi, Rennen, Verfolgung,
Krankenwagen, Streife), Paintball-Laden, Lackiererei, ein Konto mit Spielstand, Werten
(Ausdauer, Zielsicherheit, Fahren, Ruf), Fundstücken und Merkern.

**Geräusche.** `klaenge.gd` spielt Explosionen, Einschläge, Unfälle, Feuer, Wasser, Schritte und Hupen aus
`strecke/klaenge.bin` (`Tools/baue_klaenge.py`, in Sekunden neu gerechnet). Häufige Klänge haben mehrere Fassungen,
ein ferner Knall kommt mit Schallgeschwindigkeit an. `untergrund.gd` sagt, ob man auf Gras, Kies oder Asphalt
steht. Prüfung: `pruefung/klaenge.gd`. Was es dort gibt, geht den Dateien aus `Tools/Sounds` vor.

**Ton und Radio.** `ton.gd` spielt die Klänge aus `Tools/Sounds` (Motor nach Tempo, Schuss je
Waffe, Klecks, Sirene der Streifen, Rotor, Panzerdiesel, Schritte). `radio.gd` ist das
Autoradio. Auf Aus folgen Elektronische Nachtfahrt, Blasmusik, Klassik und Lech. Die Musik erzeugt
`Tools/erzeuge_radio.py` mit Googles Lyria 3 über OpenRouter (Schlüssel
`OPENROUTER_API_KEY`, ein Song etwa 0,08 USD) nach `Godot/daten/radio`; ohne die Dateien
laufen die gerechneten Schleifen.
Die 78 Sprachaufnahmen in `daten/radio_sprache` stammen aus dem LFS-Ordner
`Content/SourceData/Generiert/radio_sprache`. Bei einem unvollständigen
Konverterlauf liest das Spiel fehlende Ansagen auch direkt aus diesem Ordner.
Zwischen den Titeln sprechen vier Moderatoren, dazu Werbung und Nachrichten. Taten des Spielers
unterbrechen die Musik nach 14 Sekunden als Eilmeldung. Texte: `Tools/radio_texte.json`, Stimmen:
`Tools/erzeuge_radio_sprache.py`. Prüfungen ohne Stadt: `pruefung/radio.gd` (Ablauf) und
`pruefung/radio_pegel.gd` (alle Clips ladbar, gleich laut; `--schreibe` legt `audio/radio_pegel.json` neu an).

**Stadtgespräche.** Die Stimmen kommen räumlich aus der Richtung der
sprechenden Person. Ein Gespräch mit E hat Vorrang. Die Aufnahmen liegen
unter `audio/stadtstimmen`. Die [Quellen und Prüfschritte](audio/stadtstimmen/QUELLEN.md)
beschreiben die Synthese und den Abgleich mit den Untertiteln.

**Schießbude.** `schiessbude.gd`: wer zu Fuß in den orangen Ring tritt, startet eine Runde
von 30 Sekunden. Sechs Scheiben klappen hoch (höchstens drei zugleich); jede Paintball-Kugel,
die eine trifft, zählt 20 €. Die Bestleistung steht im Konto.

**Aussehen (mit OpenRouter).** Die Konzeptbilder und mehrere Assets entstanden mit Bildmodellen
über OpenRouter (`Tools/ueberarbeite_bild.py`, Ergebnisse in `Docs/Konzept/`):
- *Texturen* für Dachziegel, Putz, Pflaster, Wiese und Laub (`Godot/texturen/*.jpg`), nahtlos
  gemacht und im Shader `flach.gdshader` (Stile Fassade, Dach, Pflaster, Gelände) benutzt.
- *Fassaden*: drei vom Bildmodell erzeugte Fensterfelder (Sprossenfenster mit Läden, Rundbogen,
  Blumenkasten; `texturen/fenster_*.jpg`) wiederholen sich je Zelle von 2,15 × 3,2 m auf allen
  Wänden; der neutrale Putz nimmt eine Hausfarbe an (Creme, Ocker, Gelb, Lachs, Graugrün). Ohne
  die Texturen zeichnet der Shader die Fenster selbst.
- *Bäume* (`baeume.gd`): Der Konverter ersetzt die Kegelnetze durch Instanzen; Laubbäume haben
  runde Kronen aus mehreren Kugeln, Nadelbäume gestapelte Kegel.
- *Straßenmöbel* (`strassenmoebel.gd`): Laternen, Straßenbäume und Sträucher entlang des
  Straßennetzes, per Bodenstrahl nur dort, wo wirklich Boden ist.
- *Autos* (`wagenmesh.gd`): Karosserie mit glatten Normalen aus den Umrissen einer vom Bildmodell
  gezeichneten Konstruktionszeichnung (`Tools/baue_auto_profil.py`, Daten in
  `Tools/Modelle/auto_profil.json`), mit Glas, Rädern, Leuchten und Spiegeln.

**Relief.** Die Geländedaten sind echtes Höhenrelief (2 bis 66 m) und wirkten im Spiel viel zu steil.
`Tools/hoehen.py` staucht es beim Umrechnen (`LALABERG_RELIEF`, Standard 0,4, 1,0 schaltet es
aus): Bodenpunkte (Boden, Straßen, Plätze, Wasser) werden um diesen Faktor gestaucht, alles, was am
Ort steht (Häuser, Bäume, Routen, Ampeln, Netz, Startpunkt), um dieselbe Verschiebung. Straßen
über 20° Neigung: 0,8 % → 0 %, Plätze 7,7 % → 0,4 %.

**Sprache und Musik (OpenRouter).** `Tools/erzeuge_sprache.py` vertont alle 250 Dialog- und
Funkzeilen mit `gpt-audio-mini` (je Figur eine Stimme), `Tools/erzeuge_musik.py` erzeugt vier
Stücke mit Lyria (Menü, Fahrt, Hubschrauber, Verfolgung). Das Kino (`kino.gd`) spielt die Zeilen,
`musik.gd` wählt das Stück nach Lage. Die Dateien liegen in `Godot/daten/sprache` und
`Godot/daten/musik` (nicht im Repo; ohne sie bleibt es stumm).

**Leistung.** Der Bildlauf misst je Screenshot Zeichenaufrufe und Dreiecke (`LALABERG_LAST`).
Baumkronen haben eine Nah- (bis 140 m, mit Schatten) und eine Fernstufe, geparkte Autos sind
vereinfacht und bis 380 m sichtbar, Schatten reichen 180 m. Am Bayertor: rund 2 Mio. statt
12 Mio. Dreiecke, 1000 statt 1800 Aufrufe.

**Straßenraum.** Der Konverter setzt Bordsteine an die Ränder der Fahrbahn (nicht an Nähte
zwischen Straßenstücken und nicht in der Altstadt) und entfernt Gehwegstreifen, die in den
Quelldaten über der Fahrbahn liegen. Läden haben Schaufenster, Sockel Naturstein, Türen Holz.

**Altstadt.** Innerhalb des Altstadt-Rechtecks tragen die Wände Fachwerk (vier Module vom
Bildmodell, kräftige Hausfarben) und die Straßen Kopfsteinpflaster (`flach.gdshader`).

**Farbdosen.** `farbdosen.gd` stellt fünfzig Dosen mit festem Zufall in das Straßennetz
(mindestens 90 m auseinander); Einsammeln bringt 25 €, jede zehnte einen Staffelpreis.

**Reviere.** Vier Reviere mit je vier Wahrzeichen-Säulen, Bewährung, Ruf und einem Kopf
der Mannschaft, den man stellen muss (`revier.gd`).

**Drehbuch.** `drehbuch.gd` führt Missionen aus Stufen aus; `kino.gd` spielt Szenen mit
Kamerafahrten, Letterbox, Untertiteln, Figuren, Titelkarten, Funk und Entscheidungen.
Die Hauptgeschichte hat 22 Missionen, 54 Szenen, 244 Zeilen Dialog und drei Enden; dazu
kommen 22 Nebenaufträge der Mannschaften. Das lesbare Skript steht in
[`Docs/Drehbuch.md`](../Docs/Drehbuch.md).

## Die Geschichte ändern

Das Drehbuch entsteht aus Python-Modulen in `Tools/drehbuch/` (nicht die JSON von Hand
bearbeiten):

```bash
python3 Tools/drehbuch/schreibe.py         # prüft die Daten, schreibt drehbuch.json und Docs/Drehbuch.md
python3 Tools/konvertiere_sektoren.py      # kopiert alles nach Godot/daten
```

Beim Schreiben wird geprüft: jede Kennung ist eindeutig, jede Voraussetzung existiert,
es gibt keine Zyklen, jeder Ortsname steht in `orte.json`, jede Figur ist bekannt.
Stufenarten: `hin`, `bring`, `markiere`, `stelle`, `halte`, `im_wagen`, `warte_revier`
(Spiel) und `szene`, `titel`, `funk`, `wahl`, `wenn`, `setze`, `gib` (Film und Zustand).

## Prüfen

Rauchtest ohne Fenster (endet nach rund zwei Minuten, Exit-Code 0 nur, wenn alles stimmt):

```bash
godot --path Godot --headless -- --rauchtest
```

Er prüft unter anderem: Boden und Kollision, Konto, Treffer auf Passanten und Autos,
Krankenhaus, Fahndung bis zur Festnahme, Straßensperre, Ampelplan und Bremsen, Aufträge,
Laden und Lackiererei, Verfolgung, Reviernahme und die ganze Hauptgeschichte im
Zeitraffer mit allen drei Enden (über 70 Prüfungen (`welt_rauchtest.gd`), `LALABERG_PRUEFUNG ... ok=`).

Bilder (nicht headless; ohne GPU mit Software-OpenGL unter Xvfb):

```bash
xvfb-run godot --rendering-method gl_compatibility --rendering-driver opengl3 \
  --path Godot -- --rauchtest --bild=bild.png         # Spielbild nach 15 s
xvfb-run godot --rendering-method gl_compatibility --rendering-driver opengl3 \
  --path Godot -- --filmtest --bild=film.png          # vier Bilder aus dem Prolog
```

`--ohneschatten` schaltet die Sonnenschatten ab (zum Eingrenzen von Bildfehlern).
Rauch- und Filmtest schreiben nur in eine eigene Spielstanddatei.

### Bildzeiten vom westlichen Stadtrand bis zum Bayertor

Im Repository-Stamm unter Windows laufen diese beiden Tests auf einem eigenen
Desktop ohne Mausfang, Ton oder Zugriff auf den Spielstand. `$godot` enthält
den vollständigen Pfad zur Godot-EXE. Für Vergleichsmessungen dieselbe Hardware,
Fenstergröße und Renderer-Einstellung verwenden und beide Tests nacheinander ausführen.

```powershell
python Tools/teste_godot_verdeckt.py $godot --path Godot --resolution 1600x900 --log-file "$PWD/querfahrt.log" -s res://pruefung/querfahrt.gd
python Tools/teste_godot_verdeckt.py $godot --path Godot --resolution 1600x900 --log-file "$PWD/stadtfahrt.log" -s res://pruefung/stadtfahrt.gd -- --ladeprofil
```

Die Querfahrt führt den Wagen mit 20 m/s entlang einer 3,91 km langen Linie
mit Abstecher zur Klinik. Sie beginnt am westlichsten Netzknoten der Route mit
durchgehendem Straßenboden. Verkehr, Vegetation, Nachladen und die normale
dynamische Auflösung bleiben aktiv. Der Zeitgeber misst die realen Abstände
zwischen gerenderten Bildern. Bei langen Pausen ist nur der Wegvorschub auf
zwei Meter pro Bild begrenzt. Die zweite Messung prüft die Fahrphysik auf
drei kurzen Strecken.

In den `QUER`-Zeilen zählt `Budget` die Bilder über 33,33 ms im Verhältnis zu
allen Bildern. `P95` und `P99` sind Bildzeiten in Millisekunden. `Skala`
ist der kleinste bisher verwendete Auflösungsfaktor. Die Querfahrt meldet
nur dann Erfolg, wenn jedes Bild im Zeitbudget bleibt und alle Bodenproben
treffen. `RUCKLER` vermerkt Pausen über 125 ms. Die Sektorliste zeigt die
gleichzeitig aktiven Ladeaufträge und lässt allein keinen Rückschluss auf
die Ursache zu.

### Grafik manuell prüfen

1. Nach Konvertierung und Import den Prolog starten. Beim Kameraflug am Klinikum
   den vorspringenden Glaseingang, die gelb-blauen Fensterbänder und den
   Karl-Mohrenweis-Platz prüfen. Aus der Nähe werden Äste und einzelne Blattgruppen
   der Laubbäume sichtbar.
2. Zum Hauptplatz fahren und vom Marienbrunnen in Richtung Historisches Rathaus
   blicken. Die Platzfront hat fünf Fensterachsen, drei Torbögen und helle Stuckdetails.
   An den Nachbarhäusern sind Fensterläden, Schaufenster und Steinsockel sichtbar.
3. Auf einer Hauptstraße prüfen, ob Leitlinien der Fahrbahn folgen und vor
   Kreuzungen aussetzen. Eine Ampel soll abseits der Fahrbahn stehen und von
   Rot über Rot-Gelb zu Grün und anschließend Gelb wechseln.
4. Am Lech die Uferpflanzung und die Wasseroberfläche aus der Nähe ansehen.
   Für einen zweiten Durchlauf `--rendering-method gl_compatibility` ergänzen.
5. Am Hindenburgring die Straßenfassade des historischen JVA-Torbaus ansehen.
   Rundtürme, Kupferhauben, Walmdach und die beiden Fensterreihen müssen aus
   Straßenperspektive als zusammenhängender Bau wirken.
6. An der Platanenstraße den Rundbau, den roten Ganztagsanbau und die Turnhalle
   prüfen. Hinter der Halle folgen Sportfeld und Laufbahn. Im Schulhof sind das
   rote Spielfeld, der Teich und die verbindenden Wege sichtbar.
7. Von der Breslauer Straße über den REWE-Parkplatz und die Klinikzufahrt zur
   Bürgermeister-Dr.-Hartmann-Straße fahren. Marktfront, Stellplätze, Grüninseln,
   Kinderhaus und Pflegeschule lassen sich entlang dieser Strecke ansehen.
   Weiter südlich stehen die Flachdachhäuser neben den älteren Satteldachhäusern.
8. An der Waldheimer Straße zur Katharinenschule fahren und vom Sportfeld auf
   die Hofseite schauen. Steildach, Gauben und Fassadenuhr sind von dort sichtbar.
9. Vom REWE entlang der Breslauer Straße über Römerhang, Von-den-Hoff-Straße
   und Mühlweg bis zum Danziger Platz fahren. Mittelinseln, Radweg, Haltestellen
   und Querungsmarkierungen folgen dem Verlauf der vorhandenen Straße.
10. Am Danziger Platz die getrennten Zuläufe, Abbiegespuren, Inseln und Furten
    ansehen. Weiter über die Katharinenstraße zur Karolinenbrücke fahren. Roter
    Radstreifen, Gehwege, Brückenköpfe und Fahrbahn sollen durchgehend sein.
11. Von der Karolinenbrücke aus prüfen, ob das Westufer begrünt und die
    Altstadtkante gemauert erscheint. Mit Forward+ spiegeln sich die Brücke und
    die Altstadt im Wasser. Weiter flussabwärts unterscheiden sich Lady-Herkomer-Steg,
    Lechsteg und Sandauer Brücke an Deckbreite, Tragwerk und Geländern.

Referenzen zum Bestandsbau des Klinikums sind das [Eingangsfoto des Klinikums
von 2025](https://www.klinikum-landsberg.de/wp-content/uploads/Umwelterklaerung-2025_Klinikum-Landsberg-am-Lech.pdf)
und das [Luftbild des Karl-Mohrenweis-Platzes](https://www.kreisbote.de/lokales/landsberg/klinikum-landsberg-benennt-vorplatz-nach-spd-stadtrat-seinen-standort-verdankt-11131899.html).
Beim JVA-Torbau stammen Standort und Fassadenachse aus den Stadtdaten.
Die Form der öffentlich sichtbaren Details folgt dem
[Foto des Eingangsgebäudes](https://commons.wikimedia.org/wiki/File:JVA_Landsberg_Lech_-_Eingangsgeb%C3%A4ude.JPG).
Die Stadtdaten liefern auch die Umrisse für das Dach des historischen Hauptbaus
und die Gebäude der Platanenschule. Für Dächer und Freiflächen der Schule dienten
die [Schulseite](https://www.platanenschule-landsberg.de/%C3%BCber-uns/) und das
[amtliche Orthofoto](https://geodatenonline.bayern.de/geodatenonline/seiten/wms_dop20cm)
als Referenz. Dachaufbauten und Ausstattung sind visuell angenähert.

An der Hartmannstraße und in der Katharinenvorstadt erzeugt der Konverter aus
abgezeichneten Flächen zwei Belagstexturen. Die Stadt behält ihre Gelände-
und Straßengeometrie. Stellplatzreihen, Plattenwege und Sportbeläge folgen
dem [amtlichen Orthofoto](https://geodatenonline.bayern.de/geodatenonline/seiten/wms_dop20cm).
Für Gebäude und Außenanlagen dienten die
[Bestandsfotos im Umweltbericht der Stadt](https://www.landsberg.de/fileadmin/user_upload/download/Rathaus-Bauleitplanung/Bebauungsplanentwurf_2450_Klinikum_UMWELTBERICHT.pdf#page=23),
die [Marktseite](https://www.rewe.de/marktseite/landsberg-am-lech/461688/rewe-markt-breslauer-str-27/),
die [Seite des Kinderhauses](https://www.landsberg.de/rathaus/meine-stadt/kinderbetreuung/kinderhaus-an-der-roemerauterrasse/)
und das [Hoffoto der Katharinenschule](https://www.katharinenschule-landsberg.de/).
Fassaden und Hofausstattung sind modelliert und auf den vorhandenen
Gebäudegrundrissen bzw. auf dem Gelände eingepasst.

Für die Breslauer Straße orientieren sich Lage und Abfolge von Inseln und
Querungen am amtlichen Orthofoto und am
[Umbau der Stadt](https://www.landsberg.de/rathaus/aktuelles/pressemitteilungen/lob-fuer-umbau-der-breslauer-strasse/).
Der Konverter erzeugt dafür eine schmale, entlang des Straßenzugs ausgerichtete
Belagstextur. Das Straßennetz liefert die Fahrbahnhöhen und Verkehrsampeln für
den Abschnitt.

Für Danziger Platz, Katharinenstraße und Lechufer wurden Fahrbahnränder,
Inseln und Wege anhand des [amtlichen Orthofotos](https://geodatenonline.bayern.de/geodatenonline/seiten/wms_dop20cm)
eingepasst. Am Lech wurden die vier Lechquerungen gemäß dem
[Landsberger Stadtplan](https://www.landsberg.de/fileadmin/user_upload/download/Tourismus-Stadtfuehrungen/LLbrosch_stadtfuehrungen_ONLINE_2025.pdf)
modelliert. Brückenbreiten und sichtbare Bauformen orientieren sich an den
[Aufnahmen der Karolinen- und Sandauer Brücke](https://www.karl-gotsch.de/Album/D_S_andere.htm),
den [Bauangaben zum Lady-Herkomer-Steg](https://www.gls.at/DE/verkehrswegebau?inhaltID=534)
und dem [Foto des Lechstegs](https://commons.wikimedia.org/wiki/File:Landsberg_am_Lech,_Lechsteg.JPG).
Das [Karolinenwehr](https://www.landsberg.de/tourismus/erlebnisse/sehenswuerdigkeiten/lechwehr/)
liegt modelliert zwischen den beiden Uferbereichen.

Kleinere Bach- und Bahnquerungen greifen auf die in der Karte liegenden
Brückenachsen von [© OpenStreetMap-Mitwirkenden](https://www.openstreetmap.org/copyright)
zurück. Deckhöhen und Geländerdetails sind dort aus Gelände und Bildmaterial
angenähert. Die A96-Lechbrücke liegt außerhalb der bebauten Spielkarte.

## Noch offen gegenüber der Unreal-Version

Stand der Unreal-Version: Git-Historie, Commit `dea4cec`; ihre Dokumentation steht
in `Docs/Unreal-Archiv/README-Unreal-Archiv.md`.

- Insassen in den Autos (die Scheiben sind im Flachstil undurchsichtig, ein Fahrer wäre unsichtbar)
- Vereinfachte Silhouetten bei fernen Passanten
- Keine Bildraten- oder Größenmessung gegenüber Unreal

## Hinweise

- Godot 4.5.1 lädt die Stadt auch im Headless-Rauchtest. Die Ansichten von
  Danziger Platz und Lech wurden unter Windows mit Vulkan und Forward+ geprüft.
- Die Dreiecks-Wicklung wird im Konverter gedreht (siehe dessen Kopf); ohne das trägt
  der Boden von oben nicht.
- `AnimatableBody3D` mit `sync_to_physics` liest `global_position` nach dem Setzen noch
  bis zum nächsten Physikbild mit dem alten Wert; `Verkehrsauto.position_jetzt()` ist
  deshalb die verlässliche Position.
- Fahrzeuge brauchen die eingebaute Physik (`VehicleBody3D`), nicht Jolt.
- Für einen Export müssen `*.msh,*.col,*.json` im Export-Filter für Nicht-Ressourcen
  stehen, sonst fehlen die Stadtdaten im Build.
- `drehbuch.json` ist bewusst nicht in Git LFS (siehe `.gitattributes`).

## Flugplatz Geratshof und Lech

Mit `-- --geratshof` beginnt der Freiflug in der roten Maschine. Beim normalen
Spielstart führt die Südkarte nach Geratshof bei Unterdießen. Die Graspiste ist
auch mit dem Auto erreichbar. Die Karte zeigt dort außerhalb des Straßennetzes
die Luftlinie. Die blaue Maschine steht seitlich auf dem Vorfeld.

Mit `LaLaBerg testen.cmd` startet das freie Spiel ohne Dialog. Am Klinikum
umdrehen und zum hellen Taxi mit dem gelben Dachschild gehen. F startet
die kostenlose Fahrt zum Flugplatz. Zwischen Abfahrt und Ankunft liegt
eine kurze Reiseblende. Auf dem Vorfeld mit F in Falkenrot einsteigen.
Die blaue Lechblau und der Schulheli werden nach allen drei bestandenen
Flugübungen frei. Der Rettungsheli am Klinikum ist davon unabhängig.

- W gibt Schub, A und D lenken. Mit gedrückter Leertaste nach dem Anrollen abheben.
  Zum Sinken den Schub wegnehmen, mit S stärker sinken und am Boden bremsen.
- 1 startet den Steigflug mit drei Toren, 2 den Lechbogen mit acht Toren.
  Durch das goldene Tor in Flugrichtung fliegen. Ein Fehlanflug kostet 150 Punkte.
  Nach drei Fehlanflügen oder zwei Minuten endet die Runde.
- 3 startet im Endanflug. Im Kreis sanft aufsetzen, mit S anhalten.
  Abstand zum Ziel, Sinkgeschwindigkeit und Zeit bestimmen die Punkte.
- R wiederholt die Übung. 0 startet einen neuen Freiflug. Bestwerte liegen
  getrennt vom Spielstand in `user://flugschule.cfg`.
- Mit F am Boden im Stand ein- und aussteigen oder ab 25 m Höhe abspringen.
  Im Freifall die Leertaste erneut drücken. A und D lenken, S fängt die Landung ab.
  Nach sicherer Landung führen 18 Sekunden lang R oder Steuerkreuz oben zur Piste zurück.
- Am Xbox-Pad lenkt der linke Stick und regelt den Schub. RT steigt, Y steigt
  aus oder springt ab, X öffnet den Schirm. Das Steuerkreuz wählt links, oben,
  rechts die Übungen 1 bis 3 und unten den Freiflug. A wiederholt die Übung.

Die Graspiste folgt der Flurkarte. Geräte, Flugzeuge und Übungswege sind eigene
Spielgestaltung. [Quellen der Süderweiterung](strecke/fuchstal/Quellen.md).
Die Flachwasserzonen werden mit `python Tools/erzeuge_ufermaske.py` aus den
konvertierten Wasserflächen erzeugt. Die beiden erweiterten Uferabschnitte
liegen bei der Karolinenbrücke.

## Flur, Uferpfade und Deckung

Die Flurkarte gibt die Grundstücke und ihre Ausrichtung vor. Feldfrüchte,
Hecken, Obstbäume und Strohrollen sind eine eigene Ausgestaltung. Jenseits
des Geländerasters schließt eine rein sichtbare Hügelkulisse den Horizont.

Für die Neuerzeugung nach Kartenänderungen werden NumPy, Pillow und für den
Wegzuschnitt Shapely ab 2.1 mit GEOS ab 3.10 benötigt. Im Projektstamm in
dieser Reihenfolge ausführen.

```text
python Tools/erzeuge_flurkarte.py
python Tools/erzeuge_flurholz.py
python Tools/erzeuge_flurweite.py
python Tools/erzeuge_lechrand.py
python Tools/erzeuge_weganschluss.py
```

Der letzte Schritt benötigt die konvertierten Sektoren, den Bahneinschnitt
und die Straßenprofile. Danach die Bodenpakete mit Grafiktreiber erneuern.
Den verdeckten Testhelfer unter Windows auch für das Backen verwenden.
`GODOT` bezeichnet hier den Pfad zur ausführbaren Datei.

```powershell
python Tools/teste_godot_verdeckt.py $env:GODOT --audio-driver Dummy --path Godot --script ../Tools/backe_bodenpakete.gd
python Tools/teste_godot_verdeckt.py $env:GODOT --audio-driver Dummy --path Godot --script res://pruefung/landschaft.gd -- --spielbeginn=frei --geratshof --lichtreihe --pfade "--bild=$env:TEMP/flur"
```

Der Pfadtest vergleicht den Belag mit dem tatsächlichen Laufboden per
Höhenabfrage. `pruefung/parktest.gd` prüft die Belegung, das Anlaufen, die
Hocke, das Aufrichten und die Übernahme eines Autos. `pruefung/alltagstest.gd`
prüft das Fernrohr mit Maus und Gamepad sowie Treffer, Festnahme und
Hindernisse im Nahkampf. Beide starten mit `-- --spielbeginn=frei` und
einem eigenen Bildpräfix.

## Fahrschule bei Geratshof

Mit einem fahrbereiten Pkw anhalten. Aktive Missionen, Fahndung und Aufträge
außer der automatischen Lieferung zuerst beenden. F6 startet den Slalom,
F7 das Zielbremsen. Dieselbe Taste wiederholt die Übung. G bringt Wagen und
Fahrer zum Ausgangsort zurück. Für den direkten Einstieg ins Training gibt
es den Spielparameter `--fahrschule`. Der Parcours steht nur während der
Übung auf der Graspiste.

* Im Slalom alle sechs Tore der Reihe nach durchfahren. Gelb markiert das
  nächste Tor. Jeder umgeworfene Kegel kostet zwei Sekunden.
* Beim Zielbremsen nach 60 m mit mindestens 40 km/h durch die Messstelle
  fahren. 30 m weiter mit der Wagenmitte an der weißen Linie anhalten und
  mindestens 0,6 Sekunden stehen bleiben. Höchstens 3,2 m davor oder dahinter
  und 2 m seitlich sind erlaubt. Jeder Meter Abstand zählt eine Sekunde.
* Die niedrigste Wertungszeit je Übung zählt. Der Testmodus greift weder
  lesend noch schreibend auf die persönlichen Bestzeiten zu.

Die Vollkarte setzt Ziele mit Maus und Gamepad auch am Rand. Im Waffenrad
(Tab oder LB halten) steht der aktuelle Magazinstand der markierten Waffe.
Die Tests dazu heißen `pruefung/kartenziele.gd`, `pruefung/radanzeige.gd`
und `pruefung/fahrschule.gd`. Letzterer benötigt `--fahrschule` und das
Testkonto des verdeckten Starters.

## Bgm.-Dr.-Hartmann-Straße 102

Die Haustür auf der REWE-Seite und die Glastür unter der Markise öffnen sich
beim Herangehen. Vom Eingang geht es rechts die Treppe hinauf. Für Küche,
Essplatz und Wohnzimmer links am Treppengeländer vorbeigehen. Vom Wohnzimmer
aus führt der rückwärtige Treppenlauf nach unten zum Training. E bleibt für
die Tiere, das Training und das Untersuchen des Schranks belegt. Am Fuß
der Kellertreppe links an der Hantelbank vorbei und hinter der Trennwand
rechts zum Schrank gehen. Sobald der Durchgang frei ist, lässt sich an der
Werkbank mit E der Vorrat auffüllen. Das Konto merkt sich die entdeckte
Kammer. Beim nächsten Spielstart gilt weiterhin der gewählte Startort.

Das Reiheneckhaus liegt direkt im Stadtsektor S_N4_N1. Der Außenumriss stammt
aus dem Spielgelände. Raumaufteilung und Möblierung sind frei gestaltet.
`hausschnitt.gd` hält die beiden Fassaden und den Keller im Gelände frei.
Nach einer Änderung des Schnitts muss das Bodenpaket neu gebacken werden.
Der Prüflauf in `pruefung/hausweg.gd` nutzt das Testkonto und die üblichen
Bewegungsaktionen. Mit `--nur-gehen` entfallen die festen Fotomotive.
Der zusätzliche Lauf `pruefung/heimkehr.gd` prüft Keller, Speicherstand,
Sektorwechsel und Rückkehr nach Klinik und Festnahme. Über den verdeckten
Teststarter mit `--fixed-fps 30` und `--spielbeginn=frei` ausführen. Für Bilder
einen Ausgabepräfix mit `--bild=` angeben. Die Zeitvorgabe dient nur der
Wiederholbarkeit der Laufprobe. Leistung separat mit `--fpsmessung` prüfen.

## Reifenservice in der Holzhauser Straße 12

Den zuletzt gefahrenen Wagen im Hof von Euromaster abstellen und aussteigen.
Die Glastür unter dem Vordach öffnet beim Herangehen. Am Tresen prüft E
den Wagen und ersetzt defekte Reifen. Der Wagen muss auf dem Hof stehen,
unbesetzt und noch reparierbar sein. Motor und Karosserie bleiben unverändert.

Der Kundenraum gehört zum Sektor S_N3_N1. Die Anordnung innen ist ein
Entwurf für das Spiel. Nach einem neuen Wandschnitt in `stadt.gd` die
Bodenpakete samt Wänden und Verzeichnis neu erstellen. Die Gehprüfung
`pruefung/werkstatt.gd` braucht das Testkonto und einen Schreibpfad mit
`--bild=`. Die Werkstatttore führen weiterhin in einen getrennten Bereich.

## Platanenschule am Sportplatz

Vom Rundbau führt der gepflasterte Hofweg zur grünen Eingangsblende.
Die zweiflügelige Tür öffnet und schließt selbsttätig. Rechts liegen die
Klassenräume, geradeaus die Bücherei und links die zweiläufige Treppe
zum Obergeschoss. Alle Wege liegen in der Stadt, ohne Raumwechsel und
ohne Aktionstaste. Der Grundriss und die Ausstattung sind ein Spielentwurf.
Rundbau und überdachter Gang bleiben Teil der Außenanlage.

`schulwand.gd` ersetzt Hof- und Sportplatzwand im Sektor S_N3_N2. Nach
Änderungen daran die Bodenpakete samt Wänden und Verzeichnis neu backen.
`pruefung/schulweg.gd` läuft über den verdeckten Testhelfer mit Testkonto
und dem Argument `--bild=` samt Ausgabepfad und Dateipräfix. Der vollständige
Lauf fotografiert vier Licht- und Wetterlagen und geht ab dem Nachbarsektor
durch beide Stockwerke. `--nur-gehen` überspringt die festen Kameras,
`--nur-bilder` den Gehtest und `--vorher` fotografiert die Außenansichten.

## Streetball am Klinikum

Im Westen des Klinikums, hinter dem Parkplatz am Rasenplatz, liegt das blaue Feld mit zwei Körben. Auf **M** den orangefarbenen Ball bei „Streetball“ auswählen. Die Markierung führt zum offenen Tor im Südosten. Zu Fuß dort oder auf dem Spielfeld **E** drücken. Alternativ in der Figurenwahl **F8** oder **Y / △** drücken. Nach der Partie geht es zur ursprünglichen Ansicht zurück.

Im Menü mit den Pfeiltasten oder dem Steuerkreuz zwischen Duell, Mannschaft, Schwierigkeit und Geräten wechseln. **Tab / X** zeigt die Belegung. Mit Enter oder A starten. Für zwei Menschen eine Tastatur mit Maus und ein Gamepad oder zwei Gamepads verwenden. Im Team spielen die beiden Menschen gemeinsam gegen die KI.

| Aktion | Tastatur und Maus | Gamepad |
|---|---|---|
| Laufen und zielen | WASD und Maus | Linker und rechter Stick |
| Werfen | Linke Maustaste halten und im grünen Bereich lösen | RT / R2 |
| Passen | E | A / × |
| Springen | Leertaste | Y / △ |
| Block und Ball stehlen | Q und F | RB / R1 und X / □ |
| Crossover und Dribbeltrick | C und R | B / ○ und LB / L1 |
| Wurf antäuschen | Rechte Maustaste | LT / L2 |
| Pause | Esc | Start |

Der erste Spieler oder das erste Team mit 11 Punkten gewinnt. Außerhalb des Bogens zählt ein Treffer doppelt.

## Weitere Wege in der Stadt

- **Hauptplatz** – Durch die offene Tür bei „Lech & Leinen“ zwischen den beiden Schaufenstern gehen. Das Sortiment erscheint am Tresen. Mit den Pfeilen wählen und mit Enter kaufen. Das Geschäft über denselben Weg zu Fuß verlassen.
- **Klinikum** – An der Dachleiter mit E hinauf- oder hinuntersteigen. Erneut E kehrt die Richtung um. Der Rettungsheli ist sofort frei. Mit F einsteigen, mit gehaltener Leertaste abheben. W/S für Vorwärts- und Rückflug, A/D zum Drehen. Zum Landen die Leertaste loslassen und nach dem Aufsetzen mit F aussteigen.
- **Fuchstalbahn** – Am westlichen Bahnsteig in Landsberg auf die Sonderfahrt nach Unterdießen achten. Mit F an einer offenen Tür einsteigen. Zum Aussteigen am Halt erneut F drücken. Unterwegs springt die Leertaste bis kurz vor den nächsten Halt. Der Halt Geratshof liegt am Segelflugplatz mit Windenstart und Flugschule. Die Sonderfahrt über Ellighofen und Geratshof ist eine Spielidee. Die RB 69 bleibt separat.

Für die Entwicklung laufen die Prüfungen im separaten, stummen Testkonto ohne Mausfang. Mit einem gesetzten Pfad zur Godot-Programmdatei in `$exe` wird z. B. das Spiel am Platz aus der Projektwurzel wie folgt geprüft.

```powershell
python Tools/teste_godot_verdeckt.py "$exe" --audio-driver Dummy --path Godot --fixed-fps 30 --script res://pruefung/streetball.gd -- --spielbeginn=frei "--bild=$env:TEMP/Streetball"
```

Weitere Prüfungen im selben Ordner sind `ballhaltung.gd`, `trikots.gd`, `ballspiel.gd`, `geraete.gd`, `klinikweg.gd`, `ladenraub.gd`, `startverkehr.gd`, `altstadtkamera.gd`, `bodenkontakt.gd`, `fuchstalbahn.gd` und `segelflug.gd`.

## Klinikum am Karl-Mohrenweis-Platz

Unter dem gelben Band der Glasgalerie gerade auf die Schiebetüren zugehen. Beide Flügel öffnen sich von selbst. Die Kamera rückt näher, wenn du den Eingang erreichst. Hinter der grauen Matte liegt die Anmeldung, rechts der Wartebereich. Zum Verlassen wieder zum Schild „Ausgang“ gehen. Du bleibst mit derselben Figur in der Stadt. Personal und Wartebereich sind Teil der Kulisse. Der öffentlich zugängliche Bereich endet an der Anmeldung.

Der Zugang folgt der vorhandenen Nordfassade. Die Inneneinrichtung ist ein eigener Spielentwurf. Die Simulation bildet dort keine Behandlung und keine weiteren Stationen ab.

Der folgende verdeckte Test läuft mit Testkonto und freier Maus. Er stellt die Figur einmal auf den Vorplatz und geht dann zehnmal zum Tresen und zurück. `--nur-gehen` überspringt die festen Fotoansichten. `--kurz` prüft einen Besuch bei Tag.

```powershell
python Tools/teste_godot_verdeckt.py "$exe" --audio-driver Dummy --path Godot --fixed-fps 30 --script res://pruefung/klinikbesuch.gd -- --spielbeginn=frei "--bild=$env:TEMP/Klinik"
```

## Katharinenschule an der Waldheimer Straße

Auf dem Hof zwischen den Basketballkörben und dem Altbau das rote Vordach links von der großen Uhr suchen. Das helle Pflasterband führt bis zur automatischen Glastür. Geradeaus geht es durch die Garderobe zur Lernwerkstatt mit zwölf Arbeitsplätzen, der Lechtafel und dem Modell des Flusstals. Zum Verlassen dem Schild „Ausgang“ folgen. Du gehst den gesamten Weg in der Stadt, ohne Tastendruck an der Tür und ohne Szenenwechsel.

Der Eingang ist in die bestehende Gebäudewand eingelassen. Hinter der Tür ist ein eigener Spielgrundriss für das Erdgeschoss eingerichtet. Die übrigen Flügel und Obergeschosse sind geschlossen.

Nach einer Änderung am Zuschnitt von S_N2_P2 die Pakete für Boden und Wände mit `Tools/backe_bodenpakete.gd` neu berechnen. Die Wegprüfung benutzt ein Testkonto auf dem separaten Desktop. `--kurz` beschränkt sie auf einen Besuch bei Tag. Der normale Lauf fotografiert alle vier Licht- und Wetterlagen und geht zehnmal hinein und wieder hinaus.

```powershell
python Tools/teste_godot_verdeckt.py "$exe" --audio-driver Dummy --path Godot --fixed-fps 30 --script res://pruefung/katharinenbesuch.gd -- --spielbeginn=frei "--bild=$env:TEMP/Katharinenschule"
```

## Zu Fuß im Straßenverkehr

`LaLaBerg testen.cmd` startet mit `--testkonto --spielbeginn=frei` direkt am Klinikum. Die Einleitung bleibt offen. Der Ladestand verschwindet von selbst, sobald die umliegenden Sektoren bereit sind. Ein laufendes Spiel übernimmt Änderungen am Start erst nach einem Neustart. Über `LaLaBerg spielen.cmd` stehen die reguläre Geschichte, Figurenwahl und der persönliche Spielstand zur Verfügung.

### Ausrollen und Anprall

Wer während der Fahrt aussteigt, lässt den Wagen mit Restschwung zurück. Der Antrieb trennt sofort, die Vorderräder stellen sich gerade und die Bremswirkung wächst mit Bodenkontakt. Am Hang fällt der Anhalteweg je nach Richtung unterschiedlich aus.

Der Verkehr bremst vor der Figur. Wer unvermittelt direkt in den Fahrweg läuft, kann trotzdem getroffen werden. Bei leichtem Kontakt macht die Figur einen Ausfallschritt. Ab 4,5 m/s Aufpralltempo übernimmt die Körperphysik, die Kamera folgt der Bewegung und die Waffe verschwindet bis zum Aufstehen. Die Richtung der Haube und der seitliche Abstand bestimmen den Wurf. Ein Wagen kann erst nach Trennung erneut Schaden auslösen. Bei einem tödlichen Treffer gilt weiterhin die Rückkehr ins Klinikum.

### Fußstreifen

Ab zwei Fahndungssternen kann ein Beamter aus dem Streifenwagen steigen und die Dienstpistole ziehen. Zu Fuß in freier Sicht kann die Figur auf bis zu 27 m getroffen werden. Vor dem Schuss bleiben mindestens 0,84 Sekunden zum Ausweichen. Nach drei Schüssen folgt eine Pause. Wer bei zwei Sternen stehen bleibt, wird anschließend auch zu Fuß festgenommen, falls der Beamte bis zum direkten Zugriff gelangt. Hinter einer Mauer oder geduckt hinter einem ausreichend hohen Wagen lässt sich die Schusslinie unterbrechen. Ab drei Sternen kann ein zweiter Beamter zum Zugriff vorrücken.

### Lech und Außenrand

Im Wasser ohne Richtung hält sich die Figur mit kleinen Arm- und Beinbewegungen über Wasser. Mit Richtung schwimmt sie Brust, mit der Lauftaste krault sie. Am begehbaren Ufer weiter Richtung Land steuern. Am äußeren Kartenrand lässt sich die Richtung wechseln und der Kante folgen. Die Landschaft dahinter dient der Fernansicht.

### Wiederholbare Spielprüfungen

Jeweils einzeln auf dem Testdesktop mit einem getrennten Spielkonto starten. `$exe` bezeichnet den vollständigen Pfad zur Godot-Ausgabe 4.7.2.

```powershell
foreach ($probe in 'freistart','kantenlauf','reifenton','flugplatztaxi','erpfting','anprall','ausrollen','polizeieinsatz','schwimmbild','kartenkante') {
    python Tools/teste_godot_verdeckt.py "$exe" --audio-driver Dummy --path Godot --fixed-fps 30 --resolution 1152x648 --script "res://pruefung/$probe.gd" -- --spielbeginn=frei "--bild=$env:TEMP/$probe"
    if ($LASTEXITCODE -ne 0) { throw "Fehler in $probe" }
}
```
