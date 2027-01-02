extends "res://pruefung/b17.gd"
## Navi über die Stadtgrenze: Wege, Anzeige im Wagen und eine Fahrt nur nach der Linie bis Unterdießen.
##   --testkonto --kein-mausfang --spielbeginn=frei --nur=wege|fahrt|karten|bilder   --bild=ORDNER/
const HOF := Vector3(-3593,0,7720)
const PLATZ := Vector3(-10,8,1)


func _lauf() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--nur="):
			nur = arg.trim_prefix("--nur=")
		if arg.begins_with("--bild="):
			bild = arg.trim_prefix("--bild=")
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	w = current_scene
	w.drehbuch.automatisch = false
	while w.auto == null:
		await physics_frame
	s = w.sued.b17
	raum = w.get_world_3d().direct_space_state
	w.wetter.stunde = 14.5
	w.wetter.minuten_je_sekunde = 0
	w.spieler.set_physics_process(false)
	root.add_child(k)
	k.far = 5000
	k.current = true
	if DisplayServer.get_name()=="headless":
		Engine.physics_ticks_per_second *= 3
		Engine.time_scale = 3.0
		Engine.max_physics_steps_per_frame = 24
	if nur in ["","wege"]:
		_wege()
	if nur in ["","fahrt"]:
		await _nach_linie()
	if nur in ["","karten"]:
		await _karten()
	if nur == "bilder":
		await _ansichten()
	print("NAVI Fehler=",fehler)
	quit(mini(fehler,1))


func _lang(r: PackedVector3Array) -> float:
	var m := 0.0
	for i in range(1,r.size()):
		m += Vector2(r[i].x-r[i-1].x,r[i].z-r[i-1].z).length()
	return m


func _wege() -> void:
	var n = w.polizei
	for paar: Array in [["Landsberg nach Unterdießen",PLATZ,HOF],["Unterdießen nach Landsberg",HOF,PLATZ],
			["Bahnhof nach Bahnhof",w.karte.ORTE["Bahnhof Landsberg"],w.karte.ORTE["Bahnhof Unterdießen"]]]:
		var r: PackedVector3Array = n.route(paar[1],paar[2])
		var luft := _flach(paar[1]-paar[2])
		var weitester := 0.0
		for i in range(2,r.size()-1):
			weitester = maxf(weitester,_flach(r[i]-r[i-1]))
		pruefe(paar[0],n.fuehrt(paar[1],paar[2]) and _lang(r)<luft*1.5 and weitester<260.0,[r.size(),roundi(_lang(r)),roundi(luft),roundi(weitester)])
	var ab: int = n.netz_stadt
	var start: int = n._naechster_knoten(PLATZ)
	var ohne := 0
	for i in range(ab,n._knoten.size()):
		ohne += int(n._pfad(start,i).is_empty() or n._pfad(i,start).is_empty())
	pruefe("Jeder Knoten hin und zurück",ohne==0,[n._knoten.size()-ab,ohne])
	pruefe("Flugplatz bleibt Luftlinie",not n.fuehrt(PLATZ,w.karte.ORTE["Flugplatz Geratshof"]))
	pruefe("Nahes Ziel im Feld bleibt Luftlinie",not n.fuehrt(Vector3(-2900,0,6400),Vector3(-2850,0,6450)))
	# Kein Haken zurück: unterwegs beginnt jede Route in Richtung Süden.
	var haken := 0
	for z in range(3300,7300,37):
		var p := _axe(z)
		var r: PackedVector3Array = n.route(p,HOF)
		haken += int(r[1].z<p.z-0.5)
	pruefe("Linie zeigt nach vorn",haken==0,haken)
	_zeichen()
	var t := Time.get_ticks_usec()
	for i in 20:
		n.route(PLATZ,HOF)
	print("  Rechenzeit je Route %.2f ms" % ((Time.get_ticks_usec()-t)/20000.0))


