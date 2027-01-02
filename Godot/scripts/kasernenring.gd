extends RefCounted
## Die Platten liegen über einem gemeinsamen Erdplanum. Außerhalb des Zauns
## geht das 8-m-Raster mit einer Böschung in die unveränderte Flur über.
const O := Vector2(-3136,4780)
const RAND := Rect2(-3377,4728,270,282)


static func anschliessen(e: Vector2i, daten: PackedFloat32Array) -> void:
	if not RAND.grow(35).intersects(Rect2(Vector2(e),Vector2(400,400))): return
	for j in 51:
		for i in 51:
			var p := Vector2(e)+Vector2(i*8,j*8)-O
			var abstand := maxf(maxf(-240-p.x,p.x-16),maxf(-51-p.y,p.y-229))
			if abstand>32.0 or p.x>=28.0: continue
			var k := j*51+i
			var oben := 47.34+0.9*smoothstep(96,105,-p.x)
			if p.y>31 and p.x> -97:
				var ziel := 0.86 if p.x < -70 else 1.24
				oben += clampf((p.y-32.0)/18.0,0.0,1.0)*ziel
			# Die Straßenseite und die Böschung bleiben auf Originalhöhe.
			var anteil := maxf(smoothstep(5,32,abstand),smoothstep(20,28,p.x))
			daten[k] = lerpf(oben,daten[k],anteil)


static func baue(h) -> void:
	const Feld := preload("res://scripts/vorfeld.gd")
	Feld._platte(h,-240,-158,-51,-15,0.9)
	Feld._platte(h,-240,-136,-15,31,0.9)
	Feld._platte(h,-240,-105,31,225,0.9)
	Feld._platte(h,-105,-76,49,225,0.9)
	_eckrampe(h)
	Feld._rampe(h,Vector3(-86,0.45,40),Vector3(0,0.45,9),Vector3(10,0,0))
	h._zaun(Vector3(-239.85,0.9,-51),Vector3(-239.85,0.9,224.85))
	h._zaun(Vector3(-240,0.9,224.85),Vector3(-76,0.9,224.85))
	h._zaun(Vector3(-105,0.9,49),Vector3(-105,0.9,31))
	# Wohn- und Sportbereich westlich der Ringstraße, technische Dienste östlich.
	preload("res://scripts/baracken.gd").baue(h)
	preload("res://scripts/sportfeld.gd").baue(h)
	preload("res://scripts/bunkerhof.gd").baue(h)
	_strasse(h,Vector3(-151,0.912,116),Vector3(11,0.02,200))
	_strasse(h,Vector3(-125,0.912,59),Vector3(61,0.02,10))
	for z: float in [116,151.5,181,190,199]:
		_strasse(h,Vector3(-141,0.912,z),Vector3(11.0,0.019,7.5))
	for z: float in [59,162]:
		_strasse(h,Vector3(-158.75,0.912,z),Vector3(4.5,0.019,3.6))
	for i in 24:
		var z := 20.0+i*8.0
		if absf(z-59.0)>6.0:
			h._teil(Vector3(-151,0.926,z),Vector3(0.13,0.006,3),h.FIRN)
	for z: float in [12,69,106,141,174,211]:
		var ort := Vector3(-158,0.9,z)
		h._wand(ort+Vector3.UP*3.1,Vector3(0.15,6.2,0.15),h.STAHL)
		h._teil(ort+Vector3(0.85,6.2,0),Vector3(1.95,0.16,0.26),h.STAHL)
		h._teil(ort+Vector3(1.44,6.10,0),Vector3(0.85,0.08,0.23),h.LICHT,h.LICHTER)
	h._schrift("UNTERKÜNFTE  ·  KANTINE",Vector3(-160,2.4,55),0.0031)
	h._schrift("SPORTPLATZ",Vector3(-160,2.4,158),0.0031)
	for z: float in [55,158]:
		h._teil(Vector3(-160.08,2.4,z),Vector3(0.14,0.64,4.6),h.GRUEN)
		for s: float in [-1,1]:
			h._wand(Vector3(-160.08,1.52,z+2*s),Vector3(0.08,1.24,0.08),h.STAHL)


## Die Nordkante fällt nach Osten, die Ostkante steigt nach Süden.
## Die Diagonale vermeidet eine 90 cm hohe Stufe an der Ringstraße.
static func _eckrampe(h) -> void:
	var a := Vector3(-105,0.9,31)
	var b := Vector3(-96,0,31)
	var c := Vector3(-96,0.9,49)
	var d := Vector3(-105,0.9,49)
	var flaeche := PackedVector3Array([a,b,c,a,c,d])
	var bau: SurfaceTool = h._teile[h.BODEN]
	bau.set_color(h.STEIN)
	for i in [0,3]:
		var u: Vector3 = flaeche[i+1]-a
		var v: Vector3 = flaeche[i+2]-a
		bau.set_normal(v.cross(u).normalized())
		for j in 3: bau.add_vertex(flaeche[i+j])
	var netz := ConcavePolygonShape3D.new()
	netz.set_faces(flaeche)
	netz.backface_collision = true
	var teil := CollisionShape3D.new()
	teil.shape = netz
	h._fest.add_child(teil)


static func _strasse(h,p: Vector3,m: Vector3) -> void:
	h._teil(p,m,Color("636363"))
