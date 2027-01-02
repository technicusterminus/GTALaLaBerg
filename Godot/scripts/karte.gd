class_name Karte
extends CanvasLayer
## Minikarte (oben rechts, Norden oben), Vollkarte auf M und das Pausenmenue auf Esc.
## Die Kartenvorlage liegt als daten/karte.png vor (3 m je Pixel); ihre Lage kommt
## aus daten/karte.json. Fehlt sie, bleibt nur das Menue.

const ATLAS := "res://strecke/fuchstal/navi.rgb"
const FLUGPLATZ := Vector3(-2929, 0, 6402)
const ORTE := {
	"Landsberg": Vector3(-400, 0, 140),
	"Erpfting": Vector3(-3591, 0, 3018),
	"Ellighofen": Vector3(-3371, 0, 5362),
	"Westhof": preload("res://scripts/westhof.gd").ORT+Vector3(24,0,2),
	"Flugplatz Geratshof": FLUGPLATZ,
	"Unterdießen": Vector3(-3593, 0, 7720),
	"Bahnhof Landsberg": Vector3(-434, 0, 219),
	"Haltepunkt Ellighofen": Vector3(-1453, 0, 5279),
	"Haltepunkt Geratshof": Vector3(-1896, 0, 6346),
	"Bahnhof Unterdießen": Vector3(-2239, 0, 7690),
}
const BASKETBALL := preload("res://scripts/minispiele/platz.gd").ZUGANG
const MINI_PX := 200.0
const MINI_SICHT_M := 420.0
const RAND := Color(0.05, 0.05, 0.07, 0.9)
const SPIELER := Color(1.0, 0.85, 0.15)
const ZIEL := Color(0.25, 0.85, 1.0)
const ROUTE := Color("53e0ff")
const ROUTE_RAND := Color("091628")

var fokus: Node3D
var kamera: Kamera
var besitz: Node   ## besitz.gd: Haeuser auf beiden Karten
var auftraege: Auftraege
var drehbuch: Drehbuch
var _angebote: Array[Dictionary] = []
var voll := false
var markierung := Vector3.INF
var navi := preload("res://scripts/navi.gd").new()
var cockpit: Node3D   ## führt auch zum nächsten Auftragsstart, den die Karten nicht markieren
var menue_offen := false

var _bild: Texture2D
var _ursprung := Vector2.ZERO   # Meter (x, z) der linken oberen Ecke
var _m_je_px := 3.0
var _stadt := Rect2()
var _stadt_m_je_px := 3.0
var _atlas_geprueft := false
var _atlas_aktiv := false
var _mini := Control.new()
var _kreis := PackedVector2Array()
var _rand_uv := PackedVector2Array()
var _uvs := PackedVector2Array()
var _letzte_groesse := Vector2.ZERO
var _gross := Control.new()
var _menue := PanelContainer.new()
var _l_titel := Label.new()
var _steuerung := PanelContainer.new()
var _erster: Button                 ## "Weiter" bzw. der Knopf, der beim Oeffnen vorgewaehlt ist
# Bildschirmgröße und Seitenverhältnis dürfen den anvisierten Ort nicht ändern.
var _zeiger_anteil := Vector2(0.5, 0.5)
var _zeiger: Vector2:
	get:
		var r := _kartenrahmen()
		return r.position + _zeiger_anteil * r.size
	set(wert):
		var r := _kartenrahmen()
		if r.has_area():
			_zeiger_anteil = ((wert - r.position) / r.size).clamp(Vector2.ZERO, Vector2.ONE)
var _zeile := preload("res://scripts/tastenzeile.gd").new()
var _belegzeilen: Array = []
var _nachladezeile: Control      ## nur, wenn die Waffen ein Magazin haben


func _ready() -> void:
	add_to_group("karte")
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	_lade_karte()
	_mini.custom_minimum_size = Vector2(MINI_PX, MINI_PX)
	_mini.anchor_left = 1.0
	_mini.anchor_right = 1.0
	_mini.offset_left = -MINI_PX - 16.0
	_mini.offset_right = -16.0
	_mini.offset_top = 40.0
	_mini.offset_bottom = 40.0 + MINI_PX
	_mini.clip_contents = true
	_mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mini.draw.connect(_zeichne_mini)
	add_child(_mini)
	_gross.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gross.mouse_filter = Control.MOUSE_FILTER_STOP
	_gross.gui_input.connect(_markiere)
	_gross.visible = false
	_gross.draw.connect(_zeichne_gross)
	add_child(_gross)
	_zeile.mittig = false
	_zeile.groesse = 22
	_zeile.position = Vector2(24, 8)
	_zeile.size = Vector2(1100, 40)
	_zeile.text = "Navi   {setzen} Ziel setzen   {loeschen} löschen   {karte} schließen"
	_gross.add_child(_zeile)
	_baue_menue()
	_baue_steuerung()


