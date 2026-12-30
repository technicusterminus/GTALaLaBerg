extends Node3D
## Im Werkbus begegnet uns der Frühverkehr. Die Gegenrichtung benutzt
## durchgehend die freie Fahrspur und fährt an allen Haltebuchten vorbei.

const Kurs := preload("res://linie/kurs.gd")
const FARBEN := ["b13e2d","e1b654","597b90","f6f1db","31756e","812f35","cfcdba","a2b3b0"]
const ANZAHL := 26
var _kurs
var _zeit := 0.0
var _spur: Array[Curve3D]=[]
var _meter: Array[PackedFloat32Array]=[]
var _autos: Array[Node3D]=[]
var _bahn: Array[Node3D]=[]
var _netz := SurfaceTool.new()
var _stoff := StandardMaterial3D.new()


func baue(kurs: Node3D) -> void:
	_kurs=kurs
	_stoff.vertex_color_use_as_albedo=true
	_stoff.vertex_color_is_srgb=true
	_stoff.roughness=0.46
	_stoff.cull_mode=BaseMaterial3D.CULL_DISABLED
	for seite: float in [-1,1]: _strecke(seite)
	_netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ANZAHL:
		_auto(i)
		_autos.append(_fertig())
	for i in 3:
		_triebzug(i)
		_bahn.append(_fertig())
	tick(0.0)


func _bogen(k: Curve3D,x: float,z: float,r: float,von: float,bis: float) -> void:
	for i in 17:
		var w:=lerpf(von,bis,i/16.0)
		k.add_point(Vector3(x+r*cos(w),-0.14,z+r*sin(w)))


func _strecke(seite: float) -> void:
	# Positive Seite führt in Richtung Eisenried, negative zurück zur 102.
	var k:=Curve3D.new()
	k.bake_interval=1.0
	k.add_point(Vector3(160+seite*2.75,-0.14,155))
	_bogen(k,153,0.86,7+seite*2.75,0,-PI/2)
	if seite<0:
		# Abstand zum geparkten Riedl auf der Hofseite.
		for x: float in [52,31,22,10,1,-20]:
			k.add_point(Vector3(x,-0.14,-3.39-1.42*(1-smoothstep(7.0,36.0,absf(x-16)))))
	_bogen(k,-1183,-23.14,17-seite*2.75,PI/2,PI)
	for s in range(400,4761,5):
		k.add_point(Vector3(Kurs.achse(s)+seite*2.75,-0.14,-6.14-s))
	_bogen(k,-1193,-4779.14,7-seite*2.75,PI,PI*1.5)
	k.add_point(Vector3(-1133,-0.14,-4786.14+seite*2.75))
	_spur.append(k)
	# Die Fahrzeuge erhalten versetzte Fahrzeiten. Das Bremsen vor der
	# Kurve bleibt für alle gleich, schnellere Wagen laufen nicht auf.
	var t:=PackedFloat32Array()
	var m:=0.0
	while m<k.get_baked_length():
		t.append(m)
		var p:=k.sample_baked(m)
		var v:=lerpf(12.3,20.2,smoothstep(415,600,-p.z)*(1-smoothstep(4120,4380,-p.z)))
		var abstand:=minf(Vector2(p.x+1183,p.z+23.14).length(),minf(Vector2(p.x-153,p.z-0.86).length(),absf(p.z+4786)))
		m+=0.25*lerpf(6.6,v,smoothstep(23,69,abstand))
	_meter.append(t)


