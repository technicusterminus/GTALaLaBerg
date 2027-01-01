extends "res://pruefung/b17.gd"
## Unterführung der B 17 unter Fuchstalbahn und Schongauer Straße: freie Fahrbahn, lichte Höhe, Gelände ohne
## Löcher, zwei getrennte Verkehrsebenen, Zug über dem Spieler und eine Fahrt mit dem eigenen Wagen hindurch.
##   --headless -s res://pruefung/unterfuehrung.gd -- --testkonto --kein-mausfang --spielbeginn=frei [--teil=netz|ebenen|fahrt]
const NULLPUNKT := Vector2(-1143.3,2711.6)
var _achse_punkte := PackedVector3Array()
var _art := PackedInt32Array()
var _kreuz := 0


func _initialize() -> void:
	nur = "dauer"
	super()


func _dauer() -> void:
	var teil := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--teil="):
			teil = arg.trim_prefix("--teil=")
	var zug: Dictionary = s.B17.plan().zuege[0]
	var nah := INF
	for i in zug.h.size():
		var p := Vector3(zug.p[i*2],(zug.y[i*2]+zug.y[i*2+1])*0.5,zug.p[i*2+1])*0.01
		_achse_punkte.append(p)
		_art.append(int(zug.m[i]))
		var d := Vector2(p.x,p.z).distance_to(NULLPUNKT)
		if d<nah:
			nah = d
			_kreuz = i
	if teil in ["","netz"]:
		await _netz()
	if teil in ["","ebenen"]:
		await _ebenen()
	if teil in ["","fahrt"]:
		await _durchfahrt()


func _quer(i: int) -> Vector3:
	var v := (_achse_punkte[i+1]-_achse_punkte[i-1]).slide(Vector3.UP).normalized()
	return Vector3(-v.z,0,v.x)


func _netz() -> void:
	var zug: Dictionary = s.B17.plan().zuege[0]
	var falsch := []
	var licht := INF
	var unter_deckel := 0
	var woran := ""
	for i in range(_kreuz-74,_kreuz+66):
		var p := _achse_punkte[i]
		if (i-_kreuz+74)%24==0:
			hin(p+Vector3.UP*2.0,_achse_punkte[i+6]+Vector3.UP*2.0)
			await warte(90)
		for q: float in [-0.97,-0.5,0.0,0.5,0.97]:
			var o: Vector3 = p+_quer(i)*q*zug.h[i]*0.01
			var t := strahl(o,1.0)
			if t.is_empty() or t.collider.name!=&"B17" or absf(t.position.y-o.y)>0.12:
				falsch.append([i-_kreuz,q,t.get("position"),t.collider.name if t else "nichts"])
			var frage := PhysicsRayQueryParameters3D.create(o+Vector3.UP*0.3,o+Vector3.UP*20.0,1)
			frage.exclude = [w.spieler.get_rid()]
			var d := raum.intersect_ray(frage)
			if not d.is_empty():
				if d.position.y-o.y<licht:
					licht = d.position.y-o.y
					woran = str(i-_kreuz)+" "+str(q)+" "+str(d.collider.get_path())
				unter_deckel += 1
	pruefe("Fahrbahn liegt frei",falsch.is_empty(),[falsch.size(),falsch.slice(0,5)])
	pruefe("Lichte Höhe mindestens 4,5 m",unter_deckel>40 and licht>=4.5,[licht,unter_deckel,woran])
	# Gelände und Deckel: jeder Meter trägt, auch auf den Nähten zwischen feinem und grobem Raster.
	var loch := []
	var geprueft := 0
	hin(Vector3(-1140,40,2715),Vector3(-1150,30,2740))
	await warte(120)
	for z in range(2600,2850):
		for x in range(-1235,-1040):
			var t := raum.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x+0.37,60,z+0.53),Vector3(x+0.37,15,z+0.53),1))
			geprueft += 1
			if t.is_empty() or t.position.y<26.0:
				loch.append([x,z,t.get("position")])
	pruefe("Gelände ohne Löcher",loch.is_empty(),[geprueft,loch.size(),loch.slice(0,4)])
	# Oben darf sich nichts geändert haben: Gleis und Schongauer Straße laufen eben durch.
	var damm = w.sued.bahn.damm
	var stufe := 0.0
	var wo := 0.0
	var alt := [NAN,NAN]
	for n in 440:
		var z := 2660.0+n*0.25
		var a: Vector4 = damm._bei(z)
		for seite in 2:
			var t := raum.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(a.x-4.5+seite*1.6,45,z),Vector3(a.x-4.5+seite*1.6,15,z),1))
			var y: float = t.position.y if t else -99.0
			if is_finite(alt[seite]) and absf(y-alt[seite])>stufe:
				stufe = absf(y-alt[seite])
				wo = z
			alt[seite] = y
	pruefe("Feldweg neben dem Gleis ohne Stufe",stufe<0.12,[stufe,wo])
	var hoch: float = damm._grund(Vector3(-1140.0,0,2715.0))
	pruefe("Bodenabfrage oben und unten",damm._flurland.auf_deckel(-1140.0,2715.0) and absf(hoch-32.5)<0.8 and damm._grund(_achse_punkte[_kreuz-16])<_achse_punkte[_kreuz-16].y,[hoch])