## Kein Andreaskreuz darf in der Fahrbahn stehen.
func _zeichen() -> void:
	var damm = load("res://scripts/bahndamm.gd")
	var knapp := INF
	for u in load("res://scripts/bahnuebergang.gd").alle:
		for z: float in damm.WEGE:
			if absf(u.position.z-z)>12.0:
				continue
			for mast in u.get_children():
				if not mast is Node3D or mast.get_child_count()<3:
					continue
				var d: Vector3 = mast.global_position-u.global_position
				var ost: bool = u.basis.x.dot(d)>0.0
				var hin: Vector2 = damm.WEGE[z][1 if ost else 0].normalized()
				if absf(absf(u.basis.x.dot(d))-4.3)<0.05:
					knapp = minf(knapp,absf(hin.cross(Vector2(d.x,d.z)))-float(damm.WEGE[z][2])*0.5)
	pruefe("Andreaskreuze neben der Fahrbahn",knapp>0.6 and knapp<INF,knapp)


func _axe(z: float) -> Vector3:
	var zug: Dictionary = s.B17.plan().zuege[0]
	for i in zug.h.size():
		if zug.p[i*2+1]*0.01>=z:
			return Vector3(zug.p[i*2],(zug.y[i*2]+zug.y[i*2+1])*0.5,zug.p[i*2+1])*0.01
	return Vector3.INF


func _einsteigen(ort: Vector3, blick: Vector3) -> void:
	hin(ort+Vector3.UP*4,ort+blick*30)
	var frist := Time.get_ticks_msec()+60000
	while Time.get_ticks_msec()<frist and strahl(ort,4.0).is_empty():
		await warte(10)
	await warte(60)
	var auto = w.auto
	auto.queue_free()
	auto = auto.get_script().new()
	w.auto = auto
	auto.freeze = true
	auto.position = ort+Vector3.UP
	w.add_child(auto)
	w._steige_ein(auto)
	auto.global_transform = Transform3D(Basis.looking_at(blick,Vector3.UP),ort+Vector3.UP*0.8)
	auto.reset_physics_interpolation()
	await warte(3)
	auto.linear_velocity = Vector3.ZERO
	auto.freeze = false
	w.cockpit = w.Cockpit.new()
	w.cockpit.einbauen(auto,w.karte)
	await warte(30)


