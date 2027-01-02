class_name Auto
extends VehicleBody3D

const Kartenkante := preload("res://scripts/kartenkante.gd")
const RadfahrerModell := preload("res://scripts/zweiradfahrer.gd")
## Ein fahrbares Auto. Die Karosserie kommt aus Fahrzeug/wagen.json (Quelle der
## Unreal-Version); die Fahrphysik ist Godots VehicleBody3D.
## Vorwaerts ist in Godot -Z, die Quelldaten schauen nach +X: die Huelle ist
## deshalb um 90 Grad gedreht.

const MOTOR := 1500.0   ## je Antriebsrad; 0 auf 100 in rund 7 s (vorher 72 km/h nach 1 s)
const RUECKWAERTS := 900.0
const BREMSE := 45.0
const HOECHST_MS := 48.0
const SCHWERPUNKT := 0.18      ## ueber der Radmitte (Radmitte rund 0,32 m ueber der Strasse)
const HAFTUNG := 1.5            ## rund 1 g quer wie ein Strassenreifen (vorher 3,2: 2 g, kippte mit echtem Schwerpunkt)
const HANDBREMSE_HAFTUNG := 0.45   ## Anteil der Haftung hinten bei gezogener Handbremse
## Fahrwerk je Modell: Federhaerte, Druck- und Zugstufe, Federweg, Rollneigung. Sportler hart
## und tief, Bus weich mit viel Weg; der Kleinwagen behaelt die erprobten Werte.
const FAHRWERK := {
	"klein": [45.0, 2.2, 2.6, 0.25, 0.35],
	"limousine": [40.0, 2.4, 2.8, 0.22, 0.4],
	"kombi": [38.0, 2.3, 2.7, 0.24, 0.4],
	"bus": [28.0, 1.8, 2.2, 0.28, 0.5],
	"sport": [60.0, 3.0, 3.4, 0.16, 0.25],
	"super": [70.0, 3.2, 3.6, 0.14, 0.2],
	"renn": [90.0, 3.6, 4.0, 0.10, 0.15],
	"motorrad": [55.0, 2.8, 3.2, 0.14, 0.1],
	"fahrrad": [40.0, 2.4, 2.8, 0.05, 0.1],
}

@export var lack := Color(0.55, 0.06, 0.05)
## Fahrzeugmodell (Wagenmesh.MODELLE); bestimmt Karosserie, Raeder und Radstand.
@export var modell := "klein"
## Ein gestohlenes KI-Auto behaelt seinen Lack statt den des eigenen Wagens.
var uebernommen := false

## Wer gerade faehrt; solange jemand am Steuer sitzt, zaehlt der Wagen fuer
## Anprall und Polizei als "spielerauto".
signal karosserie_wird_verformt
var _auslaufzeit := 0.0
var fahrer: Node3D:
	set(neu):
		if fahrer != null and neu == null:
			# Auch beim Ausstieg zwischen zwei Physiktakten kein Restgas.
			engine_force = 0.0
			_fahrklang.stoppen()
			_auslaufzeit = 0.0
			_handbremse(false)
			if _quietschen != null:
				_quietschen.stop()
			_rutscht = 0.0
		fahrer = neu
		if neu != null:
			add_to_group("spielerauto")
		else:
			remove_from_group("spielerauto")
var halbe_huelle := Vector3.ZERO
var tempo_ms := 0.0
var gesperrt := false   ## im Film: keine Eingabe, der Wagen bremst
var leben := 100.0
var _letzter_stoss := -10.0
var _lenkung := 0.0
var _fahrklang := preload("res://scripts/fahrklang.gd").new()
var _karosserie: MeshInstance3D
var _licht_an := -1
var _bremse_an := -1.0
var _bremsen: Array = []   ## [VehicleWheel3D, Bremse]: die Bremse dreht nicht mit dem Rad
var _huelle: Node3D
var _zweirad_fahrer: RadfahrerModell   ## nur bei Zweiraedern: sichtbar, solange jemand faehrt
var _schraeg := 0.0
var _motorrad := false
var _scheinwerfer: Array[SpotLight3D] = []   ## nachts mit Fahrer: zwei echte Lichtkegel