func _ebenen() -> void:
	var V = load("res://scripts/verkehrsbremse.gd")
	var damm = w.sued.bahn.damm
	hin(_achse_punkte[_kreuz]+Vector3.UP*1.0,_achse_punkte[_kreuz+5]+Vector3.UP)
	await warte(60)
	for a in w.verkehr.autos:
		if is_instance_valid(a):
			a.set_physics_process(false)
	# Zwei Wagen fast übereinander, der obere quer zum unteren und knapp davor.
	var unten = w.verkehr.autos[0]
	var oben = w.verkehr.autos[1]
	var hier := _achse_punkte[_kreuz+3]
	var vor := (_achse_punkte[_kreuz+4]-hier).slide(Vector3.UP).normalized()
	w.spieler.global_position = Vector3(-1100,60,2600)
	unten.setze_lage(hier,vor)
	var schlimmste := 1.0
	for meter in range(1,12):
		oben.setze_lage(hier+vor*meter+Vector3.UP*(32.8-hier.y),vor.rotated(Vector3.UP,0.5))
		schlimmste = minf(schlimmste,minf(V.vor_auto(unten),V.vor_auto(oben)))
	pruefe("Oben und unten bremsen nicht füreinander",schlimmste>=1.0,schlimmste)
	oben.setze_lage(hier+vor*7.0,vor)
	pruefe("Auf gleicher Ebene wird gebremst",V.vor_auto(unten)<0.8,V.vor_auto(unten))
	for a in [unten,oben]:
		a.setze_lage(Vector3(-900,-300,3000),Vector3.FORWARD)
	# Der Zug fährt über den Spieler hinweg: kein Schaden, kein Schub.
	w.spieler.global_position = hier+Vector3.UP*0.1
	w.spieler.velocity = Vector3.ZERO
	w.spieler.set_physics_process(true)
	await warte(90)
	var stand: Vector3 = w.spieler.global_position
	var leben: float = w.spieler.leben
	var bahn = w.sued.bahn
	var bei: float = bahn.gleis.get_closest_offset(Vector3(-1143.3,32.7,2711.6))
	bahn.wartezeit = 0.0
	bahn.station = 0
	for i in bahn.halte.size():
		if bahn.halte[i]>bei and (bahn.station==0 or bahn.halte[i]<bahn.halte[bahn.station]):
			bahn.station = i
	bahn.richtung = 1
	bahn.strecke = bei-70.0
	bahn.tempo = 20.0
	var ueber := false
	for i in 900:
		await physics_frame
		for wagen in bahn.wagen:
			if Vector2(wagen.global_position.x-hier.x,wagen.global_position.z-hier.z).length()<9.0:
				ueber = true
		if bahn.strecke>bei+60.0:
			break
	pruefe("Zug fährt oben durch",ueber and bahn.strecke>bei+60.0,[ueber,bahn.strecke-bei])
	pruefe("Spieler unter dem Zug unberührt",w.spieler.global_position.distance_to(stand)<0.3 and w.spieler.leben==leben and absf(w.spieler.global_position.y-hier.y)<0.4,
			[w.spieler.global_position,stand,w.spieler.leben])
	w.spieler.set_physics_process(false)
	pruefe("Keine Schranke an der B 17",bahn.uebergaenge.all(func(u) -> bool: return absf(u.global_position.z-2711.6)>100.0 or u.global_position==Vector3.ZERO),bahn.uebergaenge.size())


