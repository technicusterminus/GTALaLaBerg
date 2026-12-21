extends RefCounted
## Lokale Achsen: Bug +X, rechts +Z. Alle Höhen ab Reifenaufstand.
## Ein gemeinsames Netz für lackiertes Blech, je ein weiteres für Scheiben und Propeller.
const ELFENBEIN := Color("#fff1d2")
const SILBER := Color("#d6e0e6")
const ROT := Color("#c51e20")
const BLAU := Color("#154076")
const SCHWARZ := Color("#151921")
const ALU := Color("#89969f")
const GLAS := Color(0.23,0.44,0.55,0.46)
const REIFEN := Color("#22232a")
const LEDER := Color("#643e31")
const MARKIERUNG := Color("#f6af3b")

var _haut := SurfaceTool.new()
var _glas := SurfaceTool.new()
var _schraube := SurfaceTool.new()
var _netz: SurfaceTool
var _hoch := false
var _lack: Color
var _hell: Color


static func baue(basis: Node3D, typ: int) -> Node3D:
	var modell = new()
	return modell._aufbau(basis, typ == 1)


func _aufbau(basis: Node3D, hoch: bool) -> Node3D:
	_hoch = hoch
	_lack = BLAU if hoch else ROT
	_hell = SILBER if hoch else ELFENBEIN
	for teil: SurfaceTool in [_haut, _glas, _schraube]:
		teil.begin(Mesh.PRIMITIVE_TRIANGLES)
		teil.set_smooth_group(0)
	_netz = _haut
	_rumpf()
	_kabine()
	for seite: float in [-1.0,1.0]:
		_flaeche(seite,0)
		_flaeche(seite,1)
		_fahrwerk(seite)
	_flaeche(1.0,2)
	_rad(1.60,0.0,0.205)
	_stab(Vector3(1.60,0.20,0),Vector3(1.74,0.98,0),0.042,ALU)
	_stab(Vector3(1.67,0.53,0),Vector3(1.75,0.96,0),0.068,_hell)
	_stab(Vector3(1.6,0.2,0),Vector3(1.6,0.2,0.137),0.029,ALU)
	_stab(Vector3(1.6,0.2,0.112),Vector3(1.67,0.56,0),0.027,ALU)
	_abschluss(basis,_haut,"Zelle",0.31,0.25)
	_abschluss(basis,_glas,"Verglasung",0.13,0.16,true)
	_netz = _schraube
	_propeller()
	var prop := _abschluss(basis,_schraube,"Luftschraube",0.32,0.23)
	prop.position = Vector3(2.42,1.31,0)
	return prop


func _abschluss(basis: Node3D, werkzeug: SurfaceTool, titel: String, rau: float, metall: float, glas := false) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = rau
	mat.metallic = metall
	if glas:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	werkzeug.generate_normals()
	werkzeug.index()
	var teil := MeshInstance3D.new()
	teil.name = titel
	teil.mesh = werkzeug.commit()
	teil.material_override = mat
	if glas:
		teil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	basis.add_child(teil)
	return teil


func _feld(a: Vector3,b: Vector3,c: Vector3,d: Vector3,aussen: Vector3,farbe: Color) -> void:
	_netz.set_color(farbe)
	# Godot erwartet vom Betrachter aus im Uhrzeigersinn umlaufende Punkte.
	if (b-a).cross(c-a).dot(aussen) > 0.0:
		_netz.add_vertex(a)
		_netz.add_vertex(c)
		_netz.add_vertex(b)
		_netz.add_vertex(a)
		_netz.add_vertex(d)
		_netz.add_vertex(c)
	else:
		_netz.add_vertex(a)
		_netz.add_vertex(b)
		_netz.add_vertex(c)
		_netz.add_vertex(a)
		_netz.add_vertex(c)
		_netz.add_vertex(d)


func _stab(a: Vector3,b: Vector3,r: float,farbe: Color,ende := -1.0,n := 8) -> void:
	var achse := (b-a).normalized()
	var p := achse.cross(Vector3.UP if absf(achse.y)<0.85 else Vector3.RIGHT).normalized()
	var q := achse.cross(p)
	var r2 := r if ende < 0.0 else ende
	var alt := p
	for i in range(1,n+1):
		var winkel := TAU*float(i%n)/float(n)
		var neu := cos(winkel)*p+sin(winkel)*q
		_feld(a+r*alt,b+r2*alt,b+r2*neu,a+r*neu,alt+neu,farbe)
		alt = neu


