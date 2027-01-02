class_name HauptplatzLeben
extends Node3D
## Kreuzende Wege zwischen Rathaus, Läden, Brunnen und den Gassen.

const RUFWEITE := 3.2
const WEGE := [
	[Vector2(-33.4, 41.0), Vector2(-30.2, 13.2), Vector2(-32.1, -9.7), Vector2(-34.5, -22.4)],
	[Vector2(-35.5, -45.1), Vector2(-34.5, -27.7), Vector2(-30.4, -15.4), Vector2(-29.4, -9.2)],
	[Vector2(-29.3, -14.8), Vector2(-29.6, -25.1), Vector2(-26.8, -35.7), Vector2(-21.6, -48.5)],
	[Vector2(-29.0, -38.7), Vector2(-14.4, -32.5), Vector2(-4.9, -17.4), Vector2(-5.1, -11.1)],
	[Vector2(-7.8, -14.9), Vector2(0.9, -13.9), Vector2(14.6, -12.6), Vector2(32.6, -17.2)],
	[Vector2(33.6, -19.5), Vector2(18.1, -18.0), Vector2(6.8, -17.1), Vector2(-2.8, -19.1)],
	[Vector2(-10.7, 24.2), Vector2(-12.6, 14.6), Vector2(-10.9, -2.6), Vector2(-4.4, -13.0)],
	[Vector2(25.5, -8.5), Vector2(12.2, -7.6), Vector2(4.8, -11.2), Vector2(-15.8, -24.2)],
	[Vector2(-15.2, -48.8), Vector2(-4.6, -45.3), Vector2(10.2, -39.2), Vector2(21.8, -33.5)],
	[Vector2(19.1, -31.8), Vector2(25.2, -27.0), Vector2(30.6, -22.3), Vector2(38.3, -19.4)],
	[Vector2(-26.4, 4.6), Vector2(-25.5, -4.8), Vector2(-25.3, -9.5), Vector2(-23.6, -14.1)],
	[Vector2(-23.3, -13.8), Vector2(-22.5, -10.7), Vector2(-21.8, -7.1), Vector2(-22.1, -3.4)],
	# Bummel direkt vor der Westzeile, den Nordgeschäften und am südlichen Ausgang.
	[Vector2(-38.0, -43.8), Vector2(-38.1, -35.5), Vector2(-37.7, -24.5), Vector2(-37.8, -13.6)],
	[Vector2(-37.1, -11.8), Vector2(-38.2, -5.2), Vector2(-38.8, 9.6), Vector2(-39.1, 17.0)],
	[Vector2(-39.9, 32.0), Vector2(-39.2, 21.8), Vector2(-38.1, 12.0)],
	[Vector2(-23.8, -53.8), Vector2(-17.9, -51.1), Vector2(-12.3, -47.8), Vector2(-4.9, -45.2)],
	[Vector2(24.1, -33.4), Vector2(14.3, -37.1), Vector2(6.0, -41.7), Vector2(-1.6, -44.5)],
	[Vector2(18.3, -1.9), Vector2(12.1, 2.0), Vector2(5.3, 8.3), Vector2(-1.8, 15.1)],
	[Vector2(-16.9, 42.8), Vector2(-12.3, 30.8), Vector2(-6.9, 22.8), Vector2(-1.2, 16.5)],
	[Vector2(-37.6, -23.1), Vector2(-36.5, -32.7), Vector2(-37.0, -42.0)],
]
const THEMEN := {
	"Bistro": [
		["Magst du die andere Hälfte?", "Gern. Ich hol noch eine zweite Gabel."],
		["Hast du schon bestellt?", "Ja, zwei Cappuccino und ein Wasser."],
		["Bleiben wir noch kurz sitzen?", "Bis die Sonne hinterm Rathaus verschwindet."],
	],
	"Westen": [
		["Brauchst du noch was vom REWE?", "Nur Milch. Ich hol uns beim Bäcker Brezen."],
		["Fährst du mit dem Rad runter?", "Ja, wir treffen uns am Inselbad."],
		["Schon wieder den Bus verpasst?", "Macht nix, ich geh zu Fuß."],
	],
	"Lech": [
		["Hörst du das Wehr von hier?", "Ja, der Lech hat ordentlich Wasser."],
		["Kommst du mit zum Markt?", "Gleich. Ich wart noch auf die Anna."],
		["Gehen wir unten am Fluss entlang?", "Gern, da ist jetzt Schatten."],
	],
	"Berg": [
		["Hast du die Aquarelle im Fenster gesehen?", "Ja, das mit dem Wehr gefällt mir."],
		["Nehmen wir den Tee für Oma mit?", "Den mit der Zitronenmelisse, bitte."],
		["Noch bis zum Bayertor?", "Ja, oben machen wir kurz Pause."],
		["Ich hab das Rad unten stehen lassen.", "Den Berg würd ich auch nicht rauffahren."],
	],
	"Auslage": [
		["Hast du die kleine Auslage schon entdeckt?", "Ja, von hier sieht man sogar die hintere Reihe."],
		["Schau mal, da ist was Neues im Fenster.", "Das hab ich beim letzten Mal noch nicht gesehen."],
		["Wollen wir nachher noch mal hier vorbeischauen?", "Gern. Ich muss erst schnell zur Post."],
		["Was würdest du davon mitnehmen?", "Das da links. Das wäre was für meine Schwester."],
		["Ich war schon lange nicht mehr in dem Laden.", "Dann werfen wir später gemeinsam einen Blick rein."],
		["Die haben das Schaufenster schön hergerichtet.", "Ja. Ich mag die kleinen Läden hier."],
	],
	"Bank": [
		["Ist hier noch frei?", "Ja, setz dich ruhig. Ich warte noch auf jemanden."],
		["Von hier sieht man den ganzen Platz.", "Drum setz ich mich nach dem Einkauf immer hierher."],
		["Warst du heute schon am Lech?", "Heute früh. Auf der Brücke hat's ganz schön gezogen."],
		["Wartest du auf mich?", "Ich hab schon mal einen Platz mit Sonne gesucht."],
		["Heute ist endlich wieder Zeit für eine Pause.", "Ja. Bleiben wir noch ein paar Minuten."],
		["Hast du den Brunnen auch schon fotografiert?", "Vorhin. Jetzt ist das Licht noch schöner."],
	],
	"Rathaus": [
		["Schau mal hoch zum Rathausgiebel.", "Die Verzierungen hatte ich von unten gar nicht bemerkt."],
		["Wo ist denn die Tourist-Information?", "Unten im Rathaus, bei den grünen Bögen."],
		["Wir treffen uns hier nach dem Einkaufen, ja?", "Am besten direkt unter der Rathausuhr."],
		["Hast du den Bus schon gesehen?", "Nein. Wir haben noch Zeit für einen Kaffee."],
	],
	"Turm": [
		["Magst du noch zum Schmalzturm hoch?", "Gern. Danach gehen wir runter an den Lech."],
		["Der Wind kommt heute durch die Gasse.", "Dann setzen wir uns lieber auf die andere Seite."],
		["Weißt du, wie spät es ist?", "Schau, da oben am Turm ist die Uhr."],
		["Die Gasse da bin ich noch nie entlanggegangen.", "Da können wir später eine Runde drehen."],
	],
	"Platz": [
		["Servus! Hast du den Brunnen schon gesehen?", "Ja. Von hier sieht man die Figur oben am besten."],
		["Draußen ist noch ein Tisch frei.", "Gut, dann trinken wir hier noch einen Kaffee."],
		["Wartest du auch auf jemanden?", "Ja, wir treffen uns gleich beim Rathaus."],
		["Gehen wir noch zum Lech runter?", "Gerne, am Wasser ist es jetzt angenehm."],
		["Hab ich dich gestern am Markt gesehen?", "Ja, ich war mit dem Rad unterwegs."],
		["Was machen wir am Sonntag?", "Erst frühstücken, danach laufen wir zum Flößerplatz."],
	],
}