func _lade_karte() -> void:
	var f := FileAccess.open("res://daten/karte.json", FileAccess.READ)
	if f == null or not FileAccess.file_exists("res://daten/karte.png"):
		return
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	var bild := Image.load_from_file(ProjectSettings.globalize_path("res://daten/karte.png"))
	if d == null or bild == null:
		return
	_bild = ImageTexture.create_from_image(bild)
	_ursprung = Vector2(float(d["x0"]), float(d["y0"])) / 100.0
	_m_je_px = float(d["breite"]) * float(d["cmProPixel"]) / 100.0 / float(bild.get_width())
	_stadt_m_je_px = _m_je_px
	_stadt = Rect2(_ursprung, Vector2(float(d["breite"]), float(d["hoehe"])) * float(d["cmProPixel"]) / 100.0)


## Die große Karte erst beim Öffnen oder vor der südlichen Stadtgrenze lesen.
## Fehlt sie, bleiben alle Bedienelemente auf der ursprünglichen Stadtkarte.
func _lade_atlas() -> void:
	if _atlas_geprueft:
		return
	_atlas_geprueft = true
	if not FileAccess.file_exists(ATLAS):
		return
	var bild := Image.new()
	if bild.load_png_from_buffer(FileAccess.get_file_as_bytes(ATLAS)) != OK:
		return
	_ursprung = Vector2(-5355, -1160)
	_m_je_px = 3.0
	_westhof(bild)
	_bild = ImageTexture.create_from_image(bild)
	_letzte_groesse = Vector2.ZERO
	_atlas_aktiv = true


## Dieselbe Vorlage versorgt Minikarte und Landkarte. Die alten Feldwege
## unter dem Rollfeld sollen bei der Orientierung nicht mehr sichtbar sein.
func _westhof(bild: Image) -> void:
	const Hof := preload("res://scripts/westhof.gd")
	var anker := Vector2(Hof.ORT.x,Hof.ORT.z)
	var boden := Color("928e83")
	for r: Rect2 in Hof.FELDER+[Hof.EINFAHRT]:
		bild.fill_rect(Rect2i(((anker+r.position-_ursprung)/_m_je_px).round(),(r.size/_m_je_px).ceil()),boden)
	for r: Rect2 in [Rect2(-66,49,48,180),Rect2(-156,12,10,205),Rect2(-147,54,51,10)]:
		bild.fill_rect(Rect2i(((anker+r.position-_ursprung)/_m_je_px).round(),(r.size/_m_je_px).ceil()),Color("4e5151"))
	for z in range(60,225,18):
		bild.fill_rect(Rect2i(((anker+Vector2(-42,z)-_ursprung)/_m_je_px).round(),Vector2i(1,3)),Color.WHITE)
	for r: Rect2 in [Rect2(-134,-13,29,40),Rect2(-47,-12,21,28),Rect2(-77,-13,22,15),Rect2(-236,110,75,104),
			Rect2(-124,103,34,26),Rect2(-120,140,34,24),Rect2(-108,177,21,27),Rect2(-235,43,17,32),
			Rect2(-210,27,40,16),Rect2(-210,79,40,16)]:
		var farbe := Color("608055") if r.size.y>80 else Color("423f38")
		bild.fill_rect(Rect2i(((anker+r.position-_ursprung)/_m_je_px).round(),(r.size/_m_je_px).ceil()),farbe)


func hat_karte() -> bool:
	return _bild != null


## Ortsabfragen verwenden weiter die Pixel der ursprünglichen Stadtkarte.
func bild_punkt(ort: Vector3) -> Vector2:
	return (Vector2(ort.x, ort.z) - _stadt.position) / _stadt_m_je_px


func im_stadtgebiet(ort: Vector3) -> bool:
	return _stadt.has_point(Vector2(ort.x, ort.z))


## Dieselbe Projektion für Minikarte, Navi, Vollkarte und Gamepad-Zeiger.
func atlaspunkt(ort: Vector3) -> Vector2:
	return (Vector2(ort.x, ort.z) - _ursprung) / _m_je_px


func _baue_menue() -> void:
	_menue.visible = false
	_menue.set_anchors_preset(Control.PRESET_CENTER)
	_menue.offset_left = -170
	_menue.offset_right = 170
	_menue.offset_top = -170
	_menue.offset_bottom = 170
	var kasten := VBoxContainer.new()
	kasten.add_theme_constant_override("separation", 10)
	_menue.add_child(kasten)
	_l_titel.text = "GTA LaLaBerg"
	_l_titel.add_theme_font_size_override("font_size", 30)
	_l_titel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kasten.add_child(_l_titel)
	for eintrag: Array in [["Weiter", schliesse_menue], ["Karte", _zeige_karte],
			["Steuerung", zeige_steuerung.bind(true)], ["Speichern", _speichern], ["Beenden", _beenden]]:
		var b := Button.new()
		b.text = eintrag[0]
		b.custom_minimum_size = Vector2(0, 48)
		b.pressed.connect(eintrag[1])
		kasten.add_child(b)
		if _erster == null:
			_erster = b
	add_child(_menue)


