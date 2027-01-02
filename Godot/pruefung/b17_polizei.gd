extends "res://pruefung/b17.gd"
## Polizei auf der B 17: Netz, Verfolgung im eigenen Wagen, Zugriff beim Anhalten, Sperre, Suche.
##   --testkonto --kein-mausfang --spielbeginn=frei --nur=netz|jagd|naht|sperre --saat=17   --bild=ORDNER/
var pol
var saat := 17


func _lauf() -> void:
	var wahl := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--nur="):
			wahl = arg.trim_prefix("--nur=")
		if arg.begins_with("--saat="):
			saat = int(arg.trim_prefix("--saat="))
		if arg.begins_with("--bild="):
			bild = arg.trim_prefix("--bild=")
	change_scene_to_file("res://szenen/welt.tscn")
	await scene_changed
	w = current_scene
	w.drehbuch.automatisch = false
	while w.auto == null:
		await physics_frame
	s = w.sued.b17
	pol = w.polizei
	raum = w.get_world_3d().direct_space_state
	w.wetter.stunde = 14.5
	w.wetter.minuten_je_sekunde = 0
	w.spieler.set_physics_process(false)
	root.add_child(k)
	k.far = 5000
	k.fov = 62
	k.current = true
	seed(saat)
	if DisplayServer.get_name()=="headless":
		Engine.physics_ticks_per_second *= 3
		Engine.time_scale = 3.0
		Engine.max_physics_steps_per_frame = 24
	if wahl in ["","netz"]:
		_netz()
	if wahl in ["","jagd"]:
		await _jagd(2,false)
	if wahl in ["","naht"]:
		await _jagd(2,false,Vector3(-1056,39,2225))
	if wahl in ["","sperre"]:
		await _jagd(4,true)
	print("B17P Fehler=",fehler)
	quit(mini(fehler,1))


func _weit(r: PackedVector3Array) -> float:
	var m := 0.0
	for i in range(1,r.size()):
		m += r[i].distance_to(r[i-1])
	return m


func _netz() -> void:
	var platz := Vector3(-10,8,1)
	var orte := {"B 17 Mitte":Vector3(-1300,37,4120),"Unterdießen":Vector3(-2090,56,7567),"Südrand":Vector3(-1440,60,8960),"LL 18 Ost":Vector3(-1470,50,7624)}
	for n in orte:
		for r in [pol.route(platz,orte[n]),pol.route(orte[n],platz)]:
			var luft: float = platz.distance_to(orte[n])
			pruefe("Weg "+n,r.size()>20 and _weit(r)<luft*1.6,[r.size(),roundi(_weit(r)),roundi(luft)])
	# Jeder Knoten erreichbar und mit Rückweg, außer den Stummeln am Kartenrand der Daten.
	var a := 0
	var b := 0
	var start: int = pol._naechster_knoten(platz)
	for i in range(pol.netz_stadt,pol._knoten.size()):
		a += int(pol._pfad(start,i).is_empty())
		b += int(pol._pfad(i,start).is_empty())
	pruefe("Alle Knoten hin und zurück",a==0 and b==0,[pol._knoten.size()-pol.netz_stadt,a,b])
	pruefe("Stadtnetz unverändert",pol.netz_knoten().size()==pol.netz_stadt)


func _foto(n: String, auf: Vector3, von: Vector3) -> void:
	if bild == "":
		return
	k.look_at_from_position(von,auf)
	for i in 6:
		await process_frame
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png(bild+n+".png")


## Wie weit die Flucht nach links muss, um einen langsameren Wagen zu überholen.
func _ausweichen(a) -> float:
	var vor: Vector3 = -a.global_basis.z
	var frei := true
	var voraus := false
	for x in get_nodes_in_group("verkehrsauto"):
		if x.geparkt:
			continue
		var d: Vector3 = x.position_jetzt()-a.global_position
		var weit := d.dot(vor)
		if weit>0.0 and weit<230.0 and x.vorwaerts().dot(vor)<-0.3:
			frei = false
		elif weit>-9.0 and weit<55.0 and x.vorwaerts().dot(vor)>0.3 and not x.polizei:
			voraus = true
	return 3.7 if voraus and frei else 0.0


