extends Verkehrsauto
## Ein eigener Umlauf je Bucht. Die Spurdaten bleiben in der Straßenmitte,
## auch beim Schwenk in die Bucht. So stimmt die Weiterfahrt nach dem Halt.
# Route, Wegpunkt, Kontrollpunkt (m), Abstand rechts, vorhandener Parker (cm), Laden
const HALTE := [
	[69,190,Vector2(-1308,-196),4.64,Vector2i(-130890,-19170),"",Vector2.ZERO],
	[33,135,Vector2(-1030,689),3.50,Vector2i(-102707,68847),"",Vector2.ZERO],
	[42,85,Vector2(-989,947),3.47,Vector2i(-99199,94860),"",Vector2.ZERO],
	[27,209,Vector2(-951,819),5.04,Vector2i(-95217,82371),"",Vector2.ZERO],
	[31,265,Vector2(-1496,-51),3.42,Vector2i.ZERO,"",Vector2.ZERO],
	[33,34,Vector2(-1204,452),3.42,Vector2i.ZERO,"",Vector2.ZERO],
	[11,220,Vector2(-324,317),3.42,Vector2i.ZERO,"",Vector2.ZERO],
	[1,221,Vector2(-33,15),4.65,Vector2i.ZERO,"Kaffeerösterei",Vector2(-40.98,8.3)],
	[6,227,Vector2(-31,-31),4.55,Vector2i.ZERO,"Eismanufaktur",Vector2(-39.4,-36.6)],
	[39,30,Vector2(-420,409),5.55,Vector2i.ZERO,"Paketdienst",Vector2(-411.84,410.38)],
	["Berg",34,Vector2(122.17,33.03),2.43,Vector2i.ZERO,"Lechbrot",Vector2(125.17,38.78)],
	["Berg",98,Vector2(317.3,118.88),2.36,Vector2i.ZERO,"",Vector2(0,0)],
	["West",40,Vector2(-2001.21,6.57),3.16,Vector2i.ZERO,"",Vector2(0,0)],
	[9,256,Vector2(-1716.72,61.63),3.65,Vector2i.ZERO,"",Vector2(0,0)],
	[31,234,Vector2(-1353.66,187.32),3.65,Vector2i.ZERO,"Stadtpost",Vector2(-1345.9,182.7)],
	[25,367,Vector2(-794.02,777.11),3.65,Vector2i.ZERO,"Lechbrot",Vector2(-791.25,783.4)],
	[66,500,Vector2(-315.95,540.47),2.58,Vector2i.ZERO,"Landkurier",Vector2(-325.3,542.06)],
	[32,35,Vector2(-1362.79,-407.71),2.58,Vector2i.ZERO,"",Vector2(0,0)],
	[28,19,Vector2(-1454.1,-857.05),2.58,Vector2i.ZERO,"",Vector2(0,0)],
	[59,54,Vector2(-872.3,-932.89),2.62,Vector2i.ZERO,"Lechbrot",Vector2(-863.34,-931.25)],
	[13,49,Vector2(-742.65,-319.33),2.62,Vector2i.ZERO,"Blütenpost",Vector2(-745.53,-324.54)],
	[49,299,Vector2(-849.61,-177.71),2.58,Vector2i.ZERO,"",Vector2.ZERO],
	[26,100,Vector2(-610.2,-688.14),3.95,Vector2i.ZERO,"",Vector2.ZERO],
	[36,88,Vector2(-127.37,-666.04),2.62,Vector2i.ZERO,"Buchversand",Vector2(-119.42,-668.42)],
	[1,114,Vector2(-176.29,-388.49),2.58,Vector2i.ZERO,"",Vector2(0,0)],
	[31,40,Vector2(-1460.11,799.53),2.58,Vector2i.ZERO,"",Vector2(0,0)],
	[16,152,Vector2(-1476.62,1195.76),2.58,Vector2i.ZERO,"",Vector2(0,0)],
	[23,22,Vector2(-1070.15,1667.96),2.58,Vector2i.ZERO,"",Vector2(0,0)],
	[23,163,Vector2(-1079.28,2044.03),2.58,Vector2i.ZERO,"",Vector2(0,0)],
	[66,557,Vector2(-317.77,822.63),2.58,Vector2i.ZERO,"Lechbrot",Vector2(-319.43,828.35)],
	[4,105,Vector2(-1068.26,276.91),2.58,Vector2i.ZERO,"Landkurier",Vector2(-1077.21,279.73)],
	[68,67,Vector2(-1305.66,1115.94),2.58,Vector2i.ZERO,"",Vector2(0,0)],
	[6,321,Vector2(-406.72,68.05),2.62,Vector2i.ZERO,"",Vector2.ZERO],
	[67,136,Vector2(-1533.34,-312.31),2.58,Vector2i.ZERO,"",Vector2(0,0)],
	[13,250,Vector2(-631.92,-220.76),2.58,Vector2i.ZERO,"Lechbrot",Vector2(-629.02,-213.99)],
	[60,21,Vector2(-1128.57,-792.14),2.58,Vector2i.ZERO,"",Vector2(0,0)],
	[37,49,Vector2(-1028.04,-52.4),3.95,Vector2i.ZERO,"",Vector2.ZERO],
	[60,99,Vector2(-1372.24,-1073.68),2.58,Vector2i.ZERO,"",Vector2(0,0)],
]

