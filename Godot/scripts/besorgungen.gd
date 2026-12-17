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

func einrichten(vorlage: Verkehrsauto, nr: int) -> bool:
	station = HALTE[nr]
	punkt = station[1]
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
	tempo_ms = 8.0+nr%4
	modell = "kombi" if station[5]!="" else ["klein","limousine","kombi"][nr%3]
	lack = Color("f5f1dd") if station[5]!="" else Color(["91362c","376280","e6d3aa","49544a","b3bbc1","1e374f","ab652f"][nr])
	weg.index = punkt+1
	weg.ort = r[punkt]
	_blick = weg.ort.direction_to(r[weg.index])
	_blick.y = 0
	_blick = _blick.normalized()
	_rechts = Vector3(-_blick.z,0,_blick.x)
	_seitversatz = station[3]
	phase = Phase.HALT
	_start_halt(weg.ort+_rechts*_seitversatz, _blick)
	_gier = -atan2(_blick.z,_blick.x)
	add_to_group("besorgungen")
	return true


func _ready() -> void:
	super()
	_setze_transform(weg.ort+_rechts*_seitversatz,_gier)
	if station[5]!="":
		# Geschlossener Hochdachaufbau auf dem Kombi-Fahrgestell.
		var farbton := Color("197576") if station[5]=="Kaffeerösterei" else Color("b84829")
		_box(_aufbau,Vector3(-0.95,1.36,0),Vector3(2.15,1.04,1.82),lack)
		_box(_aufbau,Vector3(-0.95,1.91,0),Vector3(2.08,0.065,1.74),lack)
		var kante := Color("525658")
		# Dachspoiler zwischen Kabine und Laderaum.
		for i in 9:
			var a := (float(i)+0.5)/9.0
			var h := 0.46*(1.0-a*a)
			_box(_aufbau,Vector3(0.12+0.51*a,1.41+h*0.5,0),Vector3(0.061,h,1.69-a*0.19),lack)
		for seite in [-1,1]:
			_box(_aufbau,Vector3(-0.93,0.96,seite*0.918),Vector3(2.19,0.054,0.026),kante)
			_box(_aufbau,Vector3(0.073,1.49,seite*0.916),Vector3(0.014,0.72,0.012),kante)
			_box(_aufbau,Vector3(-2.04,1.55,seite*0.44),Vector3(0.028,0.42,0.69),Color("25333d"))
			_box(_aufbau,Vector3(-2.05,1.02,seite*0.83),Vector3(0.045,0.37,0.10),Color("ad2417"))
			_box(_aufbau,Vector3(-2.07,1.08,seite*0.83),Vector3(0.04,0.075,0.102),Color("f79f35"))
			_box(_aufbau,Vector3(-0.95,1.15,0.914*seite),Vector3(2.15,0.12,0.012),farbton)
			_box(_aufbau,Vector3(-1.82,1.32,seite*0.92),Vector3(0.17,0.035,0.025),kante)
			var text := Label3D.new()
			text.text = station[5]
			text.font_size = 56
			text.pixel_size = 0.004
			text.outline_size = 0
			text.modulate = farbton
			text.position = Vector3(-0.88,1.56,0.925*seite)
			text.rotation.y = PI if seite<0 else 0.0
			text.visibility_range_end = 55
			_aufbau.add_child(text)
		_box(_aufbau,Vector3(-2.032,1.39,0),Vector3(0.02,1.06,0.023),Color("536063"))
		_box(_aufbau,Vector3(-2.045,1.17,0.15),Vector3(0.035,0.045,0.18),Color("20242a"))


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
