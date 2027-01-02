extends Node3D
const MARKT := Vector3(-1493.3,21.0,2.1)
const KIRCHE := Vector3(-17.0,6.61,-144.0)
const TURM := Vector3(9.4,49,-154.8)
var laden:Laeden
var besitz: Node   # besitz.gd
const HAUS:=Vector2(-1598.45,-49.48)
var zuhause
var werkstatt
var schule
var klinik
var katharina
var modehaus
var letzter_wagen:Auto
var _nah:=false
var _am_portal := false

var ruhe:=preload("res://scripts/ruhe.gd").new()

var raub := preload("res://scripts/ladenraub.gd").new()

var sport := preload("res://scripts/minispiele/runde.gd").new()
var leiter := preload("res://scripts/dachleiter.gd").new()
var training := preload("res://scripts/krafttraining.gd").new()

func _ready() -> void:
	add_child(training)
	add_child(leiter)
	add_child(sport)
	add_child(ruhe)
	add_child(raub)

func sektor_bereit(id:String) -> void:
	sport.sektor(id)
	if id == "S_N2_P2":
		var altbau: Node3D = get_parent().stadt.wurzel_von(id)
		if not is_instance_valid(altbau) or (is_instance_valid(katharina) and katharina.get_parent()==altbau and not katharina.is_queued_for_deletion()):
			return
		katharina = preload("res://scripts/katharinenflur.gd").new()
		altbau.add_child(katharina)
		katharina.baue()
		return
	if id == "S_N4_P0":
		var sektor_klinik: Node3D = get_parent().stadt.wurzel_von(id)
		if not is_instance_valid(sektor_klinik) or (is_instance_valid(klinik) and klinik.get_parent() == sektor_klinik and not klinik.is_queued_for_deletion()):
			return
		klinik = preload("res://scripts/klinikportal.gd").new()
		sektor_klinik.add_child(klinik)
		klinik.baue()
		return
	if id == "S_N1_N1":
		var platz: Node3D = get_parent().stadt.wurzel_von(id)
		if not is_instance_valid(platz) or (is_instance_valid(modehaus) and modehaus.get_parent()==platz):
			return
		modehaus = load("res://scripts/modehaus.gd").new()
		platz.add_child(modehaus)
		modehaus.baue()
		return
	if id=="S_N3_N2":
		var hof:Node3D=get_parent().stadt.wurzel_von(id)
		if is_instance_valid(schule) and schule.get_parent()==hof and not schule.is_queued_for_deletion():
			return
		schule=preload("res://scripts/schulhaus.gd").new()
		hof.add_child(schule)
		schule.baue()
		return
	if id!="S_N4_N1":return
	var sektor:Node3D=get_parent().stadt._geladen[id]
	if is_instance_valid(zuhause) and zuhause.get_parent()==sektor and not zuhause.is_queued_for_deletion():
		return
	zuhause=preload("res://scripts/reihenhaus.gd").new()
	sektor.add_child(zuhause)
	zuhause.bau(self)

