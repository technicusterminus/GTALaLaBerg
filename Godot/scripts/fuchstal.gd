extends Node3D
## Südlicher Kartenanschluss. Jede Kachel teilt Randpunkte und Dreiecke mit der Kollision.
const ORDNER="res://strecke/fuchstal/"
const NORDWEST="res://strecke/nordwest/"
const START=Vector2(-2929,6402)
var aktiv:={}
var takt:=0.0
var direkt:=false
var welt
var weite:=preload("res://scripts/flurferne.gd").new()
var _bekannt:={}
var nordweite:=preload("res://scripts/flurferne.gd").new()
var bahn := preload("res://scripts/fuchstalbahn.gd").new()
var dorf=preload("res://shader/dorf.gdshader")
var laeuft:=false
var b17 := preload("res://scripts/bundesstrasse.gd").new()
var saum := preload("res://scripts/landschaftssaum.gd").new()
var dorfbau := preload("res://scripts/unterdiessen.gd").new()

var flugzeuge := []
var maschine
var bereit := false
var segelflug
var kurs := preload("res://scripts/flugschule.gd").new()
var schirm := preload("res://scripts/fallschirm.gd").new()
const GIER := 0.104
var _richtung := Vector3(cos(GIER),0,-sin(GIER))
var _seite := Vector3(sin(GIER),0,cos(GIER))
var _warnung := 0.0
var rueckflug := 0.0

func _ready() -> void:
	welt=get_parent()
	add_child(weite)
	nordweite.name="Nordwesten"
	nordweite.quelle={"netz":"nordwest/weite.bin","licht":"nordwest/licht.bin","schlaege":"nordwest/schlaege.bin","ferne":"nordwest/ferne.bin"}
	nordweite.ab=KANTE.NORDWEST.position
	nordweite.groesse=KANTE.NORDWEST.size
	add_child(nordweite)
	nordweite.vorbereiten()
	add_child(bahn)
	bahn.damm._flurland.weite=weite
	b17.verkehr=welt.verkehr
	welt.stadt.sektor_bereit.connect(b17.raeume_bewuchs.bind(welt.stadt))
	add_child(b17)
	dorfbau.flur=self
	add_child(dorfbau)
	welt.stadt.ready.connect(saum.beginnen.bind(welt.stadt,bahn.damm),CONNECT_ONE_SHOT)
	direkt="--geratshof" in OS.get_cmdline_user_args()
	kurs.feld=self
	schirm.feld=self
	add_child(kurs)
	add_child(schirm)
	if direkt:
		while welt.auto==null: await get_tree().physics_frame
		await start()

func _exit_tree() -> void:
	saum.beenden()

const KANTE := preload("res://scripts/kartenkante.gd")
const STADT := KANTE.STADT

func im_gebiet(p:Vector2) -> bool:
	return KANTE.enthaelt(p)

func grund(p:Vector3) -> float:
	var punkt:=Vector2(p.x,p.z)
	var e:=_ecke(punkt)
	# Die Randkacheln reichen zehn Meter unter die Stadt. Dort zählt der Stadtboden.
	if punkt.y<1780 and STADT.has_point(punkt):return _stadtgrund(p)
	if aktiv.has(e):return hoehe(punkt)
	if FileAccess.file_exists(_pfad(e)+".bin"):
		_lade(e)
		return hoehe(punkt)
	if KANTE.BAHN.has_point(punkt):
		return bahn.damm._grund(p)
	if not STADT.has_point(punkt):return NAN
	return _stadtgrund(p)

func _stadtgrund(p:Vector3) -> float:
	var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*2,p-Vector3.UP*500,1)
	if maschine:q.exclude=[maschine.get_rid()]
	var hit:=get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():return NAN
	return hit.position.y

func piste(x:float,z:float) -> Vector3:
	var p:=Vector3(START.x,0,START.y)+_richtung*x+_seite*z
	p.y=grund(p)
	return p

func parken(p) -> void:
	p.bereitstellen(piste(24+24*p.typ,21)+Vector3.UP*0.04,GIER)

