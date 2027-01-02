extends Node

# Vollständige Spielprobe mit den echten Bewegungs- und Interaktionseingaben.
var w
var bilder := ""
var anzahl := 0
var fehler := 0

func _test(was: String, ok: bool) -> void:
	anzahl+=1
	if not ok: fehler+=1
	print("MORGEN ",was," ok=",ok)

func _warte(frames: int) -> void:
	for i in frames: await get_tree().physics_frame

func _foto(name: String) -> void:
	if bilder.is_empty(): return
	await _warte(30)
	await RenderingServer.frame_post_draw
	var foto:=get_viewport().get_texture().get_image()
	_test("Bild "+name,foto.save_png(bilder+name+".png")==OK)

func _taste(code: int) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await _warte(2)
	var los:=e.duplicate() as InputEventKey
	los.pressed=false
	Input.parse_input_event(los)
	Input.flush_buffered_events()
	await _warte(4)

func _ziel(x: float,z: float) -> void:
	for i in 440:
		var pos: Vector3=w.figuren[w.aktiv].position
		var d:=Vector2(x-pos.x,z-pos.z)
		if d.length()<0.18: break
		d=d.normalized()
		for a in ["li","re","vor","zur"]: Input.action_release("haus_"+a)
		Input.action_press("haus_re" if d.x>0 else "haus_li",absf(d.x))
		Input.action_press("haus_zur" if d.y>0 else "haus_vor",absf(d.y))
		await get_tree().physics_frame
	for a in ["li","re","vor","zur"]: Input.action_release("haus_"+a)
	await _warte(11)
	var hier: Vector3=w.figuren[w.aktiv].position
	if Vector2(hier.x-x,hier.z-z).length()>0.62:
		print("WEG FEHLT ",x," ",z," erreicht ",hier," Phase ",w.phase)
		_test("Weg "+str(w.phase),false)

func _treppe(welche: String) -> void:
	await _taste(KEY_E)
	_test("Treppenhaus "+welche,w._raum()==w.GANG)
	Input.action_press("haus_vor")
	await _warte(120)
	if welche=="Ei":
		Input.action_release("haus_vor")
		await _foto("Treppe")
		var etappe: Vector3=w.figuren[0].position
		w.speichern()
		w.laden()
		_test("Auf der Treppe geladen",w._raum()==w.GANG and w.figuren[0].position.is_equal_approx(etappe) and w.unten.teller.get_parent()==w.figuren[0])
		Input.action_press("haus_vor")
	for i in 600:
		if w._raum()!=w.GANG: break
		await get_tree().physics_frame
	Input.action_release("haus_vor")
	await _warte(8)
	_test("Drei Etagen "+welche,w._raum()==w.OG)
	await _ziel(2.49,1.56)
	await _ziel(0.82,1.56)
	await _taste(KEY_E)

func _auftakt() -> void:
	await _foto("Morgen")
	await _ziel(-3.06,0.89)
	await _taste(KEY_E)
	_test("Bogen",w.phase==w.S.STIFT)
	await _taste(KEY_3)
	await _ziel(-0.02,-1.69)
	await _taste(KEY_E)
	_test("Bini schreibt",w.aktiv==2 and w.phase==w.S.PFANNE)
	await _taste(KEY_TAB)
	await _ziel(2.29,-1.79)
	await _ziel(-2.51,-1.79)
	await _taste(KEY_E)
	_test("Susn nimmt Pfanne",w.aktiv==3 and w.phase==w.S.AUF and w.kuechen[0]._pfanne.position.x>0.6)
	await _taste(KEY_1)
	await _ziel(-2.28,1.78)
	await _ziel(2.35,1.82)
	await _ziel(3.12,-1.33)
	Input.action_press("haus_hoch")
	await _warte(27)
	Input.action_release("haus_hoch")
	var marke: float=w.stock
	await _foto("Aufzug")
	_test("Aufzug bremst",marke>0 and marke<1 and is_equal_approx(marke,w.stock))
	await _taste(KEY_F)
	await _ziel(1.82,-1.81)
	await _warte(207)
	_test("Zenta quittiert",w.phase==w.S.AB and w.stock==3)
	await _ziel(3.12,-1.33)
	Input.action_press("haus_runter")
	await _warte(166)
	Input.action_release("haus_runter")
	_test("Rückfahrt",w.phase==w.S.WIDERSPRUCH and w.stock==0 and w.unten.schluessel.visible)
	await _ziel(2.24,-1.84)
	await _ziel(-2.38,-1.83)
	await _ziel(-3.01,-0.46)
	await _taste(KEY_E)
	await _taste(KEY_2)
	_test("Versiegelt, Basti übernimmt",w.phase==w.S.SCHLUESSEL and w.aktiv==1 and w.unten.plombe.visible)
	await _ziel(-2.42,1.78)
	await _ziel(3.75,1.72)
	await _ziel(3.98,0.72)
	await _treppe("Schlüssel")
	_test("Wahl frei",w.phase==w.S.WAHL and w.uhr>=960 and w.uhr<970)
	await _taste(KEY_1)
	await _taste(KEY_B)
	var stand: float=w.uhr
	await _warte(19)
	_test("Lesepause",w.buch and w.uhr==stand)
	await _taste(KEY_B)

