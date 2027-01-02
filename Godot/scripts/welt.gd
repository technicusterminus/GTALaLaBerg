extends Node3D
## Wurzel des Spiels: baut Licht, Stadt, Spieler, Auto, Kamera und HUD zusammen
## und kuemmert sich um Ein- und Aussteigen.
##
## Film ansehen (Bilder):   ... -- --filmtest --bild=/pfad/film.png
## Rauchtest ohne Fenster:  godot --path Godot --headless -- --rauchtest
## Mit Screenshot:          ... -- --rauchtest --bild=/pfad/bild.png
## Ohne Schatten:           ... -- --rauchtest --ohneschatten
## Fotos der Altstadt:      ... -- --foto --bild=/pfad/foto.png (vier feste Blicke)

const EINSTEIGEN_M := 4.0
const STEHLEN_M := 8.0
const SONDER_M := 9.0

var sued := preload("res://scripts/fuchstal.gd").new()
var fahrschule := preload("res://scripts/fahrschule.gd").new()
var _direktkurs := "--fahrschule" in OS.get_cmdline_user_args() and "--geratshof" not in OS.get_cmdline_user_args()
var innen := preload("res://scripts/innenraeume.gd").new()
var stadt := Stadt.new()
var spieler := Spieler.new()
var kamera := Kamera.new()
const Cockpit = preload("res://scripts/cockpit.gd")
var cockpit: Cockpit
var hud := Hud.new()
var wetter := Wetter.new()
var karte := Karte.new()
var verkehr := Verkehr.new()
var polizei := Polizei.new()
var auftraege := Auftraege.new()
var laeden := Laeden.new()
var besitz := preload("res://scripts/besitz.gd").new()
var farbdosen := Farbdosen.new()
var radio := Radio.new()
var schiessbude := Schiessbude.new()
var strassenmoebel := Strassenmoebel.new()
var strassendetail := preload("res://scripts/strassendetail.gd").new()
var strassenschilder := preload("res://scripts/strassenschilder.gd").new()
var freileitung := preload("res://scripts/freileitung.gd").new()
var hallendetail := preload("res://scripts/hallendetail.gd").new()
var unterbau := preload("res://scripts/unterbau.gd").new()
var siedlungshof := Siedlungshof.new()
var musik := Musik.new()
var revier := Revier.new()
var moebel := Moebel.new()
var fassaden := Fassadendetail.new()
var gras := Gras.new()
var platz := Platz.new()
var innenstadt := preload("res://scripts/innenstadt.gd").new()
var belebung := preload("res://scripts/belebung.gd").new()
var verkehrsnaehe := preload("res://scripts/verkehrsnaehe.gd").new()
var hauptplatz_leben := HauptplatzLeben.new()
var drehbuch := Drehbuch.new()
var stadtklang := Stadtklang.new()
var auto: Auto
const Regionalbahn := preload("res://scripts/regionalbahn.gd")
var bahn: Regionalbahn
var zugtuer := {}
var aktuelles_auto: Auto
var aktuelles_sonder: Sonderfahrzeug
var panzer: Sonderfahrzeug
var hubschrauber: Sonderfahrzeug
var kampfheli: Sonderfahrzeug
var sperrgebiet := preload("res://scripts/sperrgebiet.gd").new()
var flugplatztaxi
var farbtreffer := 0

var _rauchtest := false
var _filmtest := false
var _film_bilder := 0
var _spielbild := false
var _bildtempo := preload("res://scripts/bildtempo.gd").new()
var _boden_y := 0.0
var _bildpfad := ""
var _rauch_zeit := 0.0
var _fotomodus := false


func _exit_tree() -> void:
	Figur.ladeauftraege_abschliessen()
	_bildtempo.aktualisiere(get_viewport(), wetter, false)


# Das Testkonto kann auch mit Film oder Figurenwahl geprüft werden.
# Ausschlaggebend für den direkten Einstieg ist der eigene Startschalter.
var _freistart := _freies_spiel(OS.get_cmdline_user_args())


static func _freies_spiel(args: PackedStringArray) -> bool:
	return "--spielbeginn=frei" in args


func _ready() -> void:
	add_to_group("welt")
	add_child(innen)
	sued.name = "Fuchstal"
	add_child(sued)
	add_child(fahrschule)
	_eingaben()
	_umgebung()
	if DisplayServer.get_name() != "headless":
		add_child(Himmelsverkehr.new())
	_maler()
	add_child(preload("res://scripts/hangsockel.gd").new())
	_rauchtest = "--rauchtest" in OS.get_cmdline_user_args()
	_filmtest = "--filmtest" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bild="):
			_bildpfad = arg.substr(7)

	add_child(stadt)
	bahn = stadt.get_node_or_null("Regionalbahn")
	moebel.stadt = stadt
	moebel.rasen = gras
	add_child(moebel)
	fassaden.stadt = stadt
	add_child(fassaden)
	gras.stadt = stadt
	add_child(gras)
	platz.stadt = stadt
	add_child(platz)
	innenstadt.stadt = stadt
	add_child(innenstadt)
	stadtklang.wetter = wetter
	stadtklang.stadt = stadt
	add_child(stadtklang)
	add_child(kamera)
	add_child(spieler)
	add_child(hud)
	add_child(karte)
	add_child(radio)
	karte.kamera = kamera
	karte.auftraege = auftraege
	karte.drehbuch = drehbuch
	karte.navi.netz = polizei
	add_child(verkehr)
	hauptplatz_leben.uhr = wetter
	for gast in verkehr.passanten:
		if gast.is_in_group("stadtspaziergang") and gast.begleitung == null and gast.farbe % 5 < 3 and gast.weg.gueltig() and not gast.weg.rund:
			gast.tagesplan = preload("res://scripts/stadtalltag.gd").new(gast.weg, gast.farbe, wetter)
	belebung.spieler = spieler
	belebung.verkehr = verkehr
	belebung.wetter = wetter
	add_child(belebung)
	verkehrsnaehe.spieler = spieler
	verkehrsnaehe.verkehr = verkehr
	verkehrsnaehe.wetter = wetter
	add_child(verkehrsnaehe)
	hauptplatz_leben.spieler = spieler
	hauptplatz_leben.platz = platz
	hauptplatz_leben.karte = karte
	hauptplatz_leben.laeden = laeden
	add_child(hauptplatz_leben)
	add_child(polizei)
	polizei.fahrerzugriff.ausstieg_begonnen.connect(_cockpit_aus)
	# Aufträge und Reviere brauchen das Strassennetz der Polizei (Hoehe der Ziele).
	auftraege.polizei = polizei
	revier.polizei = polizei
	add_child(auftraege)
	add_child(laeden)
	farbdosen.polizei = polizei
	add_child(farbdosen)
	add_child(schiessbude)
	strassenmoebel.stadt = stadt
	strassenmoebel.polizei = polizei
	add_child(strassenmoebel)
	strassendetail.stadt = stadt
	strassendetail.polizei = polizei
	add_child(strassendetail)
	strassenschilder.stadt = stadt
	strassenschilder.polizei = polizei
	add_child(strassenschilder)
	freileitung.stadt = stadt
	add_child(freileitung)
	hallendetail.stadt = stadt
	add_child(hallendetail)
	unterbau.stadt = stadt
	add_child(unterbau)
	siedlungshof.stadt = stadt
	add_child(siedlungshof)
	musik.welt = self
	musik.karte = karte
	musik.polizei = polizei
	musik.radio = radio
	add_child(musik)
	# Brunnen und Platzfronten entstehen in moebel.gd und platz.gd.
	add_child(revier)
	drehbuch.spieler = spieler
	drehbuch.polizei = polizei
	drehbuch.laeden = laeden
	drehbuch.revier = revier
	drehbuch.stadt = stadt
	drehbuch.welt = self
	_fotomodus = "--foto" in OS.get_cmdline_user_args()
	drehbuch.automatisch = not _freistart and not _rauchtest and not _fotomodus and not sued.direkt and not _direktkurs
	add_child(drehbuch)
	besitz.drehbuch = drehbuch
	besitz.polizei = polizei
	besitz.stadt = stadt
	besitz.wetter = wetter
	add_child(besitz)
	karte.besitz = besitz
	innen.besitz = besitz
	spieler.kamera = kamera
	spieler.wird_versetzt.connect(_vor_versetzung)
	spieler.aktiv(false)  # bis unter dem Spawn der Boden steht
	kamera.ziel = spieler
	kamera.ausnehmen(spieler)
	_fokus_auf(spieler)

	var s: Dictionary = stadt.spawn
	if s.is_empty():
		return  # Daten fehlen, Fehlermeldung kam schon aus stadt.gd
	var start := Vector3(s["x"], s["y"], s["z"])
	spieler.global_position = start + Vector3(0, 3, 0)
	kamera.yaw = deg_to_rad(float(s["blick"]))
	var westprobe := "--testkonto" in OS.get_cmdline_user_args() and "--westhof" in OS.get_cmdline_user_args()
	stadt.startaufbau = not westprobe and not sued.direkt and not _direktkurs and not _fotomodus and DisplayServer.get_name() != "headless"
	stadt.sektor_bereit.connect(innen.sektor_bereit)
	stadt.sektor_bereit.connect(_sektor_bereit.bind(start), CONNECT_ONE_SHOT)
	if _rauchtest:
		call("_rauchtest_ablauf")   # in welt_rauchtest.gd
	elif _fotomodus:
		_foto_ablauf()
	elif "--fpsmessung" in OS.get_cmdline_user_args():
		_fps_messung()
	else:
		Kamera.mausfang(true)


