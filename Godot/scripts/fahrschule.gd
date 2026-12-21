extends Node3D
## Temporärer Verkehrskurs auf der gemähten Piste von Geratshof.
## Wegkoordinaten sind Meter ab Start mit positivem Querabstand nach rechts.
const SLALOM := 1
const BREMSEN := 2
const START := 165.0
const TORE := [Vector2(23,3), Vector2(49,-3), Vector2(75,3), Vector2(101,-3), Vector2(127,3), Vector2(149,0)]
const BREITE := 2.85
const MESSUNG := Vector2(60,0)
const ZIEL := Vector2(90,0)
const DATEI := "user://fahrschule.cfg"

var aktiv := false
var uebung := 0
var vorlauf := 0.0
var zeit := 0.0
var fehler := 0
var tor := 0
var mess_kmh := 0.0
var abstand := 0.0
var fertig := false
var bestanden := false
var meldung := ""
var punktezeit := 0.0
var _pausenbeginn := 0.0
var _halt := 0.0
var _welt
var _wagen: Auto
var _zurueck: Transform3D
var _blick: Vector2
var _anker: Node3D
var _bahn: Node3D
var _anzeige: CanvasLayer
var _text: Label
var _kegel: Array[Node3D] = []
var _vorher: Vector2
var _ursprung: Vector3
var _achsen: Basis
var _rekorde := ConfigFile.new()
var _test := "--testkonto" in OS.get_cmdline_user_args()

func _ready() -> void:
	_welt = get_parent()
	set_physics_process(false)
	var args := OS.get_cmdline_user_args()
	if "--fahrschule" not in args or "--geratshof" in args:
		return
	while _welt.auto == null:
		await get_tree().physics_frame
	_welt._steige_ein(_welt.auto)
	start(SLALOM)

func eingabe(event: InputEvent) -> bool:
	if _welt.karte.voll or _welt.karte.menue_offen:
		return false
	if aktiv and (event.is_action_pressed("einsteigen") or event.is_action_pressed("cockpit")):
		return true
	if not event is InputEventKey or not event.pressed or event.echo:
		return false
	if aktiv and event.keycode == KEY_G:
		zurueck()
		return true
	if event.keycode != KEY_F6 and event.keycode != KEY_F7:
		return false
	if not aktiv:
		var auto: Auto = _welt.aktuelles_auto
		if not auto or _welt._tuer_fahrt or auto.gesperrt:
			return false
		if Wagenmesh.ist_einspurig(auto.modell) or auto.ist_ausgeschaltet() or auto.linear_velocity.length() > 1.5:
			Schaden.rueckmeldung(get_tree(), "Fahrschule · Mit einem fahrbereiten Pkw anhalten")
			return true
		if _welt.drehbuch.laeuft() or (_welt.auftraege.unterwegs and _welt.auftraege.art != Auftraege.Art.LIEFERUNG) or _welt.polizei.sterne > 0:
			Schaden.rueckmeldung(get_tree(), "Fahrschule · Zuerst Mission, Auftrag oder Fahndung beenden")
			return true
	start(SLALOM if event.keycode == KEY_F6 else BREMSEN)
	return true

