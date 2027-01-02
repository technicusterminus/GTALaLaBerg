extends Node3D
## Kundenraum am vermessenen Windfang. Alle Abstände im Koordinatensystem
## der Werkstatt, +Z zum Hof. Die Montagehalle bleibt vom Verkauf getrennt.
const BODEN:=0.20
var welt
var tuer:Node3D
var raum:=Node3D.new()
var farben:={}
var beratung:Figur
var zeit:=0.0
var willkommen:=false
var zu:=true
var schloss:CollisionShape3D
var _warte:=0.0
var _geht:=false

func _ready() -> void:
	welt=get_tree().get_first_node_in_group("welt")
	if welt==null:return
	welt.innen.werkstatt=self
	name="Kundenraum"
	add_child(raum)
	Wetter.regenschutz(self,Vector3(4.18,1.77,-3.70),Vector3(8.27,3.54,7.53))
	Wetter.regenschutz(raum,Vector3(6.96,1.67,0.78),Vector3(2.64,3.34,1.55))
	# Die vordere Festverglasung reicht nur bis zum linken Türpfosten.
	_teil(Vector3(6.26,1.34,1.43),Vector3(1.26,2.38,0.07),"36516a",true)
	_teil(Vector3(8.20,1.34,1.43),Vector3(0.16,2.38,0.07),"485f72",true)
	_teil(Vector3(7.5,2.59,1.43),Vector3(1.29,0.39,0.12),"28425a",true)
	tuer=Node3D.new()
	add_child(tuer)
	tuer.position=Vector3(7.54,0,1.56)
	var scheibe:=_teil(Vector3(0,1.3,0),Vector3(1.13,2.18,0.037),"a5c5ce",true,tuer)
	schloss=scheibe.get_child(0).get_child(0)
	var glas:=StandardMaterial3D.new()
	glas.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glas.albedo_color=Color(0.43,0.65,0.7,0.26)
	glas.roughness=0.11
	scheibe.material_override=glas
	for s in [-1,1]:
		_teil(Vector3(0.55*s,1.3,0),Vector3(0.049,2.20,0.06),"e7e6dc",false,tuer)
		_teil(Vector3(0,1.30+1.06*s,0),Vector3(1.14,0.068,0.07),"e7e6dc",false,tuer)
	_teil(Vector3(0,1.14,0),Vector3(1.12,0.13,0.05),"178763",false,tuer)
	_teil(Vector3(0.42,1.25,0.08),Vector3(0.034,0.47,0.05),"505960",false,tuer)
	_teil(Vector3(7.41,0.086,1.21),Vector3(1.58,0.222,2.47),"837c72",true)
	_teil(Vector3(7.41,0.076,2.85),Vector3(1.61,0.128,1.12),"aaa196",true).rotation.x=0.106
	_teil(Vector3(4.18,0.087,-3.70),Vector3(8.27,0.226,7.53),"b9b8b2",true)
	_teil(Vector3(4.18,3.20,-3.33),Vector3(8.29,0.18,8.0),"f1e7d7",true)
	for s in [-1,1]:
		_teil(Vector3(4.18+s*4.05,1.63,-3.73),Vector3(0.16,3.17,7.59),"e8e4d7",true)
	_teil(Vector3(4.18,1.63,-7.39),Vector3(8.3,3.17,0.18),"eae5da",true)
	_teil(Vector3(4.13,1.68,-7.27),Vector3(7.98,1.10,0.10),"0b4688")
	_teil(Vector3(4.13,1.06,-7.27),Vector3(8.0,0.13,0.10),"158361")
	_teil(Vector3(4.13,1.15,-7.27),Vector3(8.0,0.038,0.11),"f8cb28")
	_teil(Vector3(2.84,1.66,-0.10),Vector3(5.61,3.07,0.18),"e3e1d4",true)
	_teil(Vector3(7.01,2.99,0.74),Vector3(2.83,0.28,1.63),"f2eedd")
	_teil(Vector3(7.34,0.209,-0.67),Vector3(1.55,0.018,1.19),"343a45")
	# Empfang mit Eichenkante, Kassenplatz und Auftragspapieren.
	_teil(Vector3(3.84,0.70,-4.75),Vector3(4.64,1.0,0.76),"eceae6",true)
	_teil(Vector3(3.84,1.19,-4.75),Vector3(4.80,0.085,0.90),"bc9061")
	_teil(Vector3(3.84,0.65,-4.35),Vector3(4.64,0.45,0.052),"124181")
	_teil(Vector3(3.84,0.37,-4.35),Vector3(4.64,0.09,0.05),"268659")
	_teil(Vector3(2.58,1.40,-4.75),Vector3(0.12,0.38,0.14),"434847")
	_teil(Vector3(2.58,1.62,-4.76),Vector3(0.73,0.40,0.09),"222934")
	_teil(Vector3(2.58,1.59,-4.70),Vector3(0.135,0.045,0.022),"888d8d")
	_teil(Vector3(5.28,1.26,-4.59),Vector3(0.36,0.055,0.26),"f1efe9").rotation.y=0.15
	_teil(Vector3(5.24,1.297,-4.55),Vector3(0.18,0.015,0.016),"25517a")
	_teil(Vector3(4.0,1.30,-4.56),Vector3(0.22,0.15,0.28),"363c45")
	_teil(Vector3(4.0,1.382,-4.56),Vector3(0.16,0.016,0.14),"6dafaa")
	_schild("REIFENSERVICE",Vector3(4.23,1.77,-7.18),0.0061)
	_schild("Annahme",Vector3(4.04,0.67,-4.303),0.0040)
	_regal()
	_lounge()
	raum.visible=false

