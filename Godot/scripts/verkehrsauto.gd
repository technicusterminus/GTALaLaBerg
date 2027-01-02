class_name Verkehrsauto
extends AnimatableBody3D
## Ein KI-Auto auf einer festen Route (Rundkurs). Es wird nicht von der Physik
## bewegt, schiebt aber Spieler und Wagen beiseite (sync_to_physics). Es bremst
## vor Autos, Ampeln, Kurven, dem Spieler und wartepflichtigen Kreuzungen (siehe
## Verkehrsbremse), ueberholt Hindernisse und macht Platz fuer Streifen. Die Raeder drehen
## und lenken, der Aufbau nickt und neigt sich, Brems- und Blinklichter kommen aus der Textur.

const HALBE_LAENGE := 2.15
const HALBE_WAGENBREITE := 0.88
const MAX_SEITVERSATZ := 2.2   ## so weit weicht ein Wagen einem Hindernis nach rechts aus

const RUSS := Color(0.06, 0.055, 0.05)

## Kreuzungen aus dem Strassengraphen (verkehr.json): Ort in Meter (x, z), Klasse
## der Strasse, Breite; dazu je Kreuzung die Autos, deren Route sie kreuzt.
static var kreuzung_orte := PackedVector2Array()
static var kreuzung_klassen := PackedInt32Array()
static var kreuzung_breiten := PackedFloat32Array()
static var kreuzung_autos := {}
## Wer gesteuert wird (Figur oder Wagen): davor bremsen die KI-Autos.
static var fokus: Node3D

var weg := Wegfolger.new()
var tempo_ms := 10.0
var leben := 100.0
var polizei := false   ## Streifenwagen: Treffer melden sich bei der Polizei
var breiten := PackedFloat32Array()  ## Fahrbahnbreite je Wegpunkt in Metern
## Neben geparkten Wagen: Spurversatz und aeusserster Versatz je Wegpunkt (Meter rechts der
## Mitte, aus dem Konverter). Leer: ein Viertel der Breite.
var spurversatz := PackedFloat32Array()
var spurrand := PackedFloat32Array()
var spurversatz_gegen := PackedFloat32Array()   ## dasselbe nach dem Wenden
var spurrand_gegen := PackedFloat32Array()
var klasse := 3                      ## Strassenklasse, niedriger heisst wichtiger
var klassen := PackedInt32Array()    ## Klasse je Wegpunkt (die Route verkettet Strassen)
var kreuzungen := PackedInt32Array():
	set(wert):
		kreuzungen = wert
		_kreuzungsfelder.clear()
		for k in wert:
			if k < 0 or k >= kreuzung_orte.size():
				continue
			var ort := kreuzung_orte[k]
			var radius := kreuzung_breiten[k] * 0.5 + 13.1
			var von := Vector2i(((ort - Vector2.ONE * radius) / ZELLGROESSE).floor())
			var bis := Vector2i(((ort + Vector2.ONE * radius) / ZELLGROESSE).floor())
			for z in range(von.y, bis.y + 1):
				for x in range(von.x, bis.x + 1):
					var feld := Vector2i(x,z)
					if not _kreuzungsfelder.has(feld):
						_kreuzungsfelder[feld] = []
					_kreuzungsfelder[feld].append(k)
var _kreuzungsfelder := {}

var lack := Color(0.5, 0.5, 0.5)
var mehrlaenge := 0.0
var mehrbreite := 0.0
var karosserie := Vector3.ONE   ## Laenge, Breite, Hoehe gegenueber dem Grundmodell
var modell := "klein"          ## Fahrzeugmodell (Wagenmesh.MODELLE)
var ueberholungen := 0   ## wie oft dieser Wagen schon ein Hindernis ueberholt hat

## Wagen bleiben in genau einer 64-m-Zelle. Brems- und Überholprüfungen
## prüfen so nur erreichbare Wagen, auch auf der anderen Seite eines Zellrands.
const ZELLGROESSE := 64.0
static var _umfeld := {}
var _zelle := Vector2i.ZERO
var _eingetragen := false

var geparkt := false   ## abgestellt: weit unter der Stadt, unsichtbar, ohne Route
var gesperrt := false  ## Sperrwagen: steht quer auf der Strasse, Blaulicht an

var _blick := Vector3(1, 0, 0)
var _rechts := Vector3(0, 0, 1)
var _netz := MeshInstance3D.new()
var _aufbau := Node3D.new()      ## traegt die Karosserie; nickt beim Bremsen, neigt sich in Kurven
var _raeder: Array[MeshInstance3D] = []
var _bremsen: Array[MeshInstance3D] = []   ## Scheibe und Sattel: lenken mit, drehen nicht
var _rad_radius := 0.33
var _radstand := 2.6
var _drehung := 0.0              ## Winkel der Raeder (rad)
var _lenkwinkel := 0.0
var _tempo_vorher := 0.0
var _beschl := 0.0               ## geglaettete Laengsbeschleunigung (m/s^2)
var _gierrate := 0.0
var _blinker := 0.0
var _licht_stand := Vector3(-9, -9, -9)   ## zuletzt gesetzte Bremse, Blinker, Licht
## Aufhaengung: der Aufbau schwingt als gedaempfte Feder (Eigenfrequenz FEDER_HZ, Daempfung
## FEDER_D) um Heben, Nicken und Wanken; die Raeder folgen dem Boden (Strahl je Rad).
const FEDER_HZ := 1.35
const FEDER_D := 0.32
const FEDERWEG := 0.09
var _feder := Vector3.ZERO      ## Heben (m), Nicken (rad), Wanken (rad)
var _feder_v := Vector3.ZERO
var _rad_hub := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])   ## Einfederung je Rad (m)
var _radfrage := PhysicsRayQueryParameters3D.new()
## Die Route kennt nur die Höhe der Straßenmitte. Auf quer geneigter Fahrbahn liegt die Spur
## tiefer oder höher; nahe Wagen gleichen das mit den ohnehin gemessenen Radstrahlen aus.
var _bodenlage := 0.0
var _bodenziel := 0.0
const BODENAUSGLEICH := 0.4
var _pose_offen := false
var _boden_in := randf() * 0.1
var _lagen: Array = []          ## Radmitten des Modells (Wagenmesh.radlagen)
var _gier := 0.0
var _lage := Vector3.ZERO   ## zuletzt gesetzte Position, sofort gueltig (siehe position_jetzt)
var _geschwindigkeit := Vector3.ZERO
var _stoerung_bis := 0.0
var _faktor := 1.0
var _bremse := 1.0
var _verkehrslimit := 1.0
var _bremse_objekt := 1.0
var am_strassenrand := false
var freier_rand := INF
var _flucht_bis := 0.0      ## nach Schuessen in der Naehe: Gas geben
var _gasse := 0.0           ## > 0: Streife mit Blaulicht naht von hinten -> rechts ran, langsam
var _blockiert_spieler := 0.0
var _gehupt := -10.0
var _bremse_in := randf() * 0.12   ## Sekunden bis zur naechsten Berechnung, versetzt
var _seitversatz := 0.0
var _ueberholt: Node3D
var _ueberhol_bis := 0.0
var _blockiert := 0.0
var eng_zeit := 0.0          ## Sekunden Stillstand vor einem anderen Wagen (Verkehrsbremse.ENGE_S)
var geduld := 0.0            ## Sekunden vor einer Kreuzung ohne freie Fahrt (Verkehrsbremse)
var _leuchten: Array[MeshInstance3D] = []
var _blaulicht: OmniLight3D
var _blaulicht_phase := -1
var _sirene: AudioStreamPlayer3D
## Zweiraeder (Motorrad, Fahrrad): alles haengt an einem Knoten, der sich in die Kurve legt.
var _einspurig := false
var _schraeg: Node3D
var _traeger: Node3D = self
var _vorne: Array[bool] = []
var _schraeglage := 0.0
var _fahrer: Figur
var _am_lenkrad: MeshInstance3D
const Kabine := preload("res://scripts/kabinenfahrer.gd")
var _besatzung: Array[MeshInstance3D] = []
var insassenleben: Array[float] = []
var fahrer_ausgefallen := false
var _ausrollen: Tween
var _restzeit := 0.0
var _rolltempo := 0.0
var _kurbel: MeshInstance3D       ## Fahrrad: Tretkurbel mit Pedalen, dreht mit dem Tempo
var _kurbel_winkel := randf() * TAU
var _tretlager := Vector3.ZERO
const KURBEL := 0.17              ## Kurbellaenge (m)
const UEBERSETZUNG := 2.6         ## Radumdrehungen je Kurbelumdrehung