var platz: Platz
var spieler: Spieler
var karte: Karte
var laeden: Laeden
var fokus: Node3D
var _hinweis := Label3D.new()
var _gestellt := false
var _berg_bereit := false
var _naechster_weg := 0
var _baubild := -1
var _bergseite := -1
var _takt := 0.0
var _ruhe := 0.0
var _dialogvorrat := {}
var uhr: Wetter
var _treffen := 0

const SZENEN := [
	[["Hast du schon gefrühstückt?", "Nein, aber ich hab zwei Brezen dabei!"], ["Fährt dein Bus schon?", "Noch fünf Minuten. Das reicht locker."]],
	[["Kommst du zum Mittagessen?", "Ich hol nur schnell die anderen."], ["Eine Runde bis zum Lech?", "Gern, ich hab noch eine halbe Stunde."]],
	[["Soll ich dir was mitbringen?", "Ein paar Äpfel wären prima."], ["Kaffee bei uns im Hof?", "Gern. Ich bring Kuchen mit."]],
	[["Hast du schon Feierabend?", "Ja, endlich! Kommst du mit ans Wasser?"], ["Gehen wir noch was essen?", "Ja, ich ruf kurz daheim an."]],
	[["Noch so spät unterwegs?", "Ich komm gerade von der Schicht."], ["Soll ich dich noch begleiten?", "Gern, bis zur nächsten Ecke."]],
	[["Stell dich doch kurz unter!", "Gleich, ich muss erst die Wäsche reinholen!"], ["Hast du einen Schirm dabei?", "Daheim im Flur. Wie immer!"]]
]