func _regal() -> void:
	for i in 12:
		_teil(Vector3(0.39+0.68*i,BODEN+0.001,-3.7),Vector3(0.009,0.002,7.23),"999790")
		_teil(Vector3(4.16,BODEN+0.001,-0.40-i*0.60),Vector3(7.82,0.002,0.01),"999790")
	for x in [2.27,5.88]:
		for z in [-5.14,-1.69]:
			var leuchte:=OmniLight3D.new()
			leuchte.position=Vector3(x,2.77,z)
			leuchte.light_color=Color("f9f1dc")
			leuchte.omni_range=4.2
			leuchte.light_energy=1.45
			raum.add_child(leuchte)
			_teil(Vector3(x,3.012,z),Vector3(1.39,0.077,0.39),"c0c5ba")
			_teil(Vector3(x,2.966,z),Vector3(1.31,0.027,0.32),"fff9f2")
	for z in [-1.22,-4.05]:
		for x in [0.35,1.08]:
			_teil(Vector3(x,1.30,z),Vector3(0.06,2.20,0.072),"3b4959")
	for y in [0.36,1.22,2.08]:
		_teil(Vector3(0.72,y,-2.62),Vector3(0.87,0.048,2.87),"315988",true)
	var gummi:=TorusMesh.new()
	gummi.inner_radius=0.185
	gummi.outer_radius=0.334
	gummi.rings=22
	gummi.ring_segments=12
	var stoff:=StandardMaterial3D.new()
	stoff.albedo_color=Color("202126")
	stoff.roughness=0.77
	for j in 2:
		for i in 10:
			var rad:=MeshInstance3D.new()
			rad.mesh=gummi
			rad.rotation.x=PI/2
			rad.scale.y=1.54
			rad.position=Vector3(0.71,0.72+j*0.86,-1.46-i*0.267)
			rad.material_override=stoff
			raum.add_child(rad)
			if i%3==0:_teil(rad.position+Vector3(0.334,0,0),Vector3(0.016,0.125,0.10),"efe8cc")