func _enter_tree() -> void:
	_merke_zelle(_lage)


func _ready() -> void:
	sync_to_physics = true
	_radfrage.exclude = [get_rid()]
	add_to_group("verkehrsauto")
	add_to_group("verletzbar")
	var form := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var masse := Wagenmesh.masse(modell)
	var hoehe := 1.0
	if Wagenmesh.Flotte.TYPEN.has(modell):
		hoehe = Wagenmesh.Flotte.TYPEN[modell][2]-0.18
		mehrbreite = maxf(0.0,masse.y*0.5-HALBE_WAGENBREITE)
		mehrlaenge = maxf(0.0,(masse.x-4.3)*0.5)
	box.size = Vector3(masse.x, hoehe, masse.y)
	form.shape = box
	form.position = Vector3(0, hoehe*0.5+0.05, 0)
	add_child(form)
	_netz.mesh = Wagenmesh.netz(lack, false, modell, false)
	_aufbau.scale = karosserie
	_netz.visibility_range_end = 500.0
	# Beidseitig: der Innenraum zeigt nach innen und soll trotzdem Schatten werfen.
	_netz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	_aufbau.add_child(_netz)
	if Wagenmesh.Flotte.TYPEN.has(modell):
		Wagenmesh.Flotte.kennzeichen(_aufbau,modell,get_instance_id())
		_sitzteil(Kabine.lenkrad(),Kabine.kopfpunkt(modell)+Vector3(0.409,-0.345,0))
	if modell=="stadtbus":
		var ziel := Label3D.new()
		ziel.text = "1   Hauptplatz"
		ziel.font_size = 62
		ziel.pixel_size = 0.004
		ziel.outline_size = 0
		ziel.modulate = Color("ffb746")
		ziel.position = Vector3(4.55,2.624,0)
		ziel.rotation.y = PI*0.5
		ziel.visibility_range_end = 85
		_aufbau.add_child(ziel)
	_einspurig = Wagenmesh.ist_einspurig(modell)
	if _einspurig:
		_schraeg = Node3D.new()
		add_child(_schraeg)
		_traeger = _schraeg
	elif not Wagenmesh._profil(modell).is_empty():
		_besetze_kabine()
	_traeger.add_child(_aufbau)
	# Die Körpergröße und der Helm benötigen die gültige Weltlage des Aufbaus.
	if _einspurig: _setze_fahrer()
	_baue_raeder()
	if weg.gueltig():
		_setze_position(weg.ort)
	if polizei:
		add_to_group("streifenwagen")
		_baue_blaulicht()
		for seite in [-1,1]:
			var z:float=seite*Wagenmesh.masse(modell).y*0.505
			const B=preload("res://scripts/besorgungen.gd")
			B._box(_aufbau,Vector3(0,0.69,z),Vector3(1.92,0.29,0.036),Color("13498e"))
			B._box(_aufbau,Vector3(0,0.86,z),Vector3(1.95,0.052,0.038),Color("d2ee42"))
			var label:=Label3D.new()
			label.text="POLIZEI"
			label.position=Vector3(0,0.69,z+0.025*seite)
			label.rotation.y=PI if seite<0 else 0
			label.font_size=60
			label.pixel_size=0.0037
			_aufbau.add_child(label)


func _sitzteil(netz: ArrayMesh, ort: Vector3) -> MeshInstance3D:
	var teil := MeshInstance3D.new()
	teil.mesh = netz
	teil.position = ort
	teil.visibility_range_end = 54.0
	teil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aufbau.add_child(teil)
	return teil


func _besetze_kabine() -> void:
	var variante := absi(hash(lack))%4
	var paar := not polizei and modell in ["klein","limousine","kombi","city"] and variante==1 and name!=&"Taxi"
	for i in (2 if paar else 1):
		var person := _sitzteil(Kabine.netz(modell,(variante+2*i)%4,i==1),Kabine.kopfpunkt(modell,i==1)-Kabine.KOPF)
		person.name = "Fahrer" if i==0 else "Beifahrer"
		_besatzung.append(person)
		insassenleben.append(100.0)
	_am_lenkrad = _besatzung[0]
	_kabine_zeigen()


func _kabine_zeigen() -> void:
	var an := not am_strassenrand and not geparkt and not ist_ausgeschaltet() and (weg.gueltig() or polizei or name==&"Taxi" or fahrer_ausgefallen)
	if _am_lenkrad.visible != an:
		for person in _besatzung:
			person.visible = an


func insassenkopf(index: int) -> Vector3:
	return _besatzung[index].to_global(Kabine.KOPF)


func insasse_im_strahl(von: Vector3, bis: Vector3) -> Dictionary:
	if not _am_lenkrad or am_strassenrand or geparkt or ist_ausgeschaltet() or not _am_lenkrad.is_visible_in_tree():
		return {}
	var naechster := INF
	var sitz := -1
	for i in _besatzung.size():
		if insassenleben[i]<=0.0: continue
		var t := Kabine.schnitt(_besatzung[i],von,bis)
		if t<naechster:
			naechster = t
			sitz = i
	return {"index":sitz,"position":von.lerp(bis,naechster)} if sitz>=0 else {}


func insassentreffer(index: int, schaden: float) -> void:
	if index<0 or index>=insassenleben.size() or insassenleben[index]<=0.0 or schaden<=0.0: return
	var person := _besatzung[index]
	if not person.is_visible_in_tree() or am_strassenrand or geparkt or ist_ausgeschaltet(): return
	insassenleben[index] = maxf(0.0,insassenleben[index]-schaden)
	if person.has_meta("reaktion"):
		var alt := person.get_meta("reaktion") as Tween
		if alt and alt.is_valid(): alt.kill()
	var reaktion := person.create_tween()
	person.set_meta("reaktion",reaktion)
	reaktion.tween_property(person,"rotation:z",0.087,0.07)
	if insassenleben[index]>0.0:
		reaktion.tween_property(person,"rotation:z",0.0,0.39).set_trans(Tween.TRANS_SINE)
		if index==0: _stoerung_bis=Time.get_ticks_msec()*0.001+0.65
		return
	reaktion.tween_property(person,"rotation:z",-0.75,0.48).set_trans(Tween.TRANS_SINE)
	if index!=0: return
	fahrer_ausgefallen = true
	# Lieferwagen haben ihre eigene Routensteuerung. Auch diese muss enden,
	# ohne den Motor, den Lack oder die Fahrzeuglebenspunkte zu verändern.
	set_physics_process(false)
	_rolltempo = maxf(0.0,_geschwindigkeit.dot(_blick))
	_restzeit = _rolltempo/4.5
	_blinker = 2.0
	if polizei: _blinke()
	if _restzeit>0.0 and weg.gueltig():
		_ausrollen = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		_ausrollen.tween_method(_rolle_weiter,_restzeit,0.0,_restzeit)
		_ausrollen.tween_callback(_halte_an)
	else:
		_halte_an()


