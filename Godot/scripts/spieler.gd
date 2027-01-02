class_name Spieler
extends CharacterBody3D
## Der Spieler zu Fuss: laufen, springen, schiessen, Schaden nehmen. Wer bei
## null Leben ankommt, wacht im Klinikum wieder auf; das kostet Geld, nicht den
## Spielstand. Einsteigen und Aussteigen uebernimmt welt.gd.

signal wird_versetzt

const Kartenkante := preload("res://scripts/kartenkante.gd")
const GEHEN := 4.5
const RENNEN := 8.5
const SPRUNG := 5.2
const FUSS_MASKE := 1 | Verkehr.PARK_EBENE
## Hier wacht man nach einem Zusammenbruch auf: der Spawn-Punkt am Klinikum. Der
## Punkt der Unreal-Version (-1590, 156) liegt unter einem Dach; der Bodenstrahl
## von oben traefe zuerst das Dach.
const KLINIKUM := Vector3(-1672.1, 0.0, 145.3)

var kamera: Kamera
var augenhoehe := 1.50
var _spielform := CollisionShape3D.new()
var _standhoehe := 1.8
var waffe := Waffe.new()
var _gang := preload("res://scripts/gangart.gd").new()   ## Gewicht, Schrittclips, Sprungpose (gangart.gd)
var gesperrt := false   ## im Film: keine Eingabe
var in_gewahrsam := false
var _behandlung := -1
var leben := 100.0
var krankenhausbesuche := 0

var _schwerkraft: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _koerper := Node3D.new()
var _figur: Figur
var _liegt_noch := 0.0   ## Spielsekunden bis zum Aufstehen
var _wurfstart := Vector3.ZERO
var _abwurf := Vector3.ZERO
var _kontaktwagen: PhysicsBody3D
var _kontakte: Array[PhysicsBody3D] = []
var _zielt_bis := 0.0   ## Waffe im Anschlag bis zu diesem Zeitpunkt
var _schritt_uhr := 0.0
var _aktiv := true
var _lande_schonzeit := 0.0
var _warte_boden := false
var _warte_ziel := Vector3.ZERO


func kann_interagieren() -> bool:
	return _aktiv and not _warte_boden and not schwimmt and not gesperrt and not ist_ausgeschaltet() and _liegt_noch <= 0.0


func _ready() -> void:
	add_to_group("verletzbar")
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING  # siehe mitnahme()
	collision_mask = FUSS_MASKE
	_zusatztasten()
	_gang.richte_ein(self)
	var kapsel := _spielform
	var form := CapsuleShape3D.new()
	form.height = _standhoehe
	form.radius = 0.35
	kapsel.shape = form
	kapsel.position.y = _standhoehe * 0.5
	add_child(kapsel)

	var mesh := MeshInstance3D.new()
	var kapselmesh := CapsuleMesh.new()
	kapselmesh.height = 1.8
	kapselmesh.radius = 0.35
	mesh.mesh = kapselmesh
	mesh.position.y = 0.9
	var farbe := StandardMaterial3D.new()
	farbe.albedo_color = Color(0.85, 0.35, 0.15)
	mesh.material_override = farbe
	_koerper.add_child(mesh)
	# Eine Nase zeigt, wohin die Figur schaut.
	var nase := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.18, 0.18, 0.3)
	nase.mesh = box
	nase.position = Vector3(0, 1.5, -0.35)
	nase.material_override = farbe
	_koerper.add_child(nase)
	waffe.position = Vector3(0.32, 1.2, -0.3)
	_koerper.add_child(waffe)
	add_child(_koerper)
	if Figur.verfuegbar() or Figur.mensch_verfuegbar():
		# Die Spielfigur ist ein echter Mensch (MPFB, siehe Figur.mensch), nicht mehr die Puppe.
		_figur = Figur.mensch(0,1)
		_koerper.add_child(_figur)
		_figur.passe_an()
		_figur.halte_waffe(waffe,Vector3.ZERO)
		umziehen(int(Konto._stand.get("outfit",0)))
		mesh.visible = false
		nase.visible = false


## Freie Hocke und langsames Auftreten. Die automatische Deckung nutzt
## dieselbe Kapsel, verwaltet ihre eigene Bewegung aber weiterhin selbst.
var geduckt := false
var _weggesteckt := false
var _augen_im_stand := 1.5
var _kamera_im_stand := 1.5

func _zusatztasten() -> void:
	if not InputMap.has_action("waffe8"):
		InputMap.add_action("waffe8")
		var acht := InputEventKey.new()
		acht.physical_keycode = KEY_8
		InputMap.action_add_event("waffe8", acht)
	for paar: Array in [["ducken", KEY_CTRL], ["schleichen", KEY_ALT]]:
		if not InputMap.has_action(paar[0]):
			InputMap.add_action(paar[0])
			var taste := InputEventKey.new()
			taste.keycode = paar[1]
			InputMap.action_add_event(paar[0], taste)


func schleicht() -> bool:
	return geduckt or (Input.is_action_pressed("schleichen") and _freie_bewegung())


func _freie_bewegung() -> bool:
	# Die gespeicherte Gamepad-Belegung kann beim Öffnen der Karte
	# noch einen Physikschritt lang auf Fußbetrieb stehen.
	return kann_interagieren() and Gamepad.zu_fuss() and not get_tree().paused \
			and not Deckung.aktiv() and Nahkampf.schlag < 0 and not Waffenrad.offen


func _platz_zum_aufstehen() -> bool:
	# Die ganze Kapsel bis zur Stehhöhe nach oben führen. So werden
	# auch schräge Decken und seitlich überstehende Kanten erfasst.
	var hub := _standhoehe - (_spielform.shape as CapsuleShape3D).height
	return hub <= 0.001 or not test_move(global_transform, Vector3.UP * hub, null, 0.001)