## Die Steuerungsseite: Einstellungen fuers Gamepad und die Belegung, immer mit den Symbolen
## des Geraets, das man gerade in der Hand hat.
func _baue_steuerung() -> void:
	_steuerung.visible = false
	_steuerung.set_anchors_preset(Control.PRESET_CENTER)
	_steuerung.offset_left = -480
	_steuerung.offset_right = 480
	_steuerung.offset_top = -320
	_steuerung.offset_bottom = 320
	var grund := StyleBoxFlat.new()
	grund.bg_color = Color(0.075, 0.085, 0.11, 0.95)
	grund.set_corner_radius_all(8)
	_steuerung.add_theme_stylebox_override("panel", grund)
	var rand := MarginContainer.new()
	for seite: String in ["left", "right", "top", "bottom"]:
		rand.add_theme_constant_override("margin_" + seite, 22)
	_steuerung.add_child(rand)
	var kasten := VBoxContainer.new()
	kasten.add_theme_constant_override("separation", 9)
	rand.add_child(kasten)
	var titel := Label.new()
	titel.text = "Steuerung"
	titel.add_theme_font_size_override("font_size", 30)
	kasten.add_child(titel)

	var reihe := HBoxContainer.new()
	reihe.add_theme_constant_override("separation", 16)
	kasten.add_child(reihe)
	var l := Label.new()
	l.text = "Kameratempo (Gamepad)"
	l.custom_minimum_size.x = 260
	reihe.add_child(l)
	var regler := HSlider.new()
	regler.name = "Kameratempo"
	regler.min_value = 1
	regler.max_value = 10
	regler.value = Gamepad.kamera_tempo
	regler.tick_count = 10
	regler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	regler.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reihe.add_child(regler)
	var zahl := Label.new()
	zahl.text = str(int(regler.value))
	zahl.custom_minimum_size.x = 30
	reihe.add_child(zahl)
	# Am Regler sieht man sonst kaum, dass er gerade gewaehlt ist.
	regler.focus_entered.connect(func(): l.modulate = SPIELER)
	regler.focus_exited.connect(func(): l.modulate = Color.WHITE)
	regler.value_changed.connect(func(wert: float):
		Gamepad.kamera_tempo = wert
		zahl.text = str(int(wert)))
	for eintrag: Array in [["Blick oben/unten umkehren", "umkehren"], ["Vibration", "vibration"], ["Zielhilfe", "zielhilfe"]]:
		var c := CheckButton.new()
		c.name = eintrag[1]
		c.text = "%s:  %s" % [eintrag[0], "an" if Gamepad.get(eintrag[1]) else "aus"]
		c.button_pressed = Gamepad.get(eintrag[1])
		c.toggled.connect(func(an: bool):
			Gamepad.set(eintrag[1], an)
			c.text = "%s:  %s" % [eintrag[0], "an" if an else "aus"]
			if eintrag[1] == "vibration" and an:
				Gamepad.ruettle(0.5, 0.5, 0.25))
		kasten.add_child(c)

	var spalten := HBoxContainer.new()
	spalten.add_theme_constant_override("separation", 20)
	spalten.size_flags_vertical = Control.SIZE_EXPAND_FILL
	kasten.add_child(spalten)
	for spalte: Array in [["Zu Fuß", ["{bewegen} gehen", "{schauen} umsehen", "{rennen} rennen", "{springen} springen", "{zielen} zielen",
			"{feuer} schießen", "{fuss_radio} nachladen", "{waffe} Waffe wechseln", "{waffe_zurueck} Waffe zurück", "{rueckblick} zurückblicken"]],
			["Im Wagen", ["{gas} Gas", "{bremse} bremsen, rückwärts", "{lenken} lenken", "{handbremse} Handbremse", "{cockpit} Innenansicht",
			"{wagen_radio} Radiosender", "F6   Slalom", "F7   Zielbremsen", "G   Fahrschule verlassen"]],
			["Überall", ["{einsteigen} ein- und aussteigen", "{ansprechen} ansprechen, betreten", "{karte} Karte", "{menue} Menü"]]]:
		var sp := VBoxContainer.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp.add_theme_constant_override("separation", 2)
		spalten.add_child(sp)
		var kopf := Label.new()
		kopf.text = spalte[0]
		kopf.modulate = SPIELER
		sp.add_child(kopf)
		for zeile: String in spalte[1]:
			var z := preload("res://scripts/tastenzeile.gd").new()
			z.mittig = false
			z.groesse = 17
			z.text = zeile
			sp.add_child(z)
			if zeile.begins_with("{waffe_zurueck}") or zeile.begins_with("{rueckblick}"):
				_belegzeilen.append(z)       # gibt es nur auf dem Gamepad
			elif zeile.begins_with("{fuss_radio}"):
				_nachladezeile = z
	var zurueck := Button.new()
	zurueck.text = "Zurück"
	zurueck.custom_minimum_size = Vector2(0, 44)
	zurueck.pressed.connect(zeige_steuerung.bind(false))
	kasten.add_child(zurueck)
	add_child(_steuerung)


func zeige_steuerung(an: bool) -> void:
	if not an and _steuerung.visible:
		Gamepad.speichere()
	_steuerung.visible = an
	_menue.visible = menue_offen and not an
	_waehle_vor()