## Abstand zur Mitte der nächsten gebauten Straße, auch Rampen zählen. Punkte alle 4 m.
func _zur_strasse(ort: Vector3) -> float:
	if ort.z<2200.0:
		return 0.0
	var weit := INF
	for z: Dictionary in s.B17.plan().zuege:
		for i in z.h.size():
			weit = minf(weit,Vector2(z.p[i*2]*0.01-ort.x,z.p[i*2+1]*0.01-ort.z).length_squared())
	return sqrt(weit)


## Fahrbahn unter einem Streifenwagen, ohne die Wagen selbst.
func _boden(ort: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(ort+Vector3.UP*2.5,ort-Vector3.UP*4,1)
	var ohne: Array[RID] = []
	for a in get_nodes_in_group("verkehrsauto"):
		ohne.append(a.get_rid())
	ohne.append(w.auto.get_rid())
	q.exclude = ohne
	return raum.intersect_ray(q)


func _jagd(sterne: int, sperren: bool, start := Vector3(-1165,38,3250)) -> void:
	var r: RefCounted = s._regelung
	hin(start,start+Vector3(-15,-3,100))
	await warte(200)
	var a = w.auto
	var m: float = r.meter[r.naechster(start,0,r._sued)]
	var hier := _punkt(r,m)
	var boden := Time.get_ticks_msec()+60000
	while Time.get_ticks_msec()<boden and strahl(hier[0],4.0).is_empty():
		await warte(10)
	a.freeze = true
	a.global_transform = Transform3D(Basis.looking_at(hier[1],Vector3.UP),hier[0]+Vector3.UP*0.8)
	a.linear_velocity = Vector3.ZERO
	await warte(5)
	a.freeze = false
	w._steige_ein(a)
	await warte(30)
	pol.pausiert = false
	pol.setze_sterne(sterne)
	var orte := {}
	var groesster := 0.0
	var sprung := 0.0
	var nah := INF
	var daneben := 0.0
	var zu_fuss := 0
	var tiefe := 0.0
	var gesehen := 0
	var takte := 0
	var stand := 0.0
	var sperr_da := false
	var sperr_weit := 0.0
	var festnahmen: int = pol.festnahmen
	var ende := 75 if not sperren else 55
	if bild!="":
		ende = 38
	var fotos := 0
	for i in ende*20:
		await warte(9)
		m = r.meter[r.naechster(a.global_position,0,r._sued)]
		var v: float = a.linear_velocity.length()
		var ziel := _punkt(r,m+8.0+v*0.7)
		ziel[0] -= Vector3(-ziel[1].z,0,ziel[1].x)*(_ausweichen(a) if a.global_position.z>3250.0 else 0.0)
		var d: Vector3 = a.global_basis.inverse()*(ziel[0]-a.global_position)
		var lenk := clampf(atan2(d.x,-d.z)*2.2,-1.0,1.0)
		for t in ["links","rechts","vorwaerts","rueckwaerts"]:
			Input.action_release(t)
		Input.action_press("rechts" if lenk>0 else "links",absf(lenk))
		var halt := not sperren and i>ende*20*0.62
		var soll := 0.0 if halt else 27.0
		if v<soll:
			Input.action_press("vorwaerts",1.0)
		elif halt and v>1.0:
			Input.action_press("rueckwaerts",0.8)
		if not halt and i>40 and i%20==0 and v<1.0:
			var nahe := []
			for x in get_nodes_in_group("verkehrsauto"):
				if not x.geparkt and x.position_jetzt().distance_to(a.global_position)<12.0:
					nahe.append([x.modell,x.polizei,(a.global_basis.inverse()*(x.position_jetzt()-a.global_position)).round()])
			print("  Flucht steht: ",a.global_position.snapped(Vector3.ONE*0.1)," Räder=",a._raeder.filter(func(e): return e.is_in_contact()).size()," ziel=",d.round()," ",nahe)
		k.look_at_from_position(a.global_position+a.global_basis.z*11.0+Vector3.UP*4.0,a.global_position+Vector3.UP)
		w.sued.bahn.damm.lade_bei(a.global_position)
		s.lade_bei(a.global_position)
		takte += 1
		gesehen += int(pol.wird_gesehen())
		for x in pol._streifen:
			var p = x["auto"]
			if not is_instance_valid(p) or p.geparkt or not x["im_einsatz"]:
				orte.erase(p)
				continue
			var ort: Vector3 = p.position_jetzt()
			if orte.has(p):
				# Über 100 m: abgezogen und neu eingesetzt, keine Fahrt.
				if ort.distance_to(orte[p])<100.0:
					sprung = maxf(sprung,ort.distance_to(orte[p]))
					# Neun Schritte zu 1/60 s. Der Einzelschritt beim Einsetzen enthält den Spurversatz.
					groesster = maxf(groesster,ort.distance_to(orte[p])/0.15)
				if v>15.0 and p.geschwindigkeit_ms().length()<1.0:
					stand += 0.05
			orte[p] = ort
			nah = minf(nah,ort.distance_to(a.global_position))
			if ort.distance_to(a.global_position)<120.0:
				var g := _boden(ort)
				if not g.is_empty():
					tiefe = maxf(tiefe,absf(g.position.y-ort.y))
				if v>15.0:
					daneben = maxf(daneben,_zur_strasse(ort))
		if v>12.0:
			for x in get_nodes_in_group("fusspolizei"):
				zu_fuss += int(x.global_position.distance_to(a.global_position)>75.0 or i<20)
		if pol.sperre_steht:
			if not sperr_da:
				sperr_weit = pol.sperr_ort.distance_to(a.global_position)
			sperr_da = true
			if bild!="" and fotos==0 and pol.sperr_ort.distance_to(a.global_position)<45.0:
				fotos = 1
				await _foto("sperre",pol.sperr_ort,a.global_position+Vector3.UP*4.0+a.global_basis.z*9.0)
		if bild!="" and not sperren and fotos<5 and nah<60.0 and i%70==0:
			fotos += 1
			await _foto("jagd%d"%fotos,a.global_position-a.linear_velocity.normalized()*12.0,a.global_position+a.linear_velocity.normalized()*14.0+Vector3.UP*4.0)
		if i%100==0:
			print("  t=%d v=%.0f m/s ort=%s sterne=%d %s" % [i/20,v,a.global_position.round(),pol.sterne,pol.debug_streifen()])
		if pol.festnahmen>festnahmen:
			break
	for t in ["links","rechts","vorwaerts","rueckwaerts"]:
		Input.action_release(t)
	pruefe("Streife holt auf der B 17 auf",nah<30.0,nah)
	pruefe("Streife fährt Landstraßentempo",groesster>28.0 and groesster<65.0,groesster)
	pruefe("Kein Sprung",sprung<8.5,sprung)
	pruefe("Räder auf der Straße",tiefe<0.6,tiefe)
	pruefe("Bleibt auf der Fahrbahn",daneben<5.0,daneben)
	pruefe("Kein Stillstand während der Flucht",stand<6.0,stand)
	pruefe("Niemand zu Fuß in voller Fahrt",zu_fuss==0,zu_fuss)
	pruefe("Sichtkontakt",gesehen>takte*0.35,[gesehen,takte])
	if sperren:
		pruefe("Sperre voraus",sperr_da and sperr_weit>350.0,sperr_weit)
	else:
		pruefe("Festnahme nach dem Anhalten",pol.festnahmen>festnahmen)
	pol.setze_sterne(0)