func _ei() -> void:
	await _ziel(-2.37,1.7)
	await _ziel(0.69,1.49)
	await _foto("Wahl")
	await _taste(KEY_E)
	_test("Tablett",w.phase==w.S.TRAGEN and w.unten.teller.get_parent()==w.figuren[0])
	await _ziel(3.68,1.49)
	await _treppe("Ei")
	_test("Abgestellt",w.phase==w.S.TEILEN and w.oben.teller.visible)
	await _foto("Fruehstueck")
	await _taste(KEY_E)
	_test("Frühstück",w.phase==w.S.ENDE and w.weg=="ei" and w.geld==38 and w.gespeichert)
	await _foto("ZweiTeller")
	_test("Tobi sitzt bei Zenta",w._sitzt() and w.oben.zweiter_teller.is_visible_in_tree())
	await _taste(KEY_B)
	await _foto("ZettelEi")
	await _taste(KEY_B)
	w.laden()
	_test("Einladung geladen",w.geld==38 and w.rueckseite()[0]=="Morgen zwei Eier." and w._raum()==w.OG)
	await _ziel(3.57,1.66)
	await _taste(KEY_E)
	_test("Tobi steht auf und verlässt die Küche",not w._sitzt() and w._raum()==w.GANG)

func _haus() -> void:
	await _taste(KEY_E)
	for i in 97:
		if w.tritt<=0: break
		await get_tree().physics_frame
	await _warte(13)

func _strassennetz() -> void:
	# Das Volumen eines Pkw auf der ganzen Hinfahrt und über alle fünf Brücken
	# prüfen, einschließlich der Übergänge zwischen Stadt und Land.
	var welt: PhysicsDirectSpaceState3D=w.get_world_3d().direct_space_state
	var probe:=PhysicsShapeQueryParameters3D.new()
	var kiste:=BoxShape3D.new()
	kiste.size=Vector3(1.95,1.47,4.7)
	probe.shape=kiste
	probe.collision_mask=1
	probe.exclude=[w.frei.wagen.get_rid(),w.haus.busform.get_rid()]
	var boden:=PhysicsRayQueryParameters3D.new()
	boden.collision_mask=1
	boden.exclude=probe.exclude
	var strecke: Curve3D=w.linie.weg
	var geprueft:=0
	var blockiert:=0
	for i in 6:
		var ende:=int(w.linie.marken[5]) if i==0 else 2140
		for m in range(0,ende,2):
			var p:=strecke.sample_baked(m) if i==0 else Vector3(150-m,0,w.STADT.ACHSEN[i-1]-2.75)
			var vor:=strecke.sample_baked(m+1)-p if i==0 else Vector3.LEFT
			probe.transform=Transform3D(Basis.looking_at(vor),p+Vector3.UP*0.81)
			boden.from=p+Vector3.UP*0.2
			boden.to=p-Vector3.UP*0.27
			geprueft+=1
			if not welt.intersect_shape(probe,1).is_empty() or welt.intersect_ray(boden).is_empty():
				if blockiert<5: print("Unpassierbar bei ",p)
				blockiert+=1
	print("STRASSE Positionen ",geprueft," blockiert ",blockiert)
	_test("Durchfahrt und Boden",geprueft>8400 and blockiert==0)