func ducke(drunter: bool, versetzt := false) -> bool:
	if drunter == geduckt:
		return true
	if not drunter and not versetzt and not _platz_zum_aufstehen():
		return false
	if drunter:
		_augen_im_stand = augenhoehe
		_kamera_im_stand = kamera.hoehe if kamera != null else augenhoehe
	geduckt = drunter
	deckungshaltung(geduckt)
	augenhoehe = _augen_im_stand * (0.65 if geduckt else 1.0)
	if kamera != null and kamera.ziel == self:
		kamera.hoehe = augenhoehe if geduckt else _kamera_im_stand
	return true


## In niedriger Deckung muss auch die Trefferfläche in die Hocke gehen.
## Füße und Radius bleiben dabei unverändert.
func deckungshaltung(geduckt: bool) -> void:
	var form := _spielform.shape as CapsuleShape3D
	var hoehe := _standhoehe * (0.65 if geduckt else 1.0)
	if not is_equal_approx(form.height, hoehe):
		form.height = hoehe
		_spielform.position.y = hoehe * 0.5


func aktiv(an: bool) -> void:
	if not an and _liegt_noch>0.0:
		_aufstehen()
	ducke(false, true)
	if schwimmt:
		_schwimmende()
	_aktiv = an
	visible = an
	collision_layer = 1 if an else 0
	collision_mask = FUSS_MASKE if an else 0
	set_physics_process(an)
	velocity = Vector3.ZERO


# --- Schaden ----------------------------------------------------------------

func verletze(schaden: float, richtung: Vector3, art: Schaden.Art, aufprall := 0.0) -> void:
	if leben <= 0.0 or in_gewahrsam or _behandlung == Engine.get_physics_frames():
		return
	leben = maxf(0.0,leben-schaden)
	if _aktiv and (art == Schaden.Art.ANPRALL or art == Schaden.Art.SPRENGUNG):
		Klaenge.spiele(get_tree(),"Koerper",global_position,-3.0,6.0,60.0)
		var r := Vector3(richtung.x, 0.0, richtung.z).normalized()
		var tempo := remap(clampf(schaden,8.0,95.0),8.0,95.0,3.0,10.0)
		var wurf := wurftempo(aufprall) if aufprall>0.0 else Vector2(tempo,tempo*0.35)
		velocity = r*wurf.x + Vector3.UP*wurf.y
		_abwurf = Vector3.ZERO
		if aufprall>=4.5 and is_instance_valid(_kontaktwagen):
			# Die gewölbte Haube lenkt den Körper zur näheren Seite ab.
			# Sonst trägt die flache Kollisionsbox ihn wie ein Förderband.
			var quer := r.cross(Vector3.UP)
			var versatz := quer.dot(global_position-_kontaktwagen.global_position)
			_abwurf = -quer if versatz<0.0 else quer
			velocity += _abwurf*clampf(aufprall*0.27,1.9,4.6)
		# Bei Schritttempo genügt ein Ausfallschritt. Beim Wurf übernehmen
		# die Körperteile mit genau derselben Geschwindigkeit den Kontakt.
		if _figur != null and _figur.echt and not _figur.liegt() and (aufprall>=4.5 or (leben>0.0 and aufprall==0.0)):
			_figur.ragdoll(velocity)
			if _figur.liegt():
				_wurfstart = global_position
				_liegt_noch = 2.8 if aufprall==0.0 else clampf(1.05+aufprall*0.085,1.5,3.0)
				_zielt_bis = 0.0
				waffe.hide()
				# Die aufrechte Spielerkapsel darf keinen zweiten Anstoß verursachen.
				collision_layer = 0
				collision_mask = 0
	var text := ""
	if leben <= 0.0:
		text = "Umgehauen – ab ins Klinikum"
	elif art == Schaden.Art.STURZ:
		text = "Hart gelandet – %d Punkte übrig" % ceili(leben)
	else:
		text = "Getroffen – %d Punkte übrig" % ceili(leben)
	Schaden.rueckmeldung(get_tree(), text)
	print("LALABERG_SCHADEN spieler=%.0f art=%d" % [leben, art])
	if leben <= 0.0 and _liegt_noch <= 0.0:
		ins_krankenhaus()


func geschwindigkeit_ms() -> Vector3:
	return velocity


func ist_ausgeschaltet() -> bool:
	return leben <= 0.0


func lebensanteil() -> float:
	return clampf(leben / 100.0, 0.0, 1.0)


## Aufwachen im Klinikum: Leben voll, ein Viertel des Geldes weg (hoechstens
## 500), die Fahndung ist vorbei.
func ins_krankenhaus() -> void:
	if in_gewahrsam or _behandlung == Engine.get_physics_frames():
		return
	_behandlung = Engine.get_physics_frames()
	leben = 100.0
	krankenhausbesuche += 1
	var kosten := mini(500, maxi(0, Konto.geld() / 4))
	if kosten > 0:
		Konto.bezahle(kosten)
	get_tree().call_group("polizei", "verwische")
	if not _aktiv:
		get_tree().call_group("welt", "aussteigen_erzwingen")
	_zielt_bis = 0.0
	setze_auf_boden(KLINIKUM)
	Schaden.rueckmeldung(get_tree(), "Klinikum – wieder auf den Beinen, Behandlung %d €" % kosten
			if kosten > 0 else "Klinikum – wieder auf den Beinen")
	print("LALABERG_KRANKENHAUS besuch=%d kosten=%d" % [krankenhausbesuche, kosten])


## Setzt die Figur auf den Boden unter (x, z). Steht dort noch keine
## Kollision (der Sektor laedt erst), bleibt sie in der Luft stehen und wartet.
func setze_auf_boden(ziel: Vector3) -> void:
	if _liegt_noch > 0.0:
		_aufstehen()
	ducke(false, true)
	if schwimmt:
		_schwimmende()
	_kontakte.clear()
	_kontaktwagen = null
	wird_versetzt.emit()
	_lande_schonzeit = Time.get_ticks_msec() / 1000.0 + 1.5
	velocity = Vector3.ZERO
	var boden := _boden_unter(ziel)
	if boden.is_empty():
		global_position = Vector3(ziel.x, 60.0, ziel.z)
		_warte_boden = true
		_warte_ziel = ziel
	else:
		global_position = boden["position"] + Vector3(0, 0.1, 0)
		_warte_boden = false


