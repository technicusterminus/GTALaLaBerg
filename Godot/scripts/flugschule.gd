extends Node3D
## Geschicklichkeitsflüge in lokalen Pistenkoordinaten, Angaben in Metern.
const NAMEN := ["Freiflug","Steigflug","Lechbogen","Ziellandung"]
const WEGE := [
	[],
	[Vector3(104,22,0), Vector3(216,46,0), Vector3(348,68,0)],
	[Vector3(120,25,0),Vector3(252,52,15),Vector3(370,64,78),Vector3(440,64,193),Vector3(456,64,324),Vector3(383,64,441),Vector3(232,64,468),Vector3(100,64,393)],
	[Vector3(233,0,0)]
]
var feld
var aktiv := 0
var treffer := 0
var zeit := 0.0
var fehler := 0
var ergebnis := ""
var letzter := Vector3.ZERO
var tore: Array[Node3D] = []
var best := ConfigFile.new()
var datei := "user://flugschule.cfg"
var radius := 19.0
var uebung := false
var landepunkt := INF
var anzeige := Label.new()

func erledigt(nr: int) -> bool:
	if nr <= 0 or nr >= NAMEN.size():
		return false
	# Alte Spielstände führten nur positive Bestwerte. Heute zählt auch ein
	# sauber abgeschlossener Versuch mit null verbleibenden Punkten.
	var id := str(nr)
	return best.get_value("bestanden",id,false) == true or int(best.get_value("punkte",id,0)) > 0

func anzahl_bestanden() -> int:
	var anzahl := 0
	for nr in range(1,NAMEN.size()):
		if erledigt(nr):
			anzahl += 1
	return anzahl

func bestanden() -> bool:
	return anzahl_bestanden() == NAMEN.size()-1

func freigabehinweis(geraet: String) -> String:
	return "%s gesperrt · Flugschule %d/%d · Übe mit Falkenrot" % [geraet,anzahl_bestanden(),NAMEN.size()-1]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if "--rauchtest" in args or "--filmtest" in args or "--foto" in args or "--fpsmessung" in args \
			or ("--testkonto" in args and "--kein-mausfang" in args):
		datei = ""
	elif "--testkonto" in args:
		datei = "user://flugschule_test.cfg"
	if datei != "" and FileAccess.file_exists(datei) and best.load(datei) != OK:
		best.clear()
		datei = ""
		push_warning("Flugschule konnte die Bestwerte nicht lesen. Die Datei bleibt unverändert.")
	var ebene:=CanvasLayer.new()
	ebene.layer=4
	add_child(ebene)
	ebene.add_child(anzeige)
	anzeige.set_anchors_preset(Control.PRESET_CENTER_TOP)
	anzeige.grow_horizontal=Control.GROW_DIRECTION_BOTH
	anzeige.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	anzeige.offset_left=-335
	anzeige.offset_right=335
	anzeige.offset_top=39
	anzeige.offset_bottom=39
	anzeige.add_theme_font_size_override("font_size",17)
	anzeige.add_theme_color_override("font_color",Color("fff3d4"))
	var stil:=StyleBoxFlat.new()
	stil.bg_color=Color(0.025,0.07,0.12,0.88)
	stil.set_corner_radius_all(7)
	stil.content_margin_top=8
	stil.content_margin_bottom=8
	stil.content_margin_left=18
	stil.content_margin_right=18
	anzeige.add_theme_stylebox_override("normal",stil)
	anzeige.hide()

func ziel(i:int) -> Vector3:
	var t:Vector3=WEGE[aktiv][i]
	return feld.piste(t.x,t.z)+Vector3.UP*t.y

func richtung(i:int) -> Vector3:
	var vor:Vector3=ziel(i-1) if i>0 else feld.piste(0,0)
	var nach:=ziel(i+1) if i+1<WEGE[aktiv].size() else ziel(i)
	return (nach-vor).normalized()

func leeren() -> void:
	for tor in tore:tor.queue_free()
	tore.clear()
	uebung=false

func start(nr:int) -> void:
	if nr < 0 or nr >= NAMEN.size() or not is_instance_valid(feld.maschine) or feld.maschine.gesperrt_fuer_spieler():
		return
	leeren()
	aktiv=nr
	zeit=0.0
	fehler=0
	treffer=0
	landepunkt=INF
	ergebnis=""
	var p=feld.maschine
	if feld.schirm.aktiv:feld.schirm.ende()
	if feld.welt.aktuelles_sonder!=p:
		feld.welt._steige_ein_sonder(p)
	feld.ausrichten(p,nr==3)
	letzter=p.position_jetzt()
	if nr==0:return
	uebung=true
	for i in WEGE[nr].size():
		var tor:=MeshInstance3D.new()
		var ring:=TorusMesh.new()
		var r:=12.0 if nr==3 else radius
		ring.outer_radius=r+0.65
		ring.inner_radius=r-0.65
		ring.rings=64
		ring.ring_segments=8
		tor.mesh=ring
		var m:=StandardMaterial3D.new()
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color=Color("fdb940") if i==0 else Color("81cbdc")
		tor.material_override=m
		tor.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(tor)
		tor.position=ziel(i)+Vector3.UP*(0.32 if nr==3 else 0.0)
		if nr!=3:tor.basis=Basis(Quaternion(Vector3.UP,richtung(i)))
		tore.append(tor)

