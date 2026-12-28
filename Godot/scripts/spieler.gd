class_name Spieler
extends CharacterBody3D
## Der Spieler zu Fuss: laufen, springen, schiessen, Schaden nehmen. Wer bei
## null Leben ankommt, wacht im Klinikum wieder auf; das kostet Geld, nicht den
## Spielstand. Einsteigen und Aussteigen uebernimmt welt.gd.

signal wird_versetzt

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
var leben := 100.0
var krankenhausbesuche := 0

var _schwerkraft: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _koerper := Node3D.new()
var _figur: Figur
var _liegt_bis := 0.0   ## umgeworfen (Ragdoll) bis zu diesem Zeitpunkt
var _zielt_bis := 0.0   ## Waffe im Anschlag bis zu diesem Zeitpunkt
var _schritt_uhr := 0.0
var _aktiv := true
var _letzter_anprall := -10.0
var _lande_schonzeit := 0.0
var _warte_boden := false
var _warte_ziel := Vector3.ZERO


func kann_interagieren() -> bool:
	return _aktiv and not schwimmt and not gesperrt and not ist_ausgeschaltet() and _liegt_bis <= Time.get_ticks_msec() / 1000.0


func _ready() -> void:
	add_to_group("verletzbar")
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
		_figur = Figur.mensch(0)
		_koerper.add_child(_figur)
		_figur.passe_an()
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

func verletze(schaden: float, richtung: Vector3, art: Schaden.Art) -> void:
	if leben <= 0.0:
		return
	leben -= schaden
	# Ein Stoss wirft die Figur ein Stueck, ohne ihr die Kontrolle zu nehmen.
	if art == Schaden.Art.ANPRALL or art == Schaden.Art.SPRENGUNG:
		var r := Vector3(richtung.x, 0.0, richtung.z).normalized()
		velocity = r * 4.2 + Vector3(0, 2.6, 0)
		# Mit echtem Koerper: umgeworfen werden, liegen, wieder aufstehen.
		if _figur != null and _figur.echt and leben > 0.0:
			var tempo := remap(clampf(schaden, 8.0, 95.0), 8.0, 95.0, 3.0, 10.0)
			_figur.ragdoll(r * tempo + Vector3.UP * tempo * 0.35)
			_liegt_bis = Time.get_ticks_msec() / 1000.0 + 2.8
	var text := ""
	if leben <= 0.0:
		text = "Umgehauen – ab ins Klinikum"
	elif art == Schaden.Art.STURZ:
		text = "Hart gelandet – %d Punkte übrig" % ceili(leben)
	else:
		text = "Getroffen – %d Punkte übrig" % ceili(leben)
	Schaden.rueckmeldung(get_tree(), text)
	print("LALABERG_SCHADEN spieler=%.0f art=%d" % [leben, art])
	if leben <= 0.0:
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
	leben = 100.0
	krankenhausbesuche += 1
	var kosten := mini(500, maxi(0, Konto.geld() / 4))
	if kosten > 0:
		Konto.bezahle(kosten)
	get_tree().call_group("polizei", "verwische")
	setze_auf_boden(KLINIKUM)
	Schaden.rueckmeldung(get_tree(), "Klinikum – wieder auf den Beinen, Behandlung %d €" % kosten
			if kosten > 0 else "Klinikum – wieder auf den Beinen")
	print("LALABERG_KRANKENHAUS besuch=%d kosten=%d" % [krankenhausbesuche, kosten])


## Setzt die Figur auf den Boden unter (x, z). Steht dort noch keine
## Kollision (der Sektor laedt erst), bleibt sie in der Luft stehen und wartet.
func setze_auf_boden(ziel: Vector3) -> void:
	ducke(false, true)
	if schwimmt:
		_schwimmende()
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
	if not Konto.hat_waffe(art):
		Schaden.rueckmeldung(get_tree(), "%s gehört dir noch nicht – gibt es im Laden" % Waffe.NAMEN[art])
		return
	_weggesteckt = false
	waffe.visible = not schwimmt and Nahkampf.schlag < 0
	waffe.setze_art(art)
	Schaden.rueckmeldung(get_tree(), Waffe.NAMEN[art])