func _ready() -> void:
	add_to_group("auto")
	add_to_group("verletzbar")
	if Konto.hat_lack() and not uebernommen:
		lack = Konto.lack()
	mass = 1300.0
	collision_mask |= 24
	max_contacts_reported=6
	contact_monitor=true
	_motorrad = Wagenmesh.Motorraeder.TYPEN.has(modell)
	_antrieb = Technik.profil(modell)
	if _motorrad:
		mass = 192.0 if modell=="roller" else (348.0 if modell=="tourer" else 275.0)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	# Schwerpunkt gut einen halben Meter ueber der Strasse wie beim echten Wagen: erst so nickt
	# der Aufbau beim Bremsen und neigt sich in der Kurve (vorher 15 cm, fast starr).
	center_of_mass = Vector3(0, -0.055 if _motorrad else SCHWERPUNKT, 0)
	# Keine pauschale Daempfung (sie addierte sich zur Projektvorgabe und hielt den Kleinwagen
	# bei 72 km/h fest): Luft- und Rollwiderstand rechnet _widerstaende() wie beim echten Auto.
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 1.0

	var form := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var masse := Wagenmesh.masse(modell)
	var einspurig := Wagenmesh.ist_einspurig(modell)
	box.size = Vector3(maxf(masse.y, 0.5), 0.9, masse.x) if modell != "klein" else Vector3(1.8, 0.9, 4.3)
	if Wagenmesh.Flotte.TYPEN.has(modell):
		box.size.y = Wagenmesh.Flotte.TYPEN[modell][2]-0.18
	halbe_huelle = box.size * 0.5
	form.shape = box
	form.position = Vector3(0, box.size.y*0.5, 0)
	add_child(form)

	# Das Netz schaut nach +X, rechts ist +Z; um 90 Grad gedreht schaut es nach -Z (vorn)
	# und +Z wird +X (rechts). Die Radmitten liegen auf y = 0 des Wagens.
	var lagen := Wagenmesh.radlagen(modell)
	var radius := 0.315 if lagen.is_empty() else (lagen[0] as Vector4).w
	_radius=radius
	var huelle := Node3D.new()
	huelle.rotation.y = PI / 2.0
	huelle.position.y = -radius
	huelle.add_child(_baue_karosserie())
	add_child(huelle)
	_huelle = huelle
	if einspurig:
		_zweirad_fahrer = RadfahrerModell.new()
		huelle.add_child(_zweirad_fahrer)
		if not _zweirad_fahrer.richte_ein(modell, get_instance_id()):
			_zweirad_fahrer.queue_free()
			_zweirad_fahrer = null
		else:
			_zweirad_fahrer.visible = false

	# Radstand und Spur aus dem Profil des Modells (sonst die alten Werte: +-131 cm, 76 cm).
	for k in 4:
		var vorne := k < 2
		var links := k % 2 == 0
		var ort := Vector3(-0.76 if links else 0.76, 0.0, -1.31 if vorne else 1.31)
		# Zweirad: zwei Radlagen; die Physik faehrt auf vier eng stehenden Raedern (stabil),
		# zu sehen ist je Achse ein Rad in der Mitte.
		var lage_nr := k / 2 if einspurig else k
		var sichtbar := lage_nr < lagen.size() and (not einspurig or links)
		if lage_nr < lagen.size():
			var l: Vector4 = lagen[lage_nr]
			ort = Vector3(l.z, 0.0, -l.x)
			if einspurig:
				ort.x = -0.14 if links else 0.14
		var rad := VehicleWheel3D.new()
		rad.position = ort
		var fw: Array = FAHRWERK.get("motorrad" if _motorrad else modell, FAHRWERK["klein"])
		rad.wheel_radius = radius
		rad.suspension_travel = fw[3]
		rad.suspension_stiffness = fw[0]
		rad.suspension_max_force = 9000.0
		rad.wheel_rest_length = 0.12
		rad.damping_compression = fw[1]
		rad.damping_relaxation = fw[2]
		rad.wheel_friction_slip = HAFTUNG
		rad.wheel_roll_influence = fw[4]
		rad.use_as_steering = vorne
		rad.use_as_traction = true
		add_child(rad)
		_raeder.append(rad)
		# Das Radnetz (Achse entlang Z) dreht sich mit dem Rad; Godot dreht und lenkt
		# den Radknoten selbst.
		if sichtbar:
			var nr := lage_nr if einspurig else k / 2
			var netz := MeshInstance3D.new()
			netz.mesh = Wagenmesh.rad_netz(modell, nr, links and not einspurig)
			netz.rotation.y = PI / 2.0
			netz.position.x = -ort.x if einspurig else 0.0
			rad.add_child(netz)
			var bremse := MeshInstance3D.new()
			bremse.mesh = Wagenmesh.bremse_netz(modell, nr, links and not einspurig)
			bremse.position.x = netz.position.x
			rad.add_child(bremse)
			_bremsen.append([rad, bremse])