## Mit dem Gamepad braucht ein Menue immer einen vorgewaehlten Eintrag.
func _waehle_vor() -> void:
	if not Gamepad.aktiv or not menue_offen:
		return
	if _steuerung.visible:
		(_steuerung.find_child("Kameratempo", true, false) as Control).grab_focus()
	else:
		_erster.grab_focus()


func _speichern() -> void:
	Konto.speichere()
	Schaden.rueckmeldung(get_tree(), "Spielstand gespeichert")
	schliesse_menue()


func _zeige_karte() -> void:
	schliesse_menue()
	schalte_vollkarte(true)


func _beenden() -> void:
	Konto.speichere()
	get_tree().paused = false
	get_tree().quit()


func oeffne_menue() -> void:
	menue_offen = true
	voll = false
	_gross.visible = false
	_menue.visible = true
	get_tree().paused = true
	Kamera.mausfang(false)
	_waehle_vor()


func schliesse_menue() -> void:
	menue_offen = false
	_menue.visible = false
	if _steuerung.visible:
		Gamepad.speichere()
		_steuerung.visible = false
	get_tree().paused = false
	Kamera.mausfang(true)


func schalte_vollkarte(an: bool) -> void:
	if an and _bild == null:
		return
	if an:
		_lade_atlas()
	voll = an
	if an and fokus != null:
		_zeiger = _auf_vollkarte(fokus.global_position)
	_gross.visible = an
	_gross.queue_redraw()
	get_tree().paused = an
	Kamera.mausfang(not an)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menue"):
		if _steuerung.visible:
			zeige_steuerung(false)
		elif menue_offen:
			schliesse_menue()
		elif voll:
			schalte_vollkarte(false)
		else:
			oeffne_menue()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("karte") and not menue_offen:
		schalte_vollkarte(not voll)
		get_viewport().set_input_as_handled()
	elif voll and event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_A:
			_setze_marke(_zeiger)
		elif event.button_index == JOY_BUTTON_X:
			markierung = Vector3.INF
		_gross.queue_redraw()


## Ein gemeinsamer Ausschnitt für Zeichnung, Maus und Gamepad.
func _kartenrahmen() -> Rect2:
	if _bild == null or _gross.size.x <= 0.0 or _gross.size.y <= 60.0:
		return Rect2()
	var b := _bild.get_size()
	var groesse := b * minf(_gross.size.x / b.x, (_gross.size.y - 60.0) / b.y)
	return Rect2((_gross.size - groesse) * 0.5, groesse)


func _auf_vollkarte(ort: Vector3) -> Vector2:
	var r := _kartenrahmen()
	return r.position + atlaspunkt(ort) * (r.size / _bild.get_size())


func angebote_setzen(laeden: Laeden, bude: Schiessbude, markt: Vector3) -> void:
	_angebote.clear()
	for laden: Dictionary in laeden._laeden:
		if laden.aufgestellt:
			_angebote.append({"art":"laden","ort":laden.ort,"name":laden.name})
	_angebote.append({"art":"laden","ort":markt,"name":"REWE Lischka"})
	if bude.ist_aufgestellt():
		_angebote.append({"art":"stand","ort":bude.stand(),"name":"Schießbude"})


## Einträge und ihre Bildschirmpositionen für Zeichnung und Zielwahl.
## Auch über einem Startpunkt bleibt der Richtungspfeil erkennbar.
func kartenzeichen(gross: bool) -> Array[Dictionary]:
	var eintraege: Array[Dictionary] = []
	if _bild == null or fokus == null: return eintraege
	if auftraege != null:
		if auftraege.unterwegs:
			eintraege.append({"art":"ziel","ort":auftraege.hole_wegpunkt(),"name":auftraege.hole_zielname()})
		elif auftraege.angebot and auftraege._start_marke.visible:
			eintraege.append({"art":"brief","ort":auftraege.hole_wegpunkt(),"name":"Auftrag annehmen"})
	if drehbuch != null:
		var ziel := drehbuch.kartenziel()
		if ziel.is_finite():
			eintraege.append({"art":"mission","ort":ziel,"name":"Missionsziel"})
		else:
			eintraege.append_array(drehbuch.kartenangebote)
	eintraege.append_array(_angebote)
	var mitte := _mini.size*0.5
	var rand := mitte.x-11.0
	var hier := atlaspunkt(fokus.global_position)
	var faktor := _mini.size.x*_m_je_px/MINI_SICHT_M
	var rahmen := _kartenrahmen().grow(-11.0) if gross else Rect2()
	var belegt := PackedVector2Array([_auf_vollkarte(fokus.global_position) if gross else mitte])
	belegt.append(_auf_vollkarte(BASKETBALL) if gross else mitte+(atlaspunkt(BASKETBALL)-hier)*faktor)
	var ergebnis: Array[Dictionary] = []
	for e in eintraege:
		var ort: Vector3 = e.ort
		var d := (atlaspunkt(ort)-hier)*faktor
		if not gross and (e.art=="laden" or e.art=="stand") and d.length_squared()>rand*rand:
			continue
		var anker := _auf_vollkarte(ort) if gross else mitte+d.limit_length(rand)
		var punkt := anker
		# Auf dem Landkreisatlas können Bahnhof und mehrere Geschäfte in
		# einer Symbolbreite liegen. Ein kurzer Strich hält den Bezug zum Ort.
		var abstand := 24.0 if gross else 18.0
		for i in 33:
			if i>0:
				var sprung := Vector2.UP.rotated((i-1)%8*TAU/8.0)
				punkt = anker+sprung*ceilf(i/8.0)*abstand
			if gross:
				punkt = punkt.clamp(rahmen.position,rahmen.end)
			else:
				punkt = mitte+(punkt-mitte).limit_length(rand)
			var frei := true
			for anderes in belegt:
				if punkt.distance_squared_to(anderes)<abstand*abstand-0.01:
					frei = false
					break
			if frei: break
		belegt.append(punkt)
		ergebnis.append({"art":e.art,"name":e.name,"ort":ort,"punkt":punkt,"anker":anker})
	return ergebnis


