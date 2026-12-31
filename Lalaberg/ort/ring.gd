extends Node3D
## Geschlossener Werkstraßenring. Die Messfahrt verwendet dieselbe Linie
## wie die Markierungen. Eine durchgehende Platte trägt sämtliche Nähte.
const R := 38.0
const BOGEN := R*PI/2.0
const LAENGE := 712.0+4*BOGEN
var _netz := SurfaceTool.new()
var _zufall := RandomNumberGenerator.new()
var _statisch := StaticBody3D.new()


static func mitte(m: float) -> Vector3:
	var t := fposmod(m,LAENGE)
	for i in 4:
		var l := 232.0 if i%2==0 else 124.0
		var b := Vector3.RIGHT.rotated(Vector3.UP,-PI/2*i)
		var v := Vector3.FORWARD.rotated(Vector3.UP,-PI/2*i)
		var ecke := Vector3(62 if i==1 or i==2 else -62,0,118 if i>=2 else -118)
		if t<l:
			return ecke-b*R+v*(t-l)
		t-=l
		if t<BOGEN:
			return ecke-b*R*cos(t/R)+v*R*sin(t/R)
		t-=BOGEN
	return Vector3.ZERO


static func punkt(m: float, quer: float, h: float=0.0) -> Vector3:
	var v := (mitte(m+0.12)-mitte(m-0.12)).normalized()
	return mitte(m)+v.cross(Vector3.UP)*quer+Vector3.UP*h


func _flaeche(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color) -> void:
	var n := (c-a).cross(b-a).normalized()
	if n.is_zero_approx():
		return
	for p: Vector3 in [a,b,c,a,c,d]:
		_netz.set_color(col)
		_netz.set_normal(n)
		_netz.add_vertex(p)


func _streifen(t: float,u: float,l: float,r: float,y: float,farbe: Color) -> void:
	_flaeche(punkt(t,l,y),punkt(u,l,y),punkt(u,r,y),punkt(t,r,y),farbe)


func _steg(t: float,u: float,l: float,r: float,y: float,h: float,col: Color) -> void:
	_streifen(t,u,l,r,y+h,col)
	var v := punkt(t,l,y)
	var w := punkt(u,l,y)
	var o := Vector3.UP*h
	_flaeche(v,v+o,w+o,w,col.darkened(0.23))
	v = punkt(t,r,y)
	w = punkt(u,r,y)
	_flaeche(w,w+o,v+o,v,col.darkened(0.16))


func _form(p: Vector3,groesse: Vector3,basis:=Basis.IDENTITY) -> void:
	var k := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = groesse
	k.shape = box
	k.transform = Transform3D(basis,p)
	_statisch.add_child(k)


func _ready() -> void:
	_zufall.seed = 89
	add_child(_statisch)
	_form(Vector3(0,-0.5,0),Vector3(223,1,345))
	_netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	var belag := StandardMaterial3D.new()
	belag.vertex_color_use_as_albedo = true
	belag.cull_mode = BaseMaterial3D.CULL_DISABLED
	var beton := Color("a39c8b")
	var weiss := Color("d8d1b3")
	var stahl := Color("586166")
	var n := 320
	for j in n:
		if j>0 and j%32==0:
			_gruppe(belag)
		var t := j*LAENGE/n
		var u := (j+1)*LAENGE/n
		for seite: int in [-1,1]:
			var k := float(seite)
			_streifen(t,u,k*5.02,k*5.14,0.011,weiss.darkened(_zufall.randf()*0.13))
			_streifen(t,u,k*5.38,k*5.64,0.008,Color("3a3b3a"))
			_steg(t,u,k*5.62,k*5.84,0.005,0.135,beton.lightened(_zufall.randf()*0.18))
			_steg(t,u,k*5.84,k*9.5,0.001,0.128,beton.darkened(0.07+_zufall.randf()*0.05))
			_streifen(t,t+0.027,k*5.64,k*9.4,0.144,Color("5b574d"))
			var a := punkt(t,7.9*k,0)
			var b := punkt(u,7.9*k,0)
			var basis := Basis.looking_at((b-a).normalized())
			_form((a+b)*0.5+Vector3.UP*0.49,Vector3(0.19,1.08,a.distance_to(b)+0.04),basis)
			# Zur Fahrbahn hin flacher, abgeschrägter Sockel statt steiler Radfalle.
			_form((a+b)*0.5-basis.x*2.08*k+Vector3.UP*0.047,Vector3(0.52,0.14,a.distance_to(b)+0.05),basis*Basis(Vector3.FORWARD,-k*0.23))
			_steg(t,u,k*7.77,k*7.94,0.14,0.42,Color("777672"))
			_steg(t,u,k*7.79,k*7.90,0.87,0.095,stahl)
			_steg(t,t+0.115,k*7.79,k*7.9,0.53,0.40,stahl)
			if j%4==0:
				_steg(t,t+0.32,k*7.745,k*7.795,0.33,0.13,Color("db8739"))
			if j%5==1:
				_streifen(t,t+0.58,k*5.34,k*5.61,0.015,Color("171b20"))
				for i in 6:
					_streifen(t+i*0.09,t+i*0.09+0.027,k*5.35,k*5.59,0.02,stahl)
		if j%3==0:
			_streifen(t,u,-0.085,0.085,0.012,weiss)
		if j%7==3:
			var x := _zufall.randf_range(-4.4,3.8)
			_streifen(t,t+_zufall.randf_range(0.7,2.4),x,x+_zufall.randf_range(0.35,1.05),0.006,Color("414342"))
	# Startlinie der Fahrprobe. Die Werkseinfahrten liegen hinter der Brüstung.
	for k in 24:
		var x := -5.04+k*0.42
		var m := 53.0+0.42*(k%2)
		_streifen(m,m+0.42,x,x+0.42,0.018,weiss)
	_streifen(52.73,52.85,-5.04,5.04,0.018,weiss)
	_gruppe(belag)
	var strasse := MeshInstance3D.new()
	var decke := PlaneMesh.new()
	decke.size = Vector2(220,334)
	var asp := ShaderMaterial.new()
	asp.shader = preload("res://ort/belag.gdshader")
	decke.material = asp
	strasse.mesh = decke
	add_child(strasse)


func _gruppe(belag: Material) -> void:
	_netz.set_material(belag)
	_netz.index()
	var abschnitt := MeshInstance3D.new()
	abschnitt.mesh = _netz.commit()
	add_child(abschnitt)
	_netz = SurfaceTool.new()
	_netz.begin(Mesh.PRIMITIVE_TRIANGLES)