func _boden_unter(ziel: Vector3) -> Dictionary:
	var abfrage := PhysicsRayQueryParameters3D.create(
			Vector3(ziel.x, 300.0, ziel.z), Vector3(ziel.x, -300.0, ziel.z))
	abfrage.exclude = [get_rid()]
	abfrage.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_ray(abfrage)


# --- Eingabe ----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not _aktiv or schwimmt:
		return
	if gesperrt:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_0 and _freie_bewegung():
		_weggesteckt = not _weggesteckt
		waffe.visible = not _weggesteckt
		_zielt_bis = 0.0
		return
	if event.is_action_pressed("radio"):
		waffe.nachladen()
	for art in Waffe.NAMEN.size():
		if event.is_action_pressed("waffe%d" % (art + 1)):
			waehle_waffe(art)


func waehle_waffe(art: int) -> void:
	if art < 0 or art >= Waffe.RAD.size() or Nahkampf.schlag >= 0:
		return
	if not Konto.hat_waffe(art):
		Schaden.rueckmeldung(get_tree(), "Messer finden oder im Waffenladen kaufen" if art == Waffe.Art.MESSER else "%s gehört dir noch nicht – gibt es im Laden" % Waffe.RAD[art])
		return
	_weggesteckt = false
	waffe.visible = _liegt_noch<=0.0 and not schwimmt and Nahkampf.schlag < 0
	waffe.setze_art(art)
	if waffe.nahkampf(): _zielt_bis = 0.0
	if _figur!=null:
		_figur.halte_waffe(waffe,-waffe.global_basis.z.normalized() if _zielt() else Vector3.ZERO)
	Schaden.rueckmeldung(get_tree(), Waffe.RAD[art])


# --- Bewegung ---------------------------------------------------------------

## Wer von einem fahrenden Wagen springt, nimmt dessen Fahrt mit. Setzt der Verkehr einen Wagen in einem Bild
## um, meldet Godot daraus Hunderte m/s. Godots eigene Mitnahme schleuderte damit Leute 200 m in die Luft.
static func mitnahme(platte: Vector3) -> Vector3:
	return Vector3(platte.x,clampf(platte.y,0.0,2.0),platte.z) if absf(platte.y) < 12.0 and platte.length_squared() < 2500.0 else Vector3.ZERO


