extends SceneTree
## B 17: Nähte, Gelände unter der Fahrbahn, Abstand zum Gleis, Fahrt mit dem eigenen Wagen, Verkehr.
##   --testkonto --kein-mausfang --spielbeginn=frei   --bild=ORDNER/ Bilder   --nur=statik|fahrt|verkehr|dauer|bilder
const BLICKE := [
	["01-stadtnaht",Vector3(-1022,49,2135),Vector3(-1062,36,2245)],
	["02-schongauer",Vector3(-1075,37.5,2290),Vector3(-1118,33,2580)],
	["03-auffahrt",Vector3(-1080,60,2590),Vector3(-1125,32,2880)],
	["04-b17-nord",Vector3(-1112,36.5,3045),Vector3(-1165,33,3250)],
	["05-b17-gleis",Vector3(-1255,44,3745),Vector3(-1300,37,4120)],
	["06-fahrer",Vector3(-1427,40,5190),Vector3(-1470,36,5560)],
	["07-felder",Vector3(-1560,62,6050),Vector3(-1610,38,6600)],
	["08-anschluss",Vector3(-1640,120,7330),Vector3(-1760,48,7600)],
	["09-kreuzung",Vector3(-1712,56,7540),Vector3(-1760,49,7580)],
	["10-sued",Vector3(-1770,64,7830),Vector3(-1600,54,8480)],
	["11-wegweiser",Vector3(-1237,38.4,3606),Vector3(-1246,37.6,3636)],
]
var w
var s
var bild := ""
var nur := ""
var fehler := 0
var k := Camera3D.new()
var raum: PhysicsDirectSpaceState3D


func _initialize() -> void:
	call_deferred("_lauf")


func warte(n: int) -> void:
	for i in n:
		await physics_frame


func pruefe(n: String, ok: bool, wert = "") -> void:
	print("B17 ",n," ","ok " if ok else "FEHLT ",wert)
	if not ok:
		fehler += 1


func strahl(p: Vector3, hoch := 6.0) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(p+Vector3.UP*hoch,p-Vector3.UP*20,1)
	# Fahrzeuge gehören nicht zum Boden.
	var ohne: Array[RID] = [w.auto.get_rid()]
	for a in w.verkehr.autos:
		if is_instance_valid(a):
			ohne.append(a.get_rid())
	q.exclude = ohne
	return raum.intersect_ray(q)


## Kamera und Figur zusammen versetzen, sonst werden Kacheln wieder entladen.
func hin(ort: Vector3, blick: Vector3) -> void:
	w.spieler.global_position = ort+Vector3.UP*0.5
	w.spieler.velocity = Vector3.ZERO
	k.look_at_from_position(ort,blick)
	w.sued.bahn.damm.lade_bei(ort)
	s.lade_bei(ort)


func _lauf() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bild="):
			bild = arg.trim_prefix("--bild=")
		if arg.begins_with("--nur="):
			nur = arg.trim_prefix("--nur=")
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	w = current_scene
	w.drehbuch.automatisch = false
	while w.auto == null:
		await physics_frame
	s = w.sued.b17
	raum = w.get_world_3d().direct_space_state
	w.hud.hide()
	w.karte.hide()
	w.wetter.stunde = 14.5
	w.wetter.minuten_je_sekunde = 0
	w.wetter.regen = 0
	w.spieler.set_physics_process(false)
	root.add_child(k)
	k.fov = 62
	k.far = 5000
	k.current = true
	# Gleiche Schrittweite, aber schneller als Echtzeit.
	if DisplayServer.get_name()=="headless":
		Engine.physics_ticks_per_second *= 3
		Engine.time_scale = 3.0
		Engine.max_physics_steps_per_frame = 24
	if nur in ["","statik"]:
		await _statik()
	if nur in ["","verkehr"]:
		await _verkehr()
	if nur in ["","fahrt"]:
		await _fahrt()
	if nur == "dauer":
		await _dauer()
	if bild != "":
		await _bilder()
	print("B17 Fehler=",fehler)
	quit(mini(fehler,1))