func ist_ausgeschaltet() -> bool:
	return leben <= 0.0


func lebensanteil() -> float:
	return clampf(leben / 100.0, 0.0, 1.0)


## Wer den Werkstattschluessel hat, faehrt einen verstaerkten Wagen: der Schaden
## kommt nur zu zwei Dritteln an. Bei null Leben ist der Motor hin.
func verletze(schaden: float, _richtung: Vector3, art: Schaden.Art) -> void:
	if ist_ausgeschaltet():
		return
	if Konto.hat_fund(Konto.Fund.WERKSTATT):
		schaden *= 0.66
	if art==Schaden.Art.ANPRALL: preload("res://scripts/klaenge.gd").anprall(get_tree(),global_position,schaden)
	if art==Schaden.Art.ANPRALL and schaden>=3:
		karosserie_wird_verformt.emit()
		Technik.delle(_karosserie,_richtung,clampf(schaden*0.008,0.04,0.55))
		var lokal := global_basis.inverse()*_richtung
		_spur=clampf(_spur+lokal.x*schaden*0.0015,-0.085,0.085)
		linear_damp=minf(0.35,linear_damp+schaden*0.002)
	leben -= schaden
	if leben>0 and leben<=55:
		Einschuss.rauch(self,Vector3.FORWARD)
	if fahrer != null:
		Schaden.rueckmeldung(get_tree(), "Wagen beschädigt – %d %%" % ceili(leben)
				if leben > 0.0 else "Motor hin – aussteigen mit F")
	if leben > 0.0:
		return
	leben = 0.0
	engine_force = 0.0
	if art!=Schaden.Art.SPRENGUNG and motorzustand>0 and schaden<85:
		if not has_node("Qualm"): Einschuss.rauch(self,Vector3.FORWARD)
		return
	preload("res://scripts/wrack.gd").aktualisiere(self,_karosserie,Vector3.FORWARD,leben)
	print("LALABERG_WAGEN ausgeschaltet art=%d" % art)


func _process(_delta: float) -> void:
	for paar: Array in _bremsen:
		var rad: VehicleWheel3D = paar[0]
		var bremse: MeshInstance3D = paar[1]
		var soll := Basis(Vector3.UP, rad.steering) * Basis(Vector3.UP, PI / 2.0)
		bremse.transform.basis = rad.transform.basis.inverse() * soll


## Die Federung darf eine Wand nicht als Fahrbahn benutzen. Ohne Karosseriekontakt
## und bei normaler Straßenneigung gibt es nichts zu prüfen.
var _wand_vorn := false
var _wand_hinten := false


func _integrate_forces(zustand: PhysicsDirectBodyState3D) -> void:
	_wand_vorn = false
	_wand_hinten = false
	# Der Fahrer gleicht Wanken um die eigene Längsachse aus. Weltachsen
	# zu sperren würde in der Kurve auch die Neigung am Hang blockieren.
	if _motorrad and not freeze and zustand.transform.basis.y.y>0.15:
		var b := zustand.transform.basis
		var rollen := atan2(b.x.y,b.y.y)
		var rate := zustand.angular_velocity.dot(b.z)
		var ziel := clampf(-rollen*12.0,-3.0,3.0)
		var ausgleich := 1.0-exp(-38.0*zustand.step)
		zustand.angular_velocity += b.z*(ziel-rate)*ausgleich
	if fahrer == null or freeze:
		return
	for i in zustand.get_contact_count():
		var normale := zustand.get_contact_local_normal(i)
		if absf(normale.y) < 0.5 and zustand.get_contact_collider_object(i) is StaticBody3D:
			_wanddruck(zustand,normale)
	# Bei stark aufgestellter Karosserie können bereits die Federstrahlen
	# selbst gegen die Wand zeigen, auch wenn der Stoßfänger gerade frei ist.
	if zustand.transform.basis.y.y < 0.82:
		for rad in _raeder:
			if rad.is_in_contact() and absf(rad.get_contact_normal().y) < 0.5 and rad.get_contact_body() is StaticBody3D:
				_wanddruck(zustand,rad.get_contact_normal())