func _unter_zeiger(zeichen: Array[Dictionary], punkt: Vector2) -> Dictionary:
	var bestes := {}
	var abstand := 13.0*13.0
	for e in zeichen:
		var d := punkt.distance_squared_to(e.punkt)
		if d < abstand:
			abstand = d
			bestes = e
	return bestes


func _setze_marke(punkt: Vector2) -> void:
	var r := _kartenrahmen()
	# Der Stick erreicht auch die rechte und untere Kante. Rect2.has_point
	# schließt genau diese aus. Erst im Bild prüfen, dann zurückrechnen.
	if not r.has_area() or not punkt.is_finite() or punkt != punkt.clamp(r.position, r.end):
		return
	if punkt.distance_squared_to(_auf_vollkarte(BASKETBALL)) <= 13.0*13.0:
		markierung = Vector3(BASKETBALL.x,0,BASKETBALL.z)
		return
	if _atlas_aktiv and punkt.distance_squared_to(_auf_vollkarte(ORTE.Westhof)) <= 10.0*10.0:
		markierung = Vector3(ORTE.Westhof.x,0,ORTE.Westhof.z)
		return
	var zeichen := _unter_zeiger(kartenzeichen(true),punkt)
	if not zeichen.is_empty():
		markierung = Vector3(zeichen.ort.x,0,zeichen.ort.z)
		return
	var pixel := (punkt - r.position) / r.size * _bild.get_size()
	# Das Ende der Vorlage liegt bereits außerhalb der letzten Pixelzelle.
	pixel = pixel.min(_bild.get_size() - Vector2(0.5, 0.5))
	var p := _ursprung + pixel * _m_je_px
	markierung = Vector3(p.x, 0, p.y)


func _process(delta: float) -> void:
	if menue_offen and Gamepad.aktiv and get_viewport().gui_get_focus_owner() == null:
		_waehle_vor()
	if _steuerung.visible:
		for z: Control in _belegzeilen:
			z.visible = Gamepad.aktiv
		var w := get_tree().current_scene
		_nachladezeile.visible = w != null and w.get("spieler") != null and w.spieler.waffe.has_method("nachladen")
	if voll and _bild != null:
		var s: Vector2 = Gamepad.stick(false)
		if not s.is_zero_approx():
			_zeiger += s * s.length() * 620.0 * delta
	_fuehre()
	if _bild != null and fokus != null:
		if not _atlas_geprueft and fokus.global_position.z > _stadt.end.y - MINI_SICHT_M:
			_lade_atlas()
		_mini.queue_redraw()
		if voll:
			_gross.queue_redraw()


## Das Ziel auf beiden Karten: eigene Markierung vor laufendem Auftrag, sonst keines.
func _ziel() -> Vector3:
	if markierung.is_finite():
		return markierung
	return auftraege.hole_wegpunkt() if auftraege != null and auftraege.unterwegs else Vector3.INF


func _fuehre() -> void:
	if fokus == null or not is_instance_valid(fokus) or not fokus.is_inside_tree():
		return
	var neu := _ziel()
	if not neu.is_finite() and is_instance_valid(cockpit) and auftraege != null:
		neu = auftraege.hole_wegpunkt()
	var ort := fokus.global_position
	var eigenes := markierung.is_finite()
	if navi.aktualisiere(ort, neu, im_stadtgebiet(ort) and im_stadtgebiet(neu)) and eigenes and not voll:
		markierung = Vector3.INF
		navi.angekommen()


## Dunkler Rand wie im Cockpit, damit die Linie auch auf hellen Straßen auffällt.
func _linie(flaeche: Control, punkte: PackedVector2Array, breite: float) -> void:
	if punkte.size() > 1:
		flaeche.draw_polyline(punkte, ROUTE_RAND, breite+3.0, true)
		flaeche.draw_polyline(punkte, ROUTE, breite, true)