func _felge(mitte:Vector3,speichen:int,ton:String) -> void:
	var rand:=MeshInstance3D.new()
	var netz:=TorusMesh.new()
	netz.inner_radius=0.251
	netz.outer_radius=0.284
	netz.rings=36
	netz.ring_segments=8
	var lack:=StandardMaterial3D.new()
	lack.albedo_color=Color(ton)
	lack.metallic=0.57
	lack.roughness=0.32
	rand.mesh=netz
	rand.material_override=lack
	rand.rotation.z=PI/2
	rand.position=mitte
	rand.scale.y=3.0
	raum.add_child(rand)
	var nabe:=MeshInstance3D.new()
	var zylinder:=CylinderMesh.new()
	zylinder.top_radius=0.059
	zylinder.bottom_radius=0.071
	zylinder.height=0.14
	zylinder.radial_segments=18
	nabe.mesh=zylinder
	nabe.rotation.z=PI/2
	nabe.material_override=lack
	nabe.position=mitte+Vector3.RIGHT*0.01
	raum.add_child(nabe)
	for i in speichen:
		var winkel:=TAU*i/speichen
		var steg:=_teil(mitte+Vector3.UP.rotated(Vector3.RIGHT,winkel)*0.154,Vector3(0.055,0.23,0.29/speichen),ton)
		steg.material_override=lack
		steg.rotation.x=winkel+0.07

func _lounge() -> void:
	for i in 3:
		var z:float=-1.42-0.8*i
		_felge(Vector3(8.01,2.03,z),[5,7,9][i],["adaea9","697786","ad9164"][i])
		_teil(Vector3(7.63,0.62,z),Vector3(0.58,0.16,0.64),"345572",true)
		_teil(Vector3(7.92,0.99,z),Vector3(0.12,0.75,0.64),"32546e")
		for s in [-1,1]:
			_teil(Vector3(7.66,0.36,z+s*0.2),Vector3(0.36,0.35,0.048),"657072")
	_teil(Vector3(7.69,1.14,-4.45),Vector3(0.56,1.88,0.90),"35434b",true)
	_teil(Vector3(7.38,1.63,-4.45),Vector3(0.065,0.55,0.64),"0c2731")
	for i in 4:_teil(Vector3(7.34,1.46+i*0.12,-4.31),Vector3(0.035,0.05,0.17),"d6dfcc" if i%2 else "77a384")
	_teil(Vector3(7.30,1.11,-4.45),Vector3(0.28,0.038,0.66),"0e151a")
	_teil(Vector3(7.27,1.19,-4.53),Vector3(0.11,0.14,0.11),"ccbc93")

func _teil(p:Vector3,d:Vector3,c:String,fest:=false,eltern:Node3D=null) -> MeshInstance3D:
	var m:=MeshInstance3D.new()
	var netz:=BoxMesh.new()
	netz.size=d
	if not farben.has(c):
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color(c)
		farben[c]=mat
	netz.material=farben[c]
	m.mesh=netz
	m.position=p
	(eltern if eltern!=null else raum).add_child(m)
	if fest:
		var koerper:=StaticBody3D.new()
		var form:=CollisionShape3D.new()
		var quader:=BoxShape3D.new()
		quader.size=d
		form.shape=quader
		koerper.add_child(form)
		m.add_child(koerper)
	return m

func _schild(wort:String,p:Vector3,px:float) -> void:
	var text:=Label3D.new()
	text.text=wort
	text.position=p
	text.pixel_size=px
	text.font_size=50
	text.outline_size=0
	raum.add_child(text)

func innen(p:Vector3) -> bool:
	var a:=to_local(p)
	return a.x>0 and a.x<8.24 and a.z> -7.5 and a.z<1.8 and absf(a.y-1)<1.9

