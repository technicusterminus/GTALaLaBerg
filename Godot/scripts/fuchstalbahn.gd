extends "res://scripts/regionalbahn.gd"
## Fuchstalbahn Landsberg (Lech) – Geratshof – Unterdießen auf der echten Trasse der
## Strecke 5365. Der Personenverkehr ist Spielgestaltung: in Wirklichkeit fahren dort
## seit 1984 nur Güter- und Sonderzüge.
const Bau := preload("res://scripts/gleisbau.gd")
const Uebergang := preload("res://scripts/bahnuebergang.gd")
const FARBEN := {"#285488":"#7d1f2b","#285491":"#7d1f2b","#2e5793":"#8a2531","#30558d":"#8a2531","#345888":"#7d1f2b","#769caf":"#d9b25a"}
const STADT_TEMPO := 13.9      ## 50 km/h bis zum Stadtrand
const LAND_TEMPO := 22.2       ## 80 km/h im Fuchstal
const SICHT := 430.0           ## ab hier ist der Zug ausgeblendet
var welt
var namen := PackedStringArray()
var seiten := PackedInt32Array()
var uebergaenge: Array[Uebergang] = []
var stadtende := 0.0
var gleise := {}
var spult := false
var _bau := Bau.new()
var _takt := 0.0
var _anschluss := 0.0
var _motor: AudioStreamPlayer3D
var _gepfiffen := -1
var _nah := true


func _strecke_laden() -> void:
	name="Fuchstalbahn"
	linie="Fuchstalbahn"
	betreiber="LaLaBerg  /  Fuchstal"
	plan=["Landsberg (Lech)","Geratshof","Unterdießen"]
	tuerhalte=[0,1,2]
	var bei := PackedFloat32Array([0.0])
	var a := Bau.achse()
	for i in a.size():
		gleis.add_point(a[i])
		if i>0:bei.append(bei[-1]+a[i].distance_to(a[i-1]))
	# Die Kurve misst ihre Länge selbst; Punktabstände darauf umrechnen.
	var mass := gleis.get_baked_length()/bei[-1]
	for h: Array in Bau.DATEN.data.halte:
		namen.append(h[0])
		halte.append(bei[int(h[1])]*mass)
		seiten.append(int(h[2]))
	stadtende=bei[int(Bau.DATEN.data.stadtende)]*mass
	for i in halte.size():
		_bau.bahnsteig(self,namen[i],int(Bau.DATEN.data.halte[i][1]),seiten[i],
				"Landsberg (Lech)\nGeratshof\nUnterdießen\n\nZug kommt, sobald\nSie warten.")
	# Aus der Ferne sind Bahnsteige nur Punkte; ohne Grenze kosten sie überall Bildzeit.
	for m: GeometryInstance3D in find_children("*","GeometryInstance3D",true,false):
		if m.visibility_range_end==0.0:m.visibility_range_end=650
	for u: Array in Bau.DATEN.data.uebergaenge:
		var neu := Uebergang.new()
		add_child(neu)
		neu.baue(int(u[0]),String(u[1]))
		neu.bei=bei[int(u[0])]*mass
		uebergaenge.append(neu)
	station=0
	richtung=-1
	strecke=halte[0]+260
	bahnsteigseite=seiten[0]


func _fahrgaeste() -> void:
	# Reisende tauschen in Landsberg und Unterdießen; beide Bahnsteige liegen im Osten.
	for i in wagen.size():
		var gruppe := Wechsel.new()
		add_child(gruppe)
		var lagen: Array[Transform3D] = [wagenlage(i,halte[0]),wagenlage(i,halte[2])]
		gruppe.aufstellen(wagen[i],lagen,i+1)
		gruppen.append(gruppe)
	_motor=Ton.schleife(wagen[0],"SFX_Motor",-1.0)
	if _motor:
		_motor.max_distance=320
		_motor.play()


func _material(ton: String) -> StandardMaterial3D:
	return super(FARBEN.get(ton,ton))


func _hoechsttempo() -> float:
	if strecke<stadtende:return STADT_TEMPO
	if richtung<0:return minf(LAND_TEMPO,sqrt(STADT_TEMPO*STADT_TEMPO+2*0.75*(strecke-stadtende)))
	return LAND_TEMPO


func _fahrt(delta: float) -> void:
	super(delta)
	if letztes_ziel>=0 and wartezeit>0:bahnsteigseite=seiten[letztes_ziel]


