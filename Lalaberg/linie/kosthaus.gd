extends "res://auftakt/formen.gd"
## Die offene Tür ist derselbe Punkt im Grundriss und auf dem Gehweg.
const KUECHE := Transform3D(Basis(Vector3.UP,-PI/2),Vector3(4.22,0,9.55))
const SCHWELLE := Vector3(3.45,0,4.75)
var mantel:=Node3D.new()
var fluegel:=Node3D.new()
var neben:=Node3D.new()
var wand:=StaticBody3D.new()
var kapsel:=CapsuleShape3D.new()
var busform:=StaticBody3D.new()
var buskasten:=CollisionShape3D.new()

func _kollision(p: Vector3,d: Vector3) -> void:
	var box:=BoxShape3D.new()
	box.size=d
	var hit:=CollisionShape3D.new()
	hit.shape=box
	hit.position=p
	wand.add_child(hit)

func baue() -> void:
	add_child(wand)
	add_child(mantel)
	add_child(neben)
	add_child(fluegel)
	kapsel.radius=0.28
	kapsel.height=1.48
	_kollision(Vector3(0,5,-21.5),Vector3(62,10,10.3))
	_kollision(Vector3(4.22,6,9.75),Vector3(6.7,12,8.94))
	_kollision(Vector3(-7.3,0.65,0.81),Vector3(2.2,1.3,0.54))
	_kollision(Vector3(4.57,0.92,0.71),Vector3(0.24,1.86,0.24))
	_kollision(Vector3(-5.41,1.25,-0.285),Vector3(0.22,2.5,0.22))
	# Bus als Hindernis für den frei gefahrenen Riedl.
	add_child(busform)
	var kiste:=BoxShape3D.new()
	kiste.size=Vector3(10.23,2.64,2.53)
	buskasten.shape=kiste
	busform.add_child(buskasten)
	var front:=Node3D.new()
	mantel.add_child(front)
	front.position=SCHWELLE
	front.rotation.y=PI
	_box(front,Vector3(-0.77,7.53,-4.88),Vector3(6.94,9.44,9.8),"e2bc84")
	_box(mantel,Vector3(0.86,1.4,9.61),Vector3(0.11,2.8,9.72),"d4ab76")
	_box(mantel,Vector3(4.22,1.4,14.4),Vector3(6.87,2.80,0.16),"e2bc84")
	for s: float in [-1,1]:
		var breite:=3.46-0.77*s-0.94
		_box(front,Vector3(s*(0.94+breite/2),1.42,-0.07),Vector3(breite,2.84,0.20),"ebc690")
		_box(front,Vector3(s*(0.94+breite/2),0.28,0.05),Vector3(breite,0.56,0.11),"887164")
		_box(front,Vector3(s*0.99,1.31,0.086),Vector3(0.16,2.62,0.18),"456658")
	_box(front,Vector3(0,2.68,0.03),Vector3(2.21,0.32,0.19),"456658")
	_box(front,Vector3(0,2.86,0.45),Vector3(2.61,0.1,1.14),"386758")
	_text(front,Vector3(0,2.67,0.14),"KOSTHAUS",0.196,"fff3cc")
	_box(front,Vector3(-1.39,1.75,0.11),Vector3(0.52,0.38,0.12),"224765")
	_text(front,Vector3(-1.39,1.75,0.18),"102",0.235,"fff4d3")
	_box(front,Vector3(-1.39,1.24,0.11),Vector3(0.36,0.5,0.16),"67543b")
	for i in 4:
		_box(front,Vector3(-1.39,1.39-i*0.10,0.2),Vector3(0.26,0.061,0.02),"f5d894")
	fluegel.position=SCHWELLE+Vector3(0.91,0,0)
	_box(fluegel,Vector3(-0.91,1.29,0),Vector3(1.81,2.58,0.10),"23544d")
	for i in 2:
		_box(fluegel,Vector3(-0.91,0.62+1.22*i,-0.06),Vector3(1.48,1.05,0.045),"527765" if i==0 else "93afb3")
	_box(fluegel,Vector3(-1.64,1.15,-0.13),Vector3(0.09,0.45,0.11),"cf9a43")
	for etage in 3:
		var y:=4.58+3.1*etage
		_box(front,Vector3(-0.77,y-1.42,0.1),Vector3(7,0.118,0.25),"f9daaf")
		for x: float in [-3.02,-0.77,1.48]:
			_fenster(front,x,y,etage%2==0)
	_fenster(front,-2.83,1.6,false)
	_box(front,Vector3(-0.77,12.35,-4.85),Vector3(7.5,0.35,10.54),"744334")
	_box(front,Vector3(-0.77,12.07,0.16),Vector3(7.23,0.2,0.37),"fff1cf")
	for i in 6:
		var x: float=[-37,-22,-8.6,16.3,29,41][i]
		var b: float=[14,15,11,13,11,12][i]
		var h:=8.4+(i%3)*2.65
		var putz: String=["dc9b70","afbc93","deb573","d89167","e2d5b6","afbac2"][i]
		_box(neben,Vector3(x,h/2,11.1),Vector3(b,h,10.3),putz)
		_box(neben,Vector3(x,h,11.1),Vector3(b+0.58,0.59,11.2),"884538")
		_kollision(Vector3(x,h/2,11.1),Vector3(b,h,10.3))
		for j in 3+i%3:
			for sp in 5:
				_box(neben,Vector3(x+(sp-2)*b/5,1.48+j*2.56,5.9),Vector3(1.57,1.83,0.18),"fff0ca")
				_box(neben,Vector3(x+(sp-2)*b/5,1.48+j*2.56,5.79),Vector3(1.39,1.6,0.075),"486075")
	_box(self,Vector3(0,-0.095,11.5),Vector3(94,0.14,13),"778448")
	for n in [neben,mantel]:
		for m in n.find_children("*","MeshInstance3D",true,false): m.visibility_range_end=280.0

func _fenster(parent: Node3D,x: float,y: float,laden: bool) -> void:
	_box(parent,Vector3(x,y,0.11),Vector3(1.42,1.88,0.16),"ffedc8")
	for s: float in [-1,1]:
		_box(parent,Vector3(x+0.336*s,y,0.20),Vector3(0.591,1.64,0.07),"415c67")
		if laden: _box(parent,Vector3(x+0.89*s,y,0.215),Vector3(0.34,1.79,0.12),"446953")
	_box(parent,Vector3(x,y+0.39,0.24),Vector3(1.38,0.075,0.05),"eedbad")
	_box(parent,Vector3(x,y-0.94,0.25),Vector3(1.6,0.11,0.44),"ffe1bb")

func einblick(innen: bool,distanz: float) -> void:
	mantel.visible=not innen
	neben.visible=not innen
	fluegel.rotation.y=1.49*clampf(4.6-distanz,0,1)
	fluegel.visible=not innen or distanz<2.8

func schritt(p: Vector3,bewegung: Vector2) -> Vector3:
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=kapsel
	query.collision_mask=3
	for achse in [0,2]:
		var ziel:=p
		ziel[achse]+=bewegung.x if achse==0 else bewegung.y
		query.transform=Transform3D(Basis.IDENTITY,Vector3(ziel.x,0.91,ziel.z))
		if get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): p=ziel
	var strasse:=p.z< -0.6 and p.z> -11.5 and absf(p.x)<47
	p.y=-0.14 if strasse else 0
	return p