func _rolle_weiter(rest: float) -> void:
	var delta := _restzeit-rest
	_restzeit = rest
	if delta<=0.0 or _rolltempo<=0.0: return
	if ist_ausgeschaltet() or not weg.gueltig() or Verkehrsbremse.vor_spieler(self)<=0.0 or Verkehrsbremse.vor_auto(self)<=0.0:
		_halte_an()
		return
	var neu := maxf(_rolltempo-4.5*delta,0.0)
	weg.bewege((_rolltempo+neu)*delta*0.5)
	_rolltempo = neu
	if weg.blick!=Vector3.ZERO:
		_blick = _blick.lerp(weg.blick,minf(8.0*delta,1.0)).normalized()
		_rechts = Vector3(-_blick.z,0,_blick.x)
	_setze_transform(weg.ort+_rechts*_seitversatz+Vector3.UP*_bodenlage,-atan2(_blick.z,_blick.x))
	_geschwindigkeit = _blick*_rolltempo
	_bewege_teile(delta)


func _halte_an() -> void:
	_rolltempo = 0.0
	_geschwindigkeit = Vector3.ZERO
	weg.route = PackedVector3Array()
	_bewege_teile(1.0/60)


## Zweirad: ein Fahrer in Fahrhaltung auf dem Sitz (Kleidung nach der Instanz).
func _setze_fahrer() -> void:
	var f := Figur.neu((get_instance_id()+_ersatz) % 2)
	if f == null:
		return
	var p := Wagenmesh._profil(modell)
	var sitz: Dictionary = p.get("sitz", {"u": 0.6, "hoehe": 0.8})
	_aufbau.add_child(f)
	f.passe_an()
	f.einkleiden((get_instance_id()+_ersatz*137) % 100003)
	# Die Figur schaut nach -Z, das Fahrzeug nach +X.
	f.rotation.y = -PI / 2.0
	f.position = Vector3((0.5 - float(sitz["u"])) * float(p["laenge"]) - 0.05,
			float(sitz["hoehe"]) - 0.92, 0.0)
	f.fahrhaltung(modell if Figur.HALTUNG.has(modell) else "motorrad")
	if modell!="fahrrad":
		if modell=="motorrad": f.position.y -= 0.02
		f.rotation.z = 0.21 if modell=="roller" else (0.085 if modell=="tourer" else -0.10)
		Zweiradfahrer.setze_helm(f,_aufbau)
	for m: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = 140.0
	_fahrer = f
	if modell == "fahrrad" and _kurbel==null:
		_baue_kurbel()


## Tretkurbel: zwei Arme mit Pedalen um das Tretlager (vor dem Hinterrad, 30 cm hoch).
func _baue_kurbel() -> void:
	var hinten: Vector4 = Wagenmesh.radlagen(modell)[1]
	_tretlager = Vector3(hinten.x + 0.42, 0.30, 0.0)
	var netz := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [-1.0, 1.0]:
		# Arm nach oben (+Y) auf der linken Seite, nach unten rechts; Pedal quer am Ende.
		var richtung := 1.0 if s < 0.0 else -1.0
		var arm := BoxMesh.new()
		arm.size = Vector3(0.025, KURBEL, 0.012)
		st.append_from(arm, 0, Transform3D(Basis(), Vector3(0, richtung * KURBEL * 0.5, s * 0.075)))
		var pedal := BoxMesh.new()
		pedal.size = Vector3(0.09, 0.02, 0.08)
		st.append_from(pedal, 0, Transform3D(Basis(), Vector3(0, richtung * KURBEL, s * 0.12)))
	st.commit(netz)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.08, 0.08, 0.09)
	m.metallic = 0.6
	m.roughness = 0.4
	netz.surface_set_material(0, m)
	_kurbel = MeshInstance3D.new()
	_kurbel.mesh = netz
	_kurbel.position = _tretlager
	_kurbel.visibility_range_end = 80.0
	_aufbau.add_child(_kurbel)


## Fahrrad: Kurbel nach dem Tempo drehen und die Beine des Fahrers auf die Pedale stellen
## (nur nah an der Kamera; weiter weg genuegt die Kurbel).
func _tritt(delta: float, tempo: float) -> void:
	if _kurbel == null:
		return
	_kurbel_winkel = fmod(_kurbel_winkel + maxf(tempo, 0.0) / maxf(_rad_radius, 0.2)
			/ UEBERSETZUNG * delta, TAU)
	_kurbel.rotation.z = -_kurbel_winkel
	if _fahrer == null:
		return
	var kamera := get_viewport().get_camera_3d()
	if kamera == null or kamera.global_position.distance_to(_lage) > 60.0:
		return
	# Pedale im Aufbau: links oben bei Winkel 0, rechts gegenueber; vorwaerts ist +X.
	var links := _tretlager + Vector3(sin(_kurbel_winkel), cos(_kurbel_winkel), 0.0) * KURBEL \
			+ Vector3(0, 0.03, -0.12)
	var rechts := _tretlager - Vector3(sin(_kurbel_winkel), cos(_kurbel_winkel), 0.0) * KURBEL \
			+ Vector3(0, 0.03, 0.12)
	var g := _aufbau.global_transform
	_fahrer.tritt([g * links, g * rechts], (g.basis * Vector3.RIGHT).normalized(),
			(g.basis * Vector3.UP).normalized())


## Vier einzeln drehbare Raeder; die vorderen lenken. Sie haengen am Wagen, nicht am Aufbau,
## damit sie beim Nicken auf der Strasse bleiben.
func _baue_raeder() -> void:
	var lagen := Wagenmesh.radlagen(modell)
	_lagen = lagen
	for k in lagen.size():
		var l: Vector4 = lagen[k]
		var rad := MeshInstance3D.new()
		var nr := k if _einspurig else k / 2
		rad.mesh = Wagenmesh.rad_netz(modell, nr, k % 2 == 0 and not _einspurig)
		rad.position = Vector3(l.x, l.y, l.z) * karosserie
		rad.visibility_range_end = 160.0
		_traeger.add_child(rad)
		_raeder.append(rad)
		_vorne.append(l.x > 0.0)
		var bremse := MeshInstance3D.new()
		bremse.mesh = Wagenmesh.bremse_netz(modell, nr, k % 2 == 0 and not _einspurig)
		bremse.position = rad.position
		bremse.visibility_range_end = 60.0
		bremse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_traeger.add_child(bremse)
		_bremsen.append(bremse)
		_rad_radius = l.w
	if lagen.size() >= 4:
		_radstand = absf((lagen[0] as Vector4).x - (lagen[2] as Vector4).x)


## Raeder drehen und lenken, Aufbau nicken und neigen, Lampen schalten.
func _bewege_teile(delta: float, raeder_sichtbar := true) -> void:
	if _am_lenkrad!=null:
		_kabine_zeigen()
	var tempo := _geschwindigkeit.dot(_blick)
	_drehung = fmod(_drehung + tempo / maxf(_rad_radius, 0.2) * delta, TAU)
	if raeder_sichtbar:
		var lenk_soll := 0.0
		if absf(tempo) > 0.5:
			lenk_soll = clampf(atan(_gierrate * _radstand / tempo), -0.6, 0.6)
		_lenkwinkel = lerpf(_lenkwinkel, lenk_soll, minf(6.0 * delta, 1.0))
		_pose_offen = true
	var a := (tempo - _tempo_vorher) / maxf(delta, 0.001)
	_tempo_vorher = tempo
	if raeder_sichtbar:
		_tritt(delta, tempo)
	_beschl = lerpf(_beschl, clampf(a, -9.0, 6.0), minf(4.0 * delta, 1.0))
	if raeder_sichtbar:
		_federung(delta, clampf(a, -10.0, 7.0), tempo)
	var bremst := 1.0 if (_beschl < -0.8 or (absf(tempo) < 0.3 and _bremse < 0.95)) else 0.0
	var stand := Vector3(bremst, _blinker, 1.0 if Wetter.nachtwert > 0.3 else 0.0)
	if stand != _licht_stand:
		_licht_stand = stand
		_netz.set_instance_shader_parameter("bremse", bremst)
		_netz.set_instance_shader_parameter("blinker", _blinker)
		_netz.set_instance_shader_parameter("licht",stand.z)