enum Phase { RUNDE, ANFAHRT, HALT, AUSFAHRT }
var phase := Phase.RUNDE
var station: Array
var punkt := 0
var uhr := 0.0
var dauer := 0.0
var wegstrecke := 0.0
var grundspur := 0.0
var kurier: Figur
var paket: Node3D
var geliefert := false
var erste_tour := true
var ziel := Vector3.ZERO
var start := Vector3.ZERO
var warten := 0.0
var draussen := 0              ## ab diesem Wegpunkt geht es über die Landstraße zum Kreisel
var stadttempo := 0.0

func einrichten(vorlage: Verkehrsauto, nr: int) -> bool:
	station = HALTE[nr]
	punkt = station[1]
	if vorlage==null:
		return _randtour(nr)
	var r := vorlage.weg.route
	if not vorlage.weg.rund or punkt+2>=r.size() or Vector2(r[punkt].x,r[punkt].z).distance_to(station[2])>1.0:
		return false
	weg.setze(r,true)
	breiten = vorlage.breiten
	klassen = vorlage.klassen
	klasse = vorlage.klasse
	kreuzungen = vorlage.kreuzungen
	spurversatz = vorlage.spurversatz
	spurrand = vorlage.spurrand
	spurversatz_gegen = vorlage.spurversatz_gegen
	spurrand_gegen = vorlage.spurrand_gegen
	return _start(nr)


func _randtour(nr: int) -> bool:
	# Die normalen Rundkurse enden vor der Bergstraße bzw. am Stadteingang.
	# Auf den ergänzten Strecken liegen die beiden Fahrspuren schon im Pfad.
	var pfad := preload("res://scripts/randfahrten.gd").runde(station[0])
	if punkt+2>=pfad.size() or Vector2(pfad[punkt].x,pfad[punkt].z).distance_to(station[2])>1.6:
		return false
	weg.setze(pfad,true)
	station = station.duplicate()
	station[3] -= 1.34
	for feld in [spurversatz,spurrand,spurversatz_gegen,spurrand_gegen]:
		feld.resize(pfad.size())
	while draussen<pfad.size() and pfad[draussen].x>-2160.0:
		draussen += 1
	if draussen==pfad.size():
		draussen = 0
	return _start(nr)


func _start(nr: int) -> bool:
	var r := weg.route
	tempo_ms = 5.3 if str(station[0])=="Berg" else 8.0+nr%4
	modell = "transporter" if station[5]!="" else ["city","limousine","kombi","klein"][nr%4]
	lack = Color(["e5e6dc","f6f1de","cee0df","ede3cd"][nr%4]) if station[5]!="" else Color(["91362c","376280","e6d3aa","49544a","b3bbc1","1e374f","ab652f"][nr%7])
	weg.index = punkt+1
	weg.ort = r[punkt]
	_blick = weg.ort.direction_to(r[weg.index])
	_blick.y = 0
	_blick = _blick.normalized()
	_rechts = Vector3(-_blick.z,0,_blick.x)
	_seitversatz = station[3]
	phase = Phase.HALT
	am_strassenrand = true
	_start_halt(weg.ort+_rechts*_seitversatz, _blick)
	_gier = -atan2(_blick.z,_blick.x)
	add_to_group("besorgungen")
	return true


func _ready() -> void:
	super()
	_setze_transform(weg.ort+_rechts*_seitversatz,_gier)
	if station[5]!="":
		Wagenmesh.Flotte.beschrifte(_aufbau,station[5])


