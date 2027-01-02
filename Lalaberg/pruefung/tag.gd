extends Node
## Die Prüfung versetzt ausschließlich die beobachtende Figur und die Uhr.
## Partnerwahl, Stopp, Dialog und Abschied laufen über die normale Stadt.
const Kurs:=preload("res://linie/kurs.gd")
const Stimmen:=preload("res://linie/plauderei.gd")
var w
var alltag
var auge:Camera3D
var bilder:=""
var anzahl:=0
var fehler:=0

func _test(grund:String,ok:bool) -> void:
	anzahl+=1
	if not ok: fehler+=1
	print("TAG ",grund," ok=",ok)

func _warte(n:int) -> void:
	for i in n: await get_tree().physics_frame

func _bild(name:String) -> void:
	if bilder.is_empty(): return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var foto:=get_viewport().get_texture().get_image()
	_test("Bild "+name,foto.save_png(bilder+name+".png")==OK)

func _blick(von:Vector3,nach:Vector3) -> void:
	auge.global_transform=Transform3D(Basis.IDENTITY,von).looking_at(nach)
	auge.make_current()

func _ort(p:Vector3,t:float) -> void:
	alltag.laden({"minute":t})
	w._ort(w.BUS,p)
	w.redezeit=0
	await _warte(12)

func _beobachten(ort:String,p:Vector3,minute:float) -> void:
	await _ort(p,minute)
	var r
	for i in 200:
		r=alltag.unterhaltung
		if r!=null and r.seit<0.7 and r.a.person.ort==ort: break
		await _warte(12)
	_test("Begegnung "+ort,r!=null and r.a.person.ort==ort and r.seit<0.8)
	if not r or r.seit>=0.8: return
	var a=r.a
	var b=r.b
	var abstand:float=a.modell.position.distance_to(b.modell.position)
	_test(ort+" in Rufweite",abstand>=1.0 and abstand<1.95 and a!=b)
	var achse:Vector3=(a.modell.position-b.modell.position).normalized()
	var seite:=achse.cross(Vector3.UP).normalized()
	if seite.dot(p-r.mitte)<0: seite=-seite
	if absf(achse.dot(p-r.mitte))<1.38 and p.distance_to(r.mitte)<4.8: seite=-seite
	var mitte:Vector3=r.mitte+Vector3.UP*0.67
	_blick(mitte+seite*3.65+Vector3.UP*0.62+achse*0.35,mitte)
	await _warte(67)
	var pos:Vector3=a.modell.position
	var anderer:Vector3=b.modell.position
	var richtung:Vector3=(anderer-pos).normalized()
	_test(ort+" Blickkontakt",(-a.modell.basis.z).dot(richtung)>0.93 and b.modell.basis.z.dot(richtung)>0.93)
	print("TAG WORTWECHSEL ",ort," ",a.person.name," / ",b.person.name," · ",r.text)
	_test(ort+" erste Stimme",r.sprecher()==a and r.teil()==0 and alltag.unterhaltung==r)
	await _bild(ort+"_1")
	await _warte(204)
	_test(ort+" Antwort im Stand",r.sprecher()==b and r.teil()==1 and a.modell.position.distance_to(pos)<0.04 and b.modell.position.distance_to(anderer)<0.04)
	await _bild(ort+"_2")
	await _warte(202)
	_test(ort+" dritte Zeile",r.sprecher()==a and r.teil()==2 and r.text.size()==3)
	await _bild(ort+"_3")
	await _warte(242)
	_test(ort+" Abschied",not a.partner and not b.partner and a.person.wartet_bis>alltag.zeit and b.person.wartet_bis>alltag.zeit)
	await _warte(204)
	_test(ort+" weitergegangen",a.modell.position.distance_to(pos)>0.5 or b.modell.position.distance_to(anderer)>0.5)