func ausrichten(p,anflug:bool) -> void:
	var startpunkt:=piste(0,0)+Vector3.UP*0.04
	if anflug:startpunkt=piste(50,0)+Vector3.UP*21.0
	for andere in flugzeuge:
		if p!=andere: parken(andere)
	p.bereitstellen(startpunkt,GIER,33.0 if anflug else 0.0)
	welt.kamera.global_position=startpunkt+Vector3.UP*3.1
	welt.kamera.yaw=GIER-PI/2
	welt.kamera.folge_yaw=GIER-PI/2
	welt.kamera.pitch=-0.16
	welt.kamera.hoehe=3.1
	welt.kamera.abstand_setzen(15.0)

func start() -> void:
	laeuft=true
	_lade(_ecke(START))
	await get_tree().physics_frame
	aufbauen()
	var auto:Auto=welt.auto
	var pos:=piste(11,26)+Vector3.UP*0.91
	auto.global_transform=Transform3D(Basis(Vector3.UP,GIER-PI/2),pos)
	auto._standort=false
	auto.linear_velocity=Vector3.ZERO
	auto.angular_velocity=Vector3.ZERO
	auto.sleeping=false
	PhysicsServer3D.body_set_state(auto.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,auto.global_transform)
	welt.spieler.global_position=pos+_seite*2.15
	welt.spieler.velocity=Vector3.ZERO
	welt.drehbuch.automatisch=false
	await get_tree().physics_frame
	maschine=flugzeuge[0]
	welt._steige_ein_sonder(maschine)
	kurs.start(0)
	laeuft=false
	bereit=true
	print("GERATSHOF Start ",maschine.position_jetzt())

func aufbauen() -> void:
	if not flugzeuge.is_empty():return
	var flugfeld:=preload("res://scripts/flugfeld.gd").new()
	add_child(flugfeld)
	flugfeld.baue(self)
	segelflug=preload("res://scripts/segelflug.gd").new()
	segelflug.name="Segelflug"
	add_child(segelflug)
	segelflug.baue(self)
	for i in 2:
		var p:=preload("res://scripts/flugzeug.gd").new()
		p.feld=self
		p.typ=i
		add_child(p)
		flugzeuge.append(p)
		parken(p)
	var heli:=Sonderfahrzeug.new()
	heli.art=Sonderfahrzeug.Art.HUBSCHRAUBER
	heli.flugschule = kurs
	add_child(heli)
	heli.setze_lage(piste(82,27),GIER)

func absprung() -> void:
	var p=welt.aktuelles_sonder
	if p==null or p!=maschine or p.hoehe<25:return
	if kurs.uebung:kurs.ende(false)
	welt._aussteigen()
	p.verlassen=true
	schirm.start(p.position_jetzt()-p.vorwaerts()*4.6+Vector3.DOWN*0.7,p._gier,p.tempo)

func rueckholen() -> void:
	if kurs.uebung:kurs.ende(false)
	kurs.start(0)
	Schaden.rueckmeldung(get_tree(),"Kartenrand erreicht · zurück auf der Piste")

func eingabe(event:InputEvent) -> bool:
	if welt.karte.menue_offen or welt.karte.voll:return false
	if schirm.aktiv:
		if event.is_action_pressed("einsteigen"):return true
		return false
	if rueckflug>0 and welt.spieler.kann_interagieren() and welt.aktuelles_auto==null and welt.aktuelles_sonder==null:
		if (event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_R) or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_DPAD_UP):
			rueckflug=0
			kurs.start(0)
			return true
	if welt.aktuelles_sonder not in flugzeuge:return false
	maschine=welt.aktuelles_sonder
	if event.is_action_pressed("einsteigen") and maschine.hoehe>=25:
		absprung()
		return true
	if event is InputEventJoypadButton and event.pressed:
		var tasten := [JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_RIGHT]
		if event.button_index in tasten:
			kurs.start(tasten.find(event.button_index))
			return true
		if event.button_index==JOY_BUTTON_A:
			kurs.start(kurs.aktiv)
			return true
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_0,KEY_1,KEY_2,KEY_3]:
			kurs.start(int(event.keycode)-int(KEY_0))
			return true
		if event.keycode==KEY_R:
			kurs.start(kurs.aktiv)
			return true
	return false