func _wanddruck(zustand: PhysicsDirectBodyState3D, normale: Vector3) -> void:
	var weg := normale.slide(Vector3.UP).normalized()
	var lage := zustand.transform.basis
	var winkel := lage.z.dot(weg)
	# Liegen die Reifen schon an der senkrechten Fläche, zeigt der Wagen
	# nahezu parallel zur Wand. Dann zählt die Fahrt nach oben als Druck.
	if lage.y.dot(weg) > 0.82:
		winkel = -lage.z.y
	if absf(winkel) < 0.10:
		return # Entlang der Wand kann der Wagen weiterfahren.
	_wand_vorn = _wand_vorn or winkel > 0.0
	_wand_hinten = _wand_hinten or winkel < 0.0
	# Nur neu entstandenen Auftrieb und die aufrichtende Drehung wegnehmen.
	# Einen mitgebrachten Sprung lässt die Schwerkraft normal auslaufen.
	var v := zustand.linear_velocity
	var aufwaerts := maxf(0.0,_vorher.y + zustand.total_gravity.y*zustand.step)
	if v.y > aufwaerts:
		v.y = aufwaerts
		zustand.linear_velocity = v
	var achse := Vector3.UP.cross(weg)
	var kippen := zustand.angular_velocity.dot(achse)
	if kippen > 0.0:
		zustand.angular_velocity -= achse*kippen


func _fahrwunsch() -> Vector2:
	return Vector2(Input.get_axis("rueckwaerts","vorwaerts"),Input.get_axis("rechts","links"))


func _physics_process(delta: float) -> void:
	_pruefe_wand()
	if not freeze and (fahrer != null or not sleeping):
		_kartenrand()
	_vorher = linear_velocity
	_luft(delta)
	_widerstaende()
	tempo_ms = linear_velocity.length()
	# Auch beim schnellen Kamerawechsel ist die Stoßstange jeden Takt aktiv.
	if fahrer != null and tempo_ms >= 3.0:
		var ort := global_position
		var baum := get_tree()
		for rad in baum.get_nodes_in_group(&"verkehrsauto"):
			if rad is Verkehrsauto and rad._einspurig and rad.global_position.distance_squared_to(ort) < 64.0:
				rad.radsturz(self)
		# Für den Anprall zählt nur das waagerechte Tempo (Passant.pruefe_anprall).
		# Die aktuelle Gruppe erfasst auch ruhende oder gerade versetzte Personen.
		if linear_velocity.slide(Vector3.UP).length_squared() >= 9.0:
			for knoten in baum.get_nodes_in_group(&"passanten"):
				var mensch := knoten as Passant
				if mensch != null and ort.distance_squared_to(mensch.global_position) < 81.0:
					mensch.pruefe_anprall(self)
	var vorwaerts_ms := -global_basis.z.dot(linear_velocity)
	_zweirad(delta, vorwaerts_ms)
	_licht()
	if fahrer == null:
		_ausrollen(delta)
		return
	var wunsch := Vector2.ZERO if gesperrt else _fahrwunsch()
	var gas := wunsch.x
	var lenk := wunsch.y
	var bremse := 0.0
	var kraft := 0.0
	if gas > 0.0:
		kraft = gas * _antrieb[0]*(1.0-0.42*smoothstep(0.25,1.0,tempo_ms/_antrieb[1]))
	elif gas < 0.0:
		if vorwaerts_ms > 1.0:
			bremse = BREMSE * -gas
		else:
			kraft = gas * minf(RUECKWAERTS,_antrieb[0]*0.64)
	# Nur den Antrieb gegen die Wand auskuppeln. Rückzug und Lenkung bleiben frei.
	if tempo_ms > _antrieb[1] or (kraft > 0.0 and _wand_vorn) or (kraft < 0.0 and _wand_hinten):
		kraft = 0.0
	var hand := Input.is_action_pressed("handbremse") and not gesperrt
	# Haltebremse wie die Berganfahrhilfe im echten Wagen: ohne Gas und fast im Stand haelt der
	# Wagen am Hang, statt rueckwaerts die Gasse hinunterzurollen.
	if gas == 0.0 and absf(vorwaerts_ms) < 1.2 and _auf_boden():
		bremse = maxf(bremse, BREMSE * 0.5)
	if gesperrt:
		bremse = BREMSE * 1.5
	if ist_ausgeschaltet():
		kraft = 0.0
		_fahrklang.stoppen()
	else:
		var pedal := gas if kraft != 0.0 and bremse == 0.0 and not hand else 0.0
		_fahrklang.fahre(self,modell,vorwaerts_ms,pedal,_auf_boden(),delta)
	# Godot schiebt einen VehicleBody3D bei positiver Motorkraft nach +Z; die Nase dieses Wagens
	# (und die gelenkten Vorderraeder) zeigt nach -Z. Ohne Vorzeichenwechsel fuhr "vorwaerts"
	# rueckwaerts, und damit wirkte auch die Lenkung verkehrt herum.
	if _motorrad:
		kraft *= mass/1300.0
		bremse *= mass/1300.0
	engine_force = -kraft * clampf(leben/48.0,0.0,1.0)*(1.0-_widerstand*0.14)*(0.66+0.0034*leben)*(0.18+0.0082*motorzustand)
	brake = bremse+_widerstand*0.65
	_handbremse(hand)
	_rutschen(delta)
	_bremslicht(1.0 if bremse > 0.0 or _randbremse else 0.0)
	var maximal := lerpf(0.6, 0.1, clampf(tempo_ms / 30.0, 0.0, 1.0))
	if _motorrad:
		# Kurzer Radstand. Mit wachsendem Tempo sinkt der nötige Lenkwinkel.
		maximal = clampf(atan2(12.0,tempo_ms*tempo_ms),0.018,0.52)
	_lenkung = move_toward(_lenkung, lenk * maximal, 2.5 * delta)
	steering = _lenkung+(_zug+_spur)*smoothstep(0.0,5.0,tempo_ms)