## Der Fahrer kennt nur die Linie des Navis und hält sich rechts davon.
func _nach_linie() -> void:
	for a in w.verkehr.autos:
		if is_instance_valid(a) and (a.has_meta("b17") or a.has_meta("b17nord")):
			a.weg.route = PackedVector3Array()
			a.setze_lage(Vector3(-900,-300,3000+randf()*900),Vector3.FORWARD)
	var von := _axe(7000)
	var vor := (_axe(7030)-von).slide(Vector3.UP).normalized()
	await _einsteigen(von+Vector3(-vor.z,0,vor.x)*1.9,vor)
	w.karte.markierung = HOF
	await warte(30)
	var n = w.cockpit
	pruefe("Navi führt statt Luftlinie",n.titel=="Markierung" and n.route.size()>20,[n.titel,n.route.size(),roundi(n.rest)])
	var auto = w.auto
	var rest0: float = n.rest
	var rest_alt: float = rest0
	var sprung := 0.0
	var quer := 0.0
	var wo := Vector3.ZERO
	var luft := 0.0
	var flug := Vector3.ZERO
	var gefahren := 0.0
	var letzter: Vector3 = auto.global_position
	var steht := 0
	var angekommen := false
	for i in 60*260:
		await physics_frame
		var p: Vector3 = auto.global_position
		gefahren += _flach(p-letzter)
		letzter = p
		if n.titel=="Ziel erreicht":
			angekommen = true
			break
		var r: PackedVector3Array = n.route
		if r.size()<2:
			continue
		var tempo: float = auto.linear_velocity.length()
		# Punkt auf der Linie voraus, ab der Stelle neben dem Wagen.
		var bester := 1
		var nah := INF
		for j in range(1,mini(r.size(),6)):
			var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x,p.z),Vector2(r[j-1].x,r[j-1].z) if j>1 else Vector2(r[1].x,r[1].z),Vector2(r[j].x,r[j].z))
			var d := q.distance_to(Vector2(p.x,p.z))
			if d<nah:
				nah = d
				bester = j
		var voraus := maxf(6.0,tempo*0.8)
		var hier := p
		var ziel := r[-1]
		var richtung := Vector3.ZERO
		for j in range(bester,r.size()):
			var l := _flach(r[j]-hier)
			if l>=voraus:
				richtung = (r[j]-hier).slide(Vector3.UP).normalized()
				ziel = hier+richtung*voraus
				break
			voraus -= l
			hier = r[j]
		ziel += Vector3(-richtung.z,0,richtung.x)*1.5
		# Tempo nach den Knicken der nächsten 60 m.
		var soll := 19.0
		var weit := _flach(r[bester]-p)
		for j in range(bester,mini(r.size()-1,bester+12)):
			if weit>60.0:
				break
			var a := (r[j]-(r[j-1] if j>1 else p)).slide(Vector3.UP)
			var b := (r[j+1]-r[j]).slide(Vector3.UP)
			if a.length()>1.0 and b.length()>1.0:
				soll = minf(soll,sqrt(pow(clampf(sqrt(3.0*(a.length()+b.length())*0.5/maxf(a.angle_to(b),0.02)),5.0,19.0),2)+3.5*weit))
			weit += b.length()
		soll = minf(soll,maxf(4.0,sqrt(6.0*n.rest)))
		var nase: Vector3 = (-auto.global_basis.z).slide(Vector3.UP).normalized()
		_achse("vorwaerts","rueckwaerts",(soll-tempo)*0.5)
		_achse("links","rechts",nase.signed_angle_to((ziel-p).slide(Vector3.UP).normalized(),Vector3.UP)*(2.2+tempo*0.16))
		steht = steht+1 if tempo<0.5 and i>120 else 0
		if steht>60*12:
			break
		if i>60:
			var t := strahl(p,1.0)
			var hoch: float = p.y-t.position.y if not t.is_empty() else 9.0
			if hoch>luft:
				luft = hoch
				flug = p.round()
			if nah>quer and bester>1:
				quer = nah
				wo = p.round()
			sprung = maxf(sprung,n.rest-rest_alt)
		rest_alt = n.rest
		if i%1200==0:
			print("  %3d s %s rest=%d m v=%.0f" % [i/60,p.round(),roundi(n.rest),tempo])
	_achse("vorwaerts","rueckwaerts",0.0)
	_achse("links","rechts",0.0)
	pruefe("Ankunft in Unterdießen",angekommen,[auto.global_position.round(),roundi(gefahren),roundi(rest0)])
	pruefe("Angezeigte Strecke stimmt",absf(gefahren-rest0)<rest0*0.06,[roundi(gefahren),roundi(rest0)])
	pruefe("Restweg springt nicht",sprung<30.0,sprung)
	pruefe("Linie liegt auf der Straße",quer<5.0,[quer,wo])
	pruefe("Route bleibt beim Folgen stehen",w.karte.navi.berechnet<25,w.karte.navi.berechnet)
	pruefe("Wagen bleibt am Boden",luft<1.5,[luft,flug])
	pruefe("Markierung nach Ankunft gelöscht",not w.karte.markierung.is_finite())
	await warte(60)
	pruefe("Ankunft bleibt kurz stehen",n.titel=="Ziel erreicht",n.titel)
	# Abseits der Route neu rechnen, im Feld wieder ehrlich Luftlinie zeigen.
	auto.freeze = true
	w.karte.markierung = HOF
	for e: Array in [[Vector3(-3100,62,7757),true],[Vector3(-3342,62,7700),true],[Vector3(-2900,60,6400),false]]:
		var vorher: int = w.karte.navi.berechnet
		auto.global_position = e[0]
		await warte(200)
		pruefe("Nach Versetzen %s" % e[0],n.titel!="Ziel erreicht" and w.karte.navi.berechnet>vorher and (n.titel!="Luftlinie")==e[1] and (n.route.size()>1)==e[1],[w.karte.navi.berechnet-vorher,n.titel,roundi(n.rest)])