func _process(dt:float) -> void:
	var w=get_parent()
	if not is_instance_valid(w.spieler) or not w.kamera.is_inside_tree():return
	var p:Vector3=w.spieler.global_position
	# Innenstatus nur für Kasse und Interaktion. Der Laden bleibt im
	# Sektor, die Spielfigur durchläuft normal die offene Ladentür.
	if ort in [0,5]:
		var drinnen: bool = is_instance_valid(modehaus) and w.kamera.ziel==w.spieler and modehaus.innen(p)
		if drinnen and ort==0:
			ort=5
			raum=modehaus
			rueckweg=modehaus.VORPLATZ
			raub.aufstellen(ort,raum,modehaus.verkauf)
		elif not drinnen and ort==5:
			leeren()
	var aktiv:bool=is_instance_valid(zuhause) and ort==0 and w.kamera.ziel==w.spieler
	var nah:=false
	if is_instance_valid(zuhause):
		var k:=get_viewport().get_camera_3d()
		zuhause.aktualisieren(p if aktiv else Vector3.ZERO,k.global_position if k!=null else p,dt)
		if aktiv:
			var lokal:Vector3=zuhause.to_local(p)
			nah=absf(lokal.x)<2.78 and absf(lokal.z)<6.57 and lokal.y> -3.4 and lokal.y<5.49
	if is_instance_valid(werkstatt) and w.kamera.ziel==w.spieler and ort==0:
		aktiv=true
		nah=nah or werkstatt.innen(p)
	if is_instance_valid(katharina):
		var schulblick := get_viewport().get_camera_3d()
		var im_altbau: bool = w.kamera.ziel == w.spieler and ort == 0
		katharina.aktualisieren(p if im_altbau else Vector3.ZERO, schulblick.global_position if schulblick != null else p, dt)
		if im_altbau:
			aktiv = true
			nah = nah or katharina.innen(p)
	if is_instance_valid(klinik):
		var klinikblick := get_viewport().get_camera_3d()
		var besucht: bool = w.kamera.ziel == w.spieler and ort == 0
		klinik.aktualisieren(p if besucht else Vector3.ZERO, klinikblick.global_position if klinikblick != null else p, dt)
		if besucht:
			aktiv = true
			nah = nah or klinik.innen(p)
	if is_instance_valid(schule):
		var blick:=get_viewport().get_camera_3d()
		var zu_fuss:bool=w.kamera.ziel==w.spieler and ort==0
		schule.aktualisieren(p if zu_fuss else Vector3.ZERO,blick.global_position if blick!=null else p,dt)
		if zu_fuss:
			aktiv=true
			nah=nah or schule.innen(p)
	if ort==5 or (is_instance_valid(modehaus) and w.kamera.ziel==w.spieler and p.distance_squared_to(modehaus.EINGANG)<3.4):
		aktiv=true
		nah=true
	# Die 3,03 m Unterschied zwischen Vorplatz und Innenraum über die
	# Annäherung verteilen. Auch seitlich am Türrahmen sanft überblenden.
	var anteil := 0.0
	if is_instance_valid(klinik) and ort==0 and w.kamera.ziel==w.spieler:
		anteil = klinik.annaeherung(p)
	if is_instance_valid(katharina) and ort==0 and w.kamera.ziel==w.spieler:
		anteil = maxf(anteil,katharina.annaeherung(p))
	if anteil > 0.0 or _am_portal:
		if ort==0 and w.kamera.ziel==w.spieler:
			Kamerafuehrung.raumabstand(w.kamera, lerpf(4.5,1.47,anteil) if not nah else 1.47)
		_am_portal = anteil > 0.0
	if nah!=_nah:
		_nah=nah
		w.kamera.nahgrenze = 0.075 if nah else 0.5
		if not _am_portal and (aktiv or (ort==0 and w.kamera.ziel==w.spieler)):
			w.kamera.abstand_setzen(1.47 if nah else 4.5)

var ort := 0
var rueckweg := Vector3.ZERO
var raum:Node3D
var kunden := []
var materialien := {}