## Ein verlassener Wagen rollt zunächst frei und baut dann Bremsdruck auf.
## VehicleWheel3D dosiert den Bremsimpuls je Rad und Physiktakt. Das hält
## die Verzögerung von der Bildrate unabhängig, auch bei Rückwärtsfahrt.
func _ausrollen(delta: float) -> void:
	engine_force = 0.0
	_lenkung = move_toward(_lenkung,0.0,delta*1.65)
	steering = _lenkung + (_zug+_spur)*smoothstep(0.0,5.0,tempo_ms)
	if sleeping or freeze:
		_bremslicht(0.0)
		return
	if not _auf_boden():
		brake = 0.0
		_bremslicht(0.0)
		return
	_auslaufzeit = minf(1.0,_auslaufzeit+delta)
	var tempo := Vector2(linear_velocity.x,linear_velocity.z).length()
	if tempo < 0.7:
		brake = BREMSE * 0.65
		_bremslicht(0.0)
		return
	var verzug := auslaufbremsung(tempo,_auslaufzeit)
	brake = mass*verzug/(Engine.physics_ticks_per_second*_raeder.size()) + _widerstand*0.65
	_bremslicht(smoothstep(0.1,0.65,_auslaufzeit))


static func auslaufbremsung(tempo: float, dauer: float) -> float:
	var druck := smoothstep(0.0,0.85,dauer)
	# Bei Schrittgeschwindigkeit übernimmt die Haltebremse sanft.
	var langsam := 1.0 - smoothstep(0.7,4.0,tempo)
	return lerpf(0.42,2.85,druck) + langsam*1.4 + 0.85*smoothstep(14.0,35.0,tempo)


## Zweirad: Fahrer zeigen, solange jemand faehrt, treten lassen und den Aufbau in die Kurve
## legen (tan Neigung = v * Gierrate / g; die Physik faehrt auf vier eng stehenden Raedern).
## Handbremse wie im echten Wagen: nur die Hinterraeder blockieren, sie verlieren Seitenhalt,
## das Heck kommt. Die Vorderraeder lenken und rollen weiter.
var _hand_an := false
func _handbremse(an: bool) -> void:
	if not an and not _hand_an:
		return
	_hand_an = an
	for k in _raeder.size():
		if k < 2:
			continue
		var rad := _raeder[k]
		var i := k / 2 if Wagenmesh.ist_einspurig(modell) else k
		var grund := HAFTUNG * (1.0 - 0.725 * (1.0 - float(reifen[i])))
		rad.wheel_friction_slip = grund * (HANDBREMSE_HAFTUNG if an else 1.0)
		rad.brake = BREMSE * 2.2 if an else brake


func _auf_boden() -> bool:
	for r in _raeder:
		if r.is_in_contact():
			return true
	return false