static func durchquert(a:Vector3,b:Vector3,z:Vector3,n:Vector3,r:float) -> bool:
	var startseite:float=(a-z).dot(n)
	var ende:float=(b-z).dot(n)
	if startseite>=0 or ende<0:return false
	return a.lerp(b,-startseite/(ende-startseite)).distance_squared_to(z)<=r*r

func ende(ok:bool,abzug:float=0) -> void:
	if not uebung or aktiv <= 0 or aktiv >= NAMEN.size():
		return
	leeren()
	var punkte:=maxi(0,roundi(1000-zeit*3-fehler*150-abzug))
	var id := str(aktiv)
	var rekord:int=best.get_value("punkte",id,0)
	var neu := ok and not erledigt(aktiv)
	var speicherfehler := false
	if ok and (neu or punkte>rekord):
		rekord=maxi(punkte,rekord)
		best.set_value("punkte",id,rekord)
		best.set_value("bestanden",id,true)
		if datei != "" and best.save(datei) != OK:
			speicherfehler = true
	ergebnis=("%d Punkte  ·  Bestwert %d" % [punkte,rekord] if ok else "Versuch beendet")+"   |   R  Wiederholen"
	if neu and bestanden():
		ergebnis+="\nFlugschule bestanden! Lechblau und der Heli in Geratshof sind frei."
	if speicherfehler:
		ergebnis+="\nSpeichern fehlgeschlagen. Dein Fortschritt gilt für diese Fahrt."

func _physics_process(dt:float) -> void:
	if not uebung:return
	var p=feld.maschine
	if p.kaputt or not p.hat_fahrer():
		ende(false)
		return
	if p.tempo>0.5 or zeit>0.0:zeit+=dt
	var ort:Vector3=p.position_jetzt()
	if aktiv==3:
		if p.aufgesetzt and is_inf(landepunkt):
			landepunkt=ort.distance_to(ziel(0))
		if is_finite(landepunkt) and p.tempo<1 and not p.fliegt:
			ende(landepunkt<45 and p.landestoss<5.2,landepunkt*12+p.landestoss*34)
		elif zeit>65:ende(false)
		return
	var z:=ziel(treffer)
	var n:=richtung(treffer)
	if durchquert(letzter,ort,z,n,radius):
		tore[treffer].hide()
		treffer+=1
		if treffer==tore.size():
			ende(true)
		else:
			tore[treffer].material_override.albedo_color=Color("fdb940")
	elif (letzter-z).dot(n)<0 and (ort-z).dot(n)>=0:
		fehler+=1
		if fehler>=3:ende(false)
	if uebung and zeit>120:ende(false)
	letzter=ort

func _process(_dt:float) -> void:
	var w=feld.welt
	var p=w.aktuelles_sonder
	anzeige.visible=not w.karte.voll and not w.karte.menue_offen and (feld.schirm.aktiv or p in feld.flugzeuge)
	if not anzeige.visible:return
	var pad:bool=get_node("/root/Gamepad").aktiv
	if feld.schirm.aktiv:
		if pad:
			anzeige.text="Schirm offen   ·   Linker Stick lenkt und bremst" if feld.schirm.offen else "Freifall   ·   X öffnet den Fallschirm"
			return
		anzeige.text=("Schirm offen   ·   A/D lenken   ·   S abfangen" if feld.schirm.offen else "Freifall   ·   Leertaste öffnet den Fallschirm")
		return
	var zeile:String="GERATSHOF    /    %s     %03d km/h    ·    %.0f m über Grund" % [NAMEN[aktiv],roundi(p.tempo*3.6),p.hoehe]
	if not uebung and not bestanden():
		var offen := PackedStringArray()
		for nr in range(1,NAMEN.size()):
			if not erledigt(nr):
				offen.append(NAMEN[nr])
		zeile+="\nFür Lechblau und Heli fehlt noch · "+", ".join(offen)
	if uebung:
		zeile+="\n%.1f s   ·   " % zeit
		if aktiv==3:
			zeile+="Im Kreis aufsetzen, mit S bremsen" if is_inf(landepunkt) else "Abstand %.1f m   ·   S bremsen" % landepunkt
		else:
			var delta:Vector3=ziel(treffer)-p.position_jetzt()
			var seite:=rad_to_deg(atan2(delta.dot(p.rechts()),delta.dot(p.vorwaerts())))
			zeile+="Tor %d/%d   ·   %d m   ·   %s %.0f°   ·   Fehler %d" % [treffer+1,tore.size(),int(delta.length()),"rechts" if seite>0 else "links",absf(seite),fehler]
	elif ergebnis!="":
		zeile+="\n"+ergebnis
	else:
		zeile+="\n1  Steigflug    2  Lechbogen    3  Landung    0  Freiflug"
	zeile+="\nW Schub   ·   S bremsen   ·   A/D lenken   ·   Leertaste steigen   ·   "+("F Absprung" if p.hoehe>=25 else "F Ausstieg am Boden")
	if pad:
		zeile=zeile.replace("1  Steigflug    2  Lechbogen    3  Landung    0  Freiflug","Steuerkreuz    ← Steigflug    ↑ Lechbogen    → Landung    ↓ Freiflug")
		zeile=zeile.replace("W Schub   ·   S bremsen   ·   A/D lenken   ·   Leertaste steigen","Linker Stick lenkt und regelt Schub   ·   RT steigen").replace("R  Wiederholen","A  Wiederholen").replace("F Ausstieg","Y Ausstieg").replace("F Absprung","Y Absprung").replace("S bremsen","Stick zurück")
	anzeige.text=zeile