func alltagsszene(stunde: float, regen: float) -> Array:
	var zeit := 4
	if regen > 0.35:
		zeit = 5
	elif stunde >= 5 and stunde < 22:
		zeit = 0 if stunde < 11 else (1 if stunde < 14 else (2 if stunde < 17 else 3))
	var satz: Array = SZENEN[zeit][_treffen % 2]
	_treffen += 1
	return satz
var _stationen: Array[Dictionary] = []
var _naechster_besuch := 0.0
var _ansprache := 0


func _ready() -> void:
	_hinweis.text = "E  Ansprechen"
	_hinweis.name = "Ansprechen"
	_hinweis.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hinweis.font_size = 40
	_hinweis.pixel_size = 0.0038
	_hinweis.outline_size = 9
	_hinweis.modulate = Color("#f7e9b9")
	_hinweis.hide()
	add_child(_hinweis)


func _physics_process(delta: float) -> void:
	_takt -= delta
	_ruhe -= delta
	_naechster_besuch -= delta
	var kamera := get_viewport().get_camera_3d()
	if kamera == null:
		_hinweis.hide()
		return
	if platz._wurzel != null and not (_gestellt and _berg_bereit):
		_besucher_vorbereiten(kamera.global_position)
	if _takt > 0.0:
		return
	_takt = 0.32
	if not _am_platz(kamera.global_position, 28.0):
		var leute := _wohnnachbarn()
		if _ruhe<=0.0:
			_ruhe = 1.6
			var unterwegs: Array[Passant] = []
			for p: Passant in get_tree().get_nodes_in_group("stadtspaziergang"):
				if p.global_position.distance_squared_to(kamera.global_position)<32.0**2 and p.hat_figur() and p.ist_gespraechsbereit() and not p.im_gespraech():
					unterwegs.append(p)
			if _paar(unterwegs):
				_ruhe = 7.5
		_zeige_ansprechziel(leute)
		return
	if platz._wurzel == null:
		return
	var nahe := _nahe_passanten(kamera.global_position, 38.0)
	# Ein Gespräch beginnt vor dem nächsten Abstecher zur Auslage.
	if _ruhe <= 0.0:
		_ruhe = 0.95
		if _paar(nahe):
			_ruhe = 5.7
	if _naechster_besuch <= 0.0:
		_naechster_besuch = 0.94
		_platzbesuche(nahe)
	_zeige_ansprechziel(nahe)


func _wohnnachbarn() -> Array[Passant]:
	var nahe: Array[Passant] = []
	if _kann_ansprechen():
		for p: Passant in get_tree().get_nodes_in_group("wohnhof_nachbarn"):
			if p.global_position.distance_squared_to(spieler.global_position) <= RUFWEITE * RUFWEITE and p.ist_gespraechsbereit() and not p.im_gespraech():
				nahe.append(p)
		for p: Passant in get_tree().get_nodes_in_group("stadtspaziergang"):
			if p.global_position.distance_squared_to(spieler.global_position)<=RUFWEITE**2 and p.ist_gespraechsbereit() and not p.im_gespraech():
				nahe.append(p)
	return nahe