func angebot(p:Vector3) -> String:
	if ort==0:
		if sport.nah(p): return "E  Streetball spielen"
		var kauf: String = besitz.angebot(p) if besitz != null else ""
		if not kauf.is_empty(): return kauf
		var aufstieg := leiter.angebot(p)
		if not aufstieg.is_empty(): return aufstieg
		var xz:=Vector2(p.x,p.z)
		if is_instance_valid(zuhause):
			var hinweis:String=zuhause.angebot(p)
			if not hinweis.is_empty():return hinweis
		if is_instance_valid(werkstatt):
			var service:String=werkstatt.angebot(p)
			if not service.is_empty():return service
		if xz.distance_to(HAUS)<2.4:return "Zuhause · Bgm.-Dr.-Hartmann-Str. 102"
		for j in [1,4,7]:
			var tor:=Vector2(-1645.58,-36.98).lerp(Vector2(-1619.48,-43.73),(j+0.5)/9.0)
			if xz.distance_to(tor)<2.6:return "E  Garage betreten"
		if laden!=null:
			if p.distance_to(laden.ort_von(Laeden.Ladenart.WAFFEN))<5: return "E  Waffenladen betreten"
			if is_instance_valid(modehaus) and p.distance_to(modehaus.VORPLATZ)<2.7: return "Lech & Leinen · Durch die offene Tür zur Kasse"
		if p.distance_to(MARKT)<6: return "E  REWE Lischka betreten"
		if Vector2(p.x,p.z).distance_to(Vector2(KIRCHE.x,KIRCHE.z))<12 and p.y<17: return "E  Mariä Himmelfahrt betreten"
	if ort==3: return "E  Zurück ins Kirchenschiff"
	if ort in [1,2,4,7]:
		var lokal := p-raum.position
		if ort==1 and not raub.blockiert(1) and lokal.distance_to(Vector3(-3.4,0,5.2))<2.0:return "E  Brot und Obst kaufen · 5 €"
		if lokal.z>5.4 and (ort!=1 or absf(lokal.x)<1.65): return "E  Nach draußen"
		if ort==2 and lokal.z< -4.7: return "E  Auf den Kirchturm"
	return ""

