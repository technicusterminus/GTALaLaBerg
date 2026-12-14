extends SceneTree
## Öffentliche Wege im Wohnhof und Stichproben zwischen Bgm.-Dr.-Hartmann-Straße und JWR.
const TEILSTRECKEN := {
	"Hartmannstraße": [Vector2(-1710.4, 85.0), Vector2(-1719.8, 59.4), Vector2(-1733.4, 21.2)],
	"Wohnhof": [Vector2(-1618.7,-38.0),Vector2(-1613.0,-21.5),Vector2(-1607.5,-5.0)],
	"Gehölzrand": [Vector2(-1592.2,-78.0),Vector2(-1594.8,-69.0),Vector2(-1597.2,-58.3),
		Vector2(-1597.0,-56.1),Vector2(-1595.1,-48.5),Vector2(-1591.6,-39.8)],
	"Schulzugang Platanenstraße": [Vector2(-1206.2,-310.0),Vector2(-1206.5,-315.0),
		Vector2(-1200.2,-316.0),Vector2(-1195.0,-316.6)]
}


func _initialize() -> void:
	_pruefe.call_deferred()


func _pruefe() -> void:
	var szene := Node3D.new()
	root.add_child(szene)
	current_scene = szene
	var welt: Node3D = load("res://szenen/welt.tscn").instantiate()
	szene.add_child(welt)
	welt.drehbuch.automatisch = false
	var fokus := Camera3D.new()
	fokus.position = Vector3(-1608, 29, -35)
	szene.add_child(fokus)
	fokus.make_current()
	welt.stadt.fokus = fokus
	var ende := Time.get_ticks_msec() + 35000
	while Time.get_ticks_msec() < ende:
		if welt.stadt.ist_geladen("S_N4_N1") and welt.stadt.ist_geladen("S_N4_P0") and welt.stadt.ist_geladen("S_N3_N1"):
			break
		await process_frame
	for i in 6:
		await physics_frame
	var katze_ok := false
	var anzahl := 0
	var einfahrten := 0
	var paar: Array[Passant] = []
	var startorte := {}
	var lampen: Array[SpotLight3D] = []
	for id in ["S_N4_N1","S_N4_P0"]:
		var sektor: Node3D = welt.stadt.wurzel_von(id)
		if sektor != null and sektor.has_node("FriedaWeberWohnhof"):
			var hof := sektor.get_node("FriedaWeberWohnhof")
			if id == "S_N4_N1":
				var tier = hof.get_node_or_null("Hauskatze102")
				katze_ok = tier != null and tier.pfad.size() == 7 and tier.katze.global_position.is_finite()
				var nummer := hof.get_node_or_null("Hausnummer102") as Label3D
				katze_ok = katze_ok and hof.reihengaerten == 7 and nummer != null and nummer.text == "102"
				katze_ok = katze_ok and nummer.global_position.x > tier.global_position.x + 10.0
				print("KATZE Eckgarten und Eingang Richtung REWE=", katze_ok)
			anzahl += hof.fronten
			einfahrten += hof.garagenzufahrten
			paar.append_array(hof._zaunpaar)
			for kind in hof.get_children():
				if kind is Passant:
					startorte[kind] = kind.global_position
				elif kind is SpotLight3D:
					lampen.append(kind)
	var ok := katze_ok and anzahl == 27
	var raum := szene.get_world_3d().direct_space_state
	const Hof := preload("res://scripts/frieda_weber.gd")
	var stufe := 0.0
	var proben := 0
	for tor in 9:
		var vorher := NAN
		for i in 17:
			var p: Vector2 = Hof.HOFANFANG + Hof.HOFRICHTUNG*((tor+0.5)*3.0) + Hof.HOFQUER*(0.8+i*0.25)
			var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x,29,p.y),Vector3(p.x,26,p.y),1)
			var kontakt := raum.intersect_ray(ray)
			if kontakt.is_empty():
				ok = false
				continue
			var hoehe: float = kontakt.position.y
			if is_finite(vorher):
				stufe = maxf(stufe,absf(hoehe-vorher))
			vorher = hoehe
			proben += 1
	ok = ok and proben == 153 and stufe < 0.065
	print("GARAGENHOF Tore=9 Bodenproben=",proben," Hoehensprung_cm=",snappedf(stufe*100,0.1))
	for name: String in TEILSTRECKEN:
		var punkte: Array = TEILSTRECKEN[name]
		var fehler := 0
		var strecke := 0.0
		var vorher := NAN
		for j in range(1,punkte.size()):
			var a: Vector2 = punkte[j-1]
			var b: Vector2 = punkte[j]
			var schritte := ceili(a.distance_to(b))
			strecke += a.distance_to(b)
			for n in range(1,schritte+1):
				var ort := a.lerp(b,float(n)/schritte)
				var q := PhysicsRayQueryParameters3D.create(Vector3(ort.x,48,ort.y),Vector3(ort.x,5,ort.y),1)
				var t := raum.intersect_ray(q)
				if t.is_empty():
					fehler += 1
					continue
				var y: float = t["position"].y
				if t["normal"].y < 0.73 or is_finite(vorher) and absf(y-vorher) > 0.45:
					print("BODENSPRUNG ", name, " bei ", ort, " Hoehe=", y, " zuletzt=", vorher)
					fehler += 1
				vorher = y
		print("WEGPROBE ",name," Meter=",snappedf(strecke,0.1)," Fehler=",fehler)
		ok = ok and fehler == 0
	welt.wetter.minuten_je_sekunde = 0.0
	welt.wetter.stunde = 12.0
	await create_timer(0.8).timeout
	var tag := lampen.all(func(l: SpotLight3D) -> bool: return not l.visible)
	welt.wetter.stunde = 23.0
	await create_timer(1.25).timeout
	var abend := lampen.all(func(l: SpotLight3D) -> bool: return l.visible and l.light_energy > 0.5)
	# Auch die beiden Nachbarn am Zaun haben echte Stand- und Gesprächsphasen.
	# Für jeden der fünf Wege Bewegung über den gesamten Besuch beobachten.
	var bewegt := {}
	var beobachte := func() -> void:
		for person: Passant in startorte:
			if person.global_position.distance_to(startorte[person]) > 0.4:
				bewegt[person] = true
	beobachte.call()
	physics_frame.connect(beobachte)
	var gespraech := false
	var normaler := startorte.keys().filter(func(p: Passant) -> bool: return not paar.has(p))
	if not normaler.is_empty():
		var nachbar: Passant = normaler[0]
		welt.spieler.aktiv(true)
		welt.spieler.set_physics_process(false)
		welt.spieler.global_position = nachbar.global_position + Vector3(-1.65,0,0.45)
		welt.hauptplatz_leben.fokus = welt.spieler
		fokus.position = welt.spieler.global_position + Vector3.UP*1.55
		fokus.look_at(nachbar.global_position + Vector3.UP*1.45)
		fokus.make_current()
		await physics_frame
		var taste := InputEventAction.new()
		taste.action = "ansprechen"
		taste.pressed = true
		welt._unhandled_input(taste)
		var gruss := nachbar.redet_mit(welt.spieler)
		await create_timer(1.12).timeout
		gespraech = gruss and nachbar.redet_mit(welt.spieler) and nachbar._gespraech_geste == "Reden"
	print("WOHNHOF_ANSPRACHE ",gespraech)
	welt.wetter.stunde = 14.0
	welt.hud.hide()
	welt.karte.hide()
	var plausch := false
	if paar.size()==2:
		var a := paar[0]
		var b := paar[1]
		var querprobe := PhysicsRayQueryParameters3D.create(a.weg.route[-1]+Vector3.UP*0.48,b.weg.route[-1]+Vector3.UP*0.48,1,[a.get_rid(),b.get_rid()])
		var treffer := raum.intersect_ray(querprobe)
		ok = ok and not treffer.is_empty() and treffer["collider"].name=="Nachbarzaun"
		var mitte := a.weg.route[-1].lerp(b.weg.route[-1],0.5)
		fokus.position = mitte+Vector3(-3.1,1.65,4.3)
		fokus.look_at(mitte+Vector3.UP*1.1)
		var frist := Time.get_ticks_msec()+47000
		var sprecher: Passant
		var wechsel := false
		while Time.get_ticks_msec()<frist:
			await physics_frame
			if a.redet_mit(b) and b.redet_mit(a):
				var jetzt := a if a._gespraech_geste=="Reden" else b
				if sprecher==null:
					sprecher = jetzt
				elif sprecher!=jetzt and not wechsel:
					wechsel = true
					for arg in OS.get_cmdline_user_args():
						if arg.begins_with("--zaunbild=") and DisplayServer.get_name()!="headless":
							await RenderingServer.frame_post_draw
							print("ZAUNBILD ",root.get_texture().get_image().save_png(arg.trim_prefix("--zaunbild=")))
			elif wechsel and a.global_position.distance_to(a.weg.route[-1])>0.65 and b.global_position.distance_to(b.weg.route[-1])>0.65:
				plausch = true
				break
	print("ZAUN_TEST WechselUndRueckweg=",plausch," Einfahrten=",einfahrten)
	var treppe_ok := await _laufe_hangtreppe(welt.spieler)
	physics_frame.disconnect(beobachte)
	var laufen := bewegt.size()
	ok = ok and treppe_ok
	ok = ok and lampen.size()==9 and tag and abend and laufen==5 and gespraech and plausch and einfahrten==3
	print("WOHNHOF_TEST Eingaenge=", anzahl, " NachbarnInBewegung=",laufen," Lampen=",lampen.size()," Tag=",tag," Abend=",abend," ok=",ok)
	welt.stadt.fokus = null
	while not welt.stadt._in_arbeit.is_empty():
		await process_frame
	szene.queue_free()
	await process_frame
	quit(0 if ok else 1)