## Wer gerade gesteuert wird (Figur oder Wagen): darauf schauen Stadt, Polizei,
## Verkehr, Auftraege, Laeden, Reviere und HUD.
func _fokus_auf(wer: Node3D) -> void:
	stadt.fokus = wer
	hauptplatz_leben.fokus = wer
	polizei.fokus = wer
	Verkehrsauto.fokus = wer
	auftraege.fokus = wer
	laeden.fokus = wer
	farbdosen.fokus = wer
	schiessbude.fokus = wer
	revier.fokus = wer
	drehbuch.fokus = wer
	hud.ziel = wer
	karte.fokus = wer


## Vom Drehbuch bei Szenen: Film an, die Spielfigur und der Wagen stehen still, das
## HUD ist weg und die Polizei ruht. Nach dem Film kommt die Spielkamera zurueck.
func kino_modus(an: bool) -> void:
	if an:
		_cockpit_aus()
	spieler.gesperrt = an
	if auto != null:
		auto.gesperrt = an
	for a: Auto in get_tree().get_nodes_in_group("auto"):
		a.gesperrt = an
	for s: Sonderfahrzeug in get_tree().get_nodes_in_group("sonderfahrzeug"):
		s.gesperrt = an
	hud.visible = not an
	polizei.pausiert = an
	if not an:
		kamera.aktivieren()


func zaehle_farbtreffer() -> void:
	farbtreffer += 1


## Von der Polizei bei einer Festnahme: aus dem Wagen aussteigen.
func aussteigen_erzwingen() -> void:
	if not zugtuer.is_empty():
		_zug_verlassen(spieler.global_position)
	elif aktuelles_auto != null or aktuelles_sonder != null:
		_aussteigen()


## Von der Polizei bei einer Festnahme: die Figur an einen Ort setzen.
func versetze_spieler(ort: Vector3) -> void:
	spieler.setze_auf_boden(Vector3(ort.x, 0.0, ort.z))


# Vor der ersten Fahrt auch die umliegenden Strassenzuege vorbereiten.
# Eingabe beendet den Vorlauf sofort, fehlende Pakete blockieren den Start nie.
func _startviertel() -> void:
	var hinweis := Label.new()
	hud._platziere(hinweis,19,0.5,1.0,-320,-94,640,48,HORIZONTAL_ALIGNMENT_CENTER)
	var start_ms := Time.get_ticks_msec()
	var stand := -1
	var bau := -1
	# Bei kaltem Shadercache war nach 12 s gelegentlich erst der vierte
	# Sektor bereit. Den Vorlauf nur bei weiterem Ladefortschritt verlängern.
	var frist := start_ms+12000
	while not stadt.umgebung_geladen() and Time.get_ticks_msec()<frist:
		if Input.is_key_pressed(KEY_ENTER) or Input.is_action_pressed("vorwaerts"):
			break
		Figur.zubehoer_vorladen()
		# Auch Teilnetze und Kollisionsformen zählen als Fortschritt.
		if bau != stadt.baufortschritt or stand != stadt._geladen.size():
			bau = stadt.baufortschritt
			frist = mini(start_ms+45000,maxi(frist,Time.get_ticks_msec()+12000))
		if stand != stadt._geladen.size():
			stand = stadt._geladen.size()
			hinweis.text = "Landsberg wird geladen   %d / %d" % [stand,stadt.startumfang]
			if not _freistart:
				hinweis.text += "     ·     Enter zum Loslegen"
		await get_tree().process_frame
	stadt.startaufbau = false
	hinweis.queue_free()
	print("LALABERG_VORLAUF ms=",Time.get_ticks_msec()-start_ms," geladen=",stadt._geladen.size())


func _sektor_bereit(id: String, start: Vector3) -> void:
	# Der erste fertige Sektor kann ein anderer sein als der unter dem Spawn.
	if stadt.eintrag_fuer(start).get("id", "") != id:
		stadt.sektor_bereit.connect(_sektor_bereit.bind(start), CONNECT_ONE_SHOT)
		return
	if stadt.startaufbau:
		await _startviertel()
	# Die Kollisionsform steht erst nach einem Physikschritt im Raum.
	await get_tree().physics_frame
	await get_tree().physics_frame
	var boden := _boden(start)
	_boden_y = boden.y
	spieler.global_position = boden + Vector3(0, 0.1, 0)
	spieler.aktiv(true)
	preload("res://scripts/effekte.gd").waerme(get_tree())
	auto = Auto.new()
	add_child(auto)
	var voraus := kamera.vorwaerts() * 7.0
	auto.global_position = _boden(boden + voraus) + Vector3(0, 0.9, 0)
	auto.rotation.y = kamera.yaw
	_stelle_marken(start)
	if not sued.direkt and not _direktkurs:
		flugplatztaxi = preload("res://scripts/flugplatztaxi.gd").new()
		add_child(flugplatztaxi)
	var args := OS.get_cmdline_user_args()
	if not sued.direkt and not _direktkurs and not _rauchtest and not _filmtest and not _fotomodus and not "--fpsmessung" in args and ((not "--testkonto" in args and not _freistart) or "--figurentest" in args):
		var wahl := preload("res://scripts/figurenwahl.gd").new()
		add_child(wahl)
		wahl.zeigen(spieler)
	print("LALABERG_START boden=%s auto=%s" % [boden, auto.global_position])


## Der erste Auftrag beginnt zwischen Startpunkt und Wagen. Die Karte
## übernimmt direkt die erreichbaren Eingänge und den Stand der Schießbude.
func _stelle_marken(start: Vector3) -> void:
	var mitte := (start + auto.global_position) * 0.5
	auftraege.setze_start_ort(polizei.naechster_punkt(mitte))
	# Im Direktkurs soll die Liefermarke am Spawn keinen Auftrag auslösen.
	if _direktkurs:
		auftraege._erst_hinaus = true
	laeden.stelle(Laeden.Ladenart.LACKIEREREI, polizei.naechster_punkt(Vector3(-1500.0, 0, 120.0)))
	laeden.stelle(Laeden.Ladenart.WAFFEN, polizei.naechster_punkt(Vector3(-376.3, 0, 260.0)))
	# Die Schießbude steht an der Straße hinter dem Waffenladen, die Scheiben stehen
	# quer ueber der Strasse.
	laeden.stelle(Laeden.Ladenart.MODE,Vector3(-6,0.5,-12))
	innen.laden=laeden
	schiessbude.stelle(polizei.naechster_punkt(Vector3(-300.0, 0, 330.0)), Vector3.RIGHT)
	karte.angebote_setzen(laeden,schiessbude,innen.MARKT)
	drehbuch.bereit = true
	verkehrsnaehe.bereit = true
	_stelle_sonderfahrzeuge()
	if drehbuch.automatisch:
		besitz.heimkehr(self)


## Nichts weist auf sie hin: keine Saeule, kein Eintrag auf der Karte. Der Panzer
## steht im Waldstueck westlich der Stadt, der Hubschrauber auf dem Dach des Klinikums,
## dort, wo ein Rettungshubschrauber auch landen wuerde. Beide liegen im Sektor des
## Spawns, die Kollision steht also schon.
func _stelle_sonderfahrzeuge() -> void:
	panzer = _setze_sonder(Sonderfahrzeug.Art.PANZER, Vector2(-1870.7, 407.6), -deg_to_rad(35.0))
	# Das Klinikum hat in der Mitte einen Innenhof; das Flachdach beginnt 14 m weiter
	# noerdlich (y = 43,6), dort steht der Hubschrauber.
	hubschrauber = _setze_sonder(Sonderfahrzeug.Art.HUBSCHRAUBER, Vector2(-1590.0, 156.0), PI)
	kampfheli = preload("res://scripts/einsatzhof.gd").stelle(self)
	sperrgebiet.leitstelle = polizei
	add_child(sperrgebiet)
	if "--testkonto" in OS.get_cmdline_user_args() and "--westhof" in OS.get_cmdline_user_args():
		sperrgebiet.teststart.call_deferred(self)