func _spant(s: Vector4, winkel: float) -> Vector3:
	return Vector3(s.x,s.y+s.z*sin(winkel),s.w*cos(winkel))


func _rumpf() -> void:
	# Station, Mittellinie, Halbhöhe, Halbbreite. Breite Schultern am Kabinensüll.
	var rahmen: Array[Vector4] = [
		Vector4(-4.33,1.34,0.025,0.026), Vector4(-4.22,1.33,0.11,0.075),
		Vector4(-3.75,1.32,0.17,0.114),Vector4(-2.81,1.28,0.21,0.172),
		Vector4(-1.75,1.22,0.285,0.305),Vector4(-1.16,1.18,0.34,0.427),
		Vector4(-0.74,1.14,0.378,0.532),Vector4(0.02,1.12,0.405,0.595),
		Vector4(0.76,1.12,0.421,0.59),Vector4(1.27,1.14,0.423,0.528),
		Vector4(1.54,1.17,0.412,0.493),Vector4(2.0,1.205,0.392,0.451),
		Vector4(2.21,1.229,0.335,0.411),Vector4(2.31,1.25,0.26,0.35),
		Vector4(2.36,1.28,0.178,0.23),Vector4(2.375,1.31,0.02,0.025)]
	for i in range(1,rahmen.size()):
		var a := rahmen[i-1]
		var b := rahmen[i]
		for k in 48:
			var u := TAU*k/48.0
			var v := TAU*((k+1)%48)/48.0
			var pos := sin(u+PI/48.0)
			var farbe := _hell if _hoch else _lack
			if pos < -0.5 or pos > 0.52:
				farbe = _lack if _hoch else _hell
			if pos > -0.3 and pos < 0.0:
				farbe = _lack if _hoch else _hell
			if pos > 0 and pos < 0.13:
				farbe = MARKIERUNG
			if i >= 13:
				farbe = _lack
			if i == 15:
				farbe = SCHWARZ
			_feld(_spant(a,u),_spant(a,v),_spant(b,v),_spant(b,u),Vector3(0,pos,cos(u+PI/48.0)),farbe)
	for s: float in [-1.0,1.0]:
		# Lufteinlässe und Chromkranz am Motor.
		var mitte := Vector3(2.276,1.234,0.252*s)
		_stab(mitte,mitte+Vector3.RIGHT*0.066,0.122,ALU,0.108,18)
		_stab(mitte+Vector3.RIGHT*0.066,mitte+Vector3.RIGHT*0.070,0.108,SCHWARZ,0.003,18)
		for j in 3:
			var a := Vector3(2.348,1.18+j*0.05,0.177*s)
			_stab(a,a+Vector3(0,0,0.15*s),0.008,ALU)
		_stab(Vector3(1.91,0.915,0.216*s),Vector3(1.72,0.706,0.31*s),0.044,SCHWARZ)
		# Trittstufen neben den Türen.
		_stab(Vector3(-0.14,0.93,0.40*s),Vector3(-0.14,0.59,0.76*s),0.027,ALU)
		_stab(Vector3(-0.36,0.59,0.76*s),Vector3(0.12,0.59,0.76*s),0.047,SCHWARZ)


func _fenster(s: Vector4,j: int) -> Vector3:
	var t := PI*j/18.0
	return Vector3(s.x,1.31+s.y*pow(maxf(0.0,sin(t)),s.w),s.z*signf(cos(t))*pow(absf(cos(t)),s.w))