## Spuren je Rad. Für den Klang zählt die tatsächliche Seitwärtsbewegung
## der Hinterachse auf der Fahrbahn, einschließlich der Drehung des Wagens.
var _quietschen: AudioStreamPlayer3D
var _rutscht := 0.0
func _rutschen(delta: float) -> void:
	var spur := get_node_or_null("/root/Reifenspur")
	var hinten := 0
	var schlupf := 0.0
	var v := linear_velocity.slide(Vector3.UP)
	var tempo := v.length()
	for k in _raeder.size():
		var rad := _raeder[k]
		var id := rad.get_instance_id()
		if not rad.is_in_contact() or tempo_ms < 2.5:
			if spur != null:
				spur.ende(id)
			continue
		var gleiten := 1.0 - rad.get_skidinfo()
		var richtung := -rad.global_basis.z
		richtung.y = 0.0
		var quer := 0.0
		if tempo > 3.0 and richtung.length_squared() > 0.01:
			quer = absf(sin(richtung.normalized().angle_to(v.normalized())))
		var menge := maxf(gleiten, smoothstep(0.14, 0.45, quer))
		if _hand_an and k >= 2:
			menge = maxf(menge, 0.8)
		if k >= 2 and tempo > 5.0:
			var ort := rad.get_contact_point()
			var boden := rad.get_contact_normal()
			var achse := global_basis.x.slide(boden).normalized()
			var am_rad := linear_velocity + angular_velocity.cross(ort-global_position)
			schlupf += am_rad.dot(achse)
			hinten += 1
		if spur != null:
			if menge > 0.35:
				spur.markiere(id, rad.get_contact_point(), rad.get_contact_normal(), menge)
			else:
				spur.ende(id)
	var reibung := Technik.reifenreibung(tempo, schlupf/maxi(hinten,1), _hand_an, hinten>0)
	if hinten == 0 or modell == "fahrrad":
		_rutscht = 0.0
	else:
		_rutscht = move_toward(_rutscht, reibung, 5.0*delta)
	# Kurze Kontakte auf Bodenwellen bleiben still. Beim Einfangen klingt
	# der Ton aus, ohne an der Einschaltschwelle zu stottern.
	var laeuft := _quietschen != null and _quietschen.playing
	if _rutscht < (0.06 if laeuft else 0.30):
		if laeuft:
			_quietschen.stop()
		return
	if _quietschen == null:
		_quietschen = AudioStreamPlayer3D.new()
		_quietschen.name = "Quietschen"
		_quietschen.stream = Technik.quietschton()
		_quietschen.unit_size = 6.0
		_quietschen.max_db = -15.0
		add_child(_quietschen)
	_quietschen.volume_db = linear_to_db(_rutscht) - 15.0
	_quietschen.pitch_scale = lerpf(0.89, 1.05, smoothstep(5.0, 32.0, tempo))
	if not laeuft:
		_quietschen.play()


## Luftwiderstand 1/2 rho cw A v² und Rollwiderstand, nur waagerecht und mit Bodenkontakt.
const CW_A := {"klein": 0.62, "limousine": 0.66, "kombi": 0.70, "bus": 1.6, "sport": 0.58, "super": 0.55,
		"renn": 0.5, "motorrad": 0.35, "tourer": 0.53, "roller": 0.49, "fahrrad": 0.45}
func _widerstaende() -> void:
	var v := linear_velocity
	v.y = 0.0
	var tempo := v.length()
	if tempo < 0.05:
		return
	var luft := 0.6125 * float(CW_A.get(modell, 0.7)) * tempo * tempo
	var rollen := 0.0
	for r in _raeder:
		if r.is_in_contact():
			rollen = 0.012 * mass * 9.81
			break
	apply_central_force(-v / tempo * (luft + rollen * minf(tempo, 1.0)))


func _zweirad(delta: float, vorwaerts_ms: float) -> void:
	if _zweirad_fahrer != null:
		_zweirad_fahrer.visible = fahrer != null and not (fahrer is Spieler and fahrer.visible)
		_zweirad_fahrer.bewege(delta, vorwaerts_ms)
	elif not _motorrad:
		return
	var neigung := 0.32 if modell=="roller" else (0.54 if modell=="motorrad" else 0.45)
	var soll := clampf(atan(vorwaerts_ms * angular_velocity.y / 9.81), -neigung, neigung)
	_schraeg = lerpf(_schraeg, soll if fahrer!=null else 0.0, 1.0-exp(-6.0*delta))
	_huelle.transform.basis = Basis(Vector3.BACK, _schraeg) * Basis(Vector3.UP, PI / 2.0)


