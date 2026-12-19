extends RefCounted
## Gemeinsames Nahmodell für begrünte Fenster. Die Lage am Haus bestimmt
## im Shader die Blütenfarbe, die Länge der Ranken und den Ton der Keramik.

var _netz := SurfaceTool.new()
var _rng := RandomNumberGenerator.new()


func baue() -> ArrayMesh:
	_rng.seed = 9624
	_netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Schale mit vorspringendem Rand, dunkler Erde und zwei Haltebügeln.
	_kasten(Vector3(0,0.056,0.113), Vector3(0.86,0.148,0.182), "945239")
	_kasten(Vector3(0,0.127,0.113), Vector3(0.89,0.034,0.202), "b26d49")
	_kasten(Vector3(0,0.146,0.113), Vector3(0.84,0.009,0.163), "39281c")
	for seite in [-0.32,0.32]:
		_kasten(Vector3(seite,-0.029,0.115),Vector3(0.024,0.027,0.22),"484540")
		_kasten(Vector3(seite,0.03,0.218),Vector3(0.024,0.12,0.015),"49483e")
	for i in 7:
		var wurzel := Vector3((i-3)*0.119,0.145,0.122)
		for j in 7:
			var w := TAU*j/7.0+0.8*i
			var trieb := Vector3(sin(w),_rng.randf_range(0.30,1.40),cos(w)*0.74)
			_blatt(wurzel,trieb.normalized()*_rng.randf_range(0.086,0.149),0.046)
		if i % 2 == 0:
			_dolde(wurzel,i)
		else:
			_ranke(wurzel,i)
	_netz.set_material(_material())
	_netz.index()
	return _netz.commit()


func _material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shader/fenstergruen.gdshader")
	mat.set_shader_parameter("struktur",preload("res://texturen/wolkenfeld.png"))
	return mat


func _kasten(mitte: Vector3, masse: Vector3, farbe: String) -> void:
	var box := BoxMesh.new()
	box.size = masse
	var a := box.get_mesh_arrays()
	_netz.set_color(Color(farbe).srgb_to_linear())
	_netz.set_uv(Vector2.ZERO)
	for i in a[Mesh.ARRAY_INDEX]:
		_netz.set_normal(a[Mesh.ARRAY_NORMAL][i])
		_netz.add_vertex(mitte+a[Mesh.ARRAY_VERTEX][i])


func _dreieck(a: Vector3, b: Vector3, c: Vector3, farbe: Color, art: int) -> void:
	var n := (c-a).cross(b-a).normalized()
	_netz.set_normal(n)
	_netz.set_uv(Vector2(art,0))
	_netz.set_color(farbe)
	_netz.add_vertex(a)
	_netz.add_vertex(b)
	_netz.add_vertex(c)


func _stiel(a: Vector3, b: Vector3) -> void:
	var quer := (b-a).cross(Vector3.BACK).normalized()*0.003
	var ton := Color("4d592a").srgb_to_linear()
	_dreieck(a-quer,a+quer,b-quer,ton,1)
	_dreieck(b-quer,a+quer,b+quer,ton,1)


func _blatt(a: Vector3, richtung: Vector3, breite: float) -> void:
	# Herzförmiger Ansatz, schmale Spitze und zwei leicht gefaltete Hälften.
	var achse := richtung.normalized()
	var quer := achse.cross(Vector3(0,0.46,1)).normalized()*breite
	var mitte := a+richtung*0.43
	var knick := mitte+Vector3.BACK*breite*0.22
	var farbe := Color("294332").lerp(Color("839442"),_rng.randf()).srgb_to_linear()
	for seite in [-1.0,1.0]:
		var r := quer*float(seite)
		var basis := a+r*0.57-richtung*0.045
		var bauch := a+richtung*0.21+r
		var rand := a+richtung*0.58+r*0.72
		_dreieck(a,basis,knick,farbe.darkened(0.28),1)
		_dreieck(basis,bauch,knick,farbe.darkened(0.15),1)
		_dreieck(bauch,rand,knick,farbe,1)
		_dreieck(rand,a+richtung,knick,farbe.lightened(0.013),1)


func _ranke(p: Vector3, i: int) -> void:
	var a := p
	var laenge := 13 if i==1 else (9 if i==3 else 6)
	for j in laenge:
		var t := float(j)/laenge
		var x := p.x+0.049*sin(i+t*6.3)+t*0.116*cos(i*2.8)
		var b := Vector3(x,0.177-0.046*j,0.266+0.023*cos(j*0.72))
		_stiel(a,b)
		var seite := -1.0 if j%2 else 1.0
		var trieb := Vector3(seite*_rng.randf_range(0.041,0.098),-_rng.randf_range(0.034,0.104),0.036)
		_blatt(b,trieb*(1.0-0.37*t),0.055-0.024*t)
		if j%3!=2 and t<0.66:
			var ab := b+Vector3(-seite*0.043,-0.012,0.015)
			_stiel(b,ab)
			_blatt(ab,Vector3(-seite*0.047,-0.066,0.037),0.039)
		a = b


func _dolde(p: Vector3, i: int) -> void:
	var kopf := p+Vector3(0.049*sin(i*2),_rng.randf_range(0.103,0.175),0.089)
	_stiel(p,kopf)
	_blatt(p.lerp(kopf,0.42),Vector3(0.082*cos(i),0.046,0.042),0.042)
	for j in 9:
		var w := j*2.40
		var ort := kopf+Vector3(cos(w),sin(w),0.12*j)*sqrt(j)*0.019
		for k in 5:
			var winkel := w+k*TAU/5.0
			var r := Vector3(cos(winkel),sin(winkel),0.38)
			var q := Vector3(-r.y,r.x,0)*0.012
			var rand := ort+r*0.015
			var ton := Color.WHITE.darkened(_rng.randf_range(0.0,0.47))
			_dreieck(ort,rand-q,rand+q,ton.darkened(0.21),2)
			_dreieck(rand-q,ort+r*0.024,rand+q,ton,2)