func tick(dt: float) -> void:
	_zeit+=dt
	var ort: Vector3=_kurs.position_bus()
	var seite:=1 if _kurs.teil>Kurs.ANKUNFT else 0
	var k:=_spur[seite]
	var t:=_meter[seite]
	for i in ANZAHL:
		var auto:=_autos[i]
		var anteil:=fposmod((_zeit*4.0)/(t.size()-1)+(i+0.29*sin(7.5*i))/ANZAHL,1.0)
		var j: float=(anteil if seite==1 else 1-anteil)*(t.size()-1)
		var n:=mini(int(j),t.size()-2)
		var m:=lerpf(t[n],t[n+1],j-n)
		var p:=k.sample_baked(m)
		# Am Werkstor keine neuen Linksabbieger vor den Bus setzen.
		if p.distance_squared_to(ort)>370*370 or (ort.z< -4410 and (not auto.visible or p.z< -4750)):
			auto.hide()
			continue
		auto.show()
		var v:=k.sample_baked(m+1)-k.sample_baked(m-1)
		auto.transform=Transform3D(Basis.looking_at(v if seite==1 else -v),p)
	_zug(ort)


func _gleis(s: float) -> Vector3:
	return Vector3(Kurs.achse(s)-46.0,0.144,-s-6.14)


func _zug(ort: Vector3) -> void:
	# Zwei Endhalte mit 24 Sekunden Beschleunigung bzw. Ausrollen.
	var fahrt: float=4515.0/28.0+24.0
	var t:=fposmod(_zeit,2*fahrt+117)
	var hin:=t>=fahrt+18
	var u:=clampf(t-fahrt-18 if hin else t,0,fahrt)
	var m:=28*(u-12)
	if u<24: m=14*u*u/24
	elif u>fahrt-24: m=4515-14*(fahrt-u)*(fahrt-u)/24
	var s:=485+m if hin else 5000-m
	# Der seitliche Versatz der Bahn verändert die Bogenlänge. Die Abstände
	# der Kupplungen bleiben auch in der großen Kurve an den Auen konstant.
	for i in 3:
		var delta: float=(i-1)*15.9
		for j in 2:
			var mitte:=s+delta*0.5
			delta=(i-1)*31.8/(_gleis(mitte+1)-_gleis(mitte-1)).length()
		var a:=s+delta
		var p:=_gleis(a)
		var teil:=_bahn[i]
		teil.visible=p.distance_squared_to(ort)<560*560
		if teil.visible:
			var vor:=(_gleis(a+1)-_gleis(a-1)).normalized()
			teil.transform=Transform3D(Basis.looking_at(vor),p)


func _fertig() -> MeshInstance3D:
	var teil:=MeshInstance3D.new()
	_netz.set_material(_stoff)
	teil.mesh=_netz.commit()
	add_child(teil)
	_netz=SurfaceTool.new()
	_netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	return teil


func _block(p: Vector3,b: float,h: float,l: float,farbe: String,dach:=1.0,versatz:=0.0) -> void:
	var e:=PackedVector3Array()
	for i in 8:
		var oben:=i>=4
		e.append(p+Vector3((0.5 if i%2==1 else -0.5)*b*(dach if oben else 1.0),
			h*(0.5 if oben else -0.5),l*(0.5 if i%4>=2 else -0.5)*(dach if oben else 1.0)+(versatz if oben else 0.0)))
	_netz.set_color(Color(farbe))
	for f in [[0,1,3,2],[4,6,7,5],[0,4,5,1],[2,3,7,6],[1,5,7,3],[0,2,6,4]]:
		_netz.set_normal((e[f[1]]-e[f[0]]).cross(e[f[2]]-e[f[0]]).normalized())
		for j in [0,2,1,0,3,2]: _netz.add_vertex(e[f[j]])


func _rad(p: Vector3,r: float,seite: float) -> void:
	for innen in 2:
		var radius:=r*(0.56 if innen else 1.0)
		var a:=p+Vector3.RIGHT*seite*(0.016 if innen else 0.0)
		_netz.set_color(Color("bbc1bf" if innen else "28282b"))
		for i in 12:
			var b:=a+Vector3.UP.rotated(Vector3.RIGHT,TAU*i/12.0)*radius
			var c:=a+Vector3.UP.rotated(Vector3.RIGHT,TAU*(i+1)/12.0)*radius
			_netz.set_normal(Vector3.RIGHT*seite)
			for v: Vector3 in [a,c,b]: _netz.add_vertex(v)
			if not innen:
				_netz.set_normal((b-a).normalized())
				var d:=Vector3.RIGHT*seite*0.21
				for v: Vector3 in [b,c,b-d,c,c-d,b-d]: _netz.add_vertex(v)