func _statik() -> void:
	var zug: Dictionary = s.B17.plan().zuege[0]
	var auffahrt: Dictionary = s.B17.plan().zuege[1]
	# Naht zur Stadt: quer über die Schongauer Straße ohne Kante.
	hin(Vector3(-1036,46,2172),Vector3(-1050,38,2200))
	# Die Stadtkachel lädt im Hintergrund.
	var frist := Time.get_ticks_msec()+60000
	while Time.get_ticks_msec()<frist and strahl(Vector3(-1037,45,2174),4.0).is_empty():
		await warte(10)
	var stufe := 0.0
	for x in [-1041.0,-1039.5,-1038.0]:
		var alt := NAN
		for i in 60:
			var z := 2174.0+i*0.25
			var t := strahl(Vector3(x-(z-2180.0)*0.36,45,z),4.0)
			if t.is_empty():
				alt = NAN
				pruefe("Loch an der Stadtnaht",false,[x,z])
				break
			if is_finite(alt):
				stufe = maxf(stufe,absf(t.position.y-alt))
			alt = t.position.y
	pruefe("Stadtnaht ohne Stufe",stufe<0.10,stufe)
	# Stichproben über den ganzen Verlauf: oben liegt die Fahrbahn, nicht das Gelände.
	var falsch := []
	var geprueft := 0
	var gleis := INF
	for z: Array in [[auffahrt,12],[zug,40]]:
		var p: Array = z[0].p
		for i in range(z[1],z[0].h.size()-4,55):
			var ort := Vector3(p[i*2]*0.01,(z[0].y[i*2]+z[0].y[i*2+1])*0.005,p[i*2+1]*0.01)
			hin(ort+Vector3.UP*3,ort+Vector3(1,2,40))
			await warte(24)
			var vor := Vector2(p[i*2+2]-p[i*2],p[i*2+3]-p[i*2+1]).normalized()
			for q in [-0.9,-0.4,0.0,0.4,0.9]:
				var r: Vector3 = Vector3(-vor.y,0,vor.x)*q*z[0].h[i]*0.01
				var t := strahl(ort+r,2.5)
				geprueft += 1
				if t.is_empty() or t.collider.name!=&"B17" or absf(t.position.y-ort.y)>0.12:
					falsch.append([z[0].name,i,q,ort.round(),t.get("position"),t.collider.name if t else ""])
			if ort.z<7700:
				# Nur auf gleicher Höhe: In der Unterführung liegt die Bundesstraße sechs Meter tiefer.
				var a: Vector3 = w.sued.bahn.gleis.get_closest_point(ort)
				if absf(ort.y-a.y)<4.5:
					gleis = minf(gleis,Vector2(ort.x-a.x,ort.z-a.z).length()-z[0].h[i]*0.01)
	pruefe("Fahrbahn liegt oben",falsch.is_empty(),[geprueft,falsch.slice(0,6)])
	pruefe("Abstand zum Gleis",gleis>4.0,gleis)


func _verkehr() -> void:
	var r: RefCounted = s._regelung
	pruefe("Regelung läuft",r!=null and r.route.size()>3000)
	if r==null:
		return
	# Kein stehendes Hindernis auf der Fahrlinie, geprüft am Stadtrand in Höhe der Türen.
	hin(Vector3(-1000,50,2080),Vector3(-1040,40,2180))
	await warte(240)
	var steht := []
	for m in range(r.route.size()-90,r.route.size()-6,2):
		var hier := _punkt(r,r.meter[m])
		var q := PhysicsRayQueryParameters3D.create(hier[0]+Vector3.UP*0.75,hier[0]+hier[1]*7.0+Vector3.UP*0.75,0xffffffff)
		var t := raum.intersect_ray(q)
		if not t.is_empty() and not t.collider is AnimatableBody3D:
			steht.append([m,t.position.round(),t.collider.get_path()])
	pruefe("Fahrspur am Stadtrand frei",steht.is_empty(),steht.slice(0,3))
	var eigene: Array = w.verkehr.autos.filter(func(a): return a.has_meta("b17"))
	var weg := {}
	for a in eigene:
		weg[a] = r.ort(a)
	hin(Vector3(-1405,44,5090),Vector3(-1440,38,5400))
	await warte(60*28)
	var hier := [0,0]
	var luecke := INF
	var gegen := INF
	var tempo := 0.0
	var gefahren := 0
	var hoehe := 0.0
	for a in eigene:
		tempo = maxf(tempo,a.geschwindigkeit_ms().length())
		if fposmod(r.ort(a)-weg[a],r.lang)>60.0:
			gefahren += 1
		if a.position_jetzt().distance_to(k.global_position)<1000.0:
			hier[0 if a.weg.index<r._west else 1] += 1
		for b in eigene:
			if a!=b:
				# Begegnung und Kolonne getrennt: aneinander vorbei liegen die Mitten nur eine Spurbreite auseinander.
				var ab: float = a.position_jetzt().distance_to(b.position_jetzt())
				if (-a.global_basis.z).dot(-b.global_basis.z)>0.0: luecke = minf(luecke,ab)
				else: gegen = minf(gegen,ab)
		var t := strahl(a.position_jetzt(),1.0)
		if not t.is_empty() and a.position_jetzt().distance_to(k.global_position)<300.0:
			hoehe = maxf(hoehe,absf(t.position.y-a.position_jetzt().y))
	pruefe("Verkehr in beiden Richtungen",hier[0]>=2 and hier[1]>=2,hier)
	for a in eigene:
		if a.geschwindigkeit_ms().length()<1.0:
			print("  steht: ",a.modell," ",a.position_jetzt().round()," limit=%.2f soll=%.1f index=%d" % [a._verkehrslimit,a.tempo_ms,a.weg.index])
	pruefe("Alle Wagen fahren",gefahren==eigene.size(),gefahren)
	pruefe("Landstraßentempo",tempo>20.0 and tempo<29.0,tempo)
	pruefe("Kein Auffahren",luecke>4.5,luecke)
	pruefe("Gegenverkehr bleibt auf seiner Spur",gegen>3.0,gegen)
	pruefe("Räder auf der Fahrbahn",hoehe<0.2,hoehe)
	# Vorfahrt: ein Wagen auf der LL 18, einer auf der Bundesstraße.
	hin(Vector3(-1700,60,7500),Vector3(-1750,50,7575))
	await warte(60)
	var a = eigene[0]
	var b = eigene[2]
	_stelle(a,r,r.meter[r._west]-60.0)
	_stelle(b,r,r.meter[r._sued]-150.0)
	var naehe := INF
	var gequert := false
	for i in 60*32:
		await physics_frame
		naehe = minf(naehe,a.position_jetzt().distance_to(b.position_jetzt()))
		if fposmod(r.ort(a)-r.meter[r._west],r.lang)<60.0 and a.weg.index>r._west:
			gequert = true
			break
	pruefe("Vorfahrt an der LL 18",naehe>7.0 and gequert,[naehe,gequert])