func _licht() -> void:
	var p:=Vector3(-1139,0,2.4)
	var namen:=["Frueh","Mittag","Abend","Nacht"]
	var aktiv:=[]
	var licht:=[]
	for i in 4:
		await _ort(p,[372,756,1158,1385][i])
		_blick(Vector3(-1147,1.83,-3.4),Vector3(-1117,1.52,10.4))
		aktiv.append(alltag.wege.size())
		licht.append(w.get_node("Morgensonne").light_color)
		print("TAG Leben ",namen[i]," ",alltag.wege.size()," wach, ",alltag.gehende," unterwegs")
		await _bild(namen[i])
		if i==0:
			var taste:=InputEventKey.new()
			taste.pressed=true
			taste.keycode=KEY_H
			w._unhandled_input(taste)
			_test("Tätigkeiten einblenden",w.hud.nachbarn)
			# Mitten auf dem Vorplatz, in der normalen Fußperspektive.
			w.kamera.make_current()
			w._ort(w.BUS,Vector3(-1118,0,10.05))
			await _warte(24)
			await _bild("Nachbarn")
			var pad:=InputEventJoypadButton.new()
			pad.pressed=true
			pad.button_index=JOY_BUTTON_DPAD_LEFT
			w._unhandled_input(pad)
			_test("Tätigkeiten ausblenden",not w.hud.nachbarn)
			w.hud.pad=false
	_test("Nachtschicht und Tagesdichte",aktiv[3]>0 and aktiv[1]>aktiv[3])
	_test("Abendrot und Mondlicht",licht[2].r>licht[2].b and licht[3].b>licht[3].r)
	var weg=alltag.wege.front()
	var nr:int=weg.person.nr
	var bild:int=weg.person.bild
	var name:String=weg.person.name
	w.buch=true
	var minute:float=alltag.minute
	var pos:Vector3=weg.modell.position
	await _warte(42)
	_test("Pause",alltag.minute==minute and weg.modell.position==pos)
	w.buch=false
	w.speichern()
	w._ort(w.BUS,Vector3(-1194,0,-4660))
	await _warte(20)
	_test("Modell freigegeben",weg.modell==null)
	w.laden()
	_test("Uhr geladen",absf(alltag.minute-minute)<0.001)
	await _warte(12)
	_test("Identität nach Ortswechsel",weg.modell!=null and weg.person.name==name and weg.person.nr==nr and weg.person.bild==bild and weg.modell.position.distance_to(pos)<0.6)
	var daten=JSON.parse_string(FileAccess.get_file_as_string(w.konto))
	daten.erase("stadt")
	var f:=FileAccess.open(w.konto,FileAccess.WRITE)
	f.store_string(JSON.stringify(daten))
	f.close()
	w.laden()
	_test("Altes Konto",absf(alltag.minute-372.2)<0.001 and w._raum()==w.BUS)
	w.neu()
	_test("Neuer Morgen",alltag.unterhaltung==null and alltag.zeit==0 and w._raum()==w.EG and w.uhr==732)

func start(welt:Node3D) -> void:
	w=welt
	alltag=w.alltag
	auge=Camera3D.new()
	add_child(auge)
	auge.fov=43
	auge.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bilder="): bilder=arg.trim_prefix("--bilder=")
	AudioServer.set_bus_mute(0,true)
	_test("Testkonto und freie Maus",w.konto.ends_with("tag_probe.json") and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE)
	_test("Stumm",AudioServer.is_bus_mute(0))
	var texte:={}
	for ort:String in Stimmen.STIMMEN:
		for stunde in [6,12,19,23]:
			for i in 3:
				for s in Stimmen.wechsel(ort,stunde,i): texte[s]=true
	_test("216 eigene Zeilen",texte.size()==216)
	var auswahl:={}
	var ziele:={}
	var plaene:=true
	for g in alltag._alle:
		var b=g.person
		auswahl[b.ort]=true
		var erlebt:={}
		for i in range(0,1440,3):
			if not b.wach(i): continue
			b.aktualisiere(i)
			ziele[b.ziel]=true
			erlebt[b.ziel]=true
			if b.anteil<0 or b.anteil>1 or b.tempo>2.0: plaene=false
		if erlebt.size()<3: plaene=false
	_test("Jeder Plan hat mindestens drei Zielarten und Fußtempo",plaene)
	_test("Sechs Bereiche mit fünf Zielarten",auswahl.size()==6 and ziele.size()==5)
	print("TAG Bewohner ",alltag._alle.size())
	await _beobachten("Moosrain",Vector3(-2,0,4.0),372.2)
	await _beobachten("Westwerk",Vector3(-1148,0,1.5),425.0)
	await _beobachten("Torberg",Vector3(-1784,0,7.0),714.0)
	await _beobachten("Auen",Vector3(Kurs.achse(2121)-6.5,0,-2128),565.0)
	await _beobachten("Eisenried",Vector3(-1191.8,0,-4668),856.0)
	await _beobachten("Schichttor",Vector3(-1187,0,-5019),1092.0)
	await _licht()
	print("TAG ENDE pruefungen=",anzahl," fehler=",fehler)
	get_tree().quit(0 if fehler==0 else 1)