static func _box(eltern: Node3D, ort: Vector3, groesse: Vector3, farbe: Color) -> void:
	var teil := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = groesse
	var stoff := StandardMaterial3D.new()
	stoff.albedo_color = farbe
	box.material = stoff
	teil.mesh = box
	teil.position = ort
	teil.visibility_range_end = 500
	eltern.add_child(teil)


func _spur() -> float:
	if weg.index<spurversatz.size():
		return spurversatz[weg.index]
	return breiten[weg.index]*0.25 if weg.index<breiten.size() else 1.5


func _luecke() -> bool:
	var mitte := weg.ort+_rechts*_spur()
	for a: Verkehrsauto in Verkehrsauto.umgebung(mitte,20.0):
		if a==self or a.geparkt:
			continue
		var d := a.position_jetzt()-mitte
		if absf(d.y)<2 and absf(d.dot(_rechts))<1.85 and d.dot(_blick)>-maxf(4.8,a.geschwindigkeit_ms().dot(_blick)*1.55) and d.dot(_blick)<5:
			return false
	return fokus==null or fokus.global_position.distance_to(mitte)>6.0


func _physics_process(delta: float) -> void:
	if ist_ausgeschaltet() or geparkt:
		if kurier!=null:
			kurier.queue_free()
			kurier = null
		super(delta)
		return
	if erste_tour:
		# Morgens zunächst abgestellt. Erst wenn die Straße belebt ist,
		# beginnt der erste Auftrag. Danach läuft die ganze Runde weiter.
		if fokus==null or _kameraabstand_quadrat()>95.0*95.0:
			return
		erste_tour = false
	if phase==Phase.RUNDE:
		if draussen>0:
			if stadttempo==0.0:
				stadttempo = tempo_ms
			tempo_ms = move_toward(tempo_ms,19.0 if weg.index>draussen else stadttempo,delta*1.8)
		if weg.richtung<0 or weg.index not in [punkt-1,punkt] or weg.ort.distance_to(weg.route[punkt])>11.5 or _ueberholt!=null:
			super(delta)
			return
		phase = Phase.ANFAHRT
		grundspur = _seitversatz
		_fern_zeit = 0
	var nah := _kameraabstand_quadrat()<165.0*165.0
	if phase==Phase.HALT:
		uhr += delta
		if station[5]!="":
			_lieferung(nah)
		_blinker = -1.0 if uhr>dauer-1.5 else (2.0 if station[5]!="" else 0.0)
		if nah:
			_bewege_teile(delta,true)
		if uhr<dauer or uhr<warten:
			return
		warten = uhr+0.25
		if not _luecke():
			return
		am_strassenrand = false
		phase = Phase.AUSFAHRT
		wegstrecke = 0.0
		_bremse_in = 0
	var an := phase==Phase.ANFAHRT
	_blinker = 1.0 if an else -1.0
	var rest := weg.ort.distance_to(weg.route[punkt])
	if an and weg.index==punkt-1:
		rest = weg.ort.distance_to(weg.route[punkt-1])+weg.route[punkt-1].distance_to(weg.route[punkt])
	var tempo := clampf(rest*0.58,0.8,5.6) if an else minf(5.8,1.0+wegstrecke*0.67)
	_bremse_in -= delta
	if _bremse_in<=0:
		_bremse_in = 0.1
		_bremse = minf(Verkehrsbremse.vor_spieler(self),Verkehrsbremse.vor_auto(self))
		_bremse = minf(_bremse,Verkehrsbremse.vor_ampel(self))
		if fokus!=null:
			var diff := fokus.global_position-_lage
			var grenze := 5.0 if fokus is VehicleBody3D else 2.9
			if diff.dot(_blick)>0 and absf(diff.dot(_rechts))<1.85 and diff.length()<grenze:
				_bremse = 0.0
	var schritt := minf(rest if an else INF,tempo*_bremse*delta)
	var alt := _lage
	var winkel := _gier
	weg.bewege(schritt)
	wegstrecke += schritt
	var f := smoothstep(0.0,9.5,rest-schritt if an else wegstrecke)
	_seitversatz = lerpf(station[3],grundspur if an else _spur(),f)
	var achse := weg.route[punkt-1].direction_to(weg.route[punkt+1])
	achse.y = 0
	achse = achse.normalized()
	_rechts = Vector3(-achse.z,0,achse.x)
	var ort := weg.ort+_rechts*_seitversatz
	var v := ort-alt
	v.y = 0
	if v.length_squared()>0.000001:
		_blick = _blick.lerp(v.normalized(),minf(1,delta*10)).normalized()
	if an and rest-schritt<0.01:
		phase = Phase.HALT
		am_strassenrand = true
		_blick = achse
		_start_halt(ort,achse)
	elif not an and wegstrecke>=10:
		phase = Phase.RUNDE
		_blinker = 0
		_bremse_in = 0
	_setze_transform(ort,-atan2(_blick.z,_blick.x))
	_geschwindigkeit = Vector3.ZERO if phase==Phase.HALT else (ort-alt)/delta
	_gierrate = wrapf(_gier-winkel,-PI,PI)/delta
	_bewege_teile(delta,nah)