## Dreieinhalb Minuten Verkehr an der Stadtgrenze: niemand bleibt hängen, kein Dauerstau.
func _dauer() -> void:
	hin(Vector3(-1022,49,2135),Vector3(-1062,36,2245))
	var r: RefCounted = s._regelung
	var eigene: Array = w.verkehr.autos.filter(func(a): return a.has_meta("b17"))
	var weg := {}
	var alt := {}
	var stand := {}
	for a in eigene:
		weg[a] = 0.0
		alt[a] = r.ort(a)
		stand[a] = [0.0,0.0,Vector3.ZERO]
	for i in 210:
		await warte(60)
		for a in eigene:
			var neu: float = r.ort(a)
			var d: float = fposmod(neu-alt[a],r.lang)
			alt[a] = neu
			if d<200.0:
				weg[a] += d
			stand[a][0] = stand[a][0]+1.0 if d<1.0 else 0.0
			if stand[a][0]==12.0:
				var V = load("res://scripts/verkehrsbremse.gd")
				var U = load("res://scripts/bahnuebergang.gd")
				print("  hält: ",a.modell," ",a.position_jetzt().round()," soll=%.1f auto=%.2f ampel=%.2f kreuzung=%.2f kurve=%.2f gleis=%.2f" % [
						a.tempo_ms,V.vor_auto(a),V.vor_ampel(a),V.vor_kreuzung(a),V.in_kurve(a.weg),U.bremse(a)])
			if stand[a][0]>stand[a][1]:
				stand[a][1] = stand[a][0]
				stand[a][2] = a.position_jetzt().round()
	var langsam := INF
	var steher := 0.0
	for a in eigene:
		langsam = minf(langsam,weg[a]/210.0)
		steher = maxf(steher,stand[a][1])
		print("  ",a.modell," im Mittel %.1f m/s, längster Halt %.0f s bei " % [weg[a]/210.0,stand[a][1]],stand[a][2])
	pruefe("Kein Dauerstau",langsam>4.0 and steher<60.0,[langsam,steher])


func _stelle(a, r, bei: float) -> void:
	var i: int = clampi(r.meter.bsearch(bei),1,r.route.size()-1)
	var blick: Vector3 = (r.route[i]-r.route[i-1]).slide(Vector3.UP).normalized()
	a.setze_lage(r.route[i-1],blick)
	a.weg.ort = r.route[i-1]
	a.weg.index = i
	a.tempo_ms = r._v[i]