# --- Bewegung ---------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _warte_boden:
		var boden := _boden_unter(_warte_ziel)
		if boden.is_empty():
			return
		global_position = boden["position"] + Vector3(0, 0.1, 0)
		_warte_boden = false
		return
	# Umgeworfen: der Koerper liegt in der Physik, der Spieler wartet und steht dann dort
	# auf, wo er gelandet ist.
	if _figur != null and _figur.liegt():
		velocity = Vector3.ZERO
		if Time.get_ticks_msec() / 1000.0 >= _liegt_bis:
			var wo := _figur.aufstehen()
			if not is_nan(wo.x) and Vector2(wo.x - global_position.x, wo.z - global_position.z).length() < 15.0:
				var boden := _boden_unter(Vector3(wo.x, wo.y + 1.0, wo.z))
				if not boden.is_empty():
					global_position = boden["position"] + Vector3(0, 0.05, 0)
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
			richtung=Vector3.ZERO
			velocity.x=0
			velocity.z=0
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
	var strecke := Vector3(velocity.x,0,velocity.z)*delta
	move_and_slide()
	if war_am_boden and velocity.y<=0.01 and strecke.length_squared()>0.000001 and vorher.distance_squared_to(global_position)<strecke.length_squared()*0.56:
		if not _bordstein(strecke) and is_on_floor():
			_bodenkontakt_loesen(strecke)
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


## Alle halbe Sekunde (schneller beim Rennen) ein Schritt, solange man am Boden geht.
func _schritte(lauf: float) -> void:
	if lauf < 1.5 or not is_on_floor() or gesperrt or schleicht():
		_schritt_uhr = 0.0
		return
	_schritt_uhr -= get_physics_process_delta_time() * lauf / GEHEN
	if _schritt_uhr > 0.0:
		return
	_schritt_uhr = 0.5
	var name := "SFX_Schritt_Gras" if randf() < 0.3 else "SFX_Schritt"
	Ton.einmal(get_tree(), name, global_position, -8.0, randf_range(0.92, 1.08))


func _animiere(lauf: float) -> void:
	_schritte(lauf)
	var vor := Vector3(-sin(_koerper.rotation.y), 0, -cos(_koerper.rotation.y))
	_gang.animiere(_figur, is_on_floor(), velocity, vor, _zielt(), (_augen_im_stand if geduckt else augenhoehe) / 1.5, get_physics_process_delta_time(), geduckt)


func _zielt() -> bool:
	return Time.get_ticks_msec() / 1000.0 < _zielt_bis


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
	if kamera == null or Nahkampf.schlag >= 0:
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
	var treffer := get_world_3d().direct_space_state.intersect_ray(abfrage)
	var ziel: Vector3 = treffer["position"] if not treffer.is_empty() else von + r * 520.0
	var brust := global_position + Vector3.UP * (augenhoehe * 0.9)
	var dir := (ziel - brust).normalized()
	# In Ruhestellung zeigt die Mündung neben dem Bein zum Boden.
	var ruhe := Vector3.DOWN+_koerper.global_basis.x*0.30-_koerper.global_basis.z*0.28
	waffe.global_basis = Basis.looking_at(dir if _zielt() or _figur == null else ruhe.normalized())
	# Die Waffe liegt in der rechten Hand und laeuft mit der Animation mit; im Anschlag sitzt
	# sie vor der rechten Schulter.
	if _figur != null:
		if Time.get_ticks_msec() / 1000.0 < _zielt_bis:
			waffe.global_position = _anschlag(dir) - dir * waffe.muendung_abstand()
		else:
			var hand := _figur.hand_ort()
			if not is_nan(hand.x):
				waffe.global_position = hand
	if Input.is_action_pressed("feuer") and not gesperrt and not Waffenrad.offen \
			and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or (Gamepad.aktiv and Gamepad.zu_fuss())):
		_koerper.rotation.y = atan2(-dir.x, -dir.z)
		feuere_auf(ziel)


## Ein Schuss auf einen Punkt; true, wenn die Feuerrate ihn zugelassen hat.
func feuere_auf(ziel: Vector3) -> bool:
	if schwimmt or _weggesteckt or Nahkampf.schlag >= 0:
		return false
	var brust := global_position + Vector3.UP * (augenhoehe * 0.9)
	var dir := (ziel - brust).normalized()
	var muendung := brust + dir * (0.45 + waffe.muendung_abstand())
	# Mit Figur: die Waffe geht in den Anschlag, die Kugel kommt aus der Muendung vor der
	# rechten Schulter (Zielanimation Pistol_Aim_Neutral).
	if _figur != null:
		_zielt_bis = Time.get_ticks_msec() / 1000.0 + 0.9
		waffe.global_basis = Basis.looking_at(dir)
		muendung = _anschlag(dir)
		waffe.global_position = muendung - dir * waffe.muendung_abstand()
	return waffe.feuern(muendung, (ziel - muendung).normalized(), self)