func _lieferung(nah: bool) -> void:
	var zeit := start.distance_to(ziel)*0.8
	geliefert = uhr>=zeit+3.0
	if not nah or uhr>2*zeit+4.0:
		if kurier!=null:
			kurier.queue_free()
			kurier = null
		return
	if uhr<1 or not Figur.mensch_bereit(11):
		return
	if kurier==null:
		kurier = Figur.mensch(11)
		if kurier==null:
			return
		add_child(kurier)
		kurier.passe_an()
		kurier.einkleiden(64)
		paket = Node3D.new()
		kurier.add_child(paket)
		_box(paket,Vector3.ZERO,Vector3(0.29,0.25,0.34),Color("b6814d"))
		_box(paket,Vector3.ZERO,Vector3(0.052,0.254,0.345),Color("e3c493"))
	var t := uhr-1.0
	var p := start.lerp(ziel,clampf(minf(t,2*zeit+3-t)/zeit,0,1))
	var abfrage := PhysicsRayQueryParameters3D.create(p+Vector3.UP,p-Vector3.UP*1.5,1)
	abfrage.exclude = [get_rid()]
	var boden := get_world_3d().direct_space_state.intersect_ray(abfrage)
	if not boden.is_empty() and boden.normal.y>0.75:
		p.y = boden.position.y
	kurier.global_position = p
	var blick := ziel-start
	if t>=zeit and t<zeit+3:
		blick = _rechts
	if t>=zeit+3:
		blick = -blick
	kurier.global_rotation = Vector3(0,atan2(-blick.x,-blick.z),0)
	kurier.spiele("Wave" if t>=zeit and t<zeit+3 else "Walk")
	paket.visible = not geliefert
	var hand := kurier.hand_ort()
	paket.global_position = hand-Vector3.UP*0.14 if hand.is_finite() else p+Vector3.UP*0.73


func _start_halt(ort: Vector3, achse: Vector3) -> void:
	uhr = 0
	warten = 0
	geliefert = false
	start = ort+_rechts*1.27-achse*0.85
	var tuer: Vector2 = station[6]
	ziel = Vector3(tuer.x,ort.y,tuer.y)
	dauer = 7.0+start.distance_to(ziel)*1.6 if station[5]!="" else randf_range(9,24)


# Haltebuchten und die Bergstraße liegen teils deutlich über oder unter
# der Mittellinie. Den Höhenversatz je Reifen messen, ohne andere Autos
# oder Passanten als Untergrund zu verwenden.
func _taste_boden() -> void:
	if _kameraabstand_quadrat()>72.0*72.0:
		super()
		return
	var raum := get_world_3d().direct_space_state
	var frage := PhysicsRayQueryParameters3D.new()
	frage.collision_mask = 1
	frage.exclude = [get_rid()]
	for k in mini(4,_lagen.size()):
		var rad: Vector4 = _lagen[k]
		var ort := global_transform*Vector3(rad.x,0,rad.z)
		frage.from = ort+Vector3.UP*0.73
		frage.to = ort-Vector3.UP*0.73
		var hit := raum.intersect_ray(frage)
		var hub := 0.0
		if not hit.is_empty() and hit.collider is StaticBody3D and hit.normal.y>0.75:
			hub = hit.position.y-ort.y
		_rad_hub[k] = lerpf(_rad_hub[k],hub,0.68)


func _federung(delta: float,a: float,tempo: float) -> void:
	super(delta,a,tempo)
	# Die gemeinsame Höhe ist Geländeversatz, kein zusätzlicher Federweg.
	_aufbau.position.y = (_rad_hub[0]+_rad_hub[1]+_rad_hub[2]+_rad_hub[3])*0.25