## Die Karten führen auch zu Fuß und in der Außenansicht, im Auftrag und ohne Cockpit.
func _karten() -> void:
	var karte = w.karte
	var figur = w.spieler
	var platz: Vector3 = w.polizei._knoten[w.polizei._naechster_knoten(PLATZ)]
	hin(platz+Vector3.UP*2,platz+Vector3.BACK*20)
	figur.global_position = platz+Vector3.UP
	await warte(60)
	pruefe("Ohne Ziel keine Linie",karte.navi.route.is_empty() and not karte._ziel().is_finite())
	karte.schalte_vollkarte(true)
	karte._setze_marke(karte._auf_vollkarte(HOF))
	for i in 5:
		await process_frame
	var r: PackedVector3Array = karte.navi.route
	pruefe("Linie erscheint sofort auf der großen Karte",r.size()>300 and _flach(r[-1]-HOF)<20.0,[r.size(),roundi(karte.navi.rest(figur.global_position))])
	if bild!="":
		await _knips("karte_stadt")
	karte.schalte_vollkarte(false)
	await warte(20)
	if bild!="":
		await _knips("mini_stadt")
	# Hoch über der Stadt gibt es keine Straßenroute.
	figur.global_position = platz+Vector3(40,90,0)
	await warte(250)
	pruefe("Im Flug keine Straßenroute",karte.navi.route.is_empty(),karte.navi.route.size())
	figur.global_position = platz+Vector3.UP
	await warte(250)
	pruefe("Nach der Landung wieder Route",karte.navi.route.size()>300)
	karte.markierung = Vector3.INF
	for i in 4:
		await process_frame
	pruefe("Löschen entfernt die Linie",karte.navi.route.is_empty())
	# Ankunft zu Fuß löscht die Markierung auch ohne Cockpit.
	karte.markierung = platz+Vector3(5,0,0)
	for i in 4:
		await process_frame
	pruefe("Ankunft löscht die Markierung",not karte.markierung.is_finite())
	# Auftrag: Linie zum Ziel, danach weg.
	var a = w.auftraege
	a._akt_ziel = 0
	a._frist = a._jetzt()+900.0
	a.unterwegs = true
	for i in a._ziele.size():
		if _flach(a._ziele[i].ort-platz)>300.0:
			a._akt_ziel = i
			break
	await warte(250)
	r = karte.navi.route
	pruefe("Auftrag zeigt die Linie",r.size()>3 and _flach(r[-1]-a.ziel_ort())<1.0,[r.size(),a.hole_zielname()])
	if bild!="":
		await _knips("mini_auftrag")
	a.unterwegs = false
	for i in 4:
		await process_frame
	pruefe("Nach dem Auftrag ist sie weg",karte.navi.route.is_empty())


func _knips(name: String) -> void:
	for i in 4:
		await process_frame
	root.get_texture().get_image().save_png(bild+name+".png")


func _ansichten() -> void:
	var von := _axe(7260)
	var vor := (_axe(7290)-von).slide(Vector3.UP).normalized()
	for e: Array in [["b17",von,vor],["bahnuebergang",Vector3(-2195,57.9,7594.5),Vector3(-1,0,0.36).normalized()],["ort",Vector3(-3180,72,7746),Vector3(-1,0,-0.12).normalized()]]:
		await _einsteigen(e[1],e[2])
		w.karte.markierung = HOF
		await warte(40)
		root.get_texture().get_image().save_png(bild+e[0]+".png")
		w.cockpit.atlas.get_texture().get_image().save_png(bild+e[0]+"_navi.png")
		if e[0]=="bahnuebergang":
			k.current = true
			k.look_at_from_position(Vector3(-2224,62,7600),Vector3(-2240,58,7612))
			await warte(30)
			root.get_texture().get_image().save_png(bild+"luecke.png")
	w.karte.schalte_vollkarte(true)
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png(bild+"karte.png")
	w.karte.schalte_vollkarte(false)