## Angefahren werden: die KI-Autos bewegen sich nicht ueber die Physik, ein
## Stossimpuls kaeme bei der Figur nie an. Deshalb jedes Bild nachsehen, was nah
## ist, wie schnell es ist und ob es auf mich zukommt.
func _pruefe_anprall() -> void:
	var jetzt := Time.get_ticks_msec() / 1000.0
	if leben <= 0.0 or jetzt - _letzter_anprall < 1.2:
		return
	for gruppe in ["verkehrsauto", "auto"]:
		for n: Node3D in get_tree().get_nodes_in_group(gruppe):
			# Streifenwagen nehmen fest, sie fahren niemanden um.
			if n is Verkehrsauto and (n as Verkehrsauto).polizei:
				continue
			var weg := global_position - n.global_position
			if Vector2(weg.x, weg.z).length_squared() > 3.2 * 3.2 or absf(weg.y) > 2.6:
				continue
			var fahrt: Vector3 = n.geschwindigkeit_ms()
			var kmh := fahrt.length() * 3.6
			if kmh < 12.0:
				continue
			var f2 := Vector3(fahrt.x, 0, fahrt.z).normalized()
			var w2 := Vector3(weg.x, 0, weg.z).normalized()
			if f2.dot(w2) < 0.2:
				continue
			_letzter_anprall = jetzt
			verletze(remap(clampf(kmh, 12.0, 80.0), 12.0, 80.0, 8.0, 95.0), f2, Schaden.Art.ANPRALL)
			return


## Wo die Muendung im Anschlag sitzt: Schulterhoehe, etwas rechts, Arm ausgestreckt.
func _anschlag(dir: Vector3) -> Vector3:
	var rechts := dir.cross(Vector3.UP)
	rechts = rechts.normalized() if rechts.length_squared() > 0.001 else Vector3.RIGHT
	return global_position + Vector3(0, augenhoehe - 0.08, 0) + rechts * 0.16 + dir * 0.62


func waehle_modell(nr: int, hoehe: float, profil: int) -> void:
	ducke(false, true)
	var neu := Figur.mensch(nr)
	if neu == null:
		return
	if _figur != null:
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
var _welle := 0.0
var _ufer := KLINIKUM

var _ausstieg := Vector3.INF
var _start_ufer := Vector3.ZERO
var _kletterzeit := 0.0

func _uferplatz(pegel: float, vor: Vector3) -> Vector3:
	var raum := get_world_3d().direct_space_state
	for abstand: float in [0.85,1.22,1.56]:
		var ort := global_position+vor*abstand
		ort.y = pegel
		var q := PhysicsRayQueryParameters3D.create(ort+Vector3.UP*2.35,ort-Vector3.UP*0.32,1,[get_rid()])
		var hit := raum.intersect_ray(q)
		if hit.is_empty() or not hit.collider is StaticBody3D or hit.normal.y<0.7: continue
		var ziel: Vector3 = hit.position+Vector3.UP*0.09
		var hoch := Vector3.UP*(ziel.y-global_position.y)
		if test_move(global_transform,hoch): continue
		if test_move(global_transform.translated(hoch),vor*abstand,null,0.001,true): continue
		return ziel
	return Vector3.INF