## Aufbau auf Federn: Ziele aus Bremsen/Beschleunigen (Nicken), Kurve (Wanken) und Boden
## unter den Raedern (Heben, Nicken, Wanken); eine unterdaempfte Feder laeuft hin und schwingt
## nach (nach einer Vollbremsung nickt der Wagen zurueck).
func _federung(delta: float, a: float, tempo: float) -> void:
	_boden_in -= delta
	if _boden_in <= 0.0:
		_boden_in = 0.1
		_taste_boden()
	var vl := _rad_hub[0]
	var vr := _rad_hub[1]
	var hl := _rad_hub[2]
	var hr := _rad_hub[3]
	if _einspurig:
		vr = vl
		hl = _rad_hub[1]
		hr = hl
		# Schraeglage in die Kurve: tan(Neigung) = v * Gierrate / g (links positiv -> nach links).
		var soll := -atan(tempo * _gierrate / 9.81)
		_schraeglage = lerpf(_schraeglage, clampf(soll, -0.7, 0.7), minf(3.0 * delta, 1.0))
		_schraeg.rotation.x = _schraeglage
	var spur := 1.5
	var ziel := Vector3(
		(vl + vr + hl + hr) * 0.25,
		clampf(a * 0.0055, -0.045, 0.03) + ((vl + vr) - (hl + hr)) * 0.5 / maxf(_radstand, 1.0),
		# Rechts hoeher (Rad auf dem Bordstein) kippt den Aufbau nach links (-Drehung um X).
		0.0 if _einspurig else clampf(tempo * _gierrate * 0.0065, -0.05, 0.05)
				- ((vr + hr) - (vl + hl)) * 0.5 / spur)
	var w0 := TAU * FEDER_HZ
	# Bei Kameraspruengen kann noch Zeit aus einem Fernschritt anstehen.
	var schritte := maxi(1,ceili(delta * 30.0))
	var dt := delta / schritte
	for schritt in schritte:
		var beschl := (ziel - _feder) * w0 * w0 - _feder_v * 2.0 * FEDER_D * w0
		_feder_v += beschl * dt
		_feder += _feder_v * dt
	_feder.x = clampf(_feder.x, -FEDERWEG, FEDERWEG)
	if _einspurig:
		# Die Tretbewegung liest den Aufbau im Physiktakt.
		_aufbau.rotation = Vector3(_feder.z, 0.0, _feder.y)
		_aufbau.position.y = _feder.x


# Die Feder integriert jeden Physikschritt. Nur die letzte Pose geht an den Renderer.
func _process(_delta: float) -> void:
	if not _pose_offen:
		return
	_pose_offen = false
	# Optischer Aufbau der Autos, erst nach dem letzten Federschritt je Bild.
	if not _einspurig:
		_aufbau.rotation = Vector3(_feder.z, 0.0, _feder.y)
		_aufbau.position.y = _feder.x
	# Einmal je Achse drehen und pro Rad genau eine vollständige Pose schreiben.
	var hinten := Basis(Vector3.BACK,-_drehung)
	var lenkung := Basis(Vector3.UP,_lenkwinkel)
	var vorne := lenkung*hinten
	for k in mini(_raeder.size(), _lagen.size()):
		var l: Vector4 = _lagen[k]
		var ort := Vector3(l.x,l.y,l.z)*karosserie
		ort.y += _rad_hub[k]
		var achse := vorne if _vorne[k] else hinten
		if loch[k]:
			achse = achse*Basis.from_scale(_raeder[k].scale)
		_raeder[k].transform = Transform3D(achse,ort)
		_bremsen[k].transform = Transform3D(lenkung if _vorne[k] else Basis.IDENTITY,ort)


## Boden unter den vier Raedern (nur nah an der Kamera): wie weit jedes Rad gegenueber der
## Fahrbahnhoehe der Route ein- oder ausfedert (Bordstein, Buckel, Schlagloch).
func _taste_boden() -> void:
	var kamera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if kamera == null or kamera.global_position.distance_to(_lage) > 70.0:
		for k in 4:
			_rad_hub[k] = lerpf(_rad_hub[k], 0.0, 0.5)
		_bodenziel = 0.0
		return
	var raum := get_world_3d().direct_space_state
	var tiefen: Array[float] = []
	for k in mini(4, _lagen.size()):
		var l: Vector4 = _lagen[k]
		var p := global_transform * Vector3(l.x, 0.0, l.z)
		_radfrage.from = p + Vector3.UP * 0.6
		_radfrage.to = p - Vector3.UP * 0.6
		var treffer := raum.intersect_ray(_radfrage)
		var hub := 0.0
		if not treffer.is_empty():
			hub = (treffer["position"] as Vector3).y - p.y
			tiefen.append(hub)
			hub = clampf(hub, -FEDERWEG, FEDERWEG)
		_rad_hub[k] = lerpf(_rad_hub[k], hub, 0.6)
	# Mittlere Werte: Ein einzelnes Rad auf dem Bordstein hebt nicht den ganzen Wagen.
	if tiefen.size() == _lagen.size() and not tiefen.is_empty():
		tiefen.sort()
		var n := tiefen.size()
		_bodenziel = clampf(_bodenlage + (tiefen[(n - 1) / 2] + tiefen[n / 2]) * 0.5, -BODENAUSGLEICH, BODENAUSGLEICH)


## Blinker: vor einer Abbiegung auf der Route, beim Ausscheren zum Ueberholen (links), beim
## Wiedereinordnen und beim Rechts-ran-Fahren fuer die Rettungsgasse (rechts).
func _waehle_blinker() -> void:
	if ist_ausgeschaltet():
		_blinker = 2.0   # Warnblinker
		return
	if _gasse > 0.0:
		_blinker = 1.0
		return
	if _ueberholt != null:
		_blinker = -1.0 if absf(_seitversatz) < 1.0 else 0.0
		return
	_blinker = 0.0
	var r := weg.route
	if r.size() < 3:
		return
	var i := weg.index
	var strecke := 0.0
	var vorher := _lage
	for k in 6:
		var j := i + k * weg.richtung
		if weg.rund:
			j = posmod(j, r.size())
		if j < 0 or j >= r.size():
			return
		strecke += Vector2(r[j].x - vorher.x, r[j].z - vorher.z).length()
		vorher = r[j]
		if strecke > 35.0:
			return
		var j2 := j + weg.richtung
		if weg.rund:
			j2 = posmod(j2, r.size())
		if j2 < 0 or j2 >= r.size():
			return
		var d := Vector3(r[j2].x - r[j].x, 0, r[j2].z - r[j].z)
		if d.length_squared() < 0.01:
			continue
		var winkel := _blick.signed_angle_to(d.normalized(), Vector3.UP)
		if absf(winkel) > 0.6:
			# Positiver Winkel um +Y: nach links (Richtung -Z, rechts ist +Z).
			_blinker = -1.0 if winkel > 0.0 else 1.0
			return


## Dachbalken: zwei flache Leuchten links und rechts, darueber ein Punktlicht, das
## im selben Takt blau und rot blitzt und die Strasse anstrahlt.
func _baue_blaulicht() -> void:
	_blaulicht = OmniLight3D.new()
	for i in 2:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.35, 0.12, 0.3)
		m.mesh = b
		m.position = Vector3(-0.6, 1.6, -0.45 if i == 0 else 0.45)
		m.material_override = StandardMaterial3D.new()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_leuchten.append(m)
	_blaulicht.position = Vector3(-0.6, 2.0, 0)
	_blaulicht.omni_range = 22.0
	_blaulicht.light_energy = 0.0
	_blaulicht.shadow_enabled = false
	add_child(_blaulicht)
	_sirene = Ton.schleife(self, "SFX_Sirene", 2.0)