func _laufe_hangtreppe(spieler: CharacterBody3D) -> bool:
	spieler.aktiv(true)
	spieler.set_physics_process(false)
	var unten := Vector3(-1591.2,24.88,-74.9)
	var oben := Vector3(-1596.6,27.14,-57.1)
	spieler.global_position = unten
	var dt := 1.0/Engine.physics_ticks_per_second
	var treppenkontakt := 0
	for ziel in [oben,unten]:
		var erreicht := false
		for j in Engine.physics_ticks_per_second*10:
			await physics_frame
			var d := Vector3(ziel)-spieler.global_position
			d.y = 0
			if d.length()<0.14:
				erreicht = absf(spieler.global_position.y-Vector3(ziel).y)<0.34
				break
			var abwaerts := minf(0.0,spieler.velocity.y)-9.81*dt
			spieler.velocity = d.normalized()*2.8+Vector3.UP*abwaerts
			spieler.move_and_slide()
			for k in spieler.get_slide_collision_count():
				if spieler.get_slide_collision(k).get_collider().name=="Hangtreppe":
					treppenkontakt += 1
					break
		if not erreicht:
			print("TREPPENLAUF Ziel verfehlt bei ",spieler.global_position)
			return false
	print("TREPPENLAUF Aufstieg und Abstieg, Kontaktframes=",treppenkontakt)
	return treppenkontakt>Engine.physics_ticks_per_second