func _auto() -> void:
	await _ziel(-3.92,0.84)
	await _haus()
	_test("Ausgang ohne Szenenwechsel",w._raum()==w.BUS and w.aktiv==0)
	_test("Betrieb an der 102",w.autos.bewegt>0 and w.alltag.gehende>0 and w.alltag.fahrende>0)
	_strassennetz()
	await _foto("Eingang")
	await _ziel(6.32,2.38)
	await _ziel(16.34,1.34)
	await _ziel(16.34,-0.23)
	await _foto("Riedl")
	await _taste(KEY_E)
	_test("Einsteigen Riedl",w.frei.aktiv)
	if not w.frei.aktiv: return
	var startort: Vector3=w.frei.wagen.global_position
	Input.action_press("gas")
	await _warte(153)
	_test("Reifenantrieb",w.frei.kmh()>17 and w.frei.wagen.global_position.distance_to(startort)>5)
	await _foto("Stadt")
	Input.action_release("gas")
	await _taste(KEY_E)
	_test("Kein Ausstieg bei Tempo",w.frei.aktiv)
	Input.action_press("bremse")
	for i in 280:
		if w.frei.kmh()<1: break
		await get_tree().physics_frame
	Input.action_release("bremse")
	await _warte(6)
	await _taste(KEY_E)
	_test("Ausstieg Riedl",not w.frei.aktiv and w.figuren[0].position.distance_to(w.frei.wagen.position)<3.0)

# Auch während der Eingaben, der Bildaufnahmen und des Ladens jeden Takt prüfen.
var vorige_uhr:=0.0
var voriger_ort:=Vector3.ZERO
var luecken:=0

func _takt() -> void:
	var sprung: float=w.uhr-vorige_uhr
	var ort: Vector3=w.linie.position_bus()
	if sprung < -0.00001 or sprung>1.0/Engine.physics_ticks_per_second+0.00001 or ort.distance_to(voriger_ort)>0.55:
		luecken+=1
	vorige_uhr=w.uhr
	voriger_ort=ort