func start(art: int) -> void:
	if not aktiv:
		_wagen = _welt.aktuelles_auto
		_zurueck = _wagen.global_transform
		_blick = Vector2(_welt.kamera.yaw, _welt.kamera.pitch)
		_welt._cockpit_aus()
		# Den Rückkehrsektor geladen halten. Im Fuchstal lädt die Kamera die Piste.
		_anker = Node3D.new()
		add_child(_anker)
		_anker.global_transform = _zurueck
		_welt.stadt.fokus = _anker
		_welt.drehbuch.set_physics_process(false)
		_pausenbeginn = Time.get_ticks_msec() / 1000.0
		_welt.auftraege.set_physics_process(false)
		_ursprung = _welt.sued.piste(START, 0)
		_achsen = Basis(Vector3.UP, _welt.sued.GIER)
		if not _test and FileAccess.file_exists(DATEI):
			_rekorde.load(DATEI)
		_hud()
		aktiv = true
		set_physics_process(true)
	else:
		_bahn.queue_free()
	uebung = art
	vorlauf = 2.0
	zeit = 0.0
	tor = 0
	fehler = 0
	_halt = 0.0
	mess_kmh = 0.0
	abstand = 0.0
	punktezeit = 0.0
	fertig = false
	bestanden = false
	meldung = ""
	_vorher = Vector2.ZERO
	_wagen.gesperrt = true
	var yaw: float = _welt.sued.GIER - PI / 2
	_setze(Transform3D(Basis(Vector3.UP, yaw), _ursprung + Vector3.UP * 0.76), Vector2(yaw,-0.23))
	_aufbau()
	_aktualisiere(_vorher, 0.0)

func _setze(ort: Transform3D, blick: Vector2) -> void:
	_wagen.global_transform = ort
	_wagen.linear_velocity = Vector3.ZERO
	_wagen.angular_velocity = Vector3.ZERO
	_wagen.steering = 0.0
	_wagen._lenkung = 0.0
	_wagen._standort = false
	_wagen.sleeping = false
	PhysicsServer3D.body_set_state(_wagen.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, ort)
	_welt.kamera.global_position = ort.origin + Vector3.UP * 1.2
	_welt.kamera.yaw = blick.x
	_welt.kamera.folge_yaw = blick.x
	_welt.kamera.pitch = blick.y

func zurueck() -> void:
	if not aktiv:
		return
	# Auch beim Einstieg direkt aus dem Südkorridor den Boden wieder einlesen.
	_welt.sued.grund(_zurueck.origin)
	_setze(_zurueck, _blick)
	abbrechen()

func abbrechen() -> void:
	if not aktiv:
		return
	aktiv = false
	set_physics_process(false)
	if is_instance_valid(_wagen):
		_wagen.gesperrt = false
	if _welt.stadt.fokus == _anker:
		_welt.stadt.fokus = _welt.kamera.ziel
	_welt.drehbuch.set_physics_process(true)
	if _welt.auftraege.unterwegs:
		_welt.auftraege._frist += Time.get_ticks_msec() / 1000.0 - _pausenbeginn
	_welt.auftraege.set_physics_process(true)
	_kegel.clear()
	_bahn.queue_free()
	_anzeige.queue_free()
	_anker.queue_free()

func ort() -> Vector2:
	var s := _achsen.inverse() * (_wagen.global_position - _ursprung)
	return Vector2(s.x,s.z)

## Überquerung der Torlinie auf dem ganzen zurückgelegten Segment auswerten.
static func durchfahrt(von: Vector2, bis: Vector2, mitte: Vector2, halbe_breite: float) -> bool:
	if von.x >= mitte.x or bis.x < mitte.x:
		return false
	var t := (mitte.x - von.x) / (bis.x - von.x)
	return absf(lerpf(von.y, bis.y, t) - mitte.y) <= halbe_breite

static func bremspunkt(p: Vector2, tempo: float) -> bool:
	return absf(p.x-ZIEL.x) <= 3.2 and absf(p.y) <= 2.0 and tempo < 0.35