## Pfeil auf (mitte), Spitze in Blickrichtung der Kamera.
func _pfeil(zeichner: Control, mitte: Vector2, groesse: float) -> void:
	var blick := Vector2(0, -1)
	if kamera != null:
		var v := kamera.vorwaerts()
		blick = Vector2(v.x, v.z).normalized()
	var quer := Vector2(-blick.y, blick.x)
	var punkte := PackedVector2Array([mitte + blick * groesse,
			mitte - blick * groesse * 0.7 + quer * groesse * 0.6,
			mitte - blick * groesse * 0.3,
			mitte - blick * groesse * 0.7 - quer * groesse * 0.6])
	zeichner.draw_colored_polygon(punkte, SPIELER)
	zeichner.draw_polyline(punkte + PackedVector2Array([punkte[0]]), Color.BLACK, 1.5)


func _zeichne_mini() -> void:
	if _bild == null or fokus == null:
		return
	var halb := MINI_SICHT_M / _m_je_px / 2.0
	var mitte := atlaspunkt(fokus.global_position)
	var radius := _mini.size.x / 2.0
	# Kreis und Randabstände ändern sich nur beim Skalieren der Anzeige.
	if _mini.size != _letzte_groesse:
		_letzte_groesse = _mini.size
		_kreis.resize(64)
		_rand_uv.resize(64)
		_uvs.resize(64)
		for i in 64:
			var d := Vector2.from_angle(TAU * float(i) / 64.0)
			_kreis[i] = _mini.size / 2.0 + d * radius
			_rand_uv[i] = d * halb
	var bildgroesse := _bild.get_size()
	for i in 64:
		_uvs[i] = (mitte + _rand_uv[i]) / bildgroesse
	_mini.draw_colored_polygon(_kreis, Color.WHITE, _uvs, _bild)
	var faktor := _mini.size.x / (halb * 2.0)
	var mitte_mini := _mini.size / 2.0
	if _ziel().is_finite() and navi.route.size() > 1:
		var linie := PackedVector2Array([mitte_mini])
		for i in range(1, navi.route.size()):
			linie.append(mitte_mini+(atlaspunkt(navi.route[i])-mitte)*faktor)
			if linie[-1].distance_to(mitte_mini) > radius*4.0:
				break
		for teil in Geometry2D.intersect_polyline_with_polygon(linie, _kreis):
			_linie(_mini, teil, 4.0)
	var sport := (atlaspunkt(BASKETBALL)-mitte)*faktor
	if sport.length_squared() < (radius-10.0)*(radius-10.0):
		_ballzeichen(_mini,mitte_mini+sport,7.0)
	if besitz != null:
		for o: Dictionary in besitz.objekte:
			var haus := (atlaspunkt(besitz.ort_von(o)) - mitte) * faktor
			if haus.length() < radius - 10.0:
				_hauszeichen(_mini, mitte_mini + haus, 7.0, Konto.hat_besitz(o["id"]))
	_wegweiser(_mini,false)
	_pfeil(_mini, mitte_mini, 9.0)
	_mini.draw_arc(_mini.size / 2.0, radius - 1.5, 0.0, TAU, 64, Color(0.65, 0.8, 1.0, 0.9), 3.0, true)


## Kleine, gezeichnete Piktogramme mit dunkler Kontur. Die Form bleibt
## auch bei Nacht und bei eingeschränkter Farbwahrnehmung unterscheidbar.
func _symbol(f: Control, punkt: Vector2, art: String, gross: bool) -> void:
	f.draw_set_transform(punkt,0.0,Vector2.ONE*(1.17 if gross else 0.88))
	var form := PackedVector2Array()
	var farbe := Color("acdff5")
	match art:
		"brief":
			form = PackedVector2Array([Vector2(-9,-6),Vector2(9,-6),Vector2(9,6),Vector2(-9,6)])
		"ziel","mission":
			farbe = Color("ffce70") if art=="ziel" else Color("98ebbd")
			f.draw_line(Vector2(-6,-9),Vector2(-6,9),RAND,5,true)
			f.draw_line(Vector2(-6,-9),Vector2(-6,9),Color.WHITE,2,true)
			form = PackedVector2Array([Vector2(-6,-8),Vector2(9,-8),Vector2(5,-3),Vector2(9,2),Vector2(-6,2)])
		"laden":
			farbe = Color("a4ddc1")
			f.draw_arc(Vector2(0,-4),4,PI,TAU,12,RAND,5,true)
			f.draw_arc(Vector2(0,-4),4,PI,TAU,12,farbe,2,true)
			form = PackedVector2Array([Vector2(-7,-4),Vector2(7,-4),Vector2(8,8),Vector2(-8,8)])
		"story":
			farbe = Color("ffcf78")
			for i in 10: form.append(Vector2.UP.rotated(i*TAU/10.0)*(10.0 if i%2==0 else 4.9))
		"neben":
			farbe = Color("f5b1a3")
			form = PackedVector2Array([Vector2(-9,-7),Vector2(9,-7),Vector2(9,5),Vector2(0,5),
					Vector2(-6,9),Vector2(-6,5),Vector2(-9,5)])
		"stand":
			f.draw_circle(Vector2.ZERO,9,RAND,true,-1,true)
			f.draw_arc(Vector2.ZERO,6,0,TAU,24,Color("ffb28c"),2.8,true)
			f.draw_circle(Vector2.ZERO,2.4,Color.WHITE,true,-1,true)
		"navi":
			farbe = SPIELER
			form = PackedVector2Array([Vector2(0,8),Vector2(-6,-1),Vector2(-6,-6),Vector2(-3,-9),
					Vector2(3,-9),Vector2(6,-6),Vector2(6,-1)])
	if not form.is_empty():
		f.draw_colored_polygon(form,farbe)
		form.append(form[0])
		f.draw_polyline(form,RAND,2.2,true)
	match art:
		"brief":
			f.draw_polyline(PackedVector2Array([Vector2(-8,-5),Vector2(0,1.4),Vector2(8,-5)]),RAND,1.85,true)
		"neben":
			for x in [-4,0,4]: f.draw_circle(Vector2(x,-1),1.25,RAND)
		"navi":
			f.draw_circle(Vector2(0,-4),2.6,RAND,true,-1,true)
	f.draw_set_transform(Vector2.ZERO)