func blaulicht_an() -> bool:
	return polizei and not fahrer_ausgefallen and not geparkt and (weg.gueltig() or gesperrt) and not ist_ausgeschaltet()


## Ein Schuss in der Naehe: normale Fahrer geben Gas und machen sich davon.
func hoere_schuss(ort: Vector3) -> void:
	if polizei or geparkt or ist_ausgeschaltet():
		return
	if _lage.distance_to(ort) < 40.0:
		_flucht_bis = Time.get_ticks_msec() / 1000.0 + 7.0


static var _blau: Array = []
static var _kam_ort := Vector3.ZERO
static var _kam_schritt := -1
var _fern_zeit := 0.0
var _fern_takt := -1
var _fern_schritte := 1


func _kameraabstand_quadrat() -> float:
	if _fern_takt < 0:
		_fern_takt = int(get_instance_id() % 60)
	if Engine.get_physics_frames() != _kam_schritt:
		_kam_schritt = Engine.get_physics_frames()
		var kam := get_viewport().get_camera_3d()
		if kam != null:
			_kam_ort = kam.global_position
	return _lage.distance_squared_to(_kam_ort)
static var _blau_schritt := -1


## Rettungsgasse: naht eine Streife mit Blaulicht von hinten, faehrt der Wagen rechts ran.
func _pruefe_gasse() -> void:
	_gasse = 0.0
	if polizei:
		return
	# Die Streifen mit Blaulicht sucht nur der erste Wagen eines Physikschritts; meist keine.
	if Engine.get_physics_frames() != _blau_schritt:
		_blau_schritt = Engine.get_physics_frames()
		_blau.clear()
		for w: Verkehrsauto in get_tree().get_nodes_in_group("streifenwagen"):
			if w.polizei and w.blaulicht_an():
				_blau.append(w)
	for eintrag in _blau:
		if not is_instance_valid(eintrag) or eintrag==self: continue
		var s := eintrag as Verkehrsauto
		var hinter := _lage - s.position_jetzt()
		if hinter.length() < 45.0 and hinter.dot(_blick) > 0.0 and s.vorwaerts().dot(_blick) > 0.3:
			_gasse = 1.0
			return


## Steht der Spieler im Weg, wird nach gut zwei Sekunden gehupt.
func _pruefe_hupe(delta_s: float, spielerbremse: float) -> void:
	if polizei or spielerbremse > 0.3:
		_blockiert_spieler = 0.0
		return
	_blockiert_spieler += delta_s
	var jetzt := Time.get_ticks_msec() / 1000.0
	if _blockiert_spieler > 2.2 and jetzt - _gehupt > 6.0:
		_gehupt = jetzt
		var schwer := modell in ["bus","stadtbus","lkw"]
		preload("res://scripts/klaenge.gd").spiele(get_tree(),"Hupe_Gross" if schwer else "Hupe",_lage+Vector3.UP,1.0,16.0,260.0,0.04,3)


func _blinke() -> void:
	var an := blaulicht_an()
	if _sirene != null and an != _sirene.playing:
		if an:
			_sirene.play()
		else:
			_sirene.stop()
	var links := fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.25
	var phase := (1 if links else 2) if an else 0
	if phase == _blaulicht_phase: return
	_blaulicht_phase = phase
	if not an:
		_blaulicht.light_energy = 0.0
		for m in _leuchten:
			(m.material_override as StandardMaterial3D).emission_enabled = false
		return
	var farben := [Color(0.1, 0.25, 1.0), Color(1.0, 0.1, 0.05)]
	for i in 2:
		var mat := _leuchten[i].material_override as StandardMaterial3D
		var heller := (i == 0) == links
		var f: Color = farben[i]
		mat.albedo_color = f
		mat.emission_enabled = true
		mat.emission = f * (2.0 if heller else 0.15)
	_blaulicht.light_color = farben[0] if links else farben[1]
	_blaulicht.light_energy = 3.0


## Streifenwagen: dem Weg folgen und am letzten Punkt halten.
func folge_weg(punkte: PackedVector3Array, tempo_kmh: float) -> void:
	if fahrer_ausgefallen: return
	_kurve_index = -1
	weg.route = punkte
	weg.index = 0
	weg.richtung = 1
	weg.rund = false
	weg.halten = true
	weg.am_ende = false
	tempo_ms = tempo_kmh / 3.6
	breiten = PackedFloat32Array()
	spurversatz = PackedFloat32Array()
	spurrand = PackedFloat32Array()
	spurversatz_gegen = PackedFloat32Array()
	spurrand_gegen = PackedFloat32Array()
	geparkt = false
	visible = true


## Weit weg stellen und aus dem Spiel nehmen; die Polizei holt den Wagen wieder.
func parke() -> void:
	# Die Leitstelle besetzt den nächsten Einsatz mit einem frischen Wagen.
	if has_meta("glasbruch"):
		remove_meta("glasbruch")
		_netz.set_instance_shader_parameter("glasbruch",0)
	if _ausrollen and _ausrollen.is_valid(): _ausrollen.kill()
	if fahrer_ausgefallen:
		fahrer_ausgefallen = false
		set_physics_process(true)
	for i in _besatzung.size():
		var person := _besatzung[i]
		if person.has_meta("reaktion"):
			var reaktion := person.get_meta("reaktion") as Tween
			if reaktion and reaktion.is_valid(): reaktion.kill()
			person.remove_meta("reaktion")
		insassenleben[i] = 100.0
		person.rotation = Vector3.ZERO
	weg.route = PackedVector3Array()
	geparkt = true
	gesperrt = false
	_geschwindigkeit = Vector3.ZERO
	visible = false
	_setze_position(Vector3(0, -4000, 0))


func setze_sperre(an: bool) -> void:
	gesperrt = an


func am_ziel() -> bool:
	return weg.am_ende or not weg.gueltig()


func ist_geparkt() -> bool:
	return geparkt


## Ort auf der Mitte der Route (ohne den Spurversatz).
func route_ort() -> Vector3:
	return weg.ort


func weg_index() -> int:
	return weg.index


func vorwaerts() -> Vector3:
	return _blick


## Strassenklasse an der aktuellen Stelle der Route.
func klasse_jetzt() -> int:
	if weg.index < klassen.size():
		return klassen[weg.index]
	return klasse


## Rechte Seite in der Ebene, fuer Rechts-vor-Links.
func rechts2() -> Vector2:
	return Vector2(_rechts.x, _rechts.z)


func ueberholt_gerade() -> bool:
	return _ueberholt != null


## Steht ein Hindernis laenger als zwei Sekunden vor dem Wagen, die Gegenspur ist frei und
## keine rote Ampel in Sicht, schert er aus, faehrt vorbei und ordnet sich wieder ein.
func _pruefe_ueberholen() -> void:
	var jetzt := Time.get_ticks_msec() / 1000.0
	if _ueberholt != null:
		if not is_instance_valid(_ueberholt):
			_ueberholt = null
			return
		var p: Vector3 = _ueberholt.position_jetzt() if _ueberholt is Verkehrsauto \
				else _ueberholt.global_position
		if (p - _lage).dot(_blick) < -6.0 or jetzt > _ueberhol_bis \
				or Verkehrsbremse.gegenverkehr(self, 30.0):
			_ueberholt = null
		return
	var hindernis := Verkehrsbremse.hindernis_voraus(self)
	if hindernis == null or hindernis is Auto:
		_blockiert = 0.0
		return
	_blockiert += 0.12
	var breite := breiten[weg.index] if weg.index < breiten.size() else 6.0
	if _blockiert > 2.0 and breite >= 5.5 and not Verkehrsbremse.gegenverkehr(self, 45.0) \
			and (polizei or not Verkehrsbremse.ampel_haelt_voraus(self, 45.0)):
		_ueberholt = hindernis
		_ueberhol_bis = jetzt + 9.0
		_blockiert = 0.0
		ueberholungen += 1