func _physics_process(dt: float) -> void:
	if not is_instance_valid(_wagen) or _welt.aktuelles_auto != _wagen or _wagen.ist_ausgeschaltet():
		abbrechen()
		return
	if fertig:
		return
	var p := ort()
	var tempo := _wagen.linear_velocity.length()
	if vorlauf > 0:
		vorlauf = maxf(0, vorlauf-dt)
		_wagen.gesperrt = vorlauf > 0
		_vorher = p
	else:
		zeit += dt
		_treffer()
		if absf(p.y) > 11 or p.x < -5 or zeit > 90:
			_ende(false, "Kurs verlassen" if zeit <= 90 else "Zeit abgelaufen")
		elif uebung == SLALOM:
			var mitte: Vector2 = TORE[tor]
			if durchfahrt(_vorher, p, mitte, BREITE):
				tor += 1
				if tor == TORE.size():
					_ende(true, "Slalom geschafft")
				else:
					_hervorheben()
			elif p.x >= mitte.x:
				_ende(false, "Tor %d verpasst" % (tor+1))
		else:
			if tor == 0 and p.x >= MESSUNG.x:
				mess_kmh = tempo * 3.6
				if not durchfahrt(_vorher, p, MESSUNG, BREITE):
					_ende(false, "Messstelle verpasst")
				elif mess_kmh < 40:
					_ende(false, "Nur %.1f km/h · mindestens 40" % mess_kmh)
				else:
					tor = 1
					_hervorheben()
			if tor == 1:
				abstand = p.distance_to(ZIEL)
				_halt = _halt + dt if bremspunkt(p, tempo) else 0.0
				if _halt >= 0.6:
					_ende(true, "Zielbremsung geschafft")
				elif p.x > ZIEL.x+3.2 or p.x < MESSUNG.x:
					_ende(false, "Ziel verfehlt")
		_vorher = p
	_aktualisiere(p, tempo)

func _treffer() -> void:
	for k in _kegel:
		if k.rotation.z != 0.0:
			continue
		var d := _wagen.to_local(k.global_position)
		if absf(d.x) < _wagen.halbe_huelle.x + 0.16 and absf(d.z) < _wagen.halbe_huelle.z + 0.16 and absf(d.y) < 1.6:
			fehler += 1
			k.rotation.z = -PI / 2
			k.position.y += 0.18

func _ende(ok: bool, text: String) -> void:
	fertig = true
	bestanden = ok
	meldung = text
	_wagen.gesperrt = true
	punktezeit = zeit + 2.0 * fehler + abstand
	if ok and punktezeit < float(_rekorde.get_value("bestzeit", str(uebung), INF)):
		_rekorde.set_value("bestzeit", str(uebung), punktezeit)
		meldung += " · Bestzeit"
		if not _test and _rekorde.save(DATEI) != OK:
			meldung += " (nur diese Sitzung)"

# Hütchen und Markierungen folgen der örtlichen Geländehöhe, auch an der Zielbox.
var _zeichen: Array[Label3D] = []
const ORANGE := Color("#ff6725")
const GELB := Color("#ffcf42")
const HELL := Color("#fbf9e3")

func _aufbau() -> void:
	_bahn = Node3D.new()
	add_child(_bahn)
	_kegel.clear()
	_zeichen.clear()
	if uebung == SLALOM:
		for i in TORE.size():
			_tor(TORE[i], str(i+1) if i+1 < TORE.size() else "ZIEL")
	else:
		_tor(MESSUNG, "40 km/h")
		_tor(ZIEL, "STOPP")
		for s: float in [-1,1]:
			for i in 6:
				_strich(ZIEL + Vector2((i-2.5)*1.6,s*2.35), 1.65, 0.14, GELB)
			_strich(ZIEL+Vector2(s*4.8,0), 0.2, 4.8, GELB)
		_strich(ZIEL, 0.4, 4.8, HELL)
	_hervorheben()

func _tor(mitte: Vector2, name_tor: String) -> void:
	for s: float in [-1,1]:
		var k := Node3D.new()
		_bahn.add_child(k)
		k.global_transform = Transform3D(_achsen, _welt.sued.piste(START+mitte.x, mitte.y + s*BREITE))
		_kegel.append(k)
		_quader(k, Vector3(0.52,0.07,0.52), Color("#29303c"))
		for i in 5:
			var hut := CylinderMesh.new()
			hut.radial_segments = 12
			hut.height = 0.152
			hut.bottom_radius = 0.22-i*0.036
			hut.top_radius = hut.bottom_radius-0.036
			_mesh(k, hut, ORANGE if i%2 == 0 else HELL, 0.07+i*0.152+0.076)
	if mitte != ZIEL:
		for i in 7:
			_strich(mitte+Vector2(0,(i-3)*0.75),0.18,0.46,HELL)
	var z := Label3D.new()
	_bahn.add_child(z)
	z.global_position = _welt.sued.piste(START+mitte.x, mitte.y) + Vector3.UP*2.75
	z.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	z.font_size = 64
	z.outline_size = 14
	z.pixel_size = 0.012
	z.text = name_tor
	_zeichen.append(z)

