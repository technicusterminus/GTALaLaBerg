# Fliegerhorst Westhof bei Ellighofen

Auf der Landkarte (M) steht **Westhof** rund 630 m nordöstlich des Schriftzugs Ellighofen. Von der nördlichen Zufahrtsstraße zum Dorf zweigt die Einfahrt nach Westen ab. Der Militärplatz ist erfunden. Der zivile Flugplatz Geratshof und der Rettungshubschrauber am Klinikum bleiben eigenständig.

## Rundgang

Am offenen Haupttor patrouillieren zwei Wachen. Wer das Tor passiert, auf dem Gelände landet oder die Wache angreift, erhält fünf Sterne. Der Wachtrupp verfolgt die Spielfigur auch außerhalb des Hofs. Die öffentliche Straße vor dem Tor und Überflüge oberhalb von 12 m über Platzniveau bleiben frei.

* Am Haupttor steht der Milan. Am Hangar vorbei führen die gelben Linien zur Ausgabe im Zeughaus. An den gekennzeichneten Ständern füllt F die Magazine auf. Der nächste Nachschub kommt nach 30 Sekunden.
* Nördlich der Halle stehen die Jagdflugzeuge, weiter westlich der Zeppelin und die historischen Mehrdecker. Die B-52H startet von der breiten Südbahn.
* Die Ringstraße führt zu Kantine, zwei Unterkünften und Sportplatz mit Laufbahn. Gegenüber liegen die beiden begehbaren, erdüberdeckten Magazine und die Fahrzeugwerkstatt. Die zwei Panzer im Hof sind direkt nutzbar.
* Bei einer Festnahme folgt die Entlassung an der Inspektion. Nach einem tödlichen Treffer geht es am Klinikum mit 100 Leben weiter.

## Testkonto

Im klassischen Godot-Projekt startet `--testkonto --spielbeginn=frei --westhof` vor dem Tor. Die Schalter gehören zu den Spielargumenten nach dem zweiten `--`. Mit dem zusätzlichen Argument `--maschine=Staffel0` sitzt die Figur direkt in der Spitfire. Beim Start im Gelände ist die Fahndung sofort aktiv.

| Wert für `--maschine` | Fahrzeug |
| --- | --- |
| Staffel0, Staffel1, Staffel2 | Spitfire, P-51 Mustang, Corsair |
| Staffel3, Staffel4, Staffel5 | Hurricane, P-47 Thunderbolt, P-40 Warhawk |
| Staffel6 | B-52H |
| Staffel7, Staffel8 | Sopwith Camel, Fokker Dr.I |
| Zeppelin | Luftschiff LLB |
| Weihe, Milan | Senkrechtstarter, Kampfhubschrauber |
| Kette1, Kette2 | Panzer |

F steigt am Fahrzeug ein und nach dem Stillstand aus. Bei der B-52H ist auch der beidseitige Einstieg am Bug möglich. Für Flugzeuge W und Leertaste bis zum Abheben gedrückt halten. A/D lenkt, Strg senkt die Nase, S bremst. Bei Luftschiff, Jet und Hubschrauber zunächst mit der Leertaste senkrecht steigen. Die linke Maustaste betätigt die Bordwaffen der Jäger oder löst bei der B-52H einen einzelnen Abwurf aus. Der Ring zeigt die berechnete Auftreffstelle, soweit sie im Kamerabild liegt.

## Gestaltung und Grenzen

Die Gebäude und Modelle entstehen aus eigenem Code. Die Einfahrt folgt den neun Höhenmessungen des Flurgitters. Die Kaserne kombiniert einen älteren verputzten Kasernenbau mit einer verglasten Flugwerft. Stellung der Gebäude, Innenräume, Fahrzeuge und Wachverhalten sind für LaLaBerg entworfen. Referenzen für Bauformen sind die [historischen Gebäude in Schleißheim](https://www.deutsches-museum.de/flugwerft-schleissheim/ausstellung/historische-flugplatzgebaeude) und die [historische Landsberger Artilleriekaserne](https://commons.wikimedia.org/wiki/File:Artillerie-Kaserne_in_Landsberg_am_Lech,_Postkarte_von_vor_1913.jpg).

Für die Proportionen dienen [B-52H](https://www.af.mil/About-Us/Fact-Sheets/Display/Article/104465/b-52-stratofortress/), [Sopwith Camel](https://www.jonathanaereistorici.it/en/collezione/sopwith-camel/) und [Fokker Dr.I](https://greatwarflyingmuseum.org/the-aircraft/fokker-dr-i/dr-i-description-and-specifications/) als Maßvorlagen. Flugverhalten, Startwege und Reichweiten sind an die Spielwelt angepasst. Die Wachen verfolgen vom Boden aus. Der Sportplatz dient der Erkundung. Die Bauten enthalten keine zusätzlichen Sportmissionen.