# Der Kurvenverlauf haengt nur vom naechsten Knoten und der Fahrtrichtung ab.
# Die Routenpunkte bleiben bis zum Wechsel der Route unveraendert.
var _kurve_index := -1
var _kurve_richtung := 0
var _kurve := 1.0


func _berechne_bremse() -> float:
	_pruefe_ueberholen()
	var voraus := Verkehrsbremse.vor_auto(self, _ueberholt)
	# Wer so steht, fährt danach sechs Sekunden lang auch durch die enge Lücke.
	if voraus < 0.05 and _geschwindigkeit.length() < 0.3:
		eng_zeit += 0.12
		if eng_zeit > Verkehrsbremse.ENGE_S:
			eng_zeit = Verkehrsbremse.ENGE_S + 6.0
	else:
		eng_zeit = maxf(0.0, eng_zeit - 0.12)
	if not Verkehrsbremse.laeufer.is_empty(): voraus = minf(voraus, Verkehrsbremse.vor_laeufern(self))
	# Dieselbe Spielerposition gilt bis zur Bewegung in diesem Physikschritt.
	var spielerbremse := Verkehrsbremse.vor_spieler(self)
	_bremse_objekt = minf(voraus, spielerbremse if _ueberholt == null else Verkehrsbremse.vor_spieler(self, _ueberholt))
	# Mit Blaulicht gelten weder Rot noch Vorfahrt.
	var ampel := minf(1.0 if polizei else Verkehrsbremse.vor_ampel(self), Bahnuebergang.bremse(self))
	var kreuzung := 1.0 if polizei else Verkehrsbremse.vor_kreuzung(self)
	# Ungleiche Geduld, damit nicht beide zugleich anfahren.
	if kreuzung < 0.1 and _geschwindigkeit.length() < 0.3:
		geduld += 0.12 * (0.75 + 0.5 * float(get_instance_id() % 97) / 97.0)
		if geduld > Verkehrsbremse.GEDULD_S:
			geduld = Verkehrsbremse.GEDULD_S + 4.0   # so lange zum Räumen
	else:
		geduld = maxf(0.0, geduld - 0.12)
	if weg.index != _kurve_index or weg.richtung != _kurve_richtung:
		_kurve_index = weg.index
		_kurve_richtung = weg.richtung
		_kurve = Verkehrsbremse.in_kurve(weg)
	_verkehrslimit = minf(minf(voraus, ampel), minf(kreuzung, _kurve))
	_pruefe_gasse()
	_pruefe_hupe(0.12, spielerbremse)
	# Auf der Landstraße bremst b17_verkehr.gd weich ab, statt auf ein Drittel zu fallen.
	if _gasse > 0.0 and tempo_ms < 18.0:
		_verkehrslimit = minf(_verkehrslimit, 0.3)
	_waehle_blinker()
	return spielerbremse


## Stellt den Wagen an einen Ort und dreht ihn in eine Richtung.
func setze_lage(ort: Vector3, blick: Vector3) -> void:
	if fahrer_ausgefallen: return
	weg.ort = ort
	var b := Vector3(blick.x, 0, blick.z)
	if b.length_squared() > 0.0001:
		_blick = b.normalized()
	_rechts = Vector3(-_blick.z, 0.0, _blick.x)
	_setze_transform(ort, -atan2(_blick.z, _blick.x))
	geparkt = false
	visible = true


## Bei einem AnimatableBody3D mit sync_to_physics liest global_position nach dem
## Setzen noch bis zum naechsten Physikbild den alten Wert. Wer die Position
## gleich nach dem Setzen braucht (die Polizei), fragt deshalb hier.
func position_jetzt() -> Vector3:
	return _lage


## Bei einem AnimatableBody3D mit sync_to_physics gilt: die GANZE Transformation auf
## einmal setzen. Wer erst die Position und danach rotation setzt (oder umgekehrt),
## verliert das zuerst Gesetzte, der Koerper bewegt sich dann gar nicht.
func _setze_position(ort: Vector3) -> void:
	_setze_transform(ort, _gier)


func _setze_transform(ort: Vector3, gier: float) -> void:
	var ziel := Transform3D(Basis(Vector3.UP, gier), ort)
	# Sowohl der letzte Auftrag als auch der Physikkörper müssen schon passen.
	if _eingetragen and ort == _lage and gier == _gier and global_transform == ziel:
		return
	_lage = ort
	_merke_zelle(ort)
	_gier = gier
	global_transform = ziel


func _merke_zelle(ort: Vector3) -> void:
	var neu := Vector2i(floori(ort.x / ZELLGROESSE), floori(ort.z / ZELLGROESSE))
	if (_eingetragen and neu == _zelle) or not is_inside_tree():
		return
	_verlasse_zelle()
	_zelle = neu
	if not _umfeld.has(neu):
		_umfeld[neu] = []
	_umfeld[neu].append(self)
	_eingetragen = true


func _verlasse_zelle() -> void:
	if _eingetragen:
		_umfeld[_zelle].erase(self)
		if _umfeld[_zelle].is_empty():
			_umfeld.erase(_zelle)
		_eingetragen = false


func _exit_tree() -> void:
	_verlasse_zelle()
	_blau.erase(self)
	if fokus==self: fokus=null
	for k in kreuzungen:
		if kreuzung_autos.has(k):
			var teilnehmer: Array = kreuzung_autos[k]
			while teilnehmer.has(self):
				teilnehmer.erase(self)


## Alle Einzugsbereiche der eigenen Route, die diese Zelle berühren.
func kreuzungen_am(ort: Vector2) -> Array:
	return _kreuzungsfelder.get(Vector2i((ort / ZELLGROESSE).floor()), [])


static func umgebung(ort: Vector3, radius: float) -> Array:
	var lo := Vector2i(floori((ort.x-radius)/ZELLGROESSE), floori((ort.z-radius)/ZELLGROESSE))
	var hi := Vector2i(floori((ort.x+radius)/ZELLGROESSE), floori((ort.z+radius)/ZELLGROESSE))
	# Die Überholprüfung hängt den Spieler an. Auch bei nur einer Zelle
	# muss die Ergebnisliste ihr gehören.
	if lo == hi:
		return _umfeld[lo].duplicate() if _umfeld.has(lo) else []
	var wagen: Array = []
	for z in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var zelle := Vector2i(x,z)
			if _umfeld.has(zelle):
				wagen.append_array(_umfeld[zelle])
	return wagen


## Drehung um Y; das Netz schaut nach +X, die Drehung bringt +X auf die Blickrichtung.
func gier() -> float:
	return _gier


func geschwindigkeit_ms() -> Vector3:
	return _geschwindigkeit


func ist_ausgeschaltet() -> bool:
	return gestuerzt or leben <= 0.0


func lebensanteil() -> float:
	return clampf(leben / 100.0, 0.0, 1.0)


func setze_leben(neu: float) -> void:
	leben = neu


func setze_lack(farbe: Color) -> void:
	lack = farbe
	_netz.mesh = Wagenmesh.netz(lack, false, modell, false)


## Ein Paintball beult nicht, aber er nimmt Sicht und Lack: zehn Treffer setzen
## einen Wagen ausser Gefecht. Sonst liesse sich eine Verfolgung nur durch Rammen
## beenden.
func erhalte_farbe(_farbe: Color, richtung: Vector3) -> void:
	verletze(11.0, richtung, Schaden.Art.BESCHUSS)
	if polizei:
		Schaden.melde(get_tree(), Schaden.Tat.POLIZEI_BESCHOSSEN)
		return
	_stoerung_bis = Time.get_ticks_msec() / 1000.0 + 1.4