func _wegweiser(f: Control, gross: bool) -> void:
	if fokus == null: return
	var zeichen := kartenzeichen(gross)
	for e in zeichen:
		if e.punkt.distance_squared_to(e.anker) > 1.0:
			f.draw_line(e.anker,e.punkt,RAND,3.0,true)
			f.draw_line(e.anker,e.punkt,Color.WHITE,1.0,true)
	if markierung.is_finite():
		var d := (atlaspunkt(markierung)-atlaspunkt(fokus.global_position))*_m_je_px*_mini.size.x/MINI_SICHT_M
		_symbol(f,_auf_vollkarte(markierung) if gross else _mini.size*0.5+d.limit_length(_mini.size.x*0.5-11.0),"navi",gross)
	for e in zeichen:
		_symbol(f,e.punkt,e.art,gross)
		if markierung.is_finite() and atlaspunkt(e.ort).distance_squared_to(atlaspunkt(markierung))<0.01:
			f.draw_line(e.punkt+Vector2(-7,10),e.punkt+Vector2(7,10),SPIELER,2.5,true)
	if not gross: return
	var treffer := _unter_zeiger(zeichen,_zeiger if Gamepad.aktiv else f.get_local_mouse_position())
	var text := "Brief · Auftrag      Flagge · Ziel      Tasche · Laden      Stern · Geschichte      Sprechblase · Nebenmission"
	if not treffer.is_empty():
		var typ: String = {"brief":"Auftrag","ziel":"Ziel","mission":"Geschichte","laden":"Laden",
				"stand":"Schießstand","story":"Geschichte","neben":"Nebenmission"}[treffer.art]
		text = "%s · %s    %d m" % [typ,treffer.name,roundi(fokus.global_position.distance_to(treffer.ort))]
	var pos := Vector2(0,f.size.y-9)
	var groesse := clampi(int(f.size.x/54.0),11,16)
	f.draw_string_outline(ThemeDB.fallback_font,pos,text,HORIZONTAL_ALIGNMENT_CENTER,f.size.x,groesse,5,RAND)
	f.draw_string(ThemeDB.fallback_font,pos,text,HORIZONTAL_ALIGNMENT_CENTER,f.size.x,groesse,Color.WHITE)


## Haus mit Giebel: gold zu kaufen, gruen im eigenen Besitz.
func _hauszeichen(flaeche: Control, punkt: Vector2, r: float, eigen: bool) -> void:
	var umriss := PackedVector2Array([Vector2(-0.8, 0.8), Vector2(-0.8, -0.1), Vector2(0, -0.95),
			Vector2(0.8, -0.1), Vector2(0.8, 0.8)])
	var gross := PackedVector2Array()
	var klein := PackedVector2Array()
	for e in umriss:
		gross.append(punkt + e * (r + 2.0))
		klein.append(punkt + e * r)
	flaeche.draw_colored_polygon(gross, RAND)
	flaeche.draw_colored_polygon(klein, Color("58c878") if eigen else Color("f2c14e"))
	flaeche.draw_rect(Rect2(punkt + Vector2(-0.18, 0.2) * r, Vector2(0.36, 0.6) * r), RAND)


func _markiere(event: InputEvent) -> void:
	if not voll or not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		markierung = Vector3.INF
	elif event.button_index == MOUSE_BUTTON_LEFT:
		_setze_marke(event.position)
	_gross.queue_redraw()


func _ballzeichen(karte: Control, punkt: Vector2, r: float) -> void:
	karte.draw_circle(punkt, r+2.0, RAND, true,-1,true)
	karte.draw_circle(punkt, r, Color("ffa342"), true,-1,true)
	for richtung in [Vector2.RIGHT, Vector2.UP]:
		var d: Vector2 = richtung.rotated(0.45)*r
		karte.draw_line(punkt-d,punkt+d,RAND,1.3,true)
	for seite in [-1,1]:
		var m := 0.45 + (PI if seite < 0 else 0.0)
		karte.draw_arc(punkt-Vector2.from_angle(m)*r*1.35,r*0.91,m-0.8,m+0.8,14,RAND,1.2,true)