## Mit dem eigenen Wagen aus der Stadt bis auf die Bundesstraße, gelenkt wird auf die rechte Spur.
func _fahrt() -> void:
	var r: RefCounted = s._regelung
	var auto = w.auto
	for a in w.verkehr.autos.duplicate():
		if is_instance_valid(a) and a.has_meta("b17"):
			a.weg.route = PackedVector3Array()
			a.setze_lage(Vector3(-900,-300,3000+randf()*900),Vector3.FORWARD)
	# Der Kurs beginnt an der Stadtgrenze. 60 m davor in der Stadt starten.
	var bei: float = r.lang-1.0
	for i in range(r.route.size()-1,0,-1):
		if r.route[i].z<2120.0:
			bei = r.meter[i]
			break
	hin(Vector3(-1010,50,2110),Vector3(-1050,38,2200))
	var ab := _punkt(r,bei)
	var frist := Time.get_ticks_msec()+60000
	while Time.get_ticks_msec()<frist and strahl(ab[0],4.0).is_empty():
		await warte(10)
	await warte(60)
	# Frisches Fahrwerk am Startplatz, dann einsteigen und mit Gas, Bremse und Lenkung fahren.
	auto.queue_free()
	w.auto = auto.get_script().new()
	auto = w.auto
	auto.freeze = true
	auto.position = ab[0]+Vector3.UP
	w.add_child(auto)
	w._steige_ein(auto)
	auto.global_transform = Transform3D(Basis(Vector3.UP,atan2(-ab[1].x,-ab[1].z)),ab[0]+Vector3.UP)
	auto.reset_physics_interpolation()
	k.current = true
	await warte(3)
	auto.linear_velocity = Vector3.ZERO
	auto.angular_velocity = Vector3.ZERO
	auto.freeze = false
	await warte(60)
	var ende := 3000.0
	var weg := 0.0
	var luft := 0.0
	var quer := 0.0
	var wo := Vector3.ZERO
	var flug := Vector3.ZERO
	var stoss := 0.0
	var letztes := Vector3.ZERO
	var top := 0.0
	var dt := Engine.time_scale/Engine.physics_ticks_per_second
	for i in roundi(150.0/dt):
		await physics_frame
		var p: Vector3 = auto.global_position
		while weg<ende and _flach(_punkt(r,bei+weg+2.0)[0]-p)<_flach(_punkt(r,bei+weg)[0]-p):
			weg += 2.0
		if weg>=ende:
			break
		var hier := _punkt(r,bei+weg)
		var v: Vector3 = auto.linear_velocity
		var tempo := v.length()
		top = maxf(top,tempo)
		var ziel: Vector3 = _punkt(r,bei+weg+maxf(7.0,tempo*0.75))[0]
		k.look_at_from_position(p+Vector3(0,3,0)-hier[1]*8.0,p+hier[1]*10.0+Vector3.UP)
		var hinaus := (ziel-p).slide(Vector3.UP).normalized()
		var soll := minf(r._v[clampi(r.meter.bsearch(fposmod(bei+weg,r.lang)),0,r._v.size()-1)],25.0)
		var nase: Vector3 = (-auto.global_basis.z).slide(Vector3.UP).normalized()
		_achse("vorwaerts","rueckwaerts",(soll-tempo)*0.5)
		_achse("links","rechts",nase.signed_angle_to(hinaus,Vector3.UP)*(2.2+tempo*0.16))
		if i>60:
			var t := strahl(p,1.0)
			var hoch: float = p.y-t.position.y if not t.is_empty() else 9.0
			luft = maxf(luft,hoch)
			var ab_achse: float = absf((p-hier[0]).dot(Vector3(-hier[1].z,0,hier[1].x)))
			if ab_achse>quer:
				quer = ab_achse
				wo = p.round()
			if hoch>1.3 and flug==Vector3.ZERO:
				flug = p.round()
			stoss = maxf(stoss,absf(v.y-letztes.y)/dt)
		letztes = v
	_achse("vorwaerts","rueckwaerts",0.0)
	_achse("links","rechts",0.0)
	pruefe("Fahrt bis auf die B 17",weg>=ende,[weg,auto.global_position.round()])
	pruefe("Wagen bleibt am Boden",luft<1.3,[luft,flug])
	pruefe("Wagen bleibt auf der Spur",quer<1.5,[quer,wo])
	pruefe("Keine harten Stöße",stoss<45.0,stoss)
	pruefe("Reisetempo",top>23.0 and top<27.0,top)


func _achse(plus: String, minus: String, wert: float) -> void:
	Input.action_release(minus if wert>0.0 else plus)
	if wert==0.0:
		Input.action_release(minus)
	else:
		Input.action_press(plus if wert>0.0 else minus,minf(absf(wert),1.0))


func _flach(v: Vector3) -> float:
	return Vector2(v.x,v.z).length()


func _punkt(r, m: float) -> Array:
	m = fposmod(m,r.lang)
	var i: int = clampi(r.meter.bsearch(m,false)-1,0,r.route.size()-1)
	var a: Vector3 = r.route[i]
	var b: Vector3 = r.route[(i+1)%r.route.size()]
	var vor := (b-a).slide(Vector3.UP).normalized()
	var spur: float = s.B17.kurs().sp[i]
	return [a.lerp(b,(m-r.meter[i])/maxf(a.distance_to(b),0.01))+Vector3(-vor.z,0,vor.x)*spur,vor]


func _bilder() -> void:
	w.spieler.set_physics_process(false)
	for e: Array in BLICKE:
		hin(e[1],e[2])
		await warte(200)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(bild+e[0]+".png")
	print("B17 Bilder ",BLICKE.size())
