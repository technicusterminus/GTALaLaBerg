extends RefCounted
## Hochdach und Hecktüren. Ein gemeinsames Netz je Lack, Maße in Metern.
static var _modelle := {}
var _bau := SurfaceTool.new()
const GUMMI := Color("242a30")
const GLAS := Color("304654")
const ALU := Color("abb5b7")
const ROT := Color("b52328")

static func montiere(eltern: Node3D, firma: String, lack: Color) -> void:
	var streifen: Color = [Color("14716a"),Color("ba4426"),Color("19549a"),Color("815232")][firma.hash()%4]
	var key := Vector2i(lack.to_rgba32(),streifen.to_rgba32())
	if not _modelle.has(key):
		_modelle[key] = new()._form(lack,streifen)
	var aufbau := MeshInstance3D.new()
	aufbau.mesh = _modelle[key]
	aufbau.visibility_range_end = 500
	eltern.add_child(aufbau)
	for seite in [-1,1]:
		var text := Label3D.new()
		text.text = firma
		text.font_size = 56
		text.pixel_size = minf(0.004,0.055/firma.length())
		text.outline_size = 0
		text.modulate = streifen
		text.position = Vector3(-1.04,1.55,0.932*seite)
		text.rotation.y = PI if seite<0 else 0.0
		text.visibility_range_end = 65
		eltern.add_child(text)


func _punkt(p: Vector3, n: Vector3, farbe: Color) -> void:
	_bau.set_normal(n)
	_bau.set_color(farbe.srgb_to_linear())
	_bau.add_vertex(p)


func _blech(a: Vector3,b: Vector3,c: Vector3,d: Vector3,farbe: Color) -> void:
	var n := (b-a).cross(c-a).normalized()
	for p in [a,b,c,a,c,d]:
		_punkt(p,n,farbe)


func _leiste(x: float,y: float,z: float,l: float,h: float,t: float,farbe: Color) -> void:
	var mitte := Vector3(x,y,z)
	var halb := Vector3(l,h,t)*0.5
	for i in 3:
		var u := Basis.IDENTITY[(i+1)%3]*halb[(i+1)%3]
		var v := Basis.IDENTITY[(i+2)%3]*halb[(i+2)%3]
		for seite in [-1,1]:
			var m := mitte+Basis.IDENTITY[i]*halb[i]*float(seite)
			var a := u*float(seite)
			_blech(m-a-v,m+a-v,m+a+v,m-a+v,farbe)


func _form(lack: Color, akzent: Color) -> ArrayMesh:
	_bau.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Längsprofile vom gerundeten Heck bis an die Frontscheibe.
	# x, Dachhöhe, halbe Breite, Brüstung.
	var profile := [
		Vector4(-2.31,1.83,0.835,0.83),Vector4(-2.29,1.90,0.88,0.82),
		Vector4(-2.23,1.96,0.914,0.82),Vector4(-2.13,1.986,0.926,0.82),
		Vector4(-1.91,1.993,0.926,0.82),Vector4(-0.18,1.993,0.926,0.82),
		Vector4(0.04,1.984,0.923,0.84),Vector4(0.085,1.98,0.91,1.41),
		Vector4(0.26,1.935,0.853,1.425),Vector4(0.43,1.846,0.812,1.43),
		Vector4(0.60,1.71,0.779,1.43),Vector4(0.78,1.49,0.743,1.41)]
	var ringe := []
	for v: Vector4 in profile:
		var ring := [Vector3(v.x,v.w,-v.z)]
		var radius := minf(0.16,(v.y-v.w)*0.56)
		for seite in [-1,1]:
			for i in 7:
				var a := PI*0.5*(i if seite<0 else 6-i)/6.0
				ring.append(Vector3(v.x,v.y-radius+radius*sin(a),seite*(v.z-radius+radius*cos(a))))
		ring.append(Vector3(v.x,v.w,v.z))
		ringe.append(ring)
	for i in ringe.size()-1:
		for j in 15:
			for e in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
				var k: int = i+e.x
				var m: int = j+e.y
				var dx: Vector3 = ringe[mini(k+1,ringe.size()-1)][m]-ringe[maxi(k-1,0)][m]
				var dz: Vector3 = ringe[k][mini(m+1,15)]-ringe[k][maxi(m-1,0)]
				_punkt(ringe[k][m],dz.cross(dx).normalized(),lack)
	for j in range(1,15):
		for k in [0,ringe.size()-1]:
			for m in [0,j,j+1]:
				_punkt(ringe[k][m],Vector3.LEFT if k==0 else Vector3.RIGHT,lack)
	for seite: int in [-1,1]:
		var z := 0.928*seite
		_leiste(-1.056,1.14,z,2.20,0.115,0.009,akzent)
		_leiste(-1.056,1.05,z,2.20,0.024,0.009,akzent)
		_leiste(-1.05,0.885,0.953*seite,2.24,0.069,0.03,GUMMI)
		_leiste(-1.08,1.817,0.92*seite,1.96,0.022,0.018,ALU)
		_leiste(-1.04,1.995,0.676*seite,1.97,0.012,0.022,GUMMI)
		# Schiebetür und Führung auf der Bordsteinseite.
		if seite>0:
			for x in [-1.41,0.015]:
				_leiste(x,1.35,z,0.012,0.91,0.012,GUMMI)
			_leiste(-1.79,1.31,z,0.72,0.028,0.025,GUMMI)
			_leiste(-0.17,1.30,z,0.16,0.045,0.042,GUMMI)
		_leiste(-2.316,1.52,0.399*seite,0.018,0.49,0.70,GUMMI)
		_leiste(-2.329,1.52,0.399*seite,0.014,0.444,0.659,GLAS)
		_leiste(-2.322,1.12,0.382*seite,0.018,0.102,0.73,akzent)
		_leiste(-2.31,1.213,0.81*seite,0.068,0.706,0.084,GUMMI)
		for h in [1.04,1.24,1.44]:
			var licht := ROT if h!=1.24 else Color("f59426")
			_leiste(-2.35,h,0.81*seite,0.04,0.179,0.078,licht)
		for h in [1.00,1.68]:
			_leiste(-2.337,h,0.72*seite,0.041,0.068,0.052,ALU)
	_leiste(-2.329,1.345,0,0.022,0.99,0.018,GUMMI)
	_leiste(-2.35,1.02,0.154,0.041,0.053,0.18,GUMMI)
	_leiste(-2.31,1.837,0,0.028,0.046,0.54,ROT)
	_bau.index()
	var stoff := StandardMaterial3D.new()
	stoff.vertex_color_use_as_albedo = true
	stoff.roughness = 0.39
	stoff.metallic = 0.17
	stoff.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bau.set_material(stoff)
	return _bau.commit()