func _physics_process(dt:float) -> void:
	if flugzeuge.is_empty():return
	if rueckflug>0:
		rueckflug-=dt
		if welt.aktuelles_sonder or welt.aktuelles_auto or not welt.spieler.kann_interagieren():rueckflug=0
	if welt.aktuelles_sonder in flugzeuge:
		maschine=welt.aktuelles_sonder
		var ort:Vector3=maschine.position_jetzt()
		var voraus:Vector3=ort+maschine.vorwaerts()*maxf(80,maschine.tempo*6)
		_warnung-=dt
		if _warnung<0 and not im_gebiet(Vector2(voraus.x,voraus.z)):
			_warnung=2
			Schaden.rueckmeldung(get_tree(),"Kartenrand voraus · bitte abdrehen")


func _ecke(p:Vector2) -> Vector2i:
	return Vector2i(floori((p.x+5355)/400)*400-5355,floori((p.y-1780)/400)*400+1780)

func hoehe(p:Vector2) -> float:
	var e:=_ecke(p)
	if not aktiv.has(e):return NAN
	var a:PackedFloat32Array=aktiv[e][1]
	var uv:=(p-Vector2(e))/8.0
	var k:=floori(uv.x)+51*floori(uv.y)
	var u:=uv.x-floorf(uv.x)
	var v:=uv.y-floorf(uv.y)
	if u+v<=1:return a[k]*(1-u-v)+a[k+1]*u+a[k+51]*v
	return a[k+52]*(u+v-1)+a[k+51]*(1-u)+a[k+1]*(1-v)

func _process(dt:float) -> void:
	takt-=dt
	if takt>0:return
	takt=0.055
	# Der Horizont hängt nicht am eigenen Wagen, den es im Fotomodus nicht gibt.
	saum.anzeigen(self,welt.stadt)
	if laeuft or welt.auto==null:return
	var f:Node3D=welt.stadt.fokus
	if not is_instance_valid(f):return
	var p:=Vector2(f.global_position.x,f.global_position.z)
	var kamera:=get_viewport().get_camera_3d()
	if kamera and kamera.global_position.distance_squared_to(f.global_position)>160000 and kamera.global_position.z>2300:
		p=Vector2(kamera.global_position.x,kamera.global_position.z)
	if flugzeuge.is_empty() and p.distance_squared_to(START)<650*650:
		aufbauen()
		bereit=true
	if not flugzeuge.is_empty():
		for flieger in flugzeuge:
			flieger.visible=flieger.fliegt or p.distance_squared_to(Vector2(flieger.global_position.x,flieger.global_position.z))<980*980
	weite.visible=p.y>1300 and p.x< -340
	if aktiv.is_empty() and not weite.visible and p.x>-1200:return
	for e in aktiv.keys():
		if (Vector2(e)+Vector2(200,200)).distance_to(p)>1120:
			_ferne(e).nah(e,false)
			aktiv[e][0].queue_free()
			aktiv.erase(e)
	var nah:=990.0
	var ziel:=Vector2i.ZERO
	for i in range(-2,3):
		for j in range(-2,3):
			var e:=_ecke(p)+Vector2i(i,j)*400
			var dist:=(Vector2(e)+Vector2(200,200)).distance_to(p)
			if dist>=nah or aktiv.has(e):continue
			if not _gibt_es(e):continue
			nah=dist
			ziel=e
	if ziel!=Vector2i.ZERO:
		_lade(ziel)
		if nah<550:takt=0.0

## Einmal je Kachel auf der Platte nachsehen. Am Stadtrand fehlen die meisten, die Suche liefe sonst endlos.
func _gibt_es(e:Vector2i) -> bool:
	if not _bekannt.has(e):_bekannt[e]=FileAccess.file_exists(_pfad(e)+".bin")
	return _bekannt[e]

func _ferne(e:Vector2i) -> Node3D:
	return nordweite if e.y<1780 else weite