func _hervorheben() -> void:
	for i in _zeichen.size():
		_zeichen[i].visible = i >= tor and i <= tor+1
		_zeichen[i].modulate = GELB if i == tor else HELL

func _strich(p: Vector2, laenge: float, breite: float, farbe: Color) -> void:
	var ort_strich: Vector3 = _welt.sued.piste(START+p.x, p.y)
	var marke := _quader(_bahn, Vector3(laenge,0.025,breite), farbe)
	marke.global_transform = Transform3D(_achsen,ort_strich + Vector3.UP * 0.044)
	marke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _quader(an: Node3D, masse: Vector3, farbe: Color) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = masse
	return _mesh(an,box,farbe,masse.y*0.5)

func _mesh(an: Node3D, netz: Mesh, farbe: Color, y: float) -> MeshInstance3D:
	var teil := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = farbe
	teil.mesh = netz
	teil.material_override = mat
	teil.position.y = y
	an.add_child(teil)
	return teil

func _hud() -> void:
	_anzeige = CanvasLayer.new()
	_anzeige.layer = 6
	add_child(_anzeige)
	var rahmen := PanelContainer.new()
	_anzeige.add_child(rahmen)
	rahmen.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	rahmen.grow_horizontal = Control.GROW_DIRECTION_BOTH
	rahmen.offset_top = 18
	rahmen.offset_bottom = 18
	var stil := StyleBoxFlat.new()
	stil.bg_color = Color("#0e2031e8")
	stil.set_corner_radius_all(8)
	stil.set_content_margin_all(12)
	stil.border_width_left = 4
	stil.border_color = GELB
	rahmen.add_theme_stylebox_override("panel", stil)
	_text = Label.new()
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.add_theme_font_size_override("font_size", 17)
	rahmen.add_child(_text)

func _aktualisiere(p: Vector2, tempo: float) -> void:
	var titel := "Slalom" if uebung == SLALOM else "Zielbremsen"
	var vorgabe: String
	if fertig:
		titel = meldung
		vorgabe = "Wertung %.2f s" % punktezeit if bestanden else "Taste erneut drücken zum Wiederholen"
		if uebung == BREMSEN and tor == 1:
			vorgabe += "   ·   Abstand %.2f m" % abstand
	elif uebung == SLALOM:
		vorgabe = "Tor %d/%d   ·   noch %.0f m" % [tor+1,TORE.size(),TORE[tor].x-p.x]
	elif tor == 0:
		vorgabe = "Mindestens 40 km/h in %.0f m" % (MESSUNG.x-p.x)
	else:
		vorgabe = "Auf der weißen Linie anhalten   ·   %.1f m" % (ZIEL.x-p.x)
	if vorlauf > 0:
		vorgabe = "Start in %d   ·   " % ceili(vorlauf) + vorgabe
	var best: float = _rekorde.get_value("bestzeit", str(uebung), 0.0)
	var kopf := "%s   ·   %s" % [titel, vorgabe]
	var daten := "%d km/h   ·   %.2f s   ·   %d Kegel (+%d s)" % [roundi(tempo*3.6),zeit,fehler,fehler*2]
	if best > 0:
		daten += "   ·   Rekord %.2f s" % best
	_text.text = kopf+"\n"+daten+"\nF6  Slalom      F7  Zielbremsen      G  Zurück"