func _kabine() -> void:
	var form := 0.58 if _hoch else 0.87
	var h := 0.95 if _hoch else 0.89
	var spanten: Array[Vector4] = [
		Vector4(-1.63,0.10,0.24,0.95),Vector4(-1.29,0.33,0.36,0.87),
		Vector4(-0.87,0.63,0.465,0.80),Vector4(-0.54,h*0.89,0.512,form),
		Vector4(-0.11,h*0.99,0.543,form),Vector4(0.41,h,0.554,form),
		Vector4(0.79,h*0.944,0.527,form),Vector4(1.16,h*0.58,0.485,0.81),
		Vector4(1.45,0.225,0.38,0.84)]
	for i in range(1,spanten.size()):
		var a := spanten[i-1]
		var b := spanten[i]
		for j in 18:
			var p := _fenster(a,j)
			var q := _fenster(a,j+1)
			var r := _fenster(b,j+1)
			var u := _fenster(b,j)
			var dach := _hoch and j>=5 and j<13 and i<7
			var blech := dach or i<=2 or j==0 or j==17
			_netz = _haut if blech else _glas
			_feld(p,q,r,u,Vector3(0,sin(PI*(j+0.5)/18),cos(PI*(j+0.5)/18)),(_hell if dach else _lack) if blech else GLAS)
			_netz = _haut
			if i in [3,4,6,8]:
				_stab(u,r,0.024 if i!=4 else 0.016,_hell)
			if j in [1,17] or (j==9 and _hoch):
				_stab(p,u,0.025,_lack)
	for s: float in [-1.0,1.0]:
		var z: float = 0.245*s
		_stab(Vector3(0.37,1.5,z),Vector3(-0.06,1.80,z),0.114,LEDER,0.155,12)
		_stab(Vector3(-0.06,1.79,z),Vector3(-0.08,1.967,z),0.11,LEDER,0.074,12)
		_stab(Vector3(-0.08,1.967,z),Vector3(-0.08,1.992,z),0.074,LEDER,0.002,12)
		_stab(Vector3(0.78,1.49,z),Vector3(0.56,1.655,z),0.017,SCHWARZ)
		_stab(Vector3(0.56,1.655,z-0.09),Vector3(0.56,1.655,z+0.09),0.017,SCHWARZ)
		_stab(Vector3(-0.27,1.33,s*0.542),Vector3(-0.08,1.33,s*0.57),0.019,ALU)
	_stab(Vector3(0.975,1.524,-0.43),Vector3(0.975,1.524,0.43),0.178,SCHWARZ,-1,18)
	_stab(Vector3(-1.45,1.53,0),Vector3(-1.69,1.94,0),0.019,ALU,0.006)

func _profil(station: Vector4, seite: float, art: int, k: int) -> Vector3:
	# Geschlossenes, gewölbtes Profil mit runder Nase und scharfer Hinterkante.
	var winkel := TAU*(k%32)/32.0
	var u := 0.5-0.5*cos(winkel)
	var dicke := 0.2969*sqrt(u)-0.126*u-0.3516*u*u+0.2843*u*u*u-0.1036*u*u*u*u
	var w := station.z*(dicke*(0.62 if art==0 else 0.38)*signf(sin(winkel)) + (0.079*u*(1-u) if art==0 else 0.0))
	var x := station.y - u*station.z
	if art == 2:
		return Vector3(x,station.x,w)
	return Vector3(x,station.w+w,seite*station.x)


func _flaeche(seite: float, art: int) -> void:
	# Stationen von Wurzel bis Randbogen, mit Nasenlinie, Flügeltiefe und V-Stellung.
	var stationen: Array[Vector4]
	if art == 0:
		var h := 2.26 if _hoch else 0.985
		var b := 5.38 if _hoch else 4.93
		var v := 0.12 if _hoch else 0.38
		stationen = [
			Vector4(0,1.08,1.86,h),Vector4(0.65,1.07,1.78,h),
			Vector4(2.3,1.04,1.60,h+v*0.36),Vector4(b-1.42,0.96,1.33,h+v*0.73),
			Vector4(b-1.22,0.94,1.29,h+v*0.78),Vector4(b-0.84,0.90,1.22,h+v*0.86),
			Vector4(b-0.62,0.88,1.16,h+v*0.90),Vector4(b-0.25,0.82,1.07,h+v),
			Vector4(b-0.08,0.69,0.73,h+v+0.063),Vector4(b,0.45,0.16,h+v+0.125),
			Vector4(b+0.01,0.385,0.01,h+v+0.133)]
		if _hoch:
			for x: float in [-0.29,0.78]:
				_stab(Vector3(0.26,0.88,seite*0.39),Vector3(x,2.29,seite*2.88),0.032,SILBER)
		_stab(Vector3(0.665,h+v+0.06,seite*(b-0.09)),Vector3(0.45,h+v+0.104,seite*(b-0.03)),0.052,Color("#168765") if seite>0 else ROT,0.032)
	elif art == 1:
		stationen = [Vector4(0,-3.02,1.29,1.36),Vector4(1.02,-3.29,0.972,1.41),Vector4(1.20,-3.34,0.926,1.42),Vector4(1.57,-3.48,0.756,1.44),Vector4(1.73,-3.71,0.44,1.45),Vector4(1.77,-3.92,0.012,1.46)]
	else:
		stationen = [Vector4(1.32,-2.61,1.71,0),Vector4(1.56,-3.02,1.30,0),Vector4(2.17,-3.52,0.85,0),Vector4(2.29,-3.60,0.775,0),Vector4(2.52,-3.74,0.635,0),Vector4(2.62,-3.86,0.46,0),Vector4(2.65,-4.05,0.018,0)]
	for i in range(1,stationen.size()):
		var a := stationen[i-1]
		var b := stationen[i]
		var farbe := _hell
		if (art==0 and i in [4,6,8,9,10]) or (art==1 and i!=2) or (art==2 and i!=3):
			farbe = _lack
		for j in 32:
			var p := _profil(a,seite,art,j)
			var q := _profil(b,seite,art,j)
			var r := _profil(b,seite,art,j+1)
			var u := _profil(a,seite,art,j+1)
			var normal := Vector3.BACK if art==2 else Vector3.UP
			_feld(p,q,r,u,normal if j<16 else -normal,farbe)
			if j==11 and (i < 8 if art==0 else i<stationen.size()-1):
				_stab(p,q,0.006,SCHWARZ,0.006,5)