func _auto(i: int) -> void:
	var lack: String=FARBEN[i%8]
	var bus:=i%5==2
	var klein:=i%3==0
	var l:=5.32 if bus else (3.77 if klein else 4.65)
	var b:=1.95 if bus else 1.79
	var h:=1.02 if bus else (0.61 if klein else 0.52)
	_block(Vector3(0,0.64,0),b,0.69,l,lack,0.98)
	_block(Vector3(0,0.36,0),b+0.03,0.15,l+0.10,"363c41")
	var oben:=Vector3(0,0.96+h/2,l*0.071)
	_block(oben,b-0.07,h,l*0.71,"30454f",0.86 if bus else 0.73,0.16)
	_block(oben+Vector3(0,h/2,0.16),b*(0.85 if bus else 0.71),0.084,l*(0.62 if bus else 0.54),lack)
	_block(oben,b-0.06,h,0.13,lack,0.85 if bus else 0.73)
	if bus: _block(oben+Vector3(0,0,1.06),b-0.04,h,1.48,lack,0.93)
	_block(Vector3(0,0.61,-l/2),0.84,0.22,0.08,"202831")
	_block(Vector3(0,0.43,-l/2-0.058),0.47,0.11,0.037,"eceada")
	for d: float in [-1,1]:
		_block(Vector3(d*b*0.38,0.78,-l/2),0.35,0.147,0.068,"ffe9af")
		_block(Vector3(d*b*0.38,0.72,l/2),0.30,0.192,0.068,"a71f1c")
		_block(Vector3(d*b*0.5,1.02,-l*0.18),0.193,0.115,0.16,lack)
		for j: float in [-1,1]:
			_rad(Vector3(d*(b/2+0.025),0.34,l*0.31*j),0.34,d)


func _triebzug(i: int) -> void:
	_block(Vector3(0,0.65,0),2.41,0.63,15.92,"323d46")
	_block(Vector3(0,1.99,0),2.91,2.52,15.44,"e5dcca")
	_block(Vector3(0,2.46,0),2.97,1.18,15.51,"193b47")
	_block(Vector3(0,3.37,0),2.94,0.45,15.55,"217983",0.95)
	_block(Vector3(0,1.2,0),2.98,0.76,15.53,"217983")
	_block(Vector3(0,3.68,0),1.80,0.31,7.23,"879096")
	if i==1:
		_block(Vector3(0,4.0,0),1.35,0.23,1.58,"292f38")
		_block(Vector3(0,4.89,0),0.18,1.56,0.18,"455960")
		_block(Vector3(0,5.68,0),1.51,0.105,0.18,"41474b")
		_block(Vector3(0,5.74,0),1.17,0.043,0.095,"b6c1be")
	for d: float in [-1,1]:
		for j in 9:
			_block(Vector3(1.48*d,2.46,j*1.73-6.92),0.04,1.18,0.12,"afc1be")
		for n: float in [-1,1]:
			_block(Vector3(1.50*d,1.94,4.94*n),0.10,2.48,1.44,"d99a31")
			_block(Vector3(1.56*d,2.38,4.94*n),0.06,1.11,1.19,"294451")
			_block(Vector3(1.6*d,1.97,4.94*n),0.025,2.40,0.045,"152f32")
			for j: float in [-0.62,0.62]:
				_rad(Vector3(0.85*d,0.43,5.51*n+j),0.43,d)
		if i!=1:
			var z:=7.80*(i-1)
			_block(Vector3(d*0.91,1.41,z),0.44,0.22,0.11,"fff0b4" if i==0 else "ba302e")