func _fahrt(bis: int) -> void:
	var l=w.linie
	vorige_uhr=w.uhr
	voriger_ort=l.position_bus()
	luecken=0
	get_tree().physics_frame.connect(_takt)
	var start: float=w.uhr
	var startmeter: float=l.meter
	var letzte: Vector3=l.position_bus()
	var laengster:=0.0
	var laden:=false
	var fotos: Dictionary={1:"Moosrain",2:"Bahnhof",3:"Nordfahrt",4:"Auen",5:"Eisenried",6:"Wende",8:"Rueckfahrt"}
	var grenze:=0
	var sekunden:=0.0
	await _taste(KEY_E)
	_test("Abfahrt freigegeben "+str(bis),l.modus==l.ZU)
	var zustieg: int=l.zustieg
	var erste_abfahrt:=false
	var passagier:=false
	var kurve:=false
	var landblick:=false
	while grenze<65000:
		grenze+=1
		await get_tree().physics_frame
		var jetzt: Vector3=l.position_bus()
		laengster=maxf(laengster,jetzt.distance_to(letzte))
		letzte=jetzt
		if l.modus==l.HALT:
			_test("Halt %d  ·  %s  ·  %.1f m" % [l.teil,l.HALTE[l.teil],l.meter],is_zero_approx(l.tempo) and absf(l.meter-l.marken[l.teil])<0.02)
			if l.teil==1 or l.teil==5: await _foto("Halt"+str(l.teil))
			await _taste(KEY_E)
			if l.teil==bis:
				await _warte(128)
				break
			if l.teil==2: await _foto("Einstieg")
		if l.modus!=l.ROLLT: continue
		if not erste_abfahrt and l.meter-startmeter>1:
			_test("Abfahrt "+str(bis),l.meter>startmeter and not w.figuren[0].visible and l.begleiter.visible and l.tempo>0)
			erste_abfahrt=true
		if l.teil==2 and not passagier:
			_test("Platz für Zustieg",l.gaeste[0].get_parent()==w.aussen.bus and l.gaeste[0].visible)
			passagier=true
		if l.teil==3 and not kurve and l.meter>1181:
			await _foto("Kurve")
			kurve=true
			letzte=l.position_bus()
		if l.teil==5 and not landblick and l.meter>4310:
			await _taste(KEY_V)
			await _foto("Landstrasse")
			await _taste(KEY_V)
			await _taste(KEY_V)
			await _taste(KEY_V)
			landblick=true
			letzte=l.position_bus()
		if not laden and l.teil==1 and l.meter>90:
			await _taste(KEY_B)
			var pos: float=l.meter
			var u: float=w.uhr
			await _warte(31)
			_test("Lesepause im Bus",pos==l.meter and w.uhr==u)
			w.laden()
			_test("Bus geladen",w.phase==w.S.FAHRT and absf(pos-l.meter)<0.001 and absf(u-w.uhr)<0.001)
			await _taste(KEY_F)
			await _warte(55)
			_test("Manuell bremsen",l.selbst and l.tempo<13)
			Input.action_press("haus_vor")
			await _warte(66)
			Input.action_release("haus_vor")
			_test("Manuell Gas",l.tempo>11)
			await _taste(KEY_F)
			laden=true
			letzte=l.position_bus()
			continue
		if fotos.has(l.teil) and l.meter-l.marken[l.teil-1]>[0,192,186,170,490,2504,138,290,220][l.teil]:
			if l.teil==2: await _taste(KEY_V)
			if l.teil==4: await _taste(KEY_V)
			if l.teil==5:
				await _taste(KEY_V)
				await _taste(KEY_V)
			await _foto(fotos[l.teil])
			fotos.erase(l.teil)
			letzte=l.position_bus()
		sekunden+=1.0/60
	get_tree().physics_frame.disconnect(_takt)
	_test("Zeit und Ort in jedem Takt stetig "+str(bis),luecken==0)
	print("LINIE Fahrt ",bis," Strecke ",l.meter-startmeter," m Spielzeit ",w.uhr-start," s max. Schritt ",laengster)
	_test("Lückenlose Fahrt "+str(bis),l.teil==bis and l.meter-startmeter>6000 and laengster<0.55 and w.uhr-start>sekunden and w.uhr-start<sekunden+60 and l.zustieg-zustieg==4)

func _bus() -> void:
	await _ziel(-3.92,0.84)
	await _haus()
	_test("Zur Haltestelle",w._raum()==w.BUS)
	await _ziel(3.44,3.98)
	await _haus()
	_test("Rückweg noch offen",w._raum()==w.EG and w.phase==w.S.WAHL and w.weg.is_empty())
	await _ziel(-3.92,0.84)
	await _haus()
	await _ziel(2.71,0.88)
	await _foto("Werkbus")
	await _ziel(-11.98,1.98)
	await _ziel(-11.98,-11.99)
	await _ziel(-2.39,-11.95)
	await _taste(KEY_E)
	_test("Fahrgast steigt ein",w.phase==w.S.FAHRT)
	_test("Genau ein Fahrzeugverkehr",w.verkehr.visible and not w.autos.visible and w.autos.sichtbar==0 and w.alltag.visible)
	if w.phase!=w.S.FAHRT: return
	await _warte(90)
	_test("Warten auf 06:18",w.linie.modus==w.linie.BEREIT and w.uhr<1080)
	await _foto("Abfahrt")
	for i in 7320:
		if w.uhr>=1080: break
		await get_tree().physics_frame
	_test("Zeit läuft bis Abfahrt",w.uhr>=1080 and w.uhr<1081)
	await _fahrt(5)
	_test("Am Schichttor",w.phase==w.S.TOR and w.geld==38)
	_test("Schichtwechsel in Eisenried",w.autos.bewegt>0 and w.alltag.gehende>0 and w.alltag.fahrende>0)
	if w.phase!=w.S.TOR: return
	await _ziel(-1192.5,-5015.0)
	await _foto("Schichttor")
	await _ziel(-1187.4,-5020.14)
	await _taste(KEY_E)
	_test("Zeituhr",w.phase==w.S.RUECKWEG and w.geld==38)
	await _ziel(-1191.8,-5009.0)
	await _ziel(-1193.95,-5008.56)
	await _taste(KEY_E)
	await _warte(85)
	if w.phase!=w.S.FAHRT:
		_test("Rückfahrt startet",false)
		return
	await _fahrt(10)
	_test("Dienstschluss",w.phase==w.S.HEIMKEHR and w.geld==38)
	_test("Nach der Rückkehr",w.autos.bewegt>0 and not w.verkehr.visible)
	if w.phase!=w.S.HEIMKEHR: return
	await _ziel(3.39,3.86)
	await _haus()
	await _ziel(-2.6,1.5)
	await _ziel(-0.49,1.52)
	await _taste(KEY_E)
	_test("Beitrag",w.phase==w.S.ENDE and w.weg=="bus" and w.geld==50 and w.gespeichert)
	w.laden()
	await _taste(KEY_E)
	await _foto("ZettelBus")
	_test("Nur einmal eingezahlt",w.geld==50 and w.rueckseite()[0]=="Oda ist beim Kaffee")
	await _taste(KEY_B)
	await _taste(KEY_2)
	await _foto("Nachtschicht")
	_test("Oda bei Zenta",w._raum()==w.OG and w.oda.is_visible_in_tree() and w.oben.teller.is_visible_in_tree())

