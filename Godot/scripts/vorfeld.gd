extends RefCounted
## Lokale Meter ab dem Landekreis. Die Werft liegt erhöht, das Vorfeld der
## B-52 geht über eine breite Rampe in die südliche Bahn über.
const START := Vector3(-42,1.30,74)
const JET := Vector3(-89,0,3)
const PANZER := [Vector3(-65,0,17),Vector3(-65,0,25)]
const STAND := [Vector3(-62,0,-29),Vector3(-78,0,-29),Vector3(-92,0,-29),
	Vector3(-109,0.90,-29),Vector3(-126,0.90,-29),Vector3(-143,0.90,-29),Vector3(-213,0.90,-29),Vector3(-229,0.90,-29)]


static func baue(h) -> void:
	_platte(h,-136,-105,-15,31,0.90)
	_platte(h,-96,-50,-15,31,0.0)
	_platte(h,-50,16,19,31,0.0)
	_platte(h,-158,-105,-51,-15,0.90)
	_platte(h,-96,-50,-51,-15,0.0)
	_rampe(h,Vector3(-100.5,0.45,-10),Vector3(0,0,41),Vector3(4.5,-0.45,0))
	_rampe(h,Vector3(-42,0.65,40),Vector3(0,0.65,9),Vector3(34,0,0))
	_platte(h,-76,-8,49,229,1.30)
	# Die Stirnseiten bleiben frei. Kein Querzaun an den Startschwellen.
	h._zaun(Vector3(-135.85,0.9,-15),Vector3(-135.85,0.9,30.85))
	h._zaun(Vector3(-136,0.9,30.85),Vector3(-110,0.9,30.85))
	h._zaun(Vector3(-96,0,30.85),Vector3(-76,0,30.85))
	h._zaun(Vector3(-8,0,30.85),Vector3(16,0,30.85))
	h._zaun(Vector3(-157.85,0.9,-50.85),Vector3(-157.85,0.9,-34))
	h._zaun(Vector3(-50,0,-51),Vector3(-50,0,-15))
	for seite: float in [-1,1]:
		var rand := -42+33.8*seite
		h._zaun(Vector3(rand,1.3,49),Vector3(rand,1.3,228))
		h._teil(Vector3(-42+31.0*seite,1.312,139),Vector3(0.20,0.018,179),h.FIRN)
		for j in 17:
			var p := Vector3(-42+32.1*seite,1.33,54+10.5*j)
			h._teil(p,Vector3(0.33,0.07,0.55),h.STAHL)
			h._teil(p+Vector3.UP*0.065,Vector3(0.26,0.09,0.40),Color("b1dcff"),h.LICHTER)
		for j in 6:
			for z: float in [55,222]:
				h._teil(Vector3(-42+seite*(4.0+3.1*j),1.314,z),Vector3(1.6,0.018,9),h.FIRN)
	for j in 12:
		h._teil(Vector3(-42,1.312,67+j*13),Vector3(0.32,0.018,6.6),h.FIRN)
	for p: Vector3 in STAND:
		for s: float in [-1,1]:
			h._teil(p+Vector3(s*6.86,0.009,0),Vector3(0.12,0.015,14),h.GOLD)
		h._teil(p+Vector3(0,0.01,6.95),Vector3(13.8,0.016,0.12),h.GOLD)
		h._teil(p+Vector3(0,0.01,-13),Vector3(0.11,0.016,12),h.GOLD)
	for p: Vector3 in PANZER:
		for s: float in [-1,1]:
			h._teil(p+Vector3(0,0.01,s*3.1),Vector3(13,0.017,0.15),h.GOLD)
	for i in 16:
		var winkel := TAU*i/16.0
		h._teil(JET+Vector3(cos(winkel)*6.8,0.013,sin(winkel)*6.8),Vector3(0.14,0.02,2.4),h.FIRN,h.BAU,Basis(Vector3.UP,-winkel))
	# Lesbar aus dem Auto bereits vor der Einfahrt.
	h._teil(Vector3(15.95,2.05,-5.24),Vector3(0.14,1.55,4.76),Color("7c2d22"))
	h._schrift("SPERRGEBIET",Vector3(16.04,2.36,-5.24),0.0056)
	h._schrift("BETRETEN LÖST ALARM AUS",Vector3(16.04,1.80,-5.24),0.0029)


static func _platte(h,x:float,x1:float,z:float,z1:float,y:float) -> void:
	var p := Vector3((x+x1)/2,y-1.6,(z+z1)/2)
	var m := Vector3(x1-x,3.2,z1-z)
	h._teil(p,m,h.STEIN,h.BODEN)
	h._box(p,m,false)


static func _rampe(h,p:Vector3,u:Vector3,v:Vector3) -> void:
	h._flaeche(h.BODEN,p,u,v,h.STEIN)
	var r := ConcavePolygonShape3D.new()
	r.set_faces(PackedVector3Array([p-u-v,p-u+v,p+u+v,p-u-v,p+u+v,p+u-v]))
	r.backface_collision = true
	var k := CollisionShape3D.new()
	k.shape = r
	h._fest.add_child(k)
	for s: float in [-1,1]:
		if u.y != 0:
			h._flaeche(h.BAU,p+v*s-Vector3.UP*1.6,u*s,Vector3.DOWN*1.6,h.STEIN)
		else:
			h._flaeche(h.BAU,p+u*s-Vector3.UP*1.6,Vector3.DOWN*1.6,v*s,h.STEIN)