func _pfad(e:Vector2i) -> String:
	return (NORDWEST if e.y<1780 else ORDNER)+str(e.x)+"_"+str(e.y)

func _lade(e:Vector2i) -> void:
	if aktiv.has(e):return
	var pfad:=_pfad(e)
	var a:=FileAccess.get_file_as_bytes(pfad+".bin").to_float32_array()
	if a.size()<2601:return
	preload("res://scripts/erpftinger_strasse.gd").anschliessen(e,a)
	preload("res://scripts/b17.gd").anschliessen(e,a)
	preload("res://scripts/kasernenring.gd").anschliessen(e,a)
	var gruppe:=Node3D.new()
	add_child(gruppe)
	aktiv[e]=[gruppe,a]
	var bild:=Image.new()
	if bild.load_png_from_buffer(FileAccess.get_file_as_bytes(pfad+".rgb"))!=OK:
		push_error("Flurkarte fehlt "+pfad)
		return
	bild.generate_mipmaps()
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for j in 51:
		for i in 51:
			var k:=j*51+i
			st.set_uv(Vector2(i,j)/50.0)
			# Im Nordwesten endet das Gelände genau an der Stadtkante, die letzte Spalte taucht darunter.
			st.add_vertex(Vector3(-2165 if i==49 and e.y<1780 and e.x==-2555 else e.x+i*8,a[k],e.y+j*8))
			if i>0 and j>0:
				for nr in [k-52,k-51,k-1,k-51,k,k-1]:st.add_index(nr)
	st.generate_normals()
	_ferne(e).vorbereiten()
	_ferne(e).nah(e,true)
	var mat:ShaderMaterial=_ferne(e).material(ImageTexture.create_from_image(bild))
	dorfbau.boden(mat,e)
	preload("res://scripts/flurholz.gd").baue(gruppe,e,bahn,dorfbau)
	_baue(gruppe,st.commit(),mat)
	if FileAccess.file_exists(pfad+".geo"):
		var v:=FileAccess.get_file_as_bytes(pfad+".geo").to_float32_array()
		var haus:=SurfaceTool.new()
		haus.begin(Mesh.PRIMITIVE_TRIANGLES)
		haus.set_smooth_group(-1)
		for k in range(0,v.size(),6):
			haus.set_uv(Vector2(v[k+3],v[k+4]))
			haus.set_uv2(Vector2(v[k+5],0))
			haus.add_vertex(Vector3(v[k],v[k+1],v[k+2]))
		haus.generate_normals()
		var wand:=ShaderMaterial.new()
		wand.shader=dorf
		wand.set_shader_parameter("ziegel",preload("res://texturen/dach.jpg"))
		wand.set_shader_parameter("putz",preload("res://texturen/putz.jpg"))
		aktiv[e].append(_baue(gruppe,haus.commit(),wand))
		dorfbau.pruefe_kachel(e)
	var baeume:={"Baum_Linde":[],"Baum_Ahorn":[],"Baum_Fichte":[]}
	for k in range(2601,a.size(),3):
		var ort:=Vector2(a[k],a[k+1])
		var y:=hoehe(ort)
		if not is_finite(y):continue
		var m:=0.73+0.49*fposmod(ort.x*0.414,1.0)
		var art:String=["Baum_Linde","Baum_Ahorn","Baum_Fichte","Baum_Fichte"][int(a[k+2])]
		baeume[art].append(Transform3D(Basis(Vector3.UP,ort.x).scaled(Vector3.ONE*m),Vector3(ort.x,y-0.09,ort.y)))
	dorfbau.baeume(e,baeume)
	Moebel.stelle_modelle(gruppe,baeume,650)

func _baue(gruppe:Node3D,netz:Mesh,mat:Material) -> MeshInstance3D:
	var m:=MeshInstance3D.new()
	m.mesh=netz
	m.material_override=mat
	gruppe.add_child(m)
	var koerper:=StaticBody3D.new()
	var form:=CollisionShape3D.new()
	var shape:=netz.create_trimesh_shape()
	shape.backface_collision=true
	form.shape=shape
	koerper.add_child(form)
	gruppe.add_child(koerper)
	return m