func verletze(schaden: float, _richtung: Vector3, art: Schaden.Art) -> void:
	if ist_ausgeschaltet():
		return
	if art==Schaden.Art.ANPRALL: preload("res://scripts/klaenge.gd").anprall(get_tree(),_lage,schaden)
	if art==Schaden.Art.ANPRALL and schaden>=3:
		Technik.delle(_netz,_richtung,clampf(schaden*0.008,0.04,0.55))
	leben -= schaden
	if _einspurig:
		if leben<=0:
			leben = 0.0
			_stuerze(_richtung.normalized()*1.25)
		return
	if leben>0 and leben<=55:
		Einschuss.rauch(self,Vector3.RIGHT)
	if leben > 0.0:
		return
	# Stehenbleiben und russig werden: die Route endet hier, der Wagen bleibt als
	# Hindernis stehen, wo er getroffen wurde.
	leben = 0.0
	weg.route = PackedVector3Array()
	_geschwindigkeit = Vector3.ZERO
	if art!=Schaden.Art.SPRENGUNG and motorzustand>0 and schaden<85:
		if not has_node("Qualm"): Einschuss.rauch(self,Vector3.RIGHT)
		return
	preload("res://scripts/wrack.gd").aktualisiere(self,_netz,Vector3.RIGHT,leben)
	print("LALABERG_AUTO ausgeschaltet art=%d bei %s" % [art, global_position])


func _physics_process(delta_ein: float) -> void:
	if gestuerzt:
		_ersatz_fuer_zweirad(delta_ein)
		return
	_luft(delta_ein)
	if polizei:
		_blinke()
	if geparkt:
		return
	# Nahe Wagen reagieren in jedem Physikschritt. Hinter der Sichtweite der
	# Räder folgt der Verkehr derselben Route mit gebündelter, realer Schrittzeit.
	# Den Abstand nur beim faelligen Streckenschritt neu ermitteln.
	# Alle Fahrzeuge behalten die gesamte seitdem verstrichene Zeit.
	_fern_zeit += delta_ein
	if not polizei and _fern_schritte > 1 and (Engine.get_physics_frames()+_fern_takt)%_fern_schritte != 0:
		return
	var distanz := _kameraabstand_quadrat()
	_fern_schritte = 1
	if not polizei:
		if distanz > 520.0*520.0:
			_fern_schritte = 20
		elif distanz > 270.0*270.0:
			_fern_schritte = 10
		elif distanz > 165.0*165.0:
			_fern_schritte = 6
		elif distanz > 80.0*80.0:
			_fern_schritte = 3
		elif distanz > 40.0*40.0:
			_fern_schritte = 2
	var delta := _fern_zeit
	_fern_zeit = 0.0
	# Ohne Route (ausgeschaltet oder geparkt) bleibt der Wagen stehen, wo er ist.
	if ist_ausgeschaltet() or not weg.gueltig():
		_geschwindigkeit = Vector3.ZERO
		if ist_ausgeschaltet() and _blinker != 2.0:
			_blinker = 2.0
			_bewege_teile(delta, distanz < 165.0*165.0)
		return
	# Nach einem Treffer kurz fast stehen bleiben, dann wieder auf Tempo; sonst
	# waere ein Treffer nur eine Farbe, kein Ereignis.
	var soll := 0.1 if Time.get_ticks_msec() / 1000.0 < _stoerung_bis else 1.0
	# Busse nehmen vor engen Kurven Tempo heraus, Räder verlieren bergauf Fahrt.
	if modell in ["bus","stadtbus","lkw","fahrrad"] and weg.index>=0 and weg.index<weg.route.size():
		var voraus := weg.route[weg.index]-weg.ort
		if modell=="fahrrad":
			soll *= clampf(1.0-3.8*voraus.normalized().y,0.56,1.16)
		elif voraus.length_squared()<100.0:
			var danach := weg.index+weg.richtung
			if danach>=0 and danach<weg.route.size():
				var ausfahrt := (weg.route[danach]-weg.route[weg.index]).normalized()
				soll *= lerpf(0.53,1.0,smoothstep(0.32,0.96,_blick.dot(ausfahrt)))
	_faktor = move_toward(_faktor, soll, 3.0 * delta)
	_bremse_in -= delta
	var sicher := -1.0
	if _bremse_in <= 0.0:
		_bremse_in = 0.12
		sicher = _berechne_bremse()
	var flucht := 1.5 if Time.get_ticks_msec() / 1000.0 < _flucht_bis else 1.0
	var frei := tempo_ms * _rollfaktor * (0.18+0.0082*motorzustand) * (0.45+0.0055*leben) * _faktor * flucht * (1.25 if _ueberholt != null else 1.0)
	# Zu Fuß braucht die Bremsrampe das gerade berechnete freie Tempo.
	# In jedem Zwischentakt bleibt die unmittelbare Sicherheitsprüfung aktiv.
	if sicher < 0.0 or (not polizei and is_instance_valid(fokus) and fokus is Spieler):
		sicher = Verkehrsbremse.vor_spieler(self, null, frei, delta)
	_bremse = minf(_verkehrslimit,sicher)
	if sicher<=0.0:
		_geschwindigkeit=Vector3.ZERO
		_bewege_teile(delta,distanz<165.0*165.0)
		return
	var vorher := _lage
	weg.bewege(frei * _bremse * delta)
	if weg.blick != Vector3.ZERO:
		_blick = _blick.lerp(weg.blick, minf(8.0 * delta, 1.0)).normalized()
	var rechts_soll := Vector3(-_blick.z, 0.0, _blick.x)
	_rechts = _rechts.lerp(rechts_soll, minf(6.0 * delta, 1.0)).normalized()
	var breite := 6.0
	if weg.index < breiten.size():
		breite = breiten[weg.index]
	# Rechtsverkehr: eine Spur rechts von der Strassenmitte (bei zwei Spuren ein
	# Viertel der Breite). Vor einem Hindernis weicht der Wagen zusaetzlich nach
	# rechts aus, nie ueber den Fahrbahnrand hinaus.
	var spur := breite * 0.25
	var rand := maxf(0.0, breite * 0.5 - HALBE_WAGENBREITE)
	if weg.index < spurversatz.size():
		var vor := weg.richtung > 0
		spur = (spurversatz if vor else spurversatz_gegen)[weg.index]
		rand = maxf(spur, (spurrand if vor else spurrand_gegen)[weg.index])
	rand = maxf(0.0,rand-mehrbreite)
	var ziel := minf(spur + (MAX_SEITVERSATZ if _bremse_objekt < 0.9 else 0.0), rand)
	if modell == "fahrrad":
		ziel = maxf(rand - 0.4, spur)   # Radfahrer am rechten Rand
	if _ueberholt != null:
		ziel = -minf(spur, rand)   # auf die Gegenspur
	elif _gasse > 0.0:
		ziel = rand   # ganz nach rechts, Platz fuer die Streife
	# Neben einem stehenden Lieferwagen nicht zusätzlich nach rechts ausweichen.
	ziel = minf(ziel,freier_rand)
	var reaktion := 3.2 if freier_rand<INF else (1.6 if _ueberholt!=null else 0.7)
	_seitversatz = lerpf(_seitversatz,ziel,minf(reaktion*delta,1.0))
	# Das Netz schaut nach +X; Drehung um Y bringt +X auf die Blickrichtung.
	var gier_vorher := _gier
	_bodenlage = lerpf(_bodenlage, _bodenziel, minf(14.0 * delta, 1.0))
	_setze_transform(weg.ort + _rechts * _seitversatz + Vector3(0, _bodenlage, 0), -atan2(_blick.z, _blick.x))
	_geschwindigkeit = (_lage - vorher) / delta
	_gierrate = lerpf(_gierrate, wrapf(_gier - gier_vorher, -PI, PI) / delta, minf(5.0 * delta, 1.0))
	_bewege_teile(delta, distanz < 165.0*165.0)