func wechsle(spieler:Spieler) -> void:
	var p := spieler.global_position
	if ort == 0:
		if leiter.wechsle(spieler): return
		if sport.nah(p):
			sport.oeffnen()
			return
		if besitz != null and besitz.bediene(spieler): return
	var aktion:=angebot(p)
	if not aktion.begins_with("E  "):return
	if aktion.contains("Reifenservice"):
		Schaden.rueckmeldung(get_tree(),werkstatt.repariere(letzter_wagen))
		return
	if aktion.contains("Schrank"):
		zuhause.entdecke_kammer()
		Schaden.rueckmeldung(get_tree(),"Eine Führungsschiene im Boden · der Schrank gleitet zur Seite")
		return
	if aktion.contains("Krafttraining"):
		training.beginne(spieler,zuhause.nah.get_node("Keller"))
		return
	if aktion.contains("Magazine"):
		if not is_instance_valid(zuhause) or not zuhause.geheim:return
		for i in spieler.waffe.magazin.size():
			spieler.waffe.magazin[i]=spieler.waffe.kapazitaet(i)
		Schaden.rueckmeldung(get_tree(),"Magazine aufgefüllt")
		return
	if aktion.contains("Obst"):
		if spieler.leben>=100:Schaden.rueckmeldung(get_tree(),"Du bist schon fit.")
		elif Konto.bezahle(5):
			spieler.leben=minf(100,spieler.leben+32)
			Schaden.rueckmeldung(get_tree(),"Brot und Obst · gestärkt")
		else:Schaden.rueckmeldung(get_tree(),"Dafür brauchst du 5 €.")
		return
	if aktion.contains("begrüßen"):
		spieler.leben=100
		var tiere:Array=zuhause.tiere
		for i in mini(3,tiere.size()):
			var tier=tiere[i]
			tier.gerufen=4
			var d:Vector3=p-tier.global_position
			tier.global_rotation.y=atan2(d.x,d.z)
		if tiere.size()>3:tiere[3].zeit=0
		Schaden.rueckmeldung(get_tree(),"Willkommen daheim · Gesundheit aufgefüllt")
		return
	var ziel := 0
	if ort==0:
		rueckweg=p
		ziel=1 if p.distance_to(MARKT)<6 else 2
		if laden!=null:
			if p.distance_to(laden.ort_von(Laeden.Ladenart.WAFFEN))<5: ziel=4
		if aktion.contains("Garage"):ziel=7
	elif ort==3: ziel=2
	elif ort==2 and p.z-raum.position.z<0: ziel=3
	var oben := ort==3
	leeren()
	ort=ziel
	spieler.kamera.abstand_setzen(0.0 if ort==3 else (3.0 if ort!=0 else 4.5))
	spieler.kamera.hoehe=1.92 if ort==3 else 1.5
	spieler.velocity=Vector3.ZERO
	if ort==0:
		spieler.global_position=rueckweg+Vector3.UP*0.1
		return
	raum=Node3D.new()
	add_child(raum)
	if ort==3:
		raum.position=TURM
		_box(Vector3(0,-0.16,0),Vector3(7,0.32,3.3),"897664")
		for s in [-1,1]:
			_box(Vector3(0,0.44,1.56*s),Vector3(7,0.88,0.15),"b5ac98")
			_box(Vector3(3.43*s,0.6,0),Vector3(0.14,1.2,3.2),"b5ac98")
			for z in [-1.52,1.52]:
				_box(Vector3(3.3*s,1.9,z),Vector3(0.4,3.8,0.4),"e6d6ba")
		_box(Vector3(0,3.85,0),Vector3(7.4,0.25,3.7),"604534")
		spieler.global_position=TURM+Vector3.UP*0.1
		spieler.kamera.yaw=PI
		spieler.kamera.pitch=-0.11
		return
	raum.position=Vector3(rueckweg.x,155,rueckweg.z)
	var h := 4.3 if ort!=2 else 9.0
	_box(Vector3(0,-0.1,0),Vector3(14,0.2,18),"bfae98")
	_box(Vector3(0,h,0),Vector3(14,0.3,18),"dfd6bf")
	for s in [-1,1]:
		_box(Vector3(7*s,h/2,0),Vector3(0.25,h,18),"ede1c8")
		_box(Vector3(0,h/2,9*s),Vector3(14,h,0.25),"efe3cc")
		for z in [-5,0,5]:
			var licht := OmniLight3D.new()
			licht.position=Vector3(3*s,3.6,z)
			licht.omni_range=8
			licht.light_color=Color("fff1d2") if ort==2 else Color("fffffa")
			licht.light_energy=2.1
			raum.add_child(licht)
			if ort==2:
				_box(Vector3(5*s,4.5,z),Vector3(0.65,9,0.65),"fff1cf")
				for j in 4:
					_box(Vector3(6.82*s,4.4,z+j*0.45),Vector3(0.1,5,0.41),["497396","b05638","daa841","38628d"][j],false)
			else: _box(licht.position+Vector3.UP*0.3,Vector3(0.32,0.08,3.2),"ffffff",false)
	_box(Vector3(0,1.45,8.81),Vector3(3,2.9,0.13),"654533")
	_text("AUSGANG",Vector3(0,3.13,8.65),PI)
	if ort==1: _markt()
	elif ort==2: _kirche()
	elif ort==7:_garage()
	else: _geschaeft()
	spieler.global_position=raum.position+Vector3(0,0.12,-4.4 if oben else 5.15)
	spieler.kamera.yaw=PI if oben else 0.0

func leeren() -> void:
	if ort == 5:
		if is_instance_valid(raub.lade): raub.lade.stelle(0,false)
		if is_instance_valid(raub.verkauf): raub.verkauf.spiele("Idle")
		if laden != null: laden.offen = -1
	elif is_instance_valid(raum):
		raum.queue_free()
	raub.verlassen()
	raum=null
	kunden.clear()
	ort=0