func _physics_process(delta: float) -> void:
	var kamera := get_viewport().get_camera_3d()
	_fahrt(delta)
	var mitte := gleis.sample_baked(strecke)
	_nah=kamera==null or besetzt() or kamera.global_position.distance_to(mitte)<700
	for w in wagen:w.visible=_nah
	if _nah:
		_setze_wagen()
		_tuerstellung()
	for gruppe in gruppen:
		gruppe.visible=_nah or kamera.global_position.distance_to(gruppe.wartende[0].global_position)<300 or kamera.global_position.distance_to(gruppe.wartende[1].global_position)<300
		if wartezeit>0 and letztes_ziel in [0,2]:
			gruppe.wechsel(letztes_ziel/2,AUFENTHALT-wartezeit)
		else:
			gruppe.halt=-1
	var schnell := richtung*tempo
	for i in uebergaenge.size():
		var u := uebergaenge[i]
		u.aktualisiere(delta,strecke,HALB*2,schnell)
		if not u.gesichert and _nah and _gepfiffen!=i and tempo>5 and absf(u.bei-strecke-richtung*170)<12:
			_gepfiffen=i
			Ton.einmal(get_tree(),"SFX_Hupe",wagen[0].global_position+Vector3.UP*3,5.0,0.72)
	if _motor:
		_motor.pitch_scale=0.55+tempo*0.022
		_motor.volume_db=-5.0+tempo*0.25
	_anschluss-=delta
	if _anschluss<0:
		_anschluss=0.5
		anschluss()
		var nachts: bool = welt!=null and (welt.wetter.stunde<7.0 or welt.wetter.stunde>18.5)
		for l: SpotLight3D in get_tree().get_nodes_in_group("bahnsteiglicht"):
			l.visible=nachts


func _process(delta: float) -> void:
	_takt-=delta
	if _takt>0:return
	_takt=0.05
	var kamera := get_viewport().get_camera_3d()
	if kamera:gleis_bei(kamera.global_position)


## Baut je Aufruf höchstens einen fehlenden Abschnitt; der nächste zuerst.
func gleis_bei(ort: Vector3) -> bool:
	var a := Bau.achse()
	var beste := -1
	var weite := 1150.0
	for nr in ceili((a.size()-1)/float(Bau.ABSCHNITT)):
		if gleise.has(nr):continue
		var d := a[mini(a.size()-1,nr*Bau.ABSCHNITT+12)].distance_to(ort)
		if d<weite:
			weite=d
			beste=nr
	if beste<0:return false
	gleise[beste]=_bau.abschnitt(self,beste)
	return true


func besetzt() -> bool:
	return welt!=null and not welt.zugtuer.is_empty() and welt.zug==self


## Wer am Bahnsteig wartet, soll nicht den ganzen Umlauf abwarten: Ist der Zug weit weg
## und ausgeblendet, kommt er aus der nächsten sinnvollen Richtung angefahren.
func anschluss() -> bool:
	if welt==null or welt.spieler==null or besetzt() or spult:return false
	if welt.aktuelles_auto!=null or welt.aktuelles_sonder!=null:return false
	var ort: Vector3 = welt.spieler.global_position
	for i in halte.size():
		if gleis.sample_baked(halte[i]).distance_squared_to(ort)>65*65:continue
		if letztes_ziel==i and wartezeit>0:return false
		var naht := (halte[i]-strecke)*richtung
		if naht>0 and naht<620 and station==i:return false
		var kamera := get_viewport().get_camera_3d()
		if kamera and kamera.global_position.distance_to(gleis.sample_baked(strecke))<SICHT+HALB*2:return false
		if i==0:richtung=-1
		elif i==halte.size()-1:richtung=1
		else:richtung=-richtung
		station=i
		strecke=halte[i]-richtung*(SICHT+45)
		tempo=_hoechsttempo()
		wartezeit=0
		letztes_ziel=-1
		_beschriften()
		return true
	return false


func kann_spulen() -> bool:
	return besetzt() and not spult and wartezeit<=0 and absf(halte[station]-strecke)>500


## Abblenden, kurz vor den nächsten Halt setzen, Gelände laden, aufblenden.
func spulen() -> void:
	if not kann_spulen():return
	spult=true
	var ebene := CanvasLayer.new()
	ebene.layer=6
	var blende := ColorRect.new()
	blende.color=Color(0,0,0,0)
	blende.set_anchors_preset(Control.PRESET_FULL_RECT)
	ebene.add_child(blende)
	add_child(ebene)
	var auf := create_tween()
	auf.tween_property(blende,"color:a",1.0,0.45)
	await auf.finished
	if besetzt() and wartezeit<=0:
		strecke=halte[station]-richtung*230
		tempo=minf(tempo,STADT_TEMPO)
		_setze_wagen()
		set_physics_process(false)
		var frist := Time.get_ticks_msec()+12000
		while Time.get_ticks_msec()<frist and not (boden_bereit(gleis.sample_baked(strecke)) and boden_bereit(gleis.sample_baked(halte[station]))):
			await get_tree().process_frame
		while gleis_bei(gleis.sample_baked(strecke)):await get_tree().process_frame
		set_physics_process(true)
	var zu := create_tween()
	zu.tween_property(blende,"color:a",0.0,0.6)
	await zu.finished
	ebene.queue_free()
	spult=false


func boden_bereit(p: Vector3) -> bool:
	if p.z>=2180:return welt.sued.aktiv.has(welt.sued._ecke(Vector2(p.x,p.z)))
	return welt.stadt.ist_geladen(String(welt.stadt.eintrag_fuer(p).get("id","")))


func fahrtziel() -> String:
	return namen[-1] if richtung>0 else namen[0]


func haltestelle() -> String:
	return namen[maxi(0,letztes_ziel)]


func _beschriften() -> void:
	for anzeige in _innenanzeigen:anzeige.text="Fuchstalbahn    "+fahrtziel()
	for anzeige in _anzeigen:anzeige.text=fahrtziel()