## Abblendlicht wie im Verkehr; mit Fahrer werfen zwei Scheinwerfer echtes Licht nach vorn.
func _licht() -> void:
	var an := leben>0 and Wetter.nachtwert > 0.3 and fahrer != null and modell != "fahrrad"
	if _karosserie == null or _licht_an == int(an):
		return
	_licht_an = int(an)
	_karosserie.set_instance_shader_parameter("licht",1.0 if an else 0.0)
	if an and _scheinwerfer.is_empty():
		var linse := Wagenmesh.linsenort(modell)
		var seiten := [0.0] if Wagenmesh.ist_einspurig(modell) else [-linse.x,linse.x]
		var vorn := Wagenmesh.masse(modell).x * 0.5
		for x in seiten:
			var l := SpotLight3D.new()
			l.position = Vector3(x,linse.y+_huelle.position.y,-vorn)
			l.rotation_degrees = Vector3(-6.0, 0.0, 0.0)
			l.spot_range = 45.0
			l.spot_angle = 32.0
			l.light_energy = 3.0
			l.light_color = Color(1.0, 0.96, 0.88)
			l.shadow_enabled = false
			add_child(l)
			_scheinwerfer.append(l)
	for l in _scheinwerfer:
		l.visible = an


func _bremslicht(an: float) -> void:
	if _karosserie != null and an != _bremse_an:
		_bremse_an = an
		_karosserie.set_instance_shader_parameter("bremse", an)


func geschwindigkeit_ms() -> Vector3:
	return linear_velocity


## Ein Treffer: Einschussloch (setzt farbkugel.gd) und etwas Schaden - umlackiert wird nur
## in der Lackiererei.
func erhalte_farbe(_farbe: Color, richtung: Vector3) -> void:
	verletze(3.0, richtung, Schaden.Art.BESCHUSS)


func setze_lack(farbe: Color) -> void:
	lack = farbe
	if _karosserie != null:
		_karosserie.mesh = Wagenmesh.netz(lack, false, modell, false)


func _baue_karosserie() -> MeshInstance3D:
	_licht_an = -1
	_karosserie = MeshInstance3D.new()
	if Wagenmesh.Flotte.TYPEN.has(modell):
		Wagenmesh.Flotte.kennzeichen(_karosserie,modell,get_instance_id())
	_karosserie.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	_karosserie.mesh = Wagenmesh.netz(lack, false, modell, false)
	return _karosserie

const Technik := preload("res://scripts/fahrtechnik.gd")
var motorzustand := 100.0
var reifen := [1.0,1.0,1.0,1.0]
var loch := [false,false,false,false]
var _raeder: Array[VehicleWheel3D]=[]
var _radius := 0.315
var _zug := 0.0
var _widerstand := 0.0
var _spur := 0.0
var _vorher := Vector3.ZERO
var _antrieb: Array

func reifentreffer(ort:Vector3,dir:Vector3) -> bool:
	var i := Technik.rad(Wagenmesh.radlagen(modell),_huelle.to_local(ort),_huelle.global_basis.inverse()*dir)
	if i<0: return false
	loch[i]=true
	return true

func _luft(dt:float) -> void:
	if not loch.has(true): return
	_zug=0
	_widerstand=0
	for k in _raeder.size():
		var i := k/2 if Wagenmesh.ist_einspurig(modell) else k
		if not loch[i]: continue
		reifen[i]=maxf(0,reifen[i]-dt*0.32/(2 if Wagenmesh.ist_einspurig(modell) else 1))
		var defekt:float=1.0-reifen[i]
		var rad := _raeder[k]
		rad.wheel_radius=_radius*(1.0-0.31*defekt)
		rad.wheel_friction_slip=(HAFTUNG-2.32*defekt*HAFTUNG/3.2)*(HANDBREMSE_HAFTUNG if _hand_an and k>=2 else 1.0)
		if rad.get_child_count()>0:
			rad.get_child(0).scale=Vector3(1.0-0.27*defekt,1.0-0.27*defekt,1.0+0.12*defekt)
		_widerstand+=defekt
		_zug+=defekt*(1.0 if k%2==0 else -1.0)*(0.082 if k<2 else 0.034)