func _markt() -> void:
	_box(Vector3(0,2.8,-8.71),Vector3(13.6,1.28,0.15),"b3202e")
	_text("REWE    Lischka",Vector3(0,2.8,-8.55),0)
	var farben := ["e1ac35","c85331","779952","ebe7d6","587fa4"]
	for x in [-5,-2,2,5]:
		_box(Vector3(x,0.91,-1),Vector3(0.82,1.82,8),"454b4d")
		for j in 4:
			_box(Vector3(x,0.22+0.43*j,-1),Vector3(1.05,0.06,8),"dfddd4",false)
			for k in 13:
				_box(Vector3(x,0.4+0.43*j,-4.68+k*0.61),Vector3(0.97,0.31,0.54),farben[posmod(k*7+j+x,5)],false)
	_box(Vector3(-3.4,0.47,5.2),Vector3(3.7,0.94,1),"aa2331")
	_box(Vector3(-3.4,1,5.2),Vector3(3.8,0.12,1.1),"35393a")
	raub.aufstellen(ort, raum)
	for i in 3:
		var gast := Passant.new()
		gast.modellwunsch=[5,2,7][i]
		gast.farbe=i+78
		gast.tempo_ms=0.76+i*0.12
		gast.halt_am_ziel=Vector2(3,5)
		var x:float = [-3.5,3.5,0.65][i]
		gast.weg.setze(PackedVector3Array([raum.position+Vector3(x,0,2),raum.position+Vector3(x,0,-6)]),false)
		get_parent().add_child(gast)
		raum.tree_exiting.connect(gast.queue_free)
		kunden.append(gast)

func _kirche() -> void:
	_box(Vector3(0,0.012,0),Vector3(2.2,0.018,16),"8b2830",false)
	for s in [-1,1]:
		for i in 7:
			_box(Vector3(3*s,0.43,-3.6+1.33*i),Vector3(3.25,0.14,0.58),"865232")
			_box(Vector3(3*s,0.51,-3.32+1.33*i),Vector3(3.25,1.02,0.12),"5b3524")
	_box(Vector3(0,0.58,-7),Vector3(3.8,1.16,1.2),"efe0bc")
	_box(Vector3(0,3.7,-8.4),Vector3(0.23,4.8,0.2),"a97525")
	_box(Vector3(0,4.9,-8.4),Vector3(2.8,0.24,0.2),"a97525")
	_text("Zum Kirchturm",Vector3(3.2,2.1,-8.5),0)

func _text(t:String,p:Vector3,w:float) -> void:
	var schild := Label3D.new()
	schild.text=t
	schild.position=p
	schild.rotation.y=w
	schild.font_size=76
	schild.pixel_size=0.008
	raum.add_child(schild)

func _box(p:Vector3,d:Vector3,c:String,fest:=true) -> void:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size=d
	if not materialien.has(c):
		var mat := StandardMaterial3D.new()
		mat.albedo_color=Color(c)
		materialien[c]=mat
	box.material=materialien[c]
	m.mesh=box
	m.position=p
	raum.add_child(m)
	if fest:
		var koerper := StaticBody3D.new()
		var form := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size=d
		form.shape=shape
		koerper.add_child(form)
		m.add_child(koerper)

func _geschaeft() -> void:
	var ton := "393c3f"
	_box(Vector3(0,2.1,-8.72),Vector3(13.5,4.2,0.18),ton)
	_text("WAFFENHANDEL",Vector3(0,3.38,-8.56),0)
	_box(Vector3(0,0.53,-5.45),Vector3(6,1.06,0.83),"854b31")
	_box(Vector3(0,1.09,-5.45),Vector3(6.14,0.08,0.96),"d7c7a6")
	_text("Zur Kasse",Vector3(0,0.67,-4.99),0)
	var verkauf := Figur.mensch(2)
	if verkauf!=null:
		raum.add_child(verkauf)
		verkauf.position=Vector3(0,0,-6.6)
		verkauf.rotation.y=PI
		verkauf.passe_an()
		verkauf.spiele("Idle")
	raub.aufstellen(ort, raum, verkauf)
	for s in [-1,1]:
		for i in 3:
			var z:float=3.3-i*2.9
			_box(Vector3(4.5*s,0.1,z),Vector3(1.2,0.2,2.6),ton)
			_box(Vector3(4.5*s,0.67,z),Vector3(1.1,1.13,2.54),"604b36")
			_box(Vector3(4.5*s,1.26,z),Vector3(1.18,0.08,2.58),"b6a883")
			var muster := Waffe.new()
			muster.art=(i+(3 if s>0 else 0)) as Waffe.Art
			raum.add_child(muster)
			muster.position=Vector3(4.5*s,1.55,z+0.27)
			muster.rotation.z=PI/2