func _zeige_ansprechziel(nahe: Array[Passant]) -> void:
	var ziel := _ansprechziel(nahe)
	_hinweis.visible = ziel != null
	if ziel != null:
		_hinweis.global_position = ziel.global_position + Vector3.UP * 2.15


func spreche_an() -> bool:
	if not _kann_ansprechen():
		return false
	var nahe := _nahe_passanten(spieler.global_position, RUFWEITE) if _am_platz(spieler.global_position, 1.0) else _wohnnachbarn()
	var ziel := _ansprechziel(nahe)
	if ziel == null:
		return false
	_hinweis.hide()
	var antwort := _lokale_antwort(ziel)
	ziel.begegne(spieler, "Servus!", 5.0, "Wave")
	get_tree().create_timer(0.95, false).timeout.connect(_spielantwort.bind(weakref(ziel), antwort))
	return true


func _spielantwort(person: WeakRef, antwort: String) -> void:
	# Während der Sprechpause kann der Sektor samt Passanten entladen werden.
	var ziel := person.get_ref() as Passant
	if is_instance_valid(ziel) and ziel.redet_mit(spieler):
		if _kann_ansprechen():
			ziel.begegne(spieler, antwort, 3.3, "Reden")
		else:
			ziel.gespraech_beenden()


func _kann_ansprechen() -> bool:
	return fokus == spieler and is_instance_valid(spieler) and spieler.kann_interagieren() \
			and not karte.menue_offen and not karte.voll and laeden.offen < 0


func _ansprechziel(nahe: Array[Passant]) -> Passant:
	if not _kann_ansprechen():
		return null
	var kamera := get_viewport().get_camera_3d()
	if kamera == null:
		return null
	var blick := -kamera.global_basis.z
	blick.y = 0.0
	blick = blick.normalized()
	var beste := 0.0
	var ziel: Passant
	for p in nahe:
		var d := p.global_position - spieler.global_position
		if d.length() > RUFWEITE or d.length() < 0.45 or absf(d.y) > 0.92:
			continue
		var winkel := blick.dot(d.normalized())
		var wert := winkel - d.length() * 0.13
		if winkel > 0.40 and wert > beste and _in_sicht(spieler, p):
			beste = wert
			ziel = p
	return ziel


func _paar(nahe: Array[Passant]) -> bool:
	for i in nahe.size():
		var a := nahe[i]
		for j in range(i + 1, nahe.size()):
			var b := nahe[j]
			var d := b.global_position - a.global_position
			if absf(d.y) > 0.66 or d.length_squared() < 1.15 or d.length_squared() > 2.52 ** 2:
				continue
			if a.platzstation < 0 and b.platzstation < 0 and a.weg.blick.dot(b.weg.blick) > 0.78 and a.begleitung != b and b.begleitung != a:
				continue
			if not _in_sicht(a, b):
				continue
			var spontan := uhr != null and a.platzstation < 0 and b.platzstation < 0 and (_treffen % 3 != 2 or uhr.regen > 0.35)
			var satz := alltagsszene(uhr.stunde, uhr.regen) if spontan else _dialog(a, b)
			if not spontan:
				_treffen += 1
			a.begegne(b, satz[0], 5.9, "Wave" if spontan else "Reden")
			b.begegne(a, "", 5.9, "Idle")
			var dauer := clampf(String(satz[0]).length() * 0.045, 1.85, 2.85)
			get_tree().create_timer(dauer, false).timeout.connect(_antwort.bind(weakref(a), weakref(b), satz[1]))
			return true
	return false


func _antwort(erste: WeakRef, zweite: WeakRef, satz: String) -> void:
	var a := erste.get_ref() as Passant
	var b := zweite.get_ref() as Passant
	if is_instance_valid(a) and is_instance_valid(b) and a.redet_mit(b) and b.redet_mit(a):
		a.begegne(b, "", 2.55, "Idle")
		b.begegne(a, satz, 2.55, "Reden")