func maststoss(ort:Vector3) -> void:
	var v := linear_velocity.slide(Vector3.UP)
	linear_velocity-=v*clampf(0.48-0.006*v.length(),0.20,0.46)
	angular_velocity.y+=clampf(to_local(ort).x*0.32,-0.4,0.4)
	_letzter_stoss=Time.get_ticks_msec()*0.001
	verletze(minf(18,maxf(0,v.length()-5.0)*0.45),-v.normalized(),Schaden.Art.ANPRALL)

func _pruefe_wand() -> void:
	var delta_v := (linear_velocity-_vorher).slide(Vector3.UP)
	var jetzt := Time.get_ticks_msec()*0.001
	var stoss := minf(_vorher.slide(Vector3.UP).length(),delta_v.length())
	# Unter 5 m/s bleibt der Wagen heil, zu hören ist der Rempler trotzdem.
	if get_contact_count()>0 and stoss>1.4 and stoss<=5.0 and jetzt-_letzter_stoss>0.35:
		preload("res://scripts/klaenge.gd").anprall(get_tree(),global_position,(stoss-5.0)*1.6)
	if get_contact_count()>0 and stoss>5.0 and jetzt-_letzter_stoss>0.85 and not ist_ausgeschaltet():
		_letzter_stoss=jetzt
		var schaden := minf(110.0,pow(stoss-5.0,1.85)*0.24)
		verletze(schaden,delta_v.normalized(),Schaden.Art.ANPRALL)
		for a in get_colliding_bodies():
			if a is Verkehrsauto:
				a.verletze(schaden*0.8,-delta_v.normalized(),Schaden.Art.ANPRALL)
				break

var _randbremse := false
var _sicher := Transform3D.IDENTITY
var _standort := false
func _kartenrand() -> void:
	# Erst echte Kontakte auswerten, dann die Auslaufgeschwindigkeit merken.
	# Dadurch zählt die Bremsung selbst bei einer engen Kurve nicht als Unfall.
	var begrenzt := Kartenkante.bremse(global_position, linear_velocity, halbe_huelle.z + 0.9, 9.0, true)
	_randbremse = begrenzt != linear_velocity
	if _randbremse:
		linear_velocity = begrenzt
	if fahrer == null:
		return
	# Der Strahl schützt weiterhin vor Bodenlücken innerhalb der Karte.
	var v := linear_velocity.slide(Vector3.UP)
	var raum := get_world_3d().direct_space_state
	if v.length_squared()<0.20 and linear_velocity.y> -1: return
	var dir := v.normalized()
	var p := global_position+dir*(halbe_huelle.z+0.6+v.length()*0.04)
	if _fahrboden(raum,p,dir):
		if absf(linear_velocity.y)<2 and global_basis.y.y>0.8:
			_sicher=global_transform
			_standort=true
		return
	# Nur ein Sturz in der Naehe des letzten sicheren Orts; wer versetzt wurde (Auftrag, Laden),
	# landet sonst am alten Ort, solange der neue Sektor noch keinen Boden hat.
	if _standort and global_position.distance_to(_sicher.origin) > 60.0:
		_standort = false
	if _standort and global_position.y<_sicher.origin.y-1.6:
		global_transform=_sicher.translated(Vector3.UP*0.15)
		linear_velocity=Vector3.ZERO
		angular_velocity=Vector3.ZERO
	elif v.length_squared()>0.25:
		linear_velocity-=v*1.06


## Auch beim Auto darf der einzelne Vorausstrahl eine Plattenfuge treffen.
## Beidseits müssen tragende Flächen fast gleicher Höhe liegen.
func _fahrboden(raum: PhysicsDirectSpaceState3D, p: Vector3, dir: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.3,p-Vector3.UP*26,1,[get_rid()])
	if not raum.intersect_ray(q).is_empty():
		return true
	var h := 0.0
	for seite: float in [-0.11,0.11]:
		var punkt := p+dir*seite
		if not Kartenkante.enthaelt(Vector2(punkt.x,punkt.z)):
			return false
		q.from = punkt+Vector3.UP*0.25
		q.to = punkt-Vector3.UP*1.5
		var hit := raum.intersect_ray(q)
		if hit.is_empty() or not hit.collider is StaticBody3D or hit.normal.y<0.7:
			return false
		if seite>0.0:
			return absf(hit.position.y-h)<0.16
		h = hit.position.y
	return false
