extends RefCounted
## Stimmen aus den Vierteln. Je drei Begegnungen für Früh, Mittag,
## Feierabend und Nacht. Ein Wortwechsel bleibt bis zum Abschied zusammen.
const STIMMEN := {
	"Moosrain": [
		["In der 102 riecht’s nach Kaffee.", "Laut Amt wohnt da keiner.", "Dann kocht der Kaffee sich selber."],
		["Dein Rad steht noch an der Gärtnerei.", "Hab dort zwei Säcke Erde gekauft.", "Dann hol ich heut den Anhänger."],
		["Hast du meinen Hausschlüssel gesehen?", "Steckt außen, wie jeden Morgen.", "Gut, dann komm ich heut wieder rein."],

		["Wem gehört der Kuchen auf der Mülltonne?", "Der steht zum Auskühlen da.", "Dann sag ich der Krähe Bescheid."],
		["Du hast jetzt auch einen Balkon?", "Die Miete sagt ja.", "Von unten sieht man noch nix."],
		["Die Gärtnerei verschenkt Schnittlauch.", "Der wächst mir eh aus jeder Fuge.", "Dann weiß ich, wer ihn verschenkt."],

		["Sitzt ihr heute wieder im Garagenhof?", "Einen Platz hätten wir noch.", "Ich bring die letzte Flasche Apfelsaft."],
		["In der 102 fehlt ein Teller.", "Der mit dem Sprung ist bei mir.", "Behalt ihn, morgen gibt’s Suppe."],
		["Die Wäsche hängt noch draußen.", "Ich weiß, die Sonne ist schon weg.", "Der Rauch vom Grill kommt grad hin."],

		["Im dritten Stock brennt noch Licht.", "Da liest wer die Nebenkosten.", "Dann wird’s spät."],
		["Welches Tor quietscht denn so?", "Meins, seit ich’s geölt hab.", "Vorher ging’s gar nicht auf, gell?"],
		["Warum schiebst du dein Rad heim?", "Der Freilauf weckt den halben Hof.", "Jetzt flüstern wir auch schon."],
	],
	"Westwerk": [
		["Der Zug hat heut zwei Wagen mehr.", "Dann sitzen wir endlich.", "Die zwei sind für Kies."],
		["Dein Kaffee tropft durch die Tüte.", "Der Deckel hält völlig dicht.", "Unten wär auch einer gut."],
		["Auf dem Bahnsteig liegt ein Handschuh.", "Ein linker mit blauem Daumen?", "Ich hol ihn, halt mir die Tür auf."],

		["Riechst du das bis zum Bahnhof?", "Die Kantine macht Kraut.", "Dann weiß ich, woher der Wind weht."],
		["Wohin mit den leeren Paletten?", "Da, wo der Meister seinen Wagen parkt.", "Also direkt vorm Halteverbot."],
		["Der Kiosk hat heut nur halbe Brezen.", "Und was kostet so eine?", "Eine ganze, aber mit Serviette."],

		["Hast du am Gleis auf mich gewartet?", "Zwei Güterzüge lang.", "Dann trag ich heut beide Taschen."],
		["Nur dein Rad steht noch am Bahnhof.", "Meins hat einen roten Sattel.", "Eben, der liegt neben dem Rad."],
		["Gehen wir übers Wehr heim?", "Das sind zwanzig Minuten mehr.", "Ich hab dir noch gar nix erzählt."],

		["Was macht der da am Güterbahnhof?", "Die Waggons, bis er müde wird.", "Dann hat er heut schlechte Karten."],
		["Hörst du’s aus der Werkstatt klopfen?", "Da kriegt einer den Spind nicht auf.", "Ich hab den Schlüssel noch im Sack."],
		["Ist dein Zug überhaupt noch gekommen?", "Ja, aber mein Koffer ist weitergefahren.", "Komm, ich leih dir ein frisches Hemd."],
	],
	"Torberg": [
		["Wie früh warst du denn auf dem Markt?", "Ich hab den Stand mit aufgebaut.", "Für die ersten Zwetschgen tät ich’s auch."],
		["Geht die Turmuhr schon wieder vor?", "Nur von der Marktseite aus.", "Dann geh ich hintenrum zur Arbeit."],
		["Der Bäcker hat die Tür noch zu.", "Klopf zweimal ans kleine Fenster.", "Ich will Semmeln, kein Geheimnis."],

		["Was wiegt der Kürbis da drüben?", "Vier Kilo mit dem Zettel.", "Den Zettel lass ich da."],
		["Die Bank unterm Tor ist frisch gestrichen.", "Woher weißt du das?", "Sag mir, wie ich hinten ausschau."],
		["Wie war’s drüben im Rathaus?", "Ich hab eine Nummer gezogen.", "Und du hast noch Zeit zum Einkaufen?"],

		["Schau, die bauen den Markt schon ab.", "Ein Strauß ist noch übrig.", "Komm, den nehmen wir für daheim."],
		["Wo hast du den Schlüssel verloren?", "Am Wehr, beim Entenfüttern.", "Dann sperrt jetzt eine Ente bei dir auf."],
		["Läufst du mit mir bis ans Tor?", "Ich muss eigentlich zur Brücke.", "Dann lauf ich mit dir zur Brücke."],

		["Durch die Gasse wär’s kürzer.", "Da hallen meine Absätze so.", "Zieh sie aus, ich trag sie dir."],
		["Im Rathaus sitzt noch einer.", "Der löscht die Lichter im ganzen Haus.", "Und wer macht seins aus?"],
		["Ist der Markt morgen wieder hier?", "Ja, wo jetzt dein Auto steht.", "Gut, dass wir uns noch treffen."],
	],
	"Auen": [
		["Wie tief ist der Kiesweg heut?", "Bis zum zweiten Schnürloch.", "Gestern war’s noch das dritte."],
		["Wo hast du den Reiher gesehen?", "Gleich hinter der Haltestelle.", "Da wartet er länger als wir."],
		["Dein Hosenbein ist ganz nass.", "Ich bin durch die Wiese abgekürzt.", "Das Gras geht heut bis zum Knie."],

		["Gehst du zum See rüber?", "Nur so weit, bis die Bremsen kommen.", "Dann bleiben wir gleich hier."],
		["Auf der Bank liegt noch deine Zeitung.", "Leg einen Stein drauf, ich komm gleich.", "Der Stein liegt noch von gestern da."],
		["Wo gibt’s hier ein bisschen Schatten?", "An der Weide, wenn du dich beeilst.", "Ich stell die Brotzeit schon mal hin."],

		["Hörst du’s hinter uns knirschen?", "Das sind die Steinchen im Schutzblech.", "Und ich grüß schon zum dritten Mal."],
		["Ist das Ufer noch warm?", "Für die Füße langt’s.", "Ich hol die Decke vom Rad."],
		["Bleib kurz stehen, da drüben im Gras.", "Jetzt seh ich’s auch.", "Zwei Rehe, direkt an der Haltestelle."],

		["Kannst du mir kurz aufs Schloss leuchten?", "Das ist ja gar nicht dein Rad.", "Dann hat der Schlüssel doch nix."],
		["Hast du auch ein Platschen gehört?", "Da unten an der Laa?", "Ja, jetzt bin ich wieder hellwach."],
		["Siehst du noch was auf dem Weg?", "Ich geh den hellen Steinen nach.", "Wart, ich häng mich dran."],
	],
	"Eisenried": [
		["Beim Milchholen schon so in Eile?", "Die Kanne ist undicht.", "Nimm meine, ich hab heut Zeit."],
		["Von hier sieht man die Uhr am Werk.", "Von meiner Küche aus auch.", "Ich tät den Vorhang zuziehen."],
		["Du hast die Zeitung zweimal gekriegt.", "Die eine leg ich am Tor aus.", "Da fehlt bis Mittag das Rätsel."],

		["Ist der Traktor schon durch?", "Der steht vorm Laden.", "Dann gibt’s drinnen wieder Neuigkeiten."],
		["Wie weit ist’s bis zur Gießerei?", "Mit dem Rad fünf Minuten.", "Und wenn ich vorher jedem Grüß Gott sag?"],
		["Deine Leiter lehnt noch am Apfelbaum.", "Oben hängt noch ein Apfel.", "Der hat sich die Aussicht verdient."],

		["Der Laden hat mir Brot aufgehoben.", "Kommst du da heut noch vorbei?", "Ja, soll ich dir eine Hälfte abgeben?"],
		["Fährst du morgen wieder ins Westwerk?", "Wenn der Riedl anspringt.", "Dann stell ich mich zum Anschieben raus."],
		["Bei euch brennt im Hof noch Licht.", "Wir suchen eine Schraube im Kies.", "Ich hol den Magneten aus der Werkstatt."],

		["Das Werk summt bis in die Küche.", "Ich hör’s nur, wenn’s aufhört.", "Dann sind wir beide gleich wach."],
		["Hast du den Stern da oben gesehen?", "Der blinkt und fährt Richtung Torberg.", "Dann wünsch ich mir lieber nix."],
		["Wieso hast du die Hausschuhe an?", "Ich wollt bloß kurz den Müll rausbringen.", "Und jetzt sind wir fast am Werk."],
	],
	"Schichttor": [
		["Hast du schon gestempelt?", "Ich hab erst den Kaffee abgestellt.", "Der hat jetzt mehr Stunden als du."],
		["In welchem Spind ist der Gehörschutz?", "Im lauten, der so scheppert.", "Praktisch, den find ich blind."],
		["Hast du mir den Platz im Bus freigehalten?", "Die ganze Fahrt bis Eisenried.", "Ich hätte dir das mit dem Rad sagen sollen."],

		["Wie lang haben wir noch Pause?", "Eine halbe Semmel.", "Dann kau langsam."],
		["Der Pförtner hat ein neues Fenster.", "Jetzt sieht er den ganzen Parkplatz.", "Dann park ich ab morgen hinterm Werk."],
		["Die Suppe ist heut dünn.", "Da hinten gibt’s Nachschlag.", "Noch mehr Wasser schaff ich nimmer."],

		["Bleibst du heut länger in der Halle?", "Nur bis die Ablösung kommt.", "Die steht vorm Tor und sucht die Karte."],
		["Geht die Uhr am Bahnhof wieder?", "Ja. Sie zeigt jetzt gestern an.", "Dann hab ich heut noch frei."],
		["Was steht da an der Zeituhr?", "Besprechung nach Feierabend.", "Gut, dann stempel ich erst danach."],

		["Der Automat im Werk gibt nur noch Brühe.", "Auch bei der Taste für Kaffee?", "Da ist ein Löffel dabei."],
		["Wen löst du heut Nacht ab?", "Den, der mich in der Früh wieder ablöst.", "Dann grüß ihn gleich für morgen."],
		["Dein Rücklicht geht schon wieder nicht.", "Hast du ein Stück Draht?", "Komm unters Licht, ich halt das Rad."],
	],
}

static func wechsel(ort:String,stunde:int,auswahl:int) -> PackedStringArray:
	var teil:=3
	if stunde>=5 and stunde<11: teil=0
	elif stunde>=11 and stunde<17: teil=1
	elif stunde>=17 and stunde<22: teil=2
	var gruppe:Array=STIMMEN.get(ort,STIMMEN["Moosrain"])
	return PackedStringArray(gruppe[teil*3+posmod(auswahl,3)])