const Zweiradtreffer := preload("res://scripts/zweiradtreffer.gd")
var gestuerzt := false
var fahrerleben := 100.0
var _sturz: Zweiradtreffer.Sturz
var _neubesetzung := 0.0
var _rueckweg := PackedVector3Array()
var _ersatz := 0
var _stosswagen: Auto


func fahrertreffer(schaden: float, richtung: Vector3) -> bool:
	if not _einspurig or gestuerzt or geparkt or am_strassenrand or _fahrer==null or schaden<=0.0:
		return false
	fahrerleben = maxf(0.0,fahrerleben-schaden)
	if fahrerleben>0.0:
		_stoerung_bis = Time.get_ticks_msec()*0.001+0.72
		_feder_v.y -= 0.62
	else:
		_stuerze(richtung.slide(Vector3.UP).normalized()*0.95)
	return true


func _radkontakt(wagen: Auto, v: Vector3) -> bool:
	if not _einspurig or geparkt or am_strassenrand or ist_ausgeschaltet() or v.length_squared()<9.0: return false
	var halb := wagen.halbe_huelle
	var schritt := wagen.global_basis.inverse()*v*get_physics_process_delta_time()
	# Beide Räder und die Mitte einzeln prüfen. Eine lange Querachse
	# darf nicht als ganze rechteckige Fläche um die Ecke treffen.
	for i in [-1,0,1]:
		var punkt := global_position
		var radius := 0.31
		if i>=0:
			punkt = _raeder[i].global_position
			radius = _lagen[i].w
		var ort := wagen.to_local(punkt)-Vector3.UP*halb.y
		if i>=0: ort.y -= radius
		if Spieler.stosskontakt(ort,halb,schritt,radius,1.55 if i<0 else radius*2.0):
			return true
	return false


func radsturz(wagen: Auto) -> void:
	var v := (wagen.linear_velocity-_geschwindigkeit).slide(Vector3.UP)
	if not _radkontakt(wagen,v): return
	_stosswagen = wagen
	add_collision_exception_with(wagen)
	var tempo := v.length()
	var wurf := Spieler.wurftempo(tempo)
	var seite := wagen.global_basis.x*(1.0 if wagen.to_local(global_position).x>=0.0 else -1.0)
	fahrerleben = maxf(0.0,fahrerleben-tempo*tempo*0.40)
	leben = maxf(0.0,leben-tempo*tempo*0.24)
	_stuerze(v.normalized()*wurf.x+Vector3.UP*wurf.y+seite*minf(tempo*0.22,3.8))
	Schaden.melde(get_tree(),Schaden.Tat.PASSANT_ANGEFAHREN)


func _stuerze(stoss: Vector3) -> void:
	if gestuerzt: return
	gestuerzt = true
	fahrer_ausgefallen = true
	_rueckweg = weg.route
	weg.route = PackedVector3Array()
	_neubesetzung = 14.0
	var v := _geschwindigkeit.slide(Vector3.UP)+stoss
	_geschwindigkeit = Vector3.ZERO
	set_deferred("collision_layer",0)
	set_deferred("collision_mask",0)
	var seite := 1.0 if stoss.dot(_rechts)>=0.0 else -1.0
	if _fahrer!=null:
		_sturz = Zweiradtreffer.Sturz.new()
		var schwung := v.limit_length(22.0)+_rechts*seite*1.05
		_sturz.beginne(self,_fahrer,schwung,_stosswagen)
		_fahrer = null
	var gleiten := v.slide(Vector3.UP).limit_length(10.0)
	var ziel := global_position+gleiten*gleiten.length()/17.0-_rechts*seite*0.38
	var q := PhysicsRayQueryParameters3D.create(global_position+Vector3.UP*0.38,ziel+Vector3.UP*0.38,17,[get_rid()])
	if is_instance_valid(_stosswagen): q.exclude = [get_rid(),_stosswagen.get_rid()]
	var raum := get_world_3d().direct_space_state
	var wand := raum.intersect_ray(q)
	if not wand.is_empty(): ziel = global_position.lerp(wand.position,0.72)
	q.from = ziel+Vector3.UP*0.8
	q.to = ziel-Vector3.UP*2.0
	var boden := raum.intersect_ray(q)
	if not boden.is_empty(): ziel.y=boden.position.y
	var kippen := create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	kippen.tween_property(_schraeg,"rotation:x",-seite*1.48,0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	kippen.tween_property(_schraeg,"position",to_local(ziel)+Vector3.UP*(0.1 if modell=="fahrrad" else 0.23),
			maxf(0.46,gleiten.length()/8.5)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Erst wenn Fahrer, Rahmen und freie Stelle auf dem alten Kurs außer
## Sicht sind, übernimmt eine neue Person denselben Verkehrseintrag.
func _ersatz_fuer_zweirad(dt: float, k: Camera3D = null) -> void:
	_neubesetzung -= dt
	if _neubesetzung>0.0: return
	_neubesetzung = 1.0
	if k==null: k = get_viewport().get_camera_3d()
	if k==null or not Passant.ausser_sicht(k,_schraeg.global_position): return
	if is_instance_valid(_sturz) and not Passant.ausser_sicht(k,_sturz.global_position): return
	if _rueckweg.size()<2:
		hide()
		set_physics_process(false)
		return
	for i in [0,_rueckweg.size()/2,_rueckweg.size()-1]:
		var ort := _rueckweg[i]
		if not Passant.ausser_sicht(k,ort) or ort.distance_squared_to(global_position)<100: continue
		var q := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(3.2,1.5,3.2)
		q.shape = box
		q.transform = Transform3D(Basis.IDENTITY,ort+Vector3.UP*1.02)
		q.collision_mask = 17
		if not get_world_3d().direct_space_state.intersect_shape(q,1).is_empty(): continue
		if is_instance_valid(_sturz): _sturz.queue_free()
		_sturz = null
		if is_instance_valid(_stosswagen): remove_collision_exception_with(_stosswagen)
		_stosswagen = null
		gestuerzt = false
		fahrer_ausgefallen = false
		_ersatz += 1
		leben = 100.0
		fahrerleben = 100.0
		motorzustand = 100.0
		loch.fill(false)
		reifen.fill(1.0)
		_rollfaktor = 1.0
		for reifenmodell in _raeder: reifenmodell.scale = Vector3.ONE
		_schraeg.transform = Transform3D.IDENTITY
		_schraeglage = 0.0
		_feder = Vector3.ZERO
		_feder_v = Vector3.ZERO
		_setze_fahrer()
		weg.setze(_rueckweg,weg.rund)
		_rueckweg = PackedVector3Array()
		weg.index = i
		weg.richtung = -1 if i==weg.route.size()-1 else 1
		setze_lage(ort,weg.route[i+weg.richtung]-ort)
		set_deferred("collision_layer",1)
		set_deferred("collision_mask",1)
		return

const Technik := preload("res://scripts/fahrtechnik.gd")
var motorzustand := 100.0
var reifen := [1.0,1.0,1.0,1.0]
var loch := [false,false,false,false]
var _rollfaktor := 1.0

func reifentreffer(ort:Vector3,dir:Vector3) -> bool:
	var i := Technik.rad(_lagen,_traeger.to_local(ort),_traeger.global_basis.inverse()*dir)
	if i<0: return false
	loch[i]=true
	return true

func _luft(dt:float) -> void:
	if not loch.has(true): return
	_rollfaktor=1.0
	for i in _raeder.size():
		if not loch[i]: continue
		reifen[i]=maxf(0,reifen[i]-dt*0.32)
		var d:float=1.0-reifen[i]
		_raeder[i].scale=Vector3(1-0.27*d,1-0.27*d,1+0.12*d)
		_rollfaktor*=1.0-0.41*d