func _zuhause(tiere:Array) -> void:
	for j in 3:
		var tier:=preload("res://scripts/haustier.gd").new()
		raum.add_child(tier)
		tier.position=[Vector3(-1.59,0.54,-3.48),Vector3(-0.8,0.032,-2.36),Vector3(1.28,0.035,-3.91)][j]
		tier.baue(j)
		tiere.append(tier)
func _garage() -> void:
	_text("GARAGE   ·   102",Vector3(0,2.52,-8.6),0)
	_box(Vector3(0,0.04,0),Vector3(13.6,0.08,17.7),"686b69")
	for s in [-1,1]:
		_box(Vector3(3.65*s,1.62,0),Vector3(0.22,3.3,17.8),"97968e")
		_box(Vector3(1.52*s,0.09,0),Vector3(0.11,0.013,10.6),"e9dec4",false)
		_box(Vector3(2.68*s,0.55,-4.82),Vector3(1.48,1.1,3.1),"a23023")
		for j in 5:
			_box(Vector3(1.92*s,0.2+0.19*j,-4.82),Vector3(0.065,0.04,2.72),"d0cfc3",false)
		for j in 4:
			var m:=MeshInstance3D.new()
			var rad:=TorusMesh.new()
			rad.outer_radius=0.36
			rad.inner_radius=0.19
			m.mesh=rad
			m.material_override=materialien["393c3f"] if materialien.has("393c3f") else materialien["686b69"]
			m.position=Vector3(2.91*s,0.19+j*0.22,1.9)
			raum.add_child(m)

func _fitness() -> void:
	_box(Vector3(-0.43,0.008,0.74),Vector3(3.21,0.016,3.89),"343941",false)
	# Die rechte Scheibe und das Stangenende bleiben aus dem Laufweg am Treppenfuß.
	const MITTE := -0.72
	_box(Vector3(MITTE,0.52,0.58),Vector3(0.55,0.13,2.05),"814038")
	for s in [-1,1]:
		_box(Vector3(MITTE,0.24,0.58+s*0.77),Vector3(0.42,0.46,0.15),"222831")
		var x:float=MITTE+s*0.53
		_box(Vector3(x,0.77,-0.09),Vector3(0.09,1.54,0.09),"797e85")
		_box(Vector3(x,0.05,-0.09),Vector3(0.14,0.07,0.76),"363e44",false)
		_box(Vector3(x,1.48,-0.07),Vector3(0.115,0.05,0.18),"303942",false)
		for j in 6:_box(Vector3(x,0.90+j*0.085,-0.043),Vector3(0.02,0.023,0.005),"23272c",false)
	# Wandpaneel, Messingkante und Grifffächer hinter dem Kurzhantelständer.
	_box(Vector3(-2.428,1.13,1.10),Vector3(0.03,1.94,3.95),"466562",false)
	_box(Vector3(-2.39,2.088,1.10),Vector3(0.06,0.044,3.95),"d19f68",false)
	_box(Vector3(-2.04,0.45,1.10),Vector3(0.66,0.9,3.9),"343b42")
	_box(Vector3(-2.04,0.905,1.10),Vector3(0.71,0.05,3.96),"926944",false)
	for i in 5:
		var z:=2.63-i*0.77
		var r:=0.137-0.01*i
		_box(Vector3(-1.69,0.48,z),Vector3(0.037,0.73,0.735),"52615f",false)
		_box(Vector3(-1.66,0.74,z),Vector3(0.042,0.022,0.18),"cfb188",false)
		if i<2:
			# Ein gleich schweres Paar quer an der Vorderkante des Ständers.
			var hantel := _hantel(Vector3(-1.945,1.04,2.60-i*0.60),0.45,0.11)
			hantel.name = "Kurzhantel%d" % i
			hantel.rotation.y = PI/2
		else:
			_hantel(Vector3(-2.04,0.93+r,z),0.58,r)
	for i in 4:
		_box(Vector3(-0.43,0.017,-0.43+i*0.78),Vector3(3.21,0.002,0.009),"21252b",false)
	for i in [-1,1]:
		_box(Vector3(-0.43+1.49*i,0.017,0.74),Vector3(0.02,0.002,3.85),"b99163",false)
	_hantel(Vector3(MITTE,1.55,-0.09),1.72,0.245)