func _rad(x: float,z: float,r: float) -> void:
	var m := Vector3(x,r,z)
	for i in 12:
		var t := TAU*i/12.0
		var u := TAU*((i+1)%12)/12.0
		_stab(m+Vector3.BACK*(r*0.34*sin(t)),m+Vector3.BACK*(r*0.34*sin(u)),r*(0.74+0.26*cos(t)),REIFEN,r*(0.74+0.26*cos(u)),20)
	for s: float in [-1.0,1.0]:
		var axe: Vector3 = Vector3.BACK*s*r
		_stab(m,m+axe*0.31,r*0.553,SILBER,r*0.545,20)
		_stab(m+axe*0.31,m+axe*0.33,r*0.545,ALU,r*0.26,20)
		_stab(m+axe*0.33,m+axe*0.43,r*0.26,_lack,0.001,16)


func _fahrwerk(s: float) -> void:
	var rad := Vector3(-0.25,0.255,1.11*s)
	_stab(Vector3(0.05,0.91,0.34*s),rad,0.077,_hell,0.044)
	_stab(Vector3(-0.44,0.82,0.29*s),rad,0.039,ALU,0.024)
	_rad(rad.x,rad.z,rad.y)


func _propeller() -> void:
	var n := 2 if _hoch else 3
	for i in n:
		var radial := Vector3.UP.rotated(Vector3.RIGHT,TAU*i/n)
		var quer := Vector3.RIGHT.cross(radial)
		var profil: Array[Vector4] = [Vector4(0.085,0.04,0.0,0.64),Vector4(0.34,0.081,0.0,0.46),Vector4(0.74,0.066,0.047,0.24),Vector4(0.865,0.052,0.086,0.17),Vector4(0.978,0.012,0.124,0.13)]
		for j in range(1,profil.size()):
			var a: Vector4 = profil[j-1]
			var b: Vector4 = profil[j]
			var start := a.x*radial+a.z*quer
			var ende := b.x*radial+b.z*quer
			var u := quer.rotated(radial,a.w)
			var v := quer.rotated(radial,b.w)
			for k in 10:
				var p := TAU*k/10
				var q := TAU*((k+1)%10)/10
				var w := u.cross(radial)*0.27
				var t := v.cross(radial)*0.27
				var l := cos(p)*u+sin(p)*w
				var r := cos(q)*u+sin(q)*w
				_feld(start+l*a.y,ende+(cos(p)*v+sin(p)*t)*b.y,ende+(cos(q)*v+sin(q)*t)*b.y,start+r*a.y,l+r,MARKIERUNG if j==4 else SCHWARZ)
	_stab(Vector3(-0.092,0,0),Vector3(0.081,0,0),0.192,ALU,0.185,28)
	_stab(Vector3(0.081,0,0),Vector3(0.226,0,0),0.185,_lack,0.125,28)
	_stab(Vector3(0.226,0,0),Vector3(0.335,0,0),0.125,_lack,0.015,28)