func _process(dt:float) -> void:
	if welt==null:return
	_warte-=dt
	if _warte>0:return
	var k:=get_viewport().get_camera_3d()
	var pos:Vector3=welt.spieler.global_position
	if global_position.distance_squared_to(pos)>28*28 and (k==null or k.global_position.distance_squared_to(global_position)>28*28):
		# Bei Rücksetzung oder schnellem Ortswechsel die Tür nicht offen vergessen.
		if not zu or not is_equal_approx(tuer.position.x,7.54):
			zu=true
			tuer.position.x=7.54
			schloss.set_deferred("disabled",false)
		willkommen=false
		raum.hide()
		raum.process_mode=Node.PROCESS_MODE_DISABLED
		_warte=0.42
		return
	if not raum.visible:
		raum.show()
		raum.process_mode=Node.PROCESS_MODE_INHERIT
	if beratung==null:
		beratung=Figur.mensch(2)
		if beratung!=null:
			raum.add_child(beratung)
			beratung.position=Vector3(3.43,BODEN,-5.75)
			beratung.rotation.y=PI
			beratung.passe_an()
			beratung.spiele("Idle")
	var p:=to_local(pos)
	var besuch:bool=welt.kamera.ziel==welt.spieler and absf(p.y-0.20)<1.75
	var offen:bool=besuch and absf(p.x-7.5)<1.35 and absf(p.z-1.54)<2.29
	tuer.position.x=move_toward(tuer.position.x,6.20 if offen else 7.54,4.2*dt)
	if zu==offen:
		zu=not offen
		schloss.set_deferred("disabled",offen)
	var im_laden:bool=besuch and innen(pos)
	if im_laden and not willkommen:
		Schaden.rueckmeldung(get_tree(),"Grüß Gott! Reifenservice vorn am Tresen.")
		willkommen=true
	if p.z>3.7:willkommen=false
	if beratung==null:return
	zeit=fmod(zeit+dt,21.0)
	var ziel:=3.33 if zeit<10.0 else 5.19
	if im_laden:ziel=clampf(p.x,3.15,5.51)
	var gehen:=absf(ziel-beratung.position.x)>0.08
	var richtung:=Vector3(signf(ziel-beratung.position.x),0,0) if gehen else Vector3(0,0,1)
	if gehen:
		beratung.position.x=move_toward(beratung.position.x,ziel,1.14*dt)
	elif im_laden:richtung=p-beratung.position
	beratung.rotation.y=lerp_angle(beratung.rotation.y,atan2(-richtung.x,-richtung.z),minf(1,dt*7))
	if gehen!=_geht:
		beratung.spiele("Walk" if gehen else "Idle")
		_geht=gehen

func angebot(ort:Vector3) -> String:
	if global_position.distance_squared_to(ort)>130:return ""
	var p:=to_local(ort)
	if p.x<1.35 or p.x>6.36 or p.z< -4.46 or p.z> -2.72 or absf(p.y-BODEN)>0.42:return ""
	return "E  Reifenservice · Wagen prüfen"

func im_hof(p:Vector3) -> bool:
	var lokal:=to_local(p)
	return lokal.x> -2.5 and lokal.x<29.0 and lokal.z>2.65 and lokal.z<18.6 and absf(lokal.y)<2.8

func repariere(auto) -> String:
	if not is_instance_valid(auto) or not im_hof(auto.global_position):
		return "Stell deinen Wagen bitte auf dem Hof ab."
	if auto.fahrer!=null or auto.linear_velocity.length()>0.35:
		return "Der Wagen muss leer sein und stillstehen."
	if auto.ist_ausgeschaltet():return "Für dieses Fahrzeug reicht ein Reifenwechsel nicht."
	var glas := preload("res://scripts/autoglas.gd").ersetze(auto)
	if not auto.loch.has(true):
		return "Scheiben ersetzt · freie Sicht." if glas else "Alle Reifen sind in Ordnung."
	auto.loch.fill(false)
	auto.reifen.fill(1.0)
	auto._widerstand=0.0
	auto._zug=0.0
	for i in auto._raeder.size():
		var rad:VehicleWheel3D=auto._raeder[i]
		rad.wheel_radius=auto._radius
		rad.wheel_friction_slip=auto.HAFTUNG*(auto.HANDBREMSE_HAFTUNG if auto._hand_an and i>=2 else 1.0)
		if rad.get_child_count()>0:rad.get_child(0).scale=Vector3.ONE
	return "Reifen gewechselt · Scheiben ersetzt." if glas else "Reifen gewechselt · der Druck stimmt wieder."