func _in_sicht(a: PhysicsBody3D, b: PhysicsBody3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a.global_position + Vector3.UP * 1.40,
			b.global_position + Vector3.UP * 1.36, 1, [a.get_rid(), b.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _nahe_passanten(ort: Vector3, umkreis: float) -> Array[Passant]:
	var nahe: Array[Passant] = []
	for p: Passant in get_tree().get_nodes_in_group("passanten"):
		if p.global_position.distance_squared_to(ort) <= umkreis * umkreis \
				and _am_platz(p.global_position) and p.ist_gespraechsbereit():
			nahe.append(p)
	return nahe


func _am_platz(p: Vector3, saum := 0.0) -> bool:
	return p.x >= -42.0 - saum and p.x <= 47.0 + saum and p.z >= -57.0 - saum and p.z <= 56.0 + saum \
			and p.z <= 20.5 - p.x * 0.91 + saum and p.z >= -48.5 + p.x * 0.41 - saum


func _lokale_antwort(p: Passant) -> String:
	if p.tagesplan != null:
		return p.tagesplan.antwort()
	if p.is_in_group("tagesweg"):
		return p.call("antwort")
	if p.is_in_group("wohnhof_nachbarn"):
		var tipps := ["Zum REWE? Ich geh auch gleich noch einkaufen.", "Die Stockrosen am Gitter blühen heuer besonders schön.", "Grüß dich! Schön ruhig hier im Hof, gell?"]
		if Wetter.nachtwert > 0.6:
			tipps = ["Guten Abend! Ich dreh noch eine kleine Runde.", "Jetzt gehen nach und nach die Lichter an.", "Servus! Ich bin schon auf dem Heimweg."]
		_ansprache += 1
		return tipps[(_ansprache+p.farbe)%tipps.size()]
	if p.is_in_group("stadtspaziergang") and not _am_platz(p.global_position):
		if Wetter.nachtwert>0.6:
			return "Guten Abend! Noch unterwegs?"
		if p.global_position.x>80.0:
			return "Ich hol den fertig gerahmten Druck aus der Galerie." if p.farbe%2==0 else "Nach dem Anstieg gönne ich mir ein Stück Kuchen."
		if p.global_position.x< -900:
			return "Grüß dich! Ich muss noch schnell zum Einkaufen."
		return "Servus! Ich geh noch eine Runde am Lech."
	var station := _stationsthema(p)
	var ort := p.global_position
	if station == "Bistro":
		return "Die Plätze im Schatten sind heute besonders gefragt!"
	if station == "Bank":
		return "Servus. Ich ruhe mich kurz aus. Von hier sieht man fast den ganzen Hauptplatz."
	if station == "Auslage":
		var beruf: String = _stationen[p.platzstation]["art"]
		return {"Buch":"Das ist der Band mit den alten Ansichten vom Lech!",
			"Eis":"Heute gibt’s Pistazie. Magst du auch eine Kugel?",
			"Optik":"Was meinst du, die runde oder die eckige Brille?",
			"Baeckerei":"Die Brezen kommen gerade frisch aus dem Ofen.",
			"Cafe":"Wartest du auch auf einen Tisch in der Sonne?",
			"Konditorei":"Die Himbeertorte ist ja schon fast weg."}.get(beruf,"Ich schau mir gerade die neue Auslage an.")
	var tipps := [
		"Die Tourist-Information findest du unten im Rathaus, unter den großen Bögen.",
		"Das ist der Marienbrunnen. Am Brunnenrand trifft man sich hier.",
		"Der Schmalzturm steht am oberen Ende vom Hauptplatz.",
	]
	var i := 0 if ort.x < -26.0 else (2 if ort.x > 18.0 else 1)
	_ansprache += 1
	if _ansprache % 3 == 2:
		return "Schön, dass du da bist. Ich geh gleich noch zu den Läden rüber."
	if _ansprache % 3 == 0:
		return "Am Rand vom Platz findest du meistens noch einen Platz für einen Kaffee."
	return tipps[i]


func _stationsthema(p: Passant) -> String:
	if p.platzstation < 0 or p.platzstation >= _stationen.size():
		return ""
	if _stationen[p.platzstation]["art"]=="Bistro":
		return "Bistro"
	return "Bank" if _stationen[p.platzstation]["art"] == "Bankplatz" else "Auslage"


func _dialog(a: Passant, b: Passant) -> Array:
	var thema := _stationsthema(a)
	if thema.is_empty():
		thema = _stationsthema(b)
	if thema.is_empty():
		var ort := (a.global_position + b.global_position) * 0.5
		thema = "Platz"
		if not _am_platz(ort):
			thema = "Westen" if ort.x< -900 else ("Berg" if ort.x>80 else "Lech")
		elif ort.x < -29.0 and ort.z > -41.0 and ort.z < -14.0:
			thema = "Rathaus"
		elif ort.x > 18.0:
			thema = "Turm"
	if not _dialogvorrat.has(thema) or _dialogvorrat[thema].is_empty():
		var szenen: Array = THEMEN[thema].duplicate()
		szenen.shuffle()
		_dialogvorrat[thema] = szenen
	return _dialogvorrat[thema].pop_back()


func _stationen_planen() -> void:
	for fenster: Dictionary in platz.schaufenster:
		var scheibe: Vector3 = fenster["ort"]
		var vorne: Vector3 = fenster["vorne"]
		var zugang := scheibe + vorne * 0.9
		var y := platz.boden(Vector2(zugang.x, zugang.z))
		if not is_nan(y):
			zugang.y = y + 0.035
			_stationen.append({"zugang": zugang, "blick": scheibe + Vector3.UP * 1.27, "art": fenster["art"]})
	_stationen.append_array(platz.bistrositze)
	for bank: Transform3D in platz.sitzbaenke:
		for seitlich: float in [-0.40, 0.40]:
			var sitz := bank * Vector3(seitlich, 0.035, 0.0)
			var zugang := bank * Vector3(seitlich, 0.035, -0.64)
			var y := platz.boden(Vector2(zugang.x, zugang.z))
			if not is_nan(y):
				zugang.y = y + 0.035
				_stationen.append({"zugang": zugang, "blick": sitz, "art": "Bankplatz"})


func _platzbesuche(nahe: Array[Passant]) -> void:
	var belegt := {}
	for kind: Node in get_children():
		if kind is Passant and kind.platzstation >= 0:
			belegt[kind.platzstation] = true
	if belegt.size() >= 8:
		return
	var uhr := Time.get_ticks_msec() / 1000.0
	for p in nahe:
		if p.get_parent() != self or not p.hat_figur() or p.platzstation >= 0 or p.im_gespraech():
			continue
		if uhr < float(p.get_meta("naechster_platzbesuch", 0.0)):
			continue
		var naechste := -1
		var kleinster := 6.2 ** 2
		var ort := p.global_position
		for i in _stationen.size():
			if belegt.has(i) or i == p.get_meta("letzte_platzstation", -1):
				continue
			var station := _stationen[i]
			var ziel: Vector3 = station["zugang"]
			var bank: bool = station["art"] in ["Bankplatz","Bistro"]
			if absf(ziel.y - ort.y) > 1.0 or bank and not p.kann_bank_nutzen():
				continue
			var strecke := ort.distance_squared_to(ziel)
			var gewicht := strecke * (0.57 if bank and p.farbe % 3 != 2 else 1.0)
			if station["art"]=="Bistro":
				# Keine Abkürzung durch den Tisch zum gegenüberliegenden Stuhl.
				if (ort-ziel).dot(station["richtung"])>0.28:
					continue
				gewicht *= 0.35
			if strecke < 6.2 ** 2 and gewicht < kleinster and _station_erreichbar(ort, ziel, p):
				naechste = i
				kleinster = gewicht
		if naechste < 0:
			continue
		var ziel := _stationen[naechste]
		var bank: bool = ziel["art"] in ["Bankplatz","Bistro"]
		var dauer := 13.0 + p.farbe % 8 if bank else 4.0 + p.farbe % 5
		if p.platzbesuch(naechste, ziel["zugang"], ziel["blick"], bank, dauer, ziel.get("richtung",Vector3.ZERO)):
			p.set_meta("letzte_platzstation", naechste)
			p.set_meta("naechster_platzbesuch", uhr + dauer + 19.0 + p.farbe % 16)
			return


func _station_erreichbar(von: Vector3, bis: Vector3, p: Passant) -> bool:
	var raum := get_world_3d().direct_space_state
	for h: float in [0.26, 1.12]:
		var hoehe := Vector3.UP * h
		var q := PhysicsRayQueryParameters3D.create(von + hoehe, bis + hoehe, 1, [p.get_rid()])
		if not raum.intersect_ray(q).is_empty():
			return false
	for t: float in [0.25, 0.50, 0.75]:
		var punkt := von.lerp(bis, t)
		var q := PhysicsRayQueryParameters3D.create(punkt + Vector3.UP * 0.41,
				punkt - Vector3.UP * 0.54, 1, [p.get_rid()])
		var t_boden := raum.intersect_ray(q)
		if t_boden.is_empty() or absf(t_boden["position"].y - punkt.y) > 0.20:
			return false
	return true



## Früh auf der Zufahrt beginnen. Mehrere Physiktakte pro Bild dürfen
## weder alle Besucher noch beide Gehlinien auf einmal einsetzen.
func _besucher_vorbereiten(auge: Vector3) -> void:
	var bild := Engine.get_process_frames()
	if _baubild == bild:
		return
	if not _berg_bereit and auge.distance_squared_to(Vector3(102,20,18)) < 218.0**2:
		_baubild = bild
		_bergwege(_bergseite)
		_berg_bereit = _bergseite == 1
		_bergseite = 1
	elif not _gestellt and _am_platz(auge, 124.0):
		_baubild = bild
		if _naechster_weg < WEGE.size():
			_stelle_gassenbesucher(_naechster_weg)
			_naechster_weg += 1
		else:
			_stationen_planen()
			_gestellt = true


func _stelle_gassenbesucher(i: int) -> void:
	var route := PackedVector3Array()
	for p: Vector2 in WEGE[i]:
		var y := platz.boden(p)
		if not is_nan(y):
			route.append(Vector3(p.x, y + 0.035, p.y))
	if route.size() < 2:
		return
	var passant := Passant.new()
	passant.name = "HauptplatzPassant%02d" % i
	passant.tempo_ms = 0.97 + (i * 3 % 7) * 0.087
	passant.halt_am_ziel = Vector2(2.0 + i % 4, 4.0 + i % 5)
	passant.farbe = 120 + i
	passant.weg.setze(route, false)
	passant.weg.bewege(float(i % 4) * 1.25)
	add_child(passant)
	if i in [12,15,17]:
		# Zu zweit bummeln. Die Begleitung wartet nach einer Schaufensterpause.
		var freund := Passant.new()
		freund.name = "Begleitung%02d" % i
		freund.farbe = 172+i
		freund.tempo_ms = passant.tempo_ms
		freund.halt_am_ziel = passant.halt_am_ziel
		freund.weg.setze(route,false)
		freund.weg.bewege(float(i%4)*1.25)
		passant.weg.bewege(1.45)
		freund.begleitung = passant
		add_child(freund)

# Zwei Gehlinien an der Alten Bergstraße. Höhen an der Steigung eng abtasten,
# damit die Füße auch zwischen den Ladenstufen auf dem Straßenbelag bleiben.
func _bergwege(seite: int) -> void:
	var achse := [Vector2(90.5,6.9),Vector2(96.6,12.3),Vector2(102.2,18.5),
		Vector2(109.5,24.9),Vector2(116.9,30.1),Vector2(125.0,36.1)]
	var raum := get_world_3d().direct_space_state
	var route := PackedVector3Array()
	for k in range(1,achse.size()):
		var a: Vector2 = achse[k-1]
		var b: Vector2 = achse[k]
		for j in 6:
			var punkt := a.lerp(b,float(j)/6.0)+Vector2(-0.68,0.73)*float(seite)*1.68
			var oben := Vector3(punkt.x,28.0,punkt.y)
			var hit := raum.intersect_ray(PhysicsRayQueryParameters3D.create(oben,oben-Vector3.UP*16.0,1))
			if hit.is_empty() or hit.normal.y<0.72 or (not route.is_empty() and absf(hit.position.y-route[-1].y)>0.7):
				break
			route.append(hit.position+Vector3.UP*0.035)
		if route.size()<k*6:
			break
	if route.size()<10:
		return
	for j in 3:
		var gast := Passant.new()
		gast.name = "BergGast%d" % (j+3 if seite>0 else j)
		gast.farbe = 152+j+(3 if seite>0 else 0)
		gast.tempo_ms = 0.93+0.13*j
		gast.halt_am_ziel = Vector2(3.0,7.5)
		var pfad := route.duplicate()
		if j==1:
			pfad.reverse()
		gast.weg.setze(pfad,false)
		for schritt in (2+j*3 if j!=1 else 5):
			gast.weg.bewege(2.6)
		gast.add_to_group("stadtspaziergang")
		add_child(gast)