func _physics_process(delta: float) -> void:
	if in_gewahrsam:
		waffe.hide()
		return
	if _warte_boden:
		var boden := _boden_unter(_warte_ziel)
		if boden.is_empty():
			return
		global_position = boden["position"] + Vector3(0, 0.1, 0)
		_warte_boden = false
		return
	if _liegt_noch > 0.0:
		velocity = Vector3.ZERO
		waffe.hide()
		if _figur != null and _figur._becken != null:
			# Kamera und Fokus folgen dem Becken. Der Ursprung der
			# physischen Knochen bleibt bis zum Aufstehen unverändert.
			var wo := _figur._becken.global_position
			if wo.is_finite() and wo.distance_squared_to(_wurfstart)<900.0:
				global_position = wo - Vector3.UP*minf(0.75,_standhoehe*0.43)
				_koerper.position = _wurfstart-global_position
				# Nach dem seitlichen Abrutschen darf der aufrechte Rand der
				# Wagenbox die Füße nicht mitziehen. Alle anderen Kollisionen bleiben.
				if _abwurf != Vector3.ZERO and is_instance_valid(_kontaktwagen) and (wo-_kontaktwagen.global_position).dot(_abwurf)>0.68:
					for teil: PhysicalBone3D in _figur._sim.get_children():
						teil.add_collision_exception_with(_kontaktwagen)
					_abwurf = Vector3.ZERO
		_liegt_noch -= delta
		if _liegt_noch <= 0.0:
			_aufstehen()
		return
	var faktor := 1.0 + 0.33 * Konto.anteil(Konto.Wert.AUSDAUER)
	var eingabe := Vector2.ZERO
	if not gesperrt:
		eingabe = Input.get_vector("links", "rechts", "vorwaerts", "rueckwaerts")
	var richtung := Vector3.ZERO
	if kamera != null:
		richtung = kamera.rechts() * eingabe.x - kamera.vorwaerts() * eingabe.y
	if is_on_floor() and richtung.length_squared()>0.01:
		var voraus := global_position+richtung.normalized()*0.72
		var q := PhysicsRayQueryParameters3D.create(voraus+Vector3.UP*1.1,voraus-Vector3.UP*25,1,[get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty() and not is_finite(wasser.pegel(voraus)):
			richtung = _an_bodenkante(richtung)
	elif velocity.y< -4.5 and global_position.y<_ufer.y-1 and global_position.distance_squared_to(_ufer)<625 and not is_finite(wasser.pegel(global_position)):
		var q := PhysicsRayQueryParameters3D.create(global_position,global_position-Vector3.UP*65,1,[get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			global_position=_ufer+Vector3.UP*0.08
			velocity=Vector3.ZERO
	if _schwimmen(delta, richtung):
		ducke(false, true)
		_zielt_bis = 0.0
		return
	if Input.is_action_just_pressed("ducken") and is_on_floor() and _freie_bewegung():
		ducke(not geduckt)
	var tempo := (RENNEN if Input.is_action_pressed("rennen") else GEHEN) * faktor
	if schleicht():
		tempo = 1.30 if geduckt else 1.60
	velocity = _gang.beschleunige(velocity, richtung * tempo, delta, is_on_floor(), GEHEN * faktor)
	var war_am_boden := is_on_floor()
	if war_am_boden:
		if Input.is_action_just_pressed("springen") and not gesperrt and ducke(false):
			velocity.y = SPRUNG
	else:
		velocity.y -= _schwerkraft * delta
	var fallgeschwindigkeit := -velocity.y
	var vorher := global_position
	velocity = Kartenkante.bremse(global_position,velocity)
	var strecke := Vector3(velocity.x,0,velocity.z)*delta
	var mitfahrt := mitnahme(get_platform_velocity()) if war_am_boden else Vector3.ZERO
	move_and_slide()
	if war_am_boden and not is_on_floor():
		velocity += mitfahrt
	if war_am_boden and fallgeschwindigkeit>=0.0 and velocity.y<=0.01 and strecke.length_squared()>0.000001:
		var geschafft := (global_position-vorher).slide(Vector3.UP)
		if geschafft.dot(strecke)<strecke.length_squared()*0.94 and _bodenkontakt_loesen(strecke,geschafft):
			# Die nächste Beschleunigung setzt am tatsächlich begehbaren Weg an.
			velocity = (global_position-vorher).slide(Vector3.UP)/delta
	if is_on_floor() and not war_am_boden:
		_gelandet(fallgeschwindigkeit)
	# Im Anschlag schaut der Koerper dorthin, wohin gezielt wird (die Beine gehen trotzdem in
	# Laufrichtung: vor-, rueck- oder seitwaerts), sonst dreht er sich in die Laufrichtung.
	if _zielt() and kamera != null:
		var v := kamera.vorwaerts()
		_koerper.rotation.y = lerp_angle(_koerper.rotation.y, atan2(-v.x, -v.z), minf(16.0 * delta, 1.0))
	else:
		_gang.drehe(_koerper, velocity, richtung, delta)
	# Ausdauer waechst vom Laufen am Boden.
	var lauf := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and lauf > 1.5:
		Konto.uebe(Konto.Wert.AUSDAUER, lauf * delta / 9.0)
	_animiere(lauf)
	_ziele_und_feuere()
	_pruefe_anprall()


const Klaenge := preload("res://scripts/klaenge.gd")
## Alle halbe Sekunde (schneller beim Rennen) ein Schritt, solange man am Boden geht.
func _schritte(lauf: float) -> void:
	if lauf < 1.5 or not is_on_floor() or gesperrt or schleicht():
		_schritt_uhr = 0.0
		return
	_schritt_uhr -= get_physics_process_delta_time() * lauf / GEHEN
	if _schritt_uhr > 0.0:
		return
	_schritt_uhr = 0.5
	Klaenge.schritt(get_tree(),global_position,-9.0 if lauf < GEHEN*1.2 else -5.0)


func _animiere(lauf: float) -> void:
	_schritte(lauf)
	var vor := Vector3(-sin(_koerper.rotation.y), 0, -cos(_koerper.rotation.y))
	_gang.animiere(_figur, is_on_floor(), velocity, vor, _zielt(), (_augen_im_stand if geduckt else augenhoehe) / 1.5, get_physics_process_delta_time(), geduckt)


func _zielt() -> bool:
	return not waffe.nahkampf() and Time.get_ticks_msec() / 1000.0 < _zielt_bis


## Aus der Hoehe gefallen. Gemessen wird die Geschwindigkeit beim Aufsetzen: bis
## 8 m/s (gut drei Meter) faengt man sich ab, ab 22 m/s (rund 25 Meter) ist es
## vorbei, dazwischen steigt der Schaden gleichmaessig.
func _gelandet(aufprall: float) -> void:
	if Time.get_ticks_msec() / 1000.0 < _lande_schonzeit or aufprall <= 8.0:
		return
	var schaden := remap(clampf(aufprall, 8.0, 22.0), 8.0, 22.0, 6.0, 100.0)
	print("LALABERG_STURZ tempo=%.1f schaden=%.0f" % [aufprall, schaden])
	verletze(schaden, Vector3.UP, Schaden.Art.STURZ)


## Die Waffe zeigt dorthin, wo die Bildmitte hintrifft; bei gedrueckter
## Feuertaste (und eingefangener Maus) schiesst sie.
func _ziele_und_feuere() -> void:
	if kamera == null:
		return
	if waffe.nahkampf():
		if not _weggesteckt and _figur!=null:
			_figur.halte_waffe(waffe,Vector3.ZERO)
		# Einmal drücken pro Schlag. Die vorhandene Folge merkt eine weitere Eingabe vor.
		if Input.is_action_just_pressed("feuer") and not gesperrt and not Waffenrad.offen \
				and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or (Gamepad.aktiv and Gamepad.zu_fuss())):
			_weggesteckt = false
			Nahkampf.schlage()
		return
	if Nahkampf.schlag >= 0:
		return
	if _weggesteckt:
		if not _zielt() or gesperrt:
			if waffe.visible: waffe.hide()
			return
		_weggesteckt = false
		waffe.show()
	var strahl := kamera.blick_strahl()
	var von: Vector3 = strahl["von"]
	var r: Vector3 = strahl["richtung"]
	var abfrage := PhysicsRayQueryParameters3D.create(von + r * 1.0, von + r * 520.0,17)
	abfrage.exclude = [get_rid()]
	var abzug := Input.is_action_pressed("feuer") and not gesperrt and not Waffenrad.offen \
			and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or (Gamepad.aktiv and Gamepad.zu_fuss()))
	var ziel := waffe.zielpunkt(get_world_3d().direct_space_state,abfrage,abzug)
	var brust := global_position + Vector3.UP * (augenhoehe * 0.9)
	var dir := (ziel - brust).normalized()
	# In Ruhe gibt das Handgelenk die Richtung vor. Beim Zielen dreht die
	# Waffe um die Handfläche, auch während die Schulter noch in Bewegung ist.
	if _figur==null or not _figur.halte_waffe(waffe,dir if _zielt() else Vector3.ZERO):
		waffe.global_basis = Basis.looking_at(dir)
	if abzug:
		_koerper.rotation.y = atan2(-dir.x, -dir.z)
		feuere_auf(ziel)


## Ein Schuss auf einen Punkt; true, wenn die Feuerrate ihn zugelassen hat.
func feuere_auf(ziel: Vector3) -> bool:
	if in_gewahrsam or waffe.nahkampf() or _liegt_noch>0.0 or schwimmt or _weggesteckt or Nahkampf.schlag >= 0:
		return false
	var brust := global_position + Vector3.UP * (augenhoehe * 0.9)
	var dir := (ziel - brust).normalized()
	var muendung := brust + dir * (0.45 + waffe.muendung_abstand())
	if _figur != null:
		_zielt_bis = Time.get_ticks_msec() / 1000.0 + 0.9
		if _figur.halte_waffe(waffe,dir):
			muendung = waffe.muendung()
		else:
			muendung = _anschlag(dir)
	return waffe.feuern(muendung, (ziel - muendung).normalized(), self)


## Ein Anstoß schiebt die Figur zuerst nach vorne. Erst ab zügigem
## Anfahren hebt die Motorhaube den Körper deutlich an.
static func wurftempo(tempo: float) -> Vector2:
	var vor := clampf(tempo*0.62,1.5,11.0)
	var hoch := clampf((tempo-3.0)*0.34+0.32,0.32,4.85)
	return Vector2(vor,hoch)


## Fußpunkt und Wagenbewegung im Koordinatensystem der Kollisionsbox.
## Die abgerundeten Ecken entsprechen der tatsächlichen Kapsel. Ein Treffer
## verlangt zusätzlich Annäherung an die nächstliegende Fahrzeugseite.
static func stosskontakt(lokal: Vector3, halbe: Vector3, schritt: Vector3, radius: float, hoehe: float) -> bool:
	var a := Vector2(lokal.x,lokal.z)
	var h := Vector2(halbe.x,halbe.z)
	var d := Vector2(schritt.x,schritt.z)
	var abstand := a-a.clamp(-h,h)
	if abstand.dot(d) <= 0.0:
		return false
	var ende := a-d*minf(1.0,abstand.dot(d)/d.length_squared())
	var hoch := maxf(0.0,maxf(lokal.y+radius-halbe.y,-halbe.y-lokal.y-hoehe+radius))
	return ende.distance_squared_to(ende.clamp(-h,h))+hoch*hoch <= radius*radius


func _pruefe_anprall() -> void:
	if leben <= 0.0:
		return
	var kapsel := _spielform.shape as CapsuleShape3D
	# Der Abstand muss sich tatsächlich wieder öffnen, bevor derselbe Wagen
	# erneut Schaden verursachen kann. Auch für lange Busse die Box beachten.
	for i in range(_kontakte.size()-1,-1,-1):
		var wagen := _kontakte[i]
		if not is_instance_valid(wagen) or wagen.get_shape_owners().is_empty():
			_kontakte.remove_at(i)
			continue
		var box := wagen.shape_owner_get_owner(wagen.shape_find_owner(0)) as CollisionShape3D
		if box == null or box.disabled or not box.shape is BoxShape3D:
			_kontakte.remove_at(i)
			continue
		var halb := (box.shape as BoxShape3D).size*0.5
		var fuss := box.to_local(global_position)
		if absf(fuss.x)>halb.x+kapsel.radius+0.4 or absf(fuss.z)>halb.z+kapsel.radius+0.4 or absf(fuss.y)>halb.y+kapsel.height:
			_kontakte.remove_at(i)
	for gruppe: Array in [Verkehrsauto.umgebung(global_position,10.0),get_tree().get_nodes_in_group("auto")]:
		for n: PhysicsBody3D in gruppe:
			if n in _kontakte or n.global_position.distance_squared_to(global_position)>100.0:
				continue
			if n is Verkehrsauto and (n.polizei or n.geparkt):
				continue
			var v: Vector3 = n.geschwindigkeit_ms().slide(Vector3.UP)
			if v.length_squared()<3.24:
				continue
			# KI-Autos zeigen nach +X, Spielwagen nach −Z. Die vorhandene
			# Wagenbox enthält Ausrichtung, Bodenabstand und Modellmaße.
			var form := n.shape_owner_get_owner(n.shape_find_owner(0)) as CollisionShape3D
			if form == null or form.disabled or not form.shape is BoxShape3D:
				continue
			var h := (form.shape as BoxShape3D).size*0.5
			var schritt := form.global_basis.inverse()*v*get_physics_process_delta_time()
			if not stosskontakt(form.to_local(global_position),h,schritt,kapsel.radius,kapsel.height):
				continue
			_kontaktwagen = n
			_kontakte.append(n)
			var tempo := v.length()
			var schaden := remap(clampf(tempo*3.6,6.0,80.0),6.0,80.0,2.0,95.0)
			verletze(schaden,v.normalized(),Schaden.Art.ANPRALL,tempo)
			return


func _aufstehen() -> void:
	var wo := _figur.aufstehen() if _figur != null and _figur.liegt() else _wurfstart
	_liegt_noch = 0.0
	_koerper.position = Vector3.ZERO
	collision_layer = 1 if _aktiv else 0
	collision_mask = FUSS_MASKE if _aktiv else 0
	waffe.visible = not _weggesteckt and Nahkampf.schlag<0
	# Auch beim letzten Treffer ist der Flug vor der Rückkehr sichtbar.
	if leben<=0.0:
		ins_krankenhaus()
		return
	global_position = _wurfstart
	if not wo.is_finite() or Vector2(wo.x-_wurfstart.x,wo.z-_wurfstart.z).length()>=32.0:
		print("LALABERG_LANDUNG zu weit ",wo," ab ",_wurfstart)
		return
	# Nur in unmittelbarer Nähe der Landung suchen. Ein Strahl vom Himmel
	# würde unter Brücken oder Vordächern auf das falsche Stockwerk führen.
	var raum := get_world_3d().direct_space_state
	# Erst genau dort, dann im Umkreis: Ein liegender Wagen oder ein Graben darf
	# niemanden an den Unfallort zurückspringen lassen. Ist der Körper bei hartem
	# Aufschlag durch den Boden gerutscht, zählt zuletzt die Höhe des Unfallorts.
	for nr in 34:
		var k := nr%17
		var punkt := wo if k==0 else wo+Vector3.RIGHT.rotated(Vector3.UP,k*TAU/8.0)*(1.0 if k<9 else 2.4)
		if nr>=17: punkt.y = maxf(wo.y,_wurfstart.y)
		if not Kartenkante.enthaelt(Vector2(punkt.x,punkt.z)):
			continue
		var q := PhysicsRayQueryParameters3D.create(punkt+Vector3.UP*(0.5 if k<9 else 1.5),punkt-Vector3.UP*2.5,1,[get_rid()])
		var hit := raum.intersect_ray(q)
		if hit.is_empty() or not hit.collider is StaticBody3D or hit.normal.y<0.7:
			continue
		var ziel: Vector3 = hit.position+Vector3.UP*0.05
		if not test_move(Transform3D(global_basis,ziel),Vector3.ZERO,null,0.002,true):
			global_position = ziel
			return
	print("LALABERG_LANDUNG kein freier Platz bei ",wo)


## Wo die Muendung im Anschlag sitzt: Schulterhoehe, etwas rechts, Arm ausgestreckt.
func _anschlag(dir: Vector3) -> Vector3:
	var rechts := dir.cross(Vector3.UP)
	rechts = rechts.normalized() if rechts.length_squared() > 0.001 else Vector3.RIGHT
	return global_position + Vector3(0, augenhoehe - 0.08, 0) + rechts * 0.16 + dir * 0.62


func waehle_modell(nr: int, hoehe: float, profil: int) -> void:
	ducke(false, true)
	var neu := Figur.mensch(nr,profil)
	if neu == null:
		return
	if _figur != null:
		_zug = null  # Der Aufsatz gehört dem bisherigen Skelett.
		_figur.hide()
		_figur.queue_free()
	_figur = neu
	_koerper.add_child(neu)
	if nr == 10:
		neu.statur = Vector3.ONE * (hoehe / 1.2)
	# Die gemeinsame Animation ist auf eine Beckenhöhe von 87,4 cm normiert.
	# Eigene Positionsspuren verhindern schwebende Füße, auch bei den Kindern.
	if neu.echt and neu._anim != null:
		var faktor := 0.647 if nr == 10 else (0.905 if nr == 1 else 1.066)
		var bibliothek := AnimationLibrary.new()
		for name in neu._anim.get_animation_list():
			var clip := neu._anim.get_animation(name).duplicate() as Animation
			for i in clip.get_track_count():
				if clip.track_get_type(i) != Animation.TYPE_POSITION_3D or not String(clip.track_get_path(i)).ends_with(":pelvis"):
					continue
				for key in clip.track_get_key_count(i):
					var wert: Vector3 = clip.track_get_key_value(i,key)
					clip.track_set_key_value(i,key,wert*faktor)
			bibliothek.add_animation(name,clip)
		neu._anim.remove_animation_library("")
		neu._anim.add_animation_library("",bibliothek)
	neu.passe_an()
	neu.spiele("Idle")
	neu.halte_waffe(waffe,Vector3.ZERO)
	var form := _spielform.shape as CapsuleShape3D
	form.radius = 0.26 if nr == 10 else 0.35
	_standhoehe = hoehe
	deckungshaltung(false)
	augenhoehe = hoehe * 0.85 if nr == 10 else 1.50
	kamera.hoehe = augenhoehe
	# Nur instanzlokale Stoffe ändern. Passanten teilen sich dieselbe Modellressource.
	if nr == 10:
		for teil: MeshInstance3D in neu._innen.find_children("*","MeshInstance3D",true,false):
			if teil.mesh == null:
				continue
			for i in teil.mesh.get_surface_count():
				var stoff := teil.mesh.surface_get_material(i) as BaseMaterial3D
				if stoff == null:
					continue
				var ton: Color
				if "suit" in stoff.resource_name:
					ton = Color("ff899a") if profil == 2 else Color("60dab7")
				elif "short02" in stoff.resource_name:
					ton = Color("e6ad89") if profil == 2 else Color("714330")
				else:
					continue
				var eigen := stoff.duplicate() as BaseMaterial3D
				eigen.albedo_color = ton
				teil.set_surface_override_material(i,eigen)


var wasser := preload("res://scripts/wasserstand.gd").new()
const Schwimmzug := preload("res://scripts/schwimmstil.gd")
var _zug: Schwimmzug
var schwimmt := false
var _ufer := KLINIKUM

var _ausstieg := Vector3.INF
var _start_ufer := Vector3.ZERO
var _kletterzeit := 0.0
var _uferhaltung := Transform3D.IDENTITY
var _sprung_gemerkt := 0.0

# Auch ein leicht geneigter Stick gibt einen ganzen Beinschlag. Ohne Richtung
# bleibt der Sprung auf der Stelle, sofern keine Uferkante erreichbar ist.
static func wassersprung(richtung: Vector3, kraul: bool) -> Vector3:
	var vor := richtung.slide(Vector3.UP)
	if vor.length_squared() <= 0.01:
		vor = Vector3.ZERO
	return vor.normalized() * (4.05 if kraul else 3.25) + Vector3.UP * 6.4

func _uferplatz(pegel: float, vor: Vector3, absprung := false) -> Vector3:
	var raum := get_world_3d().direct_space_state
	var weiten := [0.85,1.22,1.56,1.94,2.25] if absprung else [0.85,1.22,1.56]
	for abstand: float in weiten:
		var ort := global_position+vor*abstand
		ort.y = pegel
		if not Kartenkante.enthaelt(Vector2(ort.x,ort.z)): continue
		var q := PhysicsRayQueryParameters3D.create(ort+Vector3.UP*2.35,ort-Vector3.UP*0.32,1,[get_rid()])
		var hit := raum.intersect_ray(q)
		if hit.is_empty() or not hit.collider is StaticBody3D or hit.normal.y<0.7: continue
		var ziel: Vector3 = hit.position+Vector3.UP*0.09
		# Auf Stufen kann der nächste Wasserspiegel höher liegen. Dort würde
		# die Figur nach dem Hochziehen sofort wieder ins Schwimmen wechseln.
		if ziel.y < wasser.pegel(ziel)-0.30: continue
		var hoch := Vector3.UP*(ziel.y-global_position.y)
		if test_move(global_transform,hoch): continue
		if test_move(global_transform.translated(hoch),vor*abstand,null,0.001,true): continue
		return ziel
	return Vector3.INF

func _ufer_suchen(pegel: float, vor: Vector3, sprung: bool) -> Vector3:
	var ziel := _uferplatz(pegel,vor,sprung)
	if ziel.is_finite() or not sprung:
		return ziel
	# Bei schräger Ankunft möglichst senkrecht zur Kaimauer hochsteigen.
	# Nur beim Tastendruck weiter auffächern, nie fortlaufend im Fluss.
	if is_on_wall():
		var wand := -get_wall_normal().slide(Vector3.UP).normalized()
		if wand.dot(vor)>0.21:
			ziel = _uferplatz(pegel,wand,true)
			if ziel.is_finite(): return ziel
	for winkel: float in [-0.38,0.38,-0.77,0.77]:
		ziel = _uferplatz(pegel,vor.rotated(Vector3.UP,winkel),true)
		if ziel.is_finite(): return ziel
	return Vector3.INF

func _schwimmen(delta: float, richtung: Vector3) -> bool:
	if _ausstieg.is_finite():
		_kletterzeit = minf(1.0,_kletterzeit+delta*2.15)
		# Erst anheben, dann über die Kante. Das entspricht exakt den beiden
		# geprüften Wegen der Kapsel, auch bei einer senkrechten Mauer.
		global_position = _start_ufer.lerp(_ausstieg,smoothstep(0.55,1.0,_kletterzeit))
		global_position.y = lerpf(_start_ufer.y,_ausstieg.y,smoothstep(0.0,0.55,_kletterzeit))
		# Aus dem letzten Schwimmzug mit dem Rumpf nach oben kommen.
		if _figur != null:
			var anteil := smoothstep(0.0,0.64,_kletterzeit)
			_figur.transform = _uferhaltung.interpolate_with(Transform3D.IDENTITY,anteil)
			if _zug != null:
				_zug.aufrichten(anteil)
		if _kletterzeit>=1.0:
			_ausstieg=Vector3.INF
			_schwimmende()
		return true
	var pegel := wasser.pegel(global_position)
	# Kurzer Tastendruck kurz vor dem Eintauchen. Der nächste Schwimmzug
	# löst ihn einmalig ein, Halten löst nach der Landung keinen Sprung aus.
	_sprung_gemerkt = maxf(0.0,_sprung_gemerkt-delta)
	if gesperrt or not is_finite(pegel) or (not schwimmt and velocity.y>2.0):
		_sprung_gemerkt = 0.0
	elif Input.is_action_just_pressed("springen") and (schwimmt or global_position.y<=pegel-0.44 or (
			not is_on_floor() and velocity.y<=0.0 and global_position.y<pegel+0.38)):
		_sprung_gemerkt = 0.22
	var sprung := _sprung_gemerkt>0.0
	if is_finite(pegel) and global_position.y<=pegel-0.44 and (schwimmt or velocity.y<=2.0) and (sprung or richtung.length_squared()>0.01):
		var vor := richtung.normalized()
		if richtung.length_squared()<=0.01:
			vor = kamera.vorwaerts() if kamera!=null else -_koerper.global_basis.z
		var rand := not is_finite(wasser.pegel(global_position+vor*0.52))
		if sprung or rand or is_on_wall():
			_ausstieg = _ufer_suchen(pegel,vor,sprung)
			if _ausstieg.is_finite():
				_sprung_gemerkt=0.0
				_start_ufer=global_position
				_kletterzeit=0.0
				velocity=Vector3.ZERO
				schwimmt=true
				waffe.hide()
				var blick := _ausstieg-_start_ufer
				_koerper.rotation.y = atan2(-blick.x,-blick.z)
				if _figur != null:
					_uferhaltung = _figur.transform
					_figur.spiele("Jump_Start",1.0)
				return true
			if rand and not sprung: richtung=Vector3.ZERO
	if is_on_floor() and not schwimmt and not is_finite(pegel):
		_ufer = global_position
	if global_position.y < -15.0:
		global_position = _ufer+Vector3.UP*0.2
		velocity = Vector3.ZERO
		pegel = -INF
	if not is_finite(pegel) or global_position.y > pegel-0.44 or (velocity.y>2.0 and not schwimmt):
		if schwimmt:
			_schwimmende()
		return false
	if not schwimmt and velocity.y<-2.0:
		Klaenge.spiele(get_tree(),"Platsch",global_position,clampf(-velocity.y*0.9-9.0,-8.0,2.0),8.0,90.0)
		preload("res://scripts/effekte.gd").spiele(get_tree(),"gischt",Vector3(global_position.x,pegel,global_position.z),Vector3.UP,clampf(velocity.y*-0.16,0.5,1.2),true)
	schwimmt = true
	waffe.hide()
	var z := pegel-0.91
	velocity = richtung*(3.25 if Input.is_action_pressed("rennen") else 2.05)
	velocity.y = clampf((z-global_position.y)*8,-2.5,4.0)
	if sprung:
		velocity = wassersprung(richtung, Input.is_action_pressed("rennen"))
		_schwimmende()
	velocity = Kartenkante.bremse(global_position,velocity)
	move_and_slide()
	if not schwimmt: return true
	var bewegt := Vector2(velocity.x,velocity.z).length_squared()>0.05
	if bewegt:
		_koerper.rotation.y = lerp_angle(_koerper.rotation.y,atan2(-richtung.x,-richtung.z),minf(delta*8.0,1.0))
	if _figur!=null:
		_figur.ziele_im_gehen(false)
		if _zug == null:
			var skelette := _figur.find_children("*","Skeleton3D",true,false)
			if skelette.is_empty():
				return true
			var sk := skelette[0] as Skeleton3D
			_zug = Schwimmzug.new()
			sk.add_child(_zug)
			_zug.einrichten(sk,_figur)
			_zug.zuruecksetzen()
		_zug.bewegt = bewegt
		_zug.kraul = bewegt and Input.is_action_pressed("rennen")
		_figur.spiele("Idle",0.7)
		var davor := _zug.phase
		_zug.fortschritt(delta,_figur,clampf(pegel-global_position.y,0.64,1.05))
		# Beim Kraulen taucht in jeder halben Runde ein Arm ein, beim Brustzug einmal je Runde.
		if _zug.phase<davor or (_zug.kraul and davor<0.5 and _zug.phase>=0.5):
			Klaenge.spiele(get_tree(),"Schwimmzug",global_position,-8.0 if _zug.kraul else -13.0,5.0,45.0,0.1,2)
		_zug.wasserlinie(delta,_koerper,wasser,pegel)
	return true

func _schwimmende() -> void:
	_sprung_gemerkt=0.0
	_ausstieg=Vector3.INF
	schwimmt = false
	if _zug != null: _zug.zuruecksetzen()
	waffe.visible = not _weggesteckt
	if _figur!=null:
		_figur.rotation = Vector3.ZERO
		_figur.position = Vector3.ZERO


const STOFFE := [["Original","ffffff"],["Bordeaux","db655e"],["Waldgrün","62bd80"],["Ocker","f5ba52"],["Graphit","797e88"],["Eisblau","86c5ff"]]
func umziehen(nr:int) -> void:
	if _figur==null or nr<0 or nr>=STOFFE.size(): return
	var farbe := Color(STOFFE[nr][1])
	_figur.faerbe({"Human.male_casualsuit01":farbe,"LightBrown":farbe,"LightBlue":farbe.darkened(0.35)})


## Nur falls der einzelne Vorausstrahl keinen Boden meldet. An einem
## Abgrund darf die seitliche Bewegung nur entlang einer echten Wand laufen.
func _tritt(ort: Vector3) -> float:
	if not Kartenkante.enthaelt(Vector2(ort.x,ort.z)):
		return NAN
	var probe := PhysicsRayQueryParameters3D.create(ort+Vector3.UP*0.26,ort-Vector3.UP*floor_snap_length,1,[get_rid()])
	var boden := get_world_3d().direct_space_state.intersect_ray(probe)
	if boden.is_empty() or not boden.collider is StaticBody3D or boden.normal.y<cos(floor_max_angle):
		return NAN
	return boden.position.y


func _an_bodenkante(wunsch: Vector3) -> Vector3:
	var vor := wunsch.normalized()
	var h1 := _tritt(global_position+vor*0.62)
	if is_finite(h1):
		var h2 := _tritt(global_position+vor*0.82)
		if is_finite(h2) and absf(h1-h2)<=0.245:
			return wunsch
	var probe := KinematicCollision3D.new()
	if test_move(global_transform,vor*0.72,probe,0.0005,false,4):
		for i in probe.get_collision_count():
			if not probe.get_collider(i) is StaticBody3D:
				continue
			var n := probe.get_normal(i)
			if absf(n.y)>0.6 or n.dot(vor)>=0.0:
				continue
			var quer := n.slide(Vector3.UP).normalized()
			var entlang := wunsch.slide(quer)
			if entlang.length_squared()<0.01:
				continue
			var schritt := entlang.normalized()*0.36
			if is_finite(_tritt(global_position+schritt)) and is_finite(_tritt(global_position+schritt*2.0)):
				velocity -= quer*minf(0.0,velocity.dot(quer))
				return entlang
	velocity.x = 0.0
	velocity.z = 0.0
	return Vector3.ZERO


## Nur der noch fehlende Anteil entlang einer Wand, ohne zweites Anlaufen.
static func wandrest(soll: Vector3, ist: Vector3, normal: Vector3) -> Vector3:
	var quer := normal.slide(Vector3.UP).normalized()
	if quer.is_zero_approx() or quer.dot(soll)>0.0:
		return Vector3.ZERO
	var laengs := soll.slide(quer)
	var richtung := laengs.normalized()
	var rest := laengs.length()-maxf(0.0,ist.dot(richtung))
	return richtung*maxf(0.0,rest)


func _bodenkontakt_loesen(soll: Vector3, ist: Vector3) -> bool:
	var rest := soll-ist
	if rest.length_squared()<0.000001:
		return false
	# Zuerst eine Stufe oder eine Naht in Laufrichtung prüfen. Bei einem
	# seitlichen Kontakt nur den Anteil entlang der Fassade nachholen.
	if _bordstein(rest):
		return true
	for i in get_slide_collision_count():
		var kontakt := get_slide_collision(i)
		if not kontakt.get_collider() is StaticBody3D:
			continue
		var n := kontakt.get_normal()
		if absf(n.y)>0.6:
			continue
		var tangente := wandrest(soll,ist,n)
		if tangente.length_squared()<0.000001 or (ist+tangente).length_squared()>soll.length_squared()+0.000001:
			continue
		if _bordstein(tangente):
			return true
	return false


func _bordstein(schritt: Vector3) -> bool:
	# Vor der Kapsel die Trittfläche messen. Ein dünner Vorsprung oder
	# eine Naht ohne Höhenwechsel braucht nur wenige Zentimeter Spiel.
	var radius := (_spielform.shape as CapsuleShape3D).radius
	var ziel := global_position+schritt.normalized()*(radius+0.06)
	var q := PhysicsRayQueryParameters3D.create(ziel+Vector3.UP*0.265,ziel-Vector3.UP*0.12,1,[get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not hit.collider is StaticBody3D or hit.normal.y<cos(floor_max_angle):
		return false
	var dy: float = hit.position.y-global_position.y
	if dy>0.245:
		return false
	# Vollständige Kapsel auf allen drei Teilwegen prüfen. Die Höhe
	# ergibt sich beim Absetzen aus dem wirklichen Kontakt unter dem Fuß.
	var hub := Vector3.UP*(maxf(dy,0.025)+0.009)
	if test_move(global_transform,hub,null,0.0005):
		return false
	var oben := global_transform.translated(hub)
	if test_move(oben,schritt,null,0.0005,true):
		return false
	var landung := KinematicCollision3D.new()
	if not test_move(oben.translated(schritt),-hub-Vector3.UP*0.095,landung,0.001):
		return false
	if not landung.get_collider() is StaticBody3D or landung.get_normal().y<0.25:
		return false
	var versatz := hub+schritt+landung.get_travel()
	if versatz.y>maxf(dy,0.025)+0.005 or absf(versatz.y)>0.246:
		return false
	global_position += versatz
	if not is_on_floor():
		apply_floor_snap()
	return true