func _setze_sonder(art: Sonderfahrzeug.Art, xz: Vector2, gier: float) -> Sonderfahrzeug:
	var boden := _boden(Vector3(xz.x, 0.0, xz.y))
	if absf(boden.y) < 0.001:
		push_warning("LALABERG_SONDER kein Boden bei %s" % xz)
		return null
	var s := Sonderfahrzeug.new()
	s.art = art
	add_child(s)
	s.setze_lage(boden + Vector3(0, 0.05, 0), gier)
	return s


## Hoehe des Bodens unter einer Stelle; faellt auf die Stelle selbst zurueck.
func _boden(pos: Vector3) -> Vector3:
	var von := pos + Vector3(0, 300, 0)
	var abfrage := PhysicsRayQueryParameters3D.create(von, pos + Vector3(0, -300, 0))
	abfrage.collision_mask = 1
	var treffer := get_world_3d().direct_space_state.intersect_ray(abfrage)
	return treffer["position"] if not treffer.is_empty() else pos


func _unhandled_input(event: InputEvent) -> void:
	if polizei.fahrerzugriff.fuehrt_heraus() and (event.is_action_pressed("einsteigen") or event.is_action_pressed("cockpit")):
		get_viewport().set_input_as_handled()
		return
	if fahrschule.eingabe(event):
		get_viewport().set_input_as_handled()
		return
	if sued.eingabe(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ansprechen") and spieler.kann_interagieren() and not karte.voll and not karte.menue_offen and innen.angebot(spieler.global_position).begins_with("E  "):
		innen.wechsle(spieler)
		kamera.global_position=spieler.global_position+Vector3.UP*1.5
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("cockpit") and aktuelles_auto != null and not karte.voll and not karte.menue_offen and not spieler.gesperrt:
		if is_instance_valid(cockpit):
			_cockpit_aus()
		elif not Wagenmesh.ist_einspurig(aktuelles_auto.modell):
			cockpit = Cockpit.new()
			cockpit.einbauen(aktuelles_auto,karte)
			hud._tacho.visible = false
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ansprechen") and hauptplatz_leben.spreche_an():
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("springen") and zugtuer.get("zug") == sued.bahn and not (karte.menue_offen or karte.voll):
		sued.bahn.spulen()
	elif event.is_action_pressed("einsteigen") and auto != null:
		if karte.menue_offen or karte.voll or spieler.gesperrt:
			return
		if not zugtuer.is_empty():
			if zugtuer.zug.offen():
				var ziel := _bahnsteig_ausgang()
				if ziel.is_finite():
					_zug_verlassen(ziel)
		elif aktuelles_auto == null and aktuelles_sonder == null:
			if not spieler.kann_interagieren(): return
			var tuer := _zug_in_reichweite()
			if tuer.is_empty():
				_einsteigen()
			else:
				_zug_einsteigen(tuer)
		elif aktuelles_sonder != null:
			var hinweis := aktuelles_sonder.aussteigen_hinweis()
			if hinweis.is_empty():
				_aussteigen()
			elif hinweis != "…":
				Schaden.rueckmeldung(get_tree(), hinweis)
		else:
			_aussteigen()
	elif event is InputEventMouseButton and event.pressed and not karte.menue_offen \
			and not karte.voll:
		Kamera.mausfang(true)


func _einsteigen() -> void:
	if _tuer_fahrt or not spieler.kann_interagieren(): return
	if sperrgebiet.ausgeben(spieler): return
	if flugplatztaxi and flugplatztaxi.nah():
		flugplatztaxi.fahren()
		return
	# Panzer und Hubschrauber zuerst: wer vor dem Panzer steht, will in den Panzer, auch
	# wenn daneben ein Auto parkt.
	var sonder: Sonderfahrzeug = null
	var bestes_sonder := SONDER_M
	for s: Sonderfahrzeug in get_tree().get_nodes_in_group("sonderfahrzeug"):
		if s.hat_fahrer() or s.kaputt:
			continue
		var abstand := s.position_jetzt().distance_to(spieler.global_position)
		if s.is_in_group("staffel"):
			abstand = s.call("einstiegsabstand",spieler.global_position)
		if abstand < bestes_sonder:
			bestes_sonder = abstand
			sonder = s
	if sonder != null:
		if sonder.gesperrt_fuer_spieler():
			Schaden.rueckmeldung(get_tree(), sonder.sperrtext())
		else:
			_steige_ein_sonder(sonder)
		return
	# Dann ein freier eigener Wagen in der Naehe ...
	var nah: Auto = null
	var bester := EINSTEIGEN_M
	for a: Auto in get_tree().get_nodes_in_group("auto"):
		if a.fahrer != null or a.ist_ausgeschaltet():
			continue
		var d := a.global_position.distance_to(spieler.global_position)
		if d < bester:
			bester = d
			nah = a
	# ... sonst ein fahrendes oder parkendes KI-Auto: wer es uebernimmt, stiehlt es.
	var park := verkehr.parkplatz(spieler.global_position,bester)
	if not park.is_empty() or nah == null:
		var ki: Verkehrsauto = null
		var beste: float = STEHLEN_M if park.is_empty() else spieler.global_position.distance_to(park.lage.origin)
		for v: Verkehrsauto in get_tree().get_nodes_in_group("verkehrsauto"):
			if v.ist_ausgeschaltet() or (flugplatztaxi and v == flugplatztaxi.wagen):
				continue
			var d := v.global_position.distance_to(spieler.global_position)
			if d < beste:
				beste = d
				ki = v
		if ki==null and not park.is_empty():
			_an_tuer(verkehr.uebernehme_parker(park))
			return
		if ki == null:
			Schaden.rueckmeldung(get_tree(), "Kein freies Fahrzeug in Reichweite – näher herangehen")
			return
		nah = _uebernimm(ki)
	_an_tuer(nah)


## Ein KI-Auto wird zum fahrbaren Wagen; das KI-Auto verschwindet. Das ist
## Diebstahl, und ein Streifenwagen wiegt doppelt.
func _uebernimm(ki: Verkehrsauto) -> Auto:
	var neu := Auto.new()
	neu.lack = ki.lack
	neu.modell = ki.modell
	neu.uebernommen = true
	add_child(neu)
	neu.loch=ki.loch.duplicate()
	neu.reifen=ki.reifen.duplicate()
	neu.leben=ki.leben
	neu.motorzustand=ki.motorzustand
	preload("res://scripts/autoglas.gd").uebertrage(ki,neu)
	neu.global_position = ki.position_jetzt() + Vector3.UP*(neu._radius+0.07 if Wagenmesh.ist_einspurig(neu.modell) else 0.4)
	# Das Netz der KI schaut nach +X, der fahrbare Wagen nach -Z.
	neu.rotation.y = ki.gier() - PI / 2.0
	ki.remove_from_group("verkehrsauto")
	ki.remove_from_group("verletzbar")
	Schaden.melde(get_tree(), Schaden.Tat.AUTO_GESTOHLEN)
	if ki.polizei:
		Schaden.melde(get_tree(), Schaden.Tat.POLIZEI_BESCHOSSEN)
	ki.queue_free()
	return neu


func _zug_in_reichweite() -> Dictionary:
	if not spieler.kann_interagieren():
		return {}
	var tuer := sued.bahn.einstieg(spieler.global_position)
	return bahn.einstieg(spieler.global_position) if bahn and tuer.is_empty() else tuer


func _zug_einsteigen(tuer: Dictionary) -> void:
	zugtuer = tuer
	var wagen: AnimatableBody3D = tuer.wagen
	spieler.aktiv(false)
	spieler.reparent(wagen)
	spieler.position = Vector3(-float(tuer.seite)*0.87,0.82,2.32)
	kamera.ziel = spieler
	kamera.ausnehmen(wagen)
	kamera.hoehe = 1.20
	kamera.abstand_setzen(0.0)
	# Vom Fensterplatz schräg durch den Wagen auf den Bahnsteig blicken.
	var blick := wagen.global_basis*Vector3(float(tuer.seite)*0.40,0,-1.0).normalized()
	kamera.yaw = atan2(-blick.x,-blick.z)
	kamera.pitch = -0.06
	kamera.global_position = spieler.global_position+Vector3.UP*kamera.hoehe
	Schaden.rueckmeldung(get_tree(),"Fensterplatz · "+tuer.zug.linie+" nach "+tuer.zug.fahrtziel())


func _bahnsteig_ausgang() -> Vector3:
	if zugtuer.zug == sued.bahn:
		return sued.bahn.ausgang(zugtuer)
	var wagen: Node3D = zugtuer.wagen
	var ost := 1 if wagen.global_basis.x.x > 0 else -1
	var p := wagen.to_global(Vector3(ost*2.95,0.52,float(zugtuer.z)))
	# Die feste Ausstiegsfläche liegt auf beiden modellierten Bahnsteigen 58 cm
	# über dem Gleis. Ein Dach oder ein anderer Fahrgast darf sie nicht verdecken.
	var id := String(stadt.eintrag_fuer(p).get("id",""))
	return p+Vector3.UP*0.10 if stadt.ist_geladen(id) else Vector3.INF


func _vor_versetzung() -> void:
	if fahrschule.aktiv:
		fahrschule.abbrechen()
	sued.rueckflug=0
	sued.schirm.ende()
	if innen.ort!=0:
		kamera.abstand_setzen(4.5)
		kamera.hoehe=1.5
		innen.leeren()
	if not zugtuer.is_empty():
		_zug_verlassen(spieler.global_position)


func _zug_verlassen(ort: Vector3) -> void:
	spieler.reparent(self)
	spieler.global_transform = Transform3D(Basis.IDENTITY,ort)
	zugtuer = {}
	spieler.aktiv(true)
	kamera.hoehe = spieler.augenhoehe
	kamera.abstand_setzen(4.5)
	kamera.ausnehmen(spieler)
	hud.tempo_ms = 0.0



func _steige_ein(wagen: Auto) -> void:
	innen.letzter_wagen = wagen
	aktuelles_auto = wagen
	wagen.fahrer = spieler
	radio.fahrt(true)
	spieler.aktiv(false)
	kamera.ziel = wagen
	kamera.hoehe = 1.2
	kamera.abstand_setzen(7.0)
	kamera.ausnehmen(wagen)
	_fokus_auf(wagen)
	Schaden.rueckmeldung(get_tree(), "Eingestiegen – W/S fahren, Leertaste bremsen, F aussteigen")


func _steige_ein_sonder(s: Sonderfahrzeug) -> void:
	aktuelles_sonder = s
	s.setze_fahrer(spieler)
	s.kamera = kamera
	spieler.aktiv(false)
	kamera.ziel = s
	kamera.hoehe = 4.2 if s.art == Sonderfahrzeug.Art.PANZER else 2.2
	kamera.abstand_setzen(16.0 if s.art == Sonderfahrzeug.Art.PANZER else 11.0)
	if s.art == Sonderfahrzeug.Art.KAMPFHELI:
		kamera.hoehe = 4.3
		kamera.abstand_setzen(14.5)
		kamera.yaw = s._gier - PI/2
		kamera.pitch = -0.22
	if s.art == Sonderfahrzeug.Art.FLUGZEUG:
		kamera.hoehe = 3.1
		kamera.abstand_setzen(15.0)
		kamera.yaw = s._gier - PI/2
		kamera.folge_yaw = kamera.yaw
		sued.maschine = s
	kamera.ausnehmen(s)
	_fokus_auf(s)
	Schaden.rueckmeldung(get_tree(), s.steuerungstext())
	print("LALABERG_SONDER eingestiegen art=%d" % s.art)


func _cockpit_aus() -> void:
	if is_instance_valid(cockpit):
		kamera.aktivieren()
		hud._tacho.visible = true
		cockpit.queue_free()
		cockpit = null


func _aussteigen() -> void:
	_cockpit_aus()
	radio.fahrt(false)
	if aktuelles_sonder != null:
		var s := aktuelles_sonder
		aktuelles_sonder = null
		s.setze_fahrer(null)
		var seite := s.rechts() * (5.8 if s.art == Sonderfahrzeug.Art.FLUGZEUG else 4.5)
		if s.is_in_group("staffel"):
			spieler.global_position = s.call("ausstiegspunkt")
		else:
			spieler.global_position = s.position_jetzt() + seite + Vector3(0, 0.8, 0)
		spieler.aktiv(true)
		kamera.ziel = spieler
		kamera.hoehe = spieler.augenhoehe
		kamera.abstand_setzen(4.5)
		kamera.ausnehmen(spieler)
		kamera.folge_yaw = NAN
		_fokus_auf(spieler)
		hud.tempo_ms = 0.0
		return
	var a := aktuelles_auto
	aktuelles_auto = null
	a.fahrer = null
	spieler.global_position = a.global_position - a.global_basis.x * 2.2 + Vector3(0, 0.6, 0)
	spieler.aktiv(true)
	kamera.ziel = spieler
	kamera.hoehe = spieler.augenhoehe
	kamera.abstand_setzen(4.5)
	kamera.ausnehmen(spieler)
	kamera.folge_yaw = NAN
	_fokus_auf(spieler)
	hud.tempo_ms = 0.0


func _process(delta: float) -> void:
	# In der Fahrerperspektive keine Wechsel der Renderziele und Schattenatlanten.
	# Beim Wechsel aus der Verfolgerkamera setzt Bildtempo die volle Aufloesung zurueck.
	var fahrt := aktuelles_auto != null or aktuelles_sonder != null or not zugtuer.is_empty()
	_bildtempo.aktualisiere(get_viewport(), wetter, fahrt and not is_instance_valid(cockpit))
	var tuer := {} if fahrt else _zug_in_reichweite()
	if not zugtuer.is_empty():
		var zug: Regionalbahn = zugtuer.zug
		var vorwaerts: Vector3 = -zug.wagen[0].global_basis.z
		spieler.velocity = vorwaerts * zug.richtung * zug.tempo
		hud.tempo_ms = zug.tempo
		hud.hinweis = "F  aussteigen · "+zug.haltestelle() if zug.offen() else zug.linie+"  ·  Richtung "+zug.fahrtziel()
		if zug == sued.bahn and sued.bahn.kann_spulen():
			hud.hinweis += "     Leertaste  bis zum nächsten Halt vorspulen"
	elif aktuelles_sonder != null:
		hud.tempo_ms = absf(aktuelles_sonder.tempo)
		hud.hinweis = "F  aussteigen"
		if aktuelles_sonder.art == Sonderfahrzeug.Art.KAMPFHELI:
			kamera.folge_yaw = aktuelles_sonder._gier - PI/2 if absf(aktuelles_sonder.tempo) > 3.0 else NAN
		if aktuelles_sonder.art in [Sonderfahrzeug.Art.HUBSCHRAUBER, Sonderfahrzeug.Art.KAMPFHELI]:
			hud.hinweis = aktuelles_sonder.flughinweis()
	elif aktuelles_auto != null:
		var vor := -aktuelles_auto.global_basis.z
		kamera.folge_yaw = atan2(-vor.x, -vor.z) if aktuelles_auto.tempo_ms > 2.0 else NAN
		hud.tempo_ms = aktuelles_auto.tempo_ms
		hud.hinweis = "F  aussteigen"
		if not Wagenmesh.ist_einspurig(aktuelles_auto.modell):
			hud.hinweis += "   V  Ansicht   M  Navi"
			if not fahrschule.aktiv and aktuelles_auto.tempo_ms < 0.4 and not drehbuch.laeuft() and polizei.sterne == 0:
				hud.hinweis += "   F6/F7  Fahrschule"
	elif not tuer.is_empty():
		hud.hinweis = "F  einsteigen · "+tuer.zug.linie+" nach "+tuer.zug.fahrtziel()
	elif auto != null and (spieler.global_position.distance_to(auto.global_position) < EINSTEIGEN_M or not verkehr.parkplatz(spieler.global_position,EINSTEIGEN_M).is_empty()):
		hud.hinweis = "F  einsteigen"
	else:
		hud.hinweis = ""
	if not fahrt and spieler.kann_interagieren():
		var angebot := innen.angebot(spieler.global_position)
		if angebot!="": hud.hinweis=angebot
		var wache := sperrgebiet.hinweis(spieler)
		if wache!="": hud.hinweis=wache
	if flugplatztaxi:
		if flugplatztaxi.unterwegs:
			hud.hinweis = "Taxi zum Flugplatz Geratshof"
		elif flugplatztaxi.nah():
			hud.hinweis = "F  Taxi zum Flugplatz Geratshof · kostenlos"
	hud.sterne = polizei.hole_sterne()
	hud.gesehen = polizei.wird_gesehen()
	hud.such_anteil = polizei.such_anteil()
	hud.festnahme_anteil = polizei.festnahme_anteil()
	hud.drehbuch_text = drehbuch.hud_text(kamera.vorwaerts())
	hud.auftrag_text = _auftrag_text()
	if fahrschule.aktiv or aktuelles_sonder in sued.flugzeuge or sued.schirm.aktiv:
		hud.auftrag_text = ""
		hud.drehbuch_text = ""
		hud.hinweis = ""
	hud.revier_text = "" if fahrschule.aktiv or aktuelles_sonder in sued.flugzeuge or sued.schirm.aktiv else revier.hud_text()
	hud.laden_text = laeden.menue_text()
	hud.bude_text = schiessbude.hud_text()
	hud.leben = ceili(spieler.leben)
	hud.geld = Konto.geld()
	hud.waffe = spieler.waffe.art_name()
	hud.ruf = Konto.stufe(Konto.Wert.RUF)
	if _filmtest and not _bildpfad.is_empty():
		_rauch_zeit += delta
		# Zwei Bilder aus dem Film: der Prolog beginnt von selbst.
		if _film_bilder < 4 and _rauch_zeit > 12.0 + 9.0 * _film_bilder:
			var film := get_viewport().get_texture().get_image()
			var pfad := _bildpfad.replace(".png", "_%d.png" % _film_bilder)
			film.save_png(pfad)
			print("LALABERG_BILD %s mission=%s" % [pfad, drehbuch.laeuft()])
			_film_bilder += 1
			if _film_bilder >= 4:
				get_tree().quit(0)
	if _rauchtest:
		_rauch_zeit += delta
		if not _bildpfad.is_empty() and _rauch_zeit > 15.0 and not _spielbild:
			_spielbild = true
			_bild("spiel")


## Auftragszeile mit Richtungspfeil zur Kamera, Entfernung und Restzeit.
func _auftrag_text() -> String:
	var gesteuert: Node3D = aktuelles_auto if aktuelles_auto != null else spieler
	var fokus_pos: Vector3 = gesteuert.global_position
	if not auftraege.unterwegs and not auftraege.angebot:
		return ""
	var ziel := auftraege.hole_wegpunkt()
	var d := Vector2(ziel.x - fokus_pos.x, ziel.z - fokus_pos.z)
	var pfeile := ["↑", "↖", "←", "↙", "↓", "↘", "→", "↗"]
	var ang := kamera.vorwaerts().signed_angle_to(Vector3(d.x, 0, d.y), Vector3.UP)
	var pfeil: String = pfeile[posmod(roundi(ang / (PI / 4.0)), 8)]
	if not auftraege.unterwegs:
		return "Brief auf der Karte · Auftrag annehmen   %s %d m" % [pfeil, roundi(d.length())]
	var rest := auftraege.restzeit()
	var art_text := auftraege.art_name()
	if auftraege.art == Auftraege.Art.RENNEN:
		art_text += " %d/%d" % [auftraege.rennen_punkt + 1, auftraege.rennen_punkte()]
	elif auftraege.art == Auftraege.Art.STREIFE:
		art_text += " (noch %d)" % auftraege.streife_rest
	return "%s → %s   %s %d m   %d:%02d   %d €" % [
			art_text, auftraege.hole_zielname(), pfeil, roundi(d.length()),
			floori(rest / 60.0), floori(rest) % 60, auftraege.lohn]


# --- Fotomodus ----------------------------------------------------------------

## Feste Blicke in die Altstadt, um Aenderungen an Haeusern, Daechern und Pflaster
## immer am selben Bild zu vergleichen. Auge und Ziel in Godot-Metern (x, z), Hoehe
## ueber dem Boden; ohne HUD und ohne Film. Je Blick ein Bild neben --bild=...
const FOTOS := {
	"platz_turm": [Vector2(-30, -5), 1.7, Vector2(49.5, -18.5), 9.0],      # Hauptplatz zum Schmalzturm
	"platz_rathaus": [Vector2(12, -24), 1.7, Vector2(-49.8, -30.6), 7.0],  # zum Historischen Rathaus
	"gasse": [Vector2(-6.0, -106.3), 1.7, Vector2(7.4, -145.5), 5.0],       # auf der Strasse (Netzknoten) zur Stadtpfarrkirche
	"luft": [Vector2(90, 80), 75.0, Vector2(0, -10), 0.0],                  # Luftbild ueber dem Platz
	"brunnen": [Vector2(9.5, -13.0), 1.7, Vector2(0.3, -5.2), 2.8],         # Marienbrunnen aus der Naehe
	"fassade_nah": [Vector2(-8, -26), 1.7, Vector2(-30, -16), 6.0],         # Westseite des Platzes von nah (Fassadendetails)
	"fassade_ganz_nah": [Vector2(-22, -31), 1.7, Vector2(-33, -25), 7.0],  # wenige Meter vor einer Fassade
	"wiese_nah": [Vector2(-1638, 58), 1.5, Vector2(-1633.5, 60.0), -0.7],     # Gras, Blumen schraeg von oben
	"baum_nah": [Vector2(-1627.5, 57), 1.5, Vector2(-1623.5, 54.4), -0.5],    # Bodendecker unter dem Busch
	"pflaster_nah": [Vector2(-2, -12), 1.5, Vector2(3, -18), -0.6],           # Fugen am Hauptplatz
	"kies_nah": [Vector2(-296, 108), 1.7, Vector2(-287, 101), -1.2],            # Kiesbank am Westufer
	"dach_nah": [Vector2(-880, 830), 24.0, Vector2(-850, 800), 6.0],          # Falzziegel der Vorstadt
	"turm_kopf": [Vector2(88, -4), 20.0, Vector2(49.65, -18.6), 11.0],        # Winkeldach und Laterne
	"berg_oben": [Vector2(108, 23), 48.0, Vector2(107.6, 22.6), -30.0],       # Alte Bergstrasse von oben
	"berg_hoch": [Vector2(69, -10.5), 1.7, Vector2(98, 14), 4.0],              # vom Turm bergauf
	"platz_kante": [Vector2(35, -21), 1.7, Vector2(-8, -22), 3.5],              # vom Turm auf den Platz
	"platz_brunnen": [Vector2(-11, 3), 1.7, Vector2(8, -14), 2.0],            # Brunnen mit Turm
	"platz_oben": [Vector2(0, -5), 85.0, Vector2(-0.5, -5.4), -30.0],         # Hauptplatz von oben
	"turm_gasse": [Vector2(98, 14.5), 1.7, Vector2(62, -14), 5.5],        # wie das Foto aus der Bergstrasse
	"boden": [Vector2(-30, -5), 1.7, Vector2(25, -14), -2.0],                # ueber das Pflaster (Naesse, Pfuetzen)
	# Westen: zwischen Buergermeister-Dr.-Hartmann-Strasse (um x -1650) und JVA (x -650)
	"west_luft": [Vector2(-1500, 250), 160.0, Vector2(-1000, -250), 0.0],
	"west_hartmann": [Vector2(-1640, 60), 1.7, Vector2(-1500, -40), 3.0],
	"west_breslauer": [Vector2(-1300, 30), 1.7, Vector2(-1150, -60), 3.0],
	"west_jva": [Vector2(-760, -330), 1.7, Vector2(-651, -454), 8.0],
	"klinikum": [Vector2(-1650, 95), 1.7, Vector2(-1612, 125), 4.0],
	# Katharinenvorstadt: Danziger Platz und Katharinenstrasse (Achse ab x -977 / z 813)
	"kath_danziger": [Vector2(-1040, 770), 1.7, Vector2(-977, 812), 3.0],
	"kath_strasse": [Vector2(-935, 819), 1.7, Vector2(-790, 775), 3.0],
	"kath_mitte": [Vector2(-640, 685), 1.7, Vector2(-540, 595), 3.0],
	"kath_brett": [Vector2(-933, 817), 5.0, Vector2(-928.7, 819.2), 0.0],
	"kath_insel": [Vector2(-928, 808), 9.0, Vector2(-935, 811), 0.0],
	"kath_oben": [Vector2(-601, 647), 45.0, Vector2(-600, 646), 0.0],
	# Buergermeister-Dr.-Hartmann-Strasse (Achse aus orte.json)
	"hart_sued": [Vector2(-1734, 0), 1.7, Vector2(-1705, 95), 4.0],
	"hart_klinik": [Vector2(-1688, 140), 1.7, Vector2(-1645, 240), 4.0],
	"hart_kurve": [Vector2(-1621, 325), 1.7, Vector2(-1575, 460), 4.0],
	"reihen_west": [Vector2(-1618, -22), 1.7, Vector2(-1606, -31), 1.2],
	"hart_reihen": [Vector2(-1600, 385), 1.7, Vector2(-1578, 420), 2.0],
	"hart_vorgarten": [Vector2(-1586, 402), 1.7, Vector2(-1597, 418), 1.0],
	"hart_luft": [Vector2(-1820, 120), 85.0, Vector2(-1650, 190), 0.0],
	"kath_hof": [Vector2(-760, 700), 1.7, Vector2(-720, 690), 2.0],
	"kath_hof_luft": [Vector2(-780, 760), 40.0, Vector2(-720, 700), 0.0],
	"kath_parker": [Vector2(-822, 1190), 1.7, Vector2(-830, 1135), 1.2],
	"kath_hecke": [Vector2(-722, 736), 1.7, Vector2(-772, 756), 0.8],
	"kath_haupt": [Vector2(-979.0, 1008.0), 3.0, Vector2(-983.4, 973.3), 0.5],
	"kath_wohnzeile": [Vector2(-660.0, 1058.0), 3.0, Vector2(-625.0, 1058.0), 0.5],
	"kath_luft": [Vector2(-900, 900), 110.0, Vector2(-700, 740), 0.0],
	# Strassenbilder quer durch die Stadt: Vergleich nach Aenderungen am Hausbestand
	"stadt_west": [Vector2(-871.1, 138.9), 2.2, Vector2(-901, 130), 5.0],
	"stadt_kath": [Vector2(-1063.8, 454.5), 2.2, Vector2(-1090, 457), 5.0],
	"stadt_bresl": [Vector2(-1427.7, 180.8), 2.2, Vector2(-1409, 161), 5.0],
	"stadt_nordwest": [Vector2(-1152.8, -707.9), 2.2, Vector2(-1154, -677), 5.0],
	"stadt_00": [Vector2(-131.5, -6.9), 1.8, Vector2(-133.5, -43.5), 3.0],
	"stadt_01": [Vector2(-1799.5, 41.9), 1.8, Vector2(-1814.0, 4.3), 3.0],
	"stadt_02": [Vector2(-902.3, 1178.7), 1.8, Vector2(-895.8, 1220.8), 3.0],
	"stadt_03": [Vector2(-1018.7, -995.6), 1.8, Vector2(-1033.6, -957.7), 3.0],
	"stadt_04": [Vector2(-166.3, -922.0), 1.8, Vector2(-148.2, -888.9), 3.0],
	"stadt_05": [Vector2(-931.5, 180.9), 1.8, Vector2(-972.8, 176.2), 3.0],
	"stadt_06": [Vector2(-210.9, 764.1), 1.8, Vector2(-220.1, 800.0), 3.0],
	"stadt_07": [Vector2(-1484.3, 729.0), 1.8, Vector2(-1523.1, 729.3), 3.0],
	"stadt_08": [Vector2(-675.1, -429.9), 1.8, Vector2(-725.4, -402.7), 3.0],
	"stadt_09": [Vector2(-1467.0, -569.1), 1.8, Vector2(-1547.6, -560.0), 3.0],
	"stadt_10": [Vector2(-746.7, 702.8), 1.8, Vector2(-770.5, 653.8), 3.0],
	"stadt_11": [Vector2(-1334.9, -118.4), 1.8, Vector2(-1396.4, -111.5), 3.0],
	# Wahrzeichen und Schulen
	"mark_jva": [Vector2(-640, -330), 14.0, Vector2(-651, -454), 10.0],
	"mark_platanen": [Vector2(-1215, -445), 12.0, Vector2(-1147, -499), 6.0],
	"mark_kathschule": [Vector2(-690, 1120), 42.0, Vector2(-744, 1069), 4.0],
	"mark_bayertor": [Vector2(425, 125), 2.5, Vector2(376, 111), 14.0],
	"mark_mutterturm": [Vector2(-395, -35), 3.0, Vector2(-440, -62), 10.0],
	"mark_mutterturm_nah": [Vector2(-404, -86), 9.0, Vector2(-439.6, -62.5), 9.0],
	"mark_pfarrkirche": [Vector2(-45, -110), 14.0, Vector2(7, -145), 16.0],
	"mark_johannis": [Vector2(-75, -262), 22.0, Vector2(-40, -285), 6.0],
	"mark_faerbertor": [Vector2(-212, -250), 36.0, Vector2(-171, -234), 6.0],
	"turm_pfarrkirche": [Vector2(-18, -138), 55.0, Vector2(9.4, -160.8), -8.0],
	"turm_heiligkreuz": [Vector2(192, -8), 32.0, Vector2(219, 25.35), -9.0],
	"mark_heiligkreuz": [Vector2(200, 45), 8.0, Vector2(241, 9), 14.0],
	"mark_museum": [Vector2(191, 66), 2.0, Vector2(184, 38), -6.0],
	"mark_bahnhof": [Vector2(-430, 300), 30.0, Vector2(-376, 260), 4.0],
	"mark_engel": [Vector2(-1045, 85), 5.0, Vector2(-1006, 47), 10.0],
	"mark_kloster": [Vector2(630, 10), 32.0, Vector2(695, -57), 4.0],
	"mark_christus": [Vector2(-265, -555), 16.0, Vector2(-233, -587), 8.0],
	"mark_klosterkirche": [Vector2(-95, 150), 20.0, Vector2(-58, 123), 8.0],
	"mark_lech": [Vector2(-260, 60), 25.0, Vector2(-100, 0), 5.0],
	# Freigelegte Viertel (Tools/gelaendekorrektur.py)
	"alt_nord_luft": [Vector2(-60, -330), 70.0, Vector2(80, -190), 0.0],
	"alt_nord_gasse": [Vector2(52, -165), 2.2, Vector2(70, -200), 4.0],
	"alt_torplatz": [Vector2(365, 118), 2.2, Vector2(335, 110), 1.5],
	"alt_bergstrasse": [Vector2(191.1, 112.3), 1.7, Vector2(166, 107), 3.0],
	"alt_gasse_steil": [Vector2(164.3, 84.7), 1.7, Vector2(189, 80.5), 1.0],
	"alt_laeden": [Vector2(96.5, 11.5), 1.7, Vector2(109, 24), 2.0],
	# Aus der Naehe: Putz, Sockel, Ladenholz
	"tiefe_bergstrasse": [Vector2(191.1, 112.3), 1.6, Vector2(189.2, 113.2), 1.5],
	"tiefe_nord": [Vector2(52, -165), 1.7, Vector2(53.2, -168), 1.9],
	"tiefe_daecher": [Vector2(60, -178), 1.7, Vector2(70, -200), 2.4],
	# Haustueren der Siedlungen (hausformen.gd)
	"tuer_braun": [Vector2(417.46, 290.69), 1.5, Vector2(419.42, 290.59), 1.35],
	"tuer_gruen": [Vector2(176.66, 435.56), 1.5, Vector2(174.71, 435.73), 1.35],
	"tuer_rot": [Vector2(492.48, -481.41), 1.5, Vector2(491.99, -479.51), 1.35],
	"tuer_weiss": [Vector2(419.02, 292.76), 1.5, Vector2(417.06, 292.78), 1.35],
	"tiefe_steil": [Vector2(164.3, 84.7), 1.6, Vector2(166.6, 83.3), 1.7],
	"tiefe_vorstadt": [Vector2(-708, 1080), 1.7, Vector2(-711, 1076), 2.3],
	"alt_sandauer": [Vector2(-45, -520), 18.0, Vector2(15, -490), 2.0],
	"alt_kreuz_luft": [Vector2(140, 90), 60.0, Vector2(250, 30), 0.0],
	"alt_lech_sued": [Vector2(-160, 1010), 35.0, Vector2(-240, 990), 0.0],
	"klinikum_luft": [Vector2(-1720, 40), 60.0, Vector2(-1600, 150), 0.0],
}


func _foto_ablauf() -> void:
	hud.visible = false
	karte.visible = false
	fassaden.scheibe_us = 12000
	strassendetail.scheibe_us = 12000
	strassenschilder.scheibe_us = 12000
	var blick := Node3D.new()
	add_child(blick)
	var kam := Camera3D.new()
	kam.fov = 70.0
	add_child(kam)
	var nur := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--nur="):
			nur = arg.substr(6)
	# --ansicht=name:x,z,hoehe,zielx,zielz,zielhoehe  (mehrere mit ; getrennt) für freie Standorte
	var liste := FOTOS.duplicate()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ansicht="):
			liste = {}
			for teil in arg.trim_prefix("--ansicht=").split(";"):
				var w := teil.get_slice(":", 1).split_floats(",")
				liste[teil.get_slice(":", 0)] = [Vector2(w[0], w[1]), w[2], Vector2(w[3], w[4]), w[5]]
	for name: String in liste:
		if nur != "" and not Array(nur.split(",")).any(func(n: String) -> bool: return name.begins_with(n)):
			continue
		var f: Array = liste[name]
		var auge2: Vector2 = f[0]
		var ziel2: Vector2 = f[2]
		blick.global_position = Vector3(auge2.x, 0, auge2.y)
		stadt.fokus = blick
		# Sektoren laden lassen; die Kollision steht erst nach Physikschritten.
		await get_tree().create_timer(7.0).timeout
		# Auf einem ausgelasteten Rechner genügen feste Sekunden nicht: der Sektor muss stehen.
		var ladefrist := Time.get_ticks_msec() + 40000
		var hier: String = stadt.eintrag_fuer(blick.global_position).get("id", "")
		while hier != "" and not stadt.ist_geladen(hier) and Time.get_ticks_msec() < ladefrist:
			await get_tree().create_timer(0.25).timeout
		# Auch der Hintergrund im Nachbarsektor gehört ins Bild.
		var dort: String = stadt.eintrag_fuer(Vector3(ziel2.x, 0, ziel2.y)).get("id", "")
		while dort != "" and not stadt.ist_geladen(dort) and Time.get_ticks_msec() < ladefrist:
			await get_tree().create_timer(0.25).timeout
		await get_tree().create_timer(1.0).timeout
		var frist := Time.get_ticks_msec() + 25000
		while (siedlungshof.offen > 0 or fassaden.beschaeftigt() or strassendetail.auftraege_aktiv > 0 or strassenschilder.auftraege_aktiv > 0 or freileitung.auftraege_aktiv > 0 or hallendetail.auftraege_aktiv > 0 or unterbau.auftraege_aktiv > 0) and Time.get_ticks_msec() < frist:
			await get_tree().create_timer(0.25).timeout
		await get_tree().physics_frame
		var auge := _boden(Vector3(auge2.x, 0, auge2.y)) + Vector3(0, float(f[1]), 0)
		var ziel := _boden(Vector3(ziel2.x, 0, ziel2.y)) + Vector3(0, float(f[3]), 0)
		kam.global_position = auge
		kam.look_at(ziel, Vector3.UP)
		kam.make_current()
		await get_tree().create_timer(1.5).timeout
		_bild(name)
		if "--wasist" in OS.get_cmdline_user_args():
			_nenne_bauteile(name, ziel)
		if "--sichtpruefung" in OS.get_cmdline_user_args():
			for g in stadt.find_children("*","GeometryInstance3D",true,false):
				if g.visibility_range_end > 0.0:
					var b: AABB = g.global_transform*g.get_aabb()
					var halb := Vector2(b.size.x,b.size.z).length()*0.5
					if halb > g.visibility_range_end*0.6:
						print("SICHT %s/%s halb=%.0f sicht=%.0f stueck=%d" % [g.get_parent().name,g.name,halb,g.visibility_range_end,g.multimesh.instance_count if g is MultiMeshInstance3D else 1])
	get_tree().quit(0)


## Nennt jedes Netz mit Ecken oder Teilen höchstens 2 m neben dem Zielpunkt einer Aufnahme.
func _nenne_bauteile(name: String, ziel: Vector3) -> void:
	for g: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		var lage := g.global_transform
		if not (lage * g.get_aabb()).grow(2.0).has_point(ziel):
			continue
		var treffer := 0
		if g is MultiMeshInstance3D and g.multimesh != null:
			for i in g.multimesh.instance_count:
				var o: Vector3 = lage * g.multimesh.get_instance_transform(i).origin
				treffer += 1 if o.distance_to(ziel) < 2.0 else 0
		elif g is MeshInstance3D and g.mesh is ArrayMesh:
			for f in g.mesh.get_surface_count():
				for e: Vector3 in g.mesh.surface_get_arrays(f)[Mesh.ARRAY_VERTEX]:
					treffer += 1 if (lage * e).distance_to(ziel) < 2.0 else 0
		if treffer > 0:
			print("WASIST %s %s treffer=%d" % [name, get_path_to(g), treffer])


# --- Rauchtest ----------------------------------------------------------------

## Speichert ein Bild des Spielfensters neben --bild=..., mit dem Namen als Endung.
func _bild(name: String) -> void:
	if _bildpfad.is_empty() or DisplayServer.get_name() == "headless":
		return
	var pfad := _bildpfad.replace(".png", "_%s.png" % name)
	get_viewport().get_texture().get_image().save_png(pfad)
	print("LALABERG_BILD %s" % pfad)
	_lastverteilung()
	print("LALABERG_LAST %s aufrufe=%d dreiecke=%d objekte=%d fps=%d" % [name,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			Engine.get_frames_per_second()])


## Malerei-Filter (maler.gdshader) zwischen 3D-Bild und Oberflaeche; nur mit --maler (die Stadt
## soll echt aussehen, nicht gemalt).
func _maler() -> void:
	if not "--maler" in OS.get_cmdline_user_args():
		return
	var ebene := CanvasLayer.new()
	ebene.layer = 0
	var flaeche := ColorRect.new()
	flaeche.set_anchors_preset(Control.PRESET_FULL_RECT)
	flaeche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shader/maler.gdshader")
	flaeche.material = m
	ebene.add_child(flaeche)
	add_child(ebene)


# --- Aufbau -----------------------------------------------------------------

func _umgebung() -> void:
	# Natuerliches Licht eines bayerischen Spaetsommertags: klar, aber nicht die
	# Postkartensonne Kaliforniens. Kein Grauschleier, keine Uebersaettigung.
	var himmel := ShaderMaterial.new()
	himmel.shader = preload("res://shader/himmel.gdshader")
	himmel.set_shader_parameter("wolkenfeld",preload("res://texturen/wolkenfeld.png"))
	var sky := Sky.new()
	sky.sky_material = himmel
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# Umgebungslicht zur Haelfte warmes Grau statt nur Himmelsblau: so sieht
	# ein Schatten aus, in den die Hauswaende gegenueber Licht zurueckwerfen.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.60, 0.55, 0.48)
	env.ambient_light_energy = 0.55
	env.ambient_light_sky_contribution = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.9
	env.tonemap_white = 6.0
	# Umgebungsverdeckung: dunkle Ecken in Gassen, unter Traufen, an Laibungen.
	var ohne_schatten := "--ohneschatten" in OS.get_cmdline_user_args()
	env.ssao_enabled = not ohne_schatten
	env.ssao_radius = 1.08
	env.ssao_intensity = 2.0
	env.ssao_power = 1.5
	env.ssao_detail = 0.83
	env.ssao_light_affect = 0.16
	env.glow_enabled = true
	env.glow_intensity = 0.34
	env.glow_strength = 0.9
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.2
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.0
	# Dunst nur ganz in der Ferne, damit die Altstadt klar bleibt.
	env.fog_enabled = true
	env.fog_light_color = Color(0.66, 0.76, 0.90)
	env.fog_density = 0.0002
	env.fog_aerial_perspective = 0.25
	# Der Dunst liegt ueber der Stadt, nicht vor dem Himmel: sonst faerbt er ihn ganz ein
	# (blass am Tag, einheitlich rosa am Abend).
	env.fog_sky_affect = 0.12
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sonne := DirectionalLight3D.new()
	# Tiefer und waermer als vorher: lange Schatten in den Gassen, warmes Licht auf
	# den Fassaden der Westseite des Hauptplatzes.
	sonne.rotation_degrees = Vector3(-38, 140, 0)
	sonne.shadow_enabled = not "--ohneschatten" in OS.get_cmdline_user_args()
	sonne.directional_shadow_max_distance = 140.0
	sonne.directional_shadow_blend_splits = true
	sonne.directional_shadow_split_1 = 0.22
	sonne.light_color = Color(1.0, 0.96, 0.90)
	sonne.light_energy = 1.75
	# Zwei Schattenbereiche halten die Konturen auf Straßenhöhe bei 140 m Reichweite scharf.
	sonne.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sonne.shadow_blur = 0.84
	add_child(sonne)
	# Tageszeit und Wetter stellen Sonne, Himmel und Umgebung von nun an selbst.
	wetter.name = "Wetter"
	add_child(wetter)
	wetter.richte_ein(sonne, env, himmel)
	var dunst := Strassendunst.new()
	dunst.spieler = spieler
	add_child(dunst)
	dunst.richte_ein(wetter)


func _eingaben() -> void:
	var tasten := {
		"vorwaerts": [KEY_W, KEY_UP], "rueckwaerts": [KEY_S, KEY_DOWN],
		"links": [KEY_A, KEY_LEFT], "rechts": [KEY_D, KEY_RIGHT],
		"rennen": [KEY_SHIFT], "springen": [KEY_SPACE], "handbremse": [KEY_SPACE],
		"heli_sinken": [KEY_CTRL],
		"einsteigen": [KEY_F], "ansprechen": [KEY_E], "menue": [KEY_ESCAPE], "karte": [KEY_M], "radio": [KEY_R], "cockpit": [KEY_V],
		"waffe1": [KEY_1], "waffe2": [KEY_2], "waffe3": [KEY_3], "waffe4": [KEY_4], "waffe5": [KEY_5], "waffe6": [KEY_6], "waffe7": [KEY_7],
	}
	for aktion: String in tasten:
		if not InputMap.has_action(aktion):
			InputMap.add_action(aktion)
		for taste: int in tasten[aktion]:
			var e := InputEventKey.new()
			e.physical_keycode = taste as Key
			InputMap.action_add_event(aktion, e)
	InputMap.add_action("feuer")
	var maus := InputEventMouseButton.new()
	maus.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("feuer", maus)


## Wer zeichnet wie viele Dreiecke? Summiert sichtbare Netze und MultiMeshes nach ihrem Knoten
## unter der Welt (Stadt, Sektor, Moebel ...), fuer die Bildratenarbeit.
func _lastverteilung() -> void:
	var summe := {}
	var kam := get_viewport().get_camera_3d()
	for n in find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree():
			continue
		if kam != null and g.visibility_range_end > 0.0 and g.global_position.distance_to(kam.global_position) > g.visibility_range_end:
			continue
		var tri := 0
		if g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
			tri = _dreiecke((g as MeshInstance3D).mesh)
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null:
			var mm := (g as MultiMeshInstance3D).multimesh
			if mm.mesh != null:
				tri = _dreiecke(mm.mesh) * (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count)
		var weg := String(get_path_to(g)).split("/")
		var gruppe := weg[0] if weg.size() > 0 else "?"
		if gruppe == "Stadt" and weg.size() > 2:
			gruppe = "Stadt/" + String(weg[2]).rstrip("0123456789@_")
		summe[gruppe] = int(summe.get(gruppe, 0)) + tri
	var liste := summe.keys()
	liste.sort_custom(func(a, b): return summe[a] > summe[b])
	var text := ""
	for k in liste.slice(0, 14):
		text += " %s=%dk" % [k, int(summe[k]) / 1000]
	print("LALABERG_VERTEILUNG" + text)


static func _dreiecke(m: Mesh) -> int:
	var t := 0
	for i in m.get_surface_count():
		var a := m.surface_get_arrays(i)
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		t += (idx.size() if idx.size() > 0 else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return t


## --fpsmessung: 25 s laden lassen, dann 12 s lang je Sekunde Bildrate, Prozess- und
## Physikzeit und Zeichenaufrufe ausgeben - der ruhige Zustand nach dem Laden.
func _fps_messung() -> void:
	drehbuch.automatisch = false
	# --fpsort=x,z,zielx,zielz misst an einer festen Stelle der Stadt.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fpsort="):
			var w := arg.trim_prefix("--fpsort=").split_floats(",")
			var blick := Camera3D.new()
			blick.far = 4000.0
			add_child(blick)
			blick.global_position = Vector3(w[0], 0, w[1])
			stadt.fokus = blick
			blick.make_current()
			await get_tree().create_timer(14.0).timeout
			blick.global_position = _boden(blick.global_position) + Vector3.UP * 1.7
			blick.look_at(_boden(Vector3(w[2], 0, w[3])) + Vector3.UP * 3.5)
	await get_tree().create_timer(25.0).timeout
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	# --fpswechsel=Anfang1,Anfang2 misst Gruppen von Netzen nach dem Anfang ihres Namens.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fpswechsel="):
			for anfang in arg.trim_prefix("--fpswechsel=").split(","):
				var netze := find_children(anfang+"*","Node3D",true,false)
				await _fps_wechsel("%s(%d)" % [anfang,netze.size()],netze)
			get_tree().quit(0)
			return
	if "--fpswechsel" in OS.get_cmdline_user_args():
		await _fps_wechsel("innenstadt",[innenstadt._wurzel])
		get_tree().quit(0)
		return
	for i in 12:
		await get_tree().create_timer(1.0).timeout
		print("LALABERG_TON pegel=%.1f dB" % AudioServer.get_bus_peak_volume_left_db(0, 0))
		print("LALABERG_FPS t=%d fps=%d prozess=%.1fms physik=%.1fms aufrufe=%d dreiecke=%dk gpu=%.2fms" % [25 + i,
				Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
				RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())])
	get_tree().quit(0)


## Schaltet Knoten im selben Lauf abwechselnd aus und ein.
## Fremde Rechnerlast trifft so beide Seiten gleich. Mittlere Zeiten je Bild in ms.
func _fps_wechsel(name: String, knoten: Array) -> void:
	var rid := get_viewport().get_viewport_rid()
	var summe := {true: [0.0, 0.0, 0.0, 0, 0.0], false: [0.0, 0.0, 0.0, 0, 0.0]}
	for runde in 12:
		var an := runde % 2 == 0
		for k in knoten:
			if is_instance_valid(k):
				k.visible = an
		for i in 6:
			await get_tree().process_frame
		var bis := Time.get_ticks_msec() + 1500
		while Time.get_ticks_msec() < bis:
			await get_tree().process_frame
			summe[an][0] += RenderingServer.viewport_get_measured_render_time_gpu(rid)
			summe[an][1] += RenderingServer.viewport_get_measured_render_time_cpu(rid)
			summe[an][2] += get_process_delta_time() * 1000.0
			summe[an][3] += 1
			summe[an][4] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	for k in knoten:
		if is_instance_valid(k):
			k.visible = true
	for an: bool in summe:
		var n := float(maxi(summe[an][3], 1))
		print("LALABERG_WECHSEL %s an=%s gpu=%.2f cpu=%.2f bild=%.2f bilder=%d aufrufe=%d" % [
				name, an, summe[an][0] / n, summe[an][1] / n, summe[an][2] / n, n, summe[an][4] / n])


var _tuer_fahrt := false
func _an_tuer(a:Auto) -> void:
	if _tuer_fahrt: return
	if Wagenmesh.ist_einspurig(a.modell):
		_steige_ein(a)
		return
	_tuer_fahrt=true
	var seite := -1.0 if a.to_local(spieler.global_position).x<0 else 1.0
	var massen := Wagenmesh.masse(a.modell)
	var x := float({"transporter":1.02,"stadtbus":3.55,"lkw":2.21,"bus":1.6}.get(a.modell,0.12))
	var scharnier := Vector3(x+0.59,0,seite*massen.y*0.49)
	var teil := a._karosserie
	var original := teil.mesh
	var fluegel := Auto.Technik.tuer(teil,scharnier,seite)
	var start := spieler.global_position
	var vor := Vector3(seite*(massen.y*0.5+0.58),-a._radius,-x+0.35)
	var sitz := Vector3(seite*massen.y*0.22,-a._radius+0.14,-x)
	spieler.aktiv(false)
	spieler.visible=true
	spieler.waffe.hide()
	var figur := spieler._figur
	if figur!=null:
		figur.ziele_im_gehen(false)
		figur.spiele("Walk")
	var zeit := 0.0
	var sitzt := false
	while zeit<1.38 and is_instance_valid(a) and not a.ist_ausgeschaltet():
		await get_tree().physics_frame
		if not is_instance_valid(a) or not is_instance_valid(fluegel): break
		zeit+=get_physics_process_delta_time()
		var winkel := smoothstep(0.30,0.67,zeit)-smoothstep(1.02,1.37,zeit)
		fluegel.rotation.y=seite*winkel*1.12
		var schritt := start.lerp(a.to_global(vor),smoothstep(0.0,0.43,zeit))
		spieler.global_position=schritt.lerp(a.to_global(sitz),smoothstep(0.64,1.15,zeit))
		spieler._koerper.global_rotation.y=a.global_rotation.y+seite*1.57*(1.0-smoothstep(0.55,0.96,zeit))
		if zeit>=0.49 and not sitzt:
			sitzt=true
			if figur!=null: figur.spiele("Sitting_Enter",1.4)
	if is_instance_valid(fluegel): fluegel.queue_free()
	if is_instance_valid(teil) and not a.ist_ausgeschaltet(): teil.mesh=original
	spieler.waffe.show()
	_tuer_fahrt=false
	if not is_instance_valid(a) or a.ist_ausgeschaltet():
		spieler.global_position=start
		spieler.aktiv(true)
		return
	_steige_ein(a)

var _alarmzeit := [-90.0,-90.0]
func alarm(brand:bool,ort:Vector3) -> void:
	var nr:=int(brand)
	var jetzt:=Time.get_ticks_msec()*0.001
	if jetzt-_alarmzeit[nr]<55 or not is_instance_valid(polizei) or ort.y>100: return
	var ziel:=polizei.naechster_punkt(ort)
	var pfad:=PackedVector3Array()
	for i in 8:
		var richtung:=Vector3.RIGHT.rotated(Vector3.UP,i*PI/4+nr*0.73)
		var start:=polizei.naechster_punkt(ziel+richtung*175)
		if start.distance_to(ziel)<90: continue
		pfad=polizei.route(start,ziel)
		if pfad.size()>3:break
	if pfad.size()<4:return
	_alarmzeit[nr]=jetzt
	pfad.remove_at(pfad.size()-1)
	pfad.remove_at(0)
	var einsatz:=preload("res://scripts/einsatz.gd").new()
	add_child(einsatz)
	einsatz.los(brand,pfad)
