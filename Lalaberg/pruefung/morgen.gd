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
	for i in 310:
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
	if hier.distance_to(Vector3(x,0,z))>0.62:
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

func _bus() -> void:
	await _ziel(-3.92,0.84)
	await _taste(KEY_E)
	_test("Zur Haltestelle",w._raum()==w.BUS)
	await _taste(KEY_E)
	_test("Rückweg noch offen",w._raum()==w.EG and w.phase==w.S.WAHL and w.weg.is_empty())
	await _taste(KEY_E)
	await _ziel(-1.22,0.88)
	await _foto("Werkbus")
	await _ziel(-2.39,0.01)
	await _taste(KEY_E)
	_test("Fahrgast steigt ein",w.phase==w.S.FAHRT)
	await _warte(140)
	_test("Abfahrt",w.aussen.bus.position.x<w.bus_start.x and not w.figuren[0].visible)
	await _warte(166)
	await _foto("Nachtschicht")
	_test("Oda bei Zenta",w._raum()==w.OG and w.oda.is_visible_in_tree() and w.oben.teller.is_visible_in_tree())
	await _warte(205)
	_test("Dienstschluss",w.phase==w.S.HEIMKEHR and w.geld==38)
	await _ziel(-2.61,1.52)
	await _ziel(-0.49,1.52)
	await _taste(KEY_E)
	_test("Beitrag",w.phase==w.S.ENDE and w.weg=="bus" and w.geld==50 and w.gespeichert)
	w.laden()
	await _taste(KEY_E)
	await _foto("ZettelBus")
	_test("Nur einmal eingezahlt",w.geld==50 and w.rueckseite()[0]=="Oda ist beim Kaffee")
	await _taste(KEY_B)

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