func _schwimmen(delta: float, richtung: Vector3) -> bool:
	if _ausstieg.is_finite():
		_kletterzeit = minf(1.0,_kletterzeit+delta*2.15)
		global_position = _start_ufer.lerp(_ausstieg,smoothstep(0.52,1.0,_kletterzeit))
		global_position.y = lerpf(_start_ufer.y,_ausstieg.y,smoothstep(0.0,0.6,_kletterzeit))
		if _kletterzeit>=1.0:
			_ausstieg=Vector3.INF
			_schwimmende()
		return true
	var pegel := wasser.pegel(global_position)
	if is_finite(pegel) and global_position.y<pegel-0.44 and richtung.length_squared()>0.01:
		var vor := richtung.normalized()
		var rand := not is_finite(wasser.pegel(global_position+vor*0.52))
		if rand or is_on_wall():
			_ausstieg = _uferplatz(pegel,vor)
			if _ausstieg.is_finite():
				_start_ufer=global_position
				_kletterzeit=0.0
				velocity=Vector3.ZERO
				var platz := _ausstieg
				_schwimmende()
				_ausstieg=platz
				schwimmt=true
				waffe.hide()
				if _figur!=null: _figur.spiele("Jump_Start",1.0)
				return true
			if rand: richtung=Vector3.ZERO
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
	schwimmt = true
	waffe.hide()
	_welle += delta*(4.4 if richtung.length_squared()>0.05 else 2.2)
	var z := pegel-0.91+sin(_welle)*0.043
	velocity = richtung*(3.25 if Input.is_action_pressed("rennen") else 2.05)
	velocity.y = clampf((z-global_position.y)*8,-2.5,4.0)
	if Input.is_action_just_pressed("springen") and not gesperrt:
		velocity.y = 6.4
		_schwimmende()
	move_and_slide()
	if not schwimmt: return true
	var bewegt := richtung.length_squared()>0.05
	if bewegt:
		_koerper.rotation.y = lerp_angle(_koerper.rotation.y,atan2(-richtung.x,-richtung.z),minf(delta*8.0,1.0))
	if _figur!=null:
		_figur.ziele_im_gehen(false)
		if _zug == null:
			_zug = Schwimmzug.new()
			var skelette := _figur.find_children("*","Skeleton3D",true,false)
			if not skelette.is_empty(): skelette[0].add_child(_zug)
		_zug.active=true
		_zug.phase=_welle
		_zug.bewegt=bewegt
		_zug.kraul=Input.is_action_pressed("rennen")
		_figur.spiele("Idle",0.7)
		_figur.rotation.x = lerpf(_figur.rotation.x,_zug.neigung, minf(6*delta,1.0))
		_figur.rotation.z = sin(_welle)*0.11
		_figur.position = Vector3.UP*0.89-_figur.basis.y*0.89
	return true

func _schwimmende() -> void:
	_ausstieg=Vector3.INF
	schwimmt = false
	if _zug != null: _zug.active=false
	waffe.visible = not _weggesteckt
	if _figur!=null:
		_figur.rotation = Vector3.ZERO
		_figur.position = Vector3.ZERO


const STOFFE := [["Original","ffffff"],["Bordeaux","db655e"],["Waldgrün","62bd80"],["Ocker","f5ba52"],["Graphit","797e88"],["Eisblau","86c5ff"]]
func umziehen(nr:int) -> void:
	if _figur==null or nr<0 or nr>=STOFFE.size(): return
	var farbe := Color(STOFFE[nr][1])
	_figur.faerbe({"Human.male_casualsuit01":farbe,"LightBrown":farbe,"LightBlue":farbe.darkened(0.35)})


func _bodenkontakt_loesen(schritt: Vector3) -> void:
	for i in get_slide_collision_count():
		if get_slide_collision(i).get_normal().y < 0.72:
			return
	var ziel := global_position + schritt
	var q := PhysicsRayQueryParameters3D.create(ziel+Vector3.UP*0.15,ziel-Vector3.UP*0.15,1,[get_rid()])
	var boden := get_world_3d().direct_space_state.intersect_ray(q)
	if boden.is_empty() or boden.normal.y < 0.76 or not boden.collider is StaticBody3D:
		return
	var dy: float = boden.position.y-global_position.y
	if absf(dy) > 0.09:
		return
	# Die volle Kapsel muss über der Naht frei sein, auch unter Überhängen.
	var hub := Vector3.UP*(maxf(dy,0.0)+0.05)
	if test_move(global_transform.translated(hub),schritt,null,0.001,true):
		return
	global_position = ziel+Vector3.UP*(dy+0.009)


func _bordstein(schritt: Vector3) -> bool:
	if schritt.length_squared()<0.000001: return false
	var vor := schritt.normalized()
	# Vor der 35-cm-Kapsel den Belag jenseits der Bordsteinkante messen.
	var ziel := global_position+vor*0.43
	var q := PhysicsRayQueryParameters3D.create(ziel+Vector3.UP*0.275,ziel-Vector3.UP*0.04,1,[get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not hit.collider is StaticBody3D or hit.normal.y<0.82: return false
	var dy: float=hit.position.y-global_position.y
	if dy<0.025 or dy>0.245: return false
	var hoch := Vector3.UP*(dy+0.022)
	var oben := global_transform.translated(hoch)
	if test_move(oben,vor*0.12,null,0.001,true): return false
	global_position+=hoch+schritt
	return true
