extends Node3D
var aktiv := false
var offen := false
var winkel := 0.0
var feld
var zeit := 0.0
var segel := Node3D.new()
var vortrieb := 0.0
var stoffe := {}

func _ready() -> void:
	add_child(segel)
	segel.visible=false
	# Gewölbter Zellenflügel aus farbigen Rippen mit Untersegel und Fangleinen.
	for i in 11:
		var netz:=SurfaceTool.new()
		netz.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in 12:
			var a:=punkt(i,j)
			var b:=punkt(i+1,j)
			var c:=punkt(i,j+1)
			var d:=punkt(i+1,j+1)
			for p in [a,b,c,b,d,c]:
				netz.add_vertex(p)
		netz.generate_normals()
		var flaeche:=MeshInstance3D.new()
		flaeche.mesh=netz.commit()
		flaeche.material_override=stoff(["e23c26","ffb72a","ffefd3","15445a","17475a","ffedd5","17475a","15445a","ffefd3","ffb72a","e23c26"][i])
		segel.add_child(flaeche)
	for i in [0,2,4,7,9,11]:
		for j in [7,11]:
			var o:=Vector3(0.31*signf(i-5.5),1.24,0)
			var end:=punkt(i,j)
			var leine:=MeshInstance3D.new()
			var seil:=BoxMesh.new()
			seil.size=Vector3(0.013,0.013,o.distance_to(end))
			leine.mesh=seil
			leine.material_override=stoff("413b32")
			segel.add_child(leine)
			leine.position=(end+o)*0.5
			leine.basis=Basis.looking_at(end-o,Vector3.UP)

func stoff(farbe:String) -> Material:
	if not stoffe.has(farbe):
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color(farbe)
		mat.roughness=0.85
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		stoffe[farbe]=mat
	return stoffe[farbe]

func punkt(i:int,j:int) -> Vector3:
	var t:float=i/5.5-1.0
	var a:float=j*TAU/12
	return Vector3(3.8*t,6.1-1.44*t*t+0.32*sin(a)*(1.2-0.65*cos(a))-0.09*cos(a),1.44*cos(a)+0.4*t*t)

func start(ort:Vector3,gier:float,tempo:float) -> void:
	aktiv=true
	offen=false
	winkel=gier-PI/2
	zeit=0
	vortrieb=tempo*0.68
	segel.visible=false
	var w=feld.welt
	var p:Spieler=w.spieler
	p.global_position=ort
	p.velocity=Vector3.DOWN
	p.gesperrt=true
	p.waffe.hide()
	p.set_physics_process(false)
	if p._figur: p._figur.spiele("Jump_Start")
	w.kamera.yaw=winkel
	w.kamera.pitch=-0.26
	w.kamera.abstand_setzen(13.0)
	w.kamera.hoehe=2.7
	global_position=ort

func ende() -> void:
	if not aktiv: return
	aktiv=false
	offen=false
	segel.visible=false
	var w=feld.welt
	var p:Spieler=w.spieler
	var aufprall:float=-p.velocity.y
	p.velocity=Vector3.ZERO
	p.gesperrt=false
	p.waffe.show()
	p.set_physics_process(true)
	w.kamera.folge_yaw=NAN
	w.kamera.abstand_setzen(4.5)
	w.kamera.hoehe=p.augenhoehe
	if p.is_on_floor() and aufprall>8: p._gelandet(aufprall)

func _physics_process(dt:float) -> void:
	if not aktiv: return
	var p:Spieler=feld.welt.spieler
	zeit+=dt
	if not offen and zeit>0.22 and Input.is_action_just_pressed("springen"):
		offen=true
		segel.visible=true
		segel.scale=Vector3.ONE*0.12
	var lenken:=Input.get_axis("rechts","links")
	winkel+=lenken*(1.12 if offen else 0.62)*dt
	var zug:=Input.get_axis("rueckwaerts","vorwaerts")
	var vor:=Vector3(-sin(winkel),0,-cos(winkel))
	vortrieb=move_toward(vortrieb,8+zug*4 if offen else 13.0,dt*22)
	var sinken:=move_toward(p.velocity.y,-3.6-zug*1.1 if offen else -47.0,(28 if offen else 12)*dt)
	p.velocity=vor*vortrieb+Vector3.UP*sinken
	p.move_and_slide()
	p._koerper.rotation.y=winkel
	global_position=p.global_position
	rotation.y=winkel
	segel.scale=segel.scale.lerp(Vector3.ONE,minf(1,dt*6))
	segel.rotation.z=lerpf(segel.rotation.z,lenken*0.14,dt*3)
	feld.welt.kamera.folge_yaw=winkel
	var wasser:float=p.wasser.pegel(global_position)
	if p.is_on_floor() or global_position.y<wasser-0.44:
		var sicher:=offen and p.is_on_floor() and sinken>=-7
		ende()
		if sicher and p.kann_interagieren():
			feld.rueckflug=18.0
			Schaden.rueckmeldung(get_tree(),"Sicher gelandet   ·   "+("Steuerkreuz hoch" if get_node("/root/Gamepad").aktiv else "R")+" zurück zur Flugschule")
	elif global_position.y< -12:
		ende()
		feld.rueckholen()