func start(welt: Node3D) -> void:
	w=welt
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bilder="): bilder=arg.trim_prefix("--bilder=")
	_test("Testkonto",w.konto.ends_with("_probe.json"))
	_test("Maus frei",Input.mouse_mode==Input.MOUSE_MODE_VISIBLE)
	_test("Vier Figuren",w.figuren.size()==4 and w.aktiv==0)
	# Erst nach dem ersten Bild Eingaben schicken. Das Laden der Materialien
	# kann mehrere Physiktakte im selben gerenderten Bild nachholen.
	await RenderingServer.frame_post_draw
	await _warte(12)
	var knopf:=InputEventJoypadButton.new()
	knopf.button_index=JOY_BUTTON_LEFT_SHOULDER
	knopf.pressed=true
	Input.parse_input_event(knopf)
	Input.flush_buffered_events()
	await _warte(5)
	_test("Gamepad wechselt zu Susn",w.aktiv==3 and w.hud.pad)
	var frei:=knopf.duplicate() as InputEventJoypadButton
	frei.pressed=false
	Input.parse_input_event(frei)
	Input.flush_buffered_events()
	await _taste(KEY_1)
	_test("Tastatur übernimmt",w.aktiv==0 and not w.hud.pad)
	await _warte(25)
	var t:=Time.get_ticks_msec()
	var a:=Engine.get_frames_drawn()
	await _warte(120)
	print("MORGEN MESSUNG fps=",1000.0*(Engine.get_frames_drawn()-a)/maxi(1,Time.get_ticks_msec()-t))
	await _auto()
	w.neu()
	await _warte(15)
	await _auftakt()
	if fehler==0:
		w.speichern()
		var pfad: String=w.konto
		w.konto="user://besenrein_102_probe_weg.json"
		await _ei()
		w.konto=pfad
		w.laden()
		_test("Wahl geladen",w.phase==w.S.WAHL and w._raum()==w.EG)
		w.konto="user://besenrein_102_probe_weg.json"
		await _bus()
		w.konto=pfad
		w.laden()
		# Nur die Wartezeit abkürzen. Der reguläre Physiktakt löst die Frist aus.
		w.uhr=1079.95
		await _warte(9)
		_test("Bus verpasst",w.phase==w.S.TRAGEN and w.geld==38 and w.weg=="ei")
		await _taste(KEY_N)
		await _taste(KEY_ENTER)
		_test("Neustart",w.phase==w.S.BOGEN and w.geld==38 and w.uhr==732)
	print("MORGEN ENDE pruefungen=",anzahl," fehler=",fehler)
	get_tree().quit(0 if fehler==0 else 1)