func _durchfahrt() -> void:
	for a in w.verkehr.autos:
		if is_instance_valid(a):
			a.set_physics_process(false)
			a.setze_lage(Vector3(-900,-300,3000+randf()*900),Vector3.FORWARD)
	for richtung: int in [1,-1]:
		var von := _kreuz-60*richtung
		var start := _achse_punkte[von]
		hin(start+Vector3.UP*2.0,_achse_punkte[von+5*richtung])
		await warte(150)
		var auto = w.auto
		if auto!=null:
			w.spieler.set_physics_process(false)
			auto.queue_free()
		w.auto = load("res://scripts/auto.gd").new()
		auto = w.auto
		auto.freeze = true
		auto.position = start+Vector3.UP
		w.add_child(auto)
		w._steige_ein(auto)
		var blick := (_achse_punkte[von+richtung]-start).slide(Vector3.UP).normalized()
		auto.global_transform = Transform3D(Basis(Vector3.UP,atan2(-blick.x,-blick.z)),start+Vector3(-blick.z,0,blick.x)*2.0+Vector3.UP)
		auto.reset_physics_interpolation()
		k.current = true
		await warte(3)
		auto.linear_velocity = Vector3.ZERO
		auto.angular_velocity = Vector3.ZERO
		auto.freeze = false
		await warte(60)
		var i := von
		var ende := _kreuz+55*richtung
		var luft := 0.0
		var quer := 0.0
		var top := 0.0
		var tiefst := INF
		var dt := Engine.time_scale/Engine.physics_ticks_per_second
		for bild_nr in roundi(60.0/dt):
			await physics_frame
			var p: Vector3 = auto.global_position
			while i!=ende and _flach(_achse_punkte[i+richtung]-p)<_flach(_achse_punkte[i]-p):
				i += richtung
			if i==ende:
				break
			var vor := (_achse_punkte[i+richtung]-_achse_punkte[i]).slide(Vector3.UP).normalized()
			var rechts := Vector3(-vor.z,0,vor.x)
			var tempo: float = auto.linear_velocity.length()
			top = maxf(top,tempo)
			tiefst = minf(tiefst,p.y)
			var ziel := _achse_punkte[clampi(i+richtung*(2+roundi(tempo*0.19)),0,_achse_punkte.size()-1)]+rechts*2.0
			var nase: Vector3 = (-auto.global_basis.z).slide(Vector3.UP).normalized()
			_achse("vorwaerts","rueckwaerts",(24.0-tempo)*0.5)
			_achse("links","rechts",nase.signed_angle_to((ziel-p).slide(Vector3.UP).normalized(),Vector3.UP)*(2.2+tempo*0.16))
			k.look_at_from_position(p+Vector3(0,2.2,0)-vor*7.0,p+vor*10.0+Vector3.UP)
			quer = maxf(quer,absf((p-_achse_punkte[i]).dot(rechts)-2.0))
			var t := strahl(p,1.0)
			luft = maxf(luft,p.y-t.position.y if t else 9.0)
		_achse("vorwaerts","rueckwaerts",0.0)
		_achse("links","rechts",0.0)
		var wohin := "nach Süden" if richtung>0 else "nach Norden"
		pruefe("Fahrt "+wohin,i==ende,[i-_kreuz,auto.global_position.round()])
		pruefe("Spur, Boden, Tiefe "+wohin,quer<1.4 and luft<1.3 and tiefst<28.5 and top>20.0,[quer,luft,tiefst,top])