func _hantel(p:Vector3,l:float,r:float) -> Node3D:
	var traeger := Node3D.new()
	traeger.position = p
	raum.add_child(traeger)
	for s in [-1,0,1]:
		var m:=MeshInstance3D.new()
		var z:=CylinderMesh.new()
		z.height=l if s==0 else r*0.62
		z.top_radius=0.017 if s==0 else r
		z.bottom_radius=z.top_radius
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color("b8bcc1") if s==0 else Color("1f2329")
		z.material=mat
		m.mesh=z
		m.rotation.z=PI/2
		m.position=Vector3.RIGHT*s*(l/2-r*0.55)
		traeger.add_child(m)
		if s==0:continue
		var nabe:=MeshInstance3D.new()
		var ring:=CylinderMesh.new()
		ring.top_radius=r*0.51
		ring.bottom_radius=ring.top_radius
		ring.height=0.01
		nabe.mesh=ring
		nabe.position=m.position+Vector3.RIGHT*s*(0.31*r+0.006)
		nabe.rotation.z=PI/2
		nabe.material_override=materialien["cfb188"]
		traeger.add_child(nabe)
	return traeger

func _kammer() -> void:

	_box(Vector3(0,0.49,-5.08),Vector3(4.42,0.98,0.62),"314539")
	_box(Vector3(0,1.0,-5),Vector3(4.55,0.14,0.77),"826246")
	_box(Vector3(0,1.80,-5.39),Vector3(4.42,1.46,0.10),"526663",false)
	_box(Vector3(0,2.50,-5.19),Vector3(4.46,0.069,0.54),"866344",false)
	for s in [-1,1]:
		_box(Vector3(2.23*s,1.80,-5.21),Vector3(0.054,1.46,0.49),"89674b",false)
	_box(Vector3(0,2.45,-5.00),Vector3(4.27,0.044,0.07),"fff1cf",false)
	for j in 6:
		var x:float=(j-2.5)*0.73
		_box(Vector3(x,0.51,-4.75),Vector3(0.712,0.86,0.043),"4b6058",false)
		_box(Vector3(x,0.84,-4.71),Vector3(0.23,0.029,0.042),"b29c71",false)
	for i in Waffe.NAMEN.size():
		var w:=Waffe.new()
		w.art=i as Waffe.Art
		raum.add_child(w)
		w.rotation.y=-PI/2
		w.position=Vector3(-1.6+i%4*1.02,1.31+floori(i/4.0)*0.63,-5)
		for j in [-1,1]:
			var pos:=Vector3(0.12+j*0.14,-0.054,-0.14)
			_box(w.position+pos,Vector3(0.026,0.029,0.4),"a99e8c",false)
		var label:=Label3D.new()
		label.text=Waffe.NAMEN[i]
		label.pixel_size=0.0015
		label.position=w.position+Vector3(0.25,0.25,0)
		raum.add_child(label)