## Ortsnamen liegen in zwei Spalten neben dem Atlas. In Landsberg teilen
## sich Stadt und Bahnhof fast dieselbe Kartenzeile, daher die Auffächerung.
func _ortstext(rahmen: Rect2, punkt: Vector2, text: String, farbe: Color, links: bool, versatz := 0.0) -> void:
	var schrift := ThemeDB.fallback_font
	var groesse := clampi(roundi(_gross.size.y/52.0),13,17)
	var breite := schrift.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,groesse).x
	var seite := -1.0 if links else 1.0
	var rand := rahmen.position.x if links else rahmen.end.x
	var x := rand - breite - 22.0 if links else rand + 22.0
	x = clampf(x,10.0,_gross.size.x-breite-10.0)
	var y := clampf(punkt.y+versatz,60.0,_gross.size.y-50.0)
	var ende := Vector2(x+breite+7.0 if links else x-7.0,y)
	# Bei schmalen Bildschirmen über bzw. unter den dicht gesetzten Punkten bleiben.
	if (ende.x-punkt.x)*seite < 25.0:
		y = clampf(y+(-22.0 if versatz<=0.0 else 22.0),60.0,_gross.size.y-50.0)
		ende = Vector2(clampf(punkt.x,x,x+breite),y+9.0*signf(punkt.y-y))
	var knie := punkt.lerp(ende,0.42)
	knie.y = ende.y
	var linie := PackedVector2Array([punkt,knie,ende])
	_gross.draw_polyline(linie,Color(0,0,0,0.75),3.0,true)
	_gross.draw_polyline(linie,Color(farbe,0.73),1.2,true)
	var ort := Vector2(x,y+(schrift.get_ascent(groesse)-schrift.get_descent(groesse))*0.5).round()
	_gross.draw_string_outline(schrift,ort,text,HORIZONTAL_ALIGNMENT_LEFT,-1,groesse,5,RAND)
	_gross.draw_string(schrift,ort,text,HORIZONTAL_ALIGNMENT_LEFT,-1,groesse,farbe)


func _zeichne_gross() -> void:
	if _bild == null:
		return
	var flaeche := _gross.size
	_gross.draw_rect(Rect2(Vector2.ZERO, flaeche), Color(0, 0, 0, 0.82))
	var rahmen := _kartenrahmen()
	if not rahmen.has_area():
		return
	_gross.draw_texture_rect(_bild, rahmen, false)
	if _ziel().is_finite() and navi.route.size() > 1 and fokus != null:
		var linie := PackedVector2Array([_auf_vollkarte(fokus.global_position)])
		for i in range(1, navi.route.size()):
			linie.append(_auf_vollkarte(navi.route[i]))
		_linie(_gross, linie, 3.0)
	var zugang := _auf_vollkarte(BASKETBALL)
	_ortstext(rahmen,zugang,"Streetball",Color("ffb762"),true)
	if _atlas_aktiv:
		for ort: String in ORTE:
			var punkt := _auf_vollkarte(ORTE[ort])
			var links := ort in ["Erpfting","Ellighofen","Unterdießen","Flugplatz Geratshof"]
			var versatz := -24.0 if ort=="Landsberg" else (24.0 if ort=="Bahnhof Landsberg" else 0.0)
			_ortstext(rahmen,punkt,ort,ZIEL if ORTE[ort]==FLUGPLATZ else (Color("ffb762") if ort=="Westhof" else Color.WHITE),links,versatz)
	_ballzeichen(_gross,zugang,11.0)
	if besitz != null:
		for o: Dictionary in besitz.objekte:
			var haus := _auf_vollkarte(besitz.ort_von(o))
			_hauszeichen(_gross, haus, 8.0, Konto.hat_besitz(o["id"]))
	if _atlas_aktiv:
		for ort: String in ORTE:
			var punkt := _auf_vollkarte(ORTE[ort])
			var flug: bool = ORTE[ort] == FLUGPLATZ
			var farbe := ZIEL if flug else Color.WHITE
			if flug:
				_gross.draw_circle(punkt, 12, RAND)
				_gross.draw_arc(punkt, 11, 0, TAU, 32, farbe, 2, true)
				for linie: Vector4 in [Vector4(0, -7, 0, 7), Vector4(-7, -1, 7, -1), Vector4(-3, 6, 3, 6)]:
					_gross.draw_line(punkt + Vector2(linie.x, linie.y), punkt + Vector2(linie.z, linie.w), farbe, 2, true)
			else:
				_gross.draw_circle(punkt, 5, RAND)
				_gross.draw_circle(punkt, 3, SPIELER)
	_wegweiser(_gross,true)
	if fokus != null:
		_pfeil(_gross, _auf_vollkarte(fokus.global_position), 12.0)
	if Gamepad.aktiv:
		var zeiger := _zeiger
		for stufe: Array in [[Color(0, 0, 0, 0.8), 5.0], [Color.WHITE, 2.0]]:
			_gross.draw_arc(zeiger, 13.0, 0.0, TAU, 40, stufe[0], stufe[1], true)
			for i in 4:
				var d := Vector2.RIGHT.rotated(i * PI / 2.0)
				_gross.draw_line(zeiger + d * 8.0, zeiger + d * 22.0, stufe[0], stufe[1], true)
