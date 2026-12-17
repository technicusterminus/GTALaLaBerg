extends RefCounted
## Aufbau in Metern, +X nach vorn. Länge, halbe Breite, Höhe,
## Vorderachse, Hinterachse, Radius, Gürtellinie, Scheibenfuß, Lampenhöhe.
const TYPEN := {
	"city":[3.56,0.835,1.54,1.13,-1.12,0.304,0.89,1.08,0.61],
	"transporter":[5.10,0.99,2.28,1.62,-1.58,0.36,1.12,2.04,0.78],
	"lkw":[6.60,1.13,3.12,2.16,-1.82,0.43,1.36,3.24,0.64],
	"stadtbus":[9.20,1.21,3.14,2.63,-2.69,0.47,1.22,4.55,0.69]
}
const GUMMI := Color("20252b")
const GLAS := Color("263f51")
const ALU := Color("abb5b7")
const ROT := Color("bd2231")
const GELB := Color("ee8725")
const LED := Color("d5eef7")
const BLAU := Color("11618b")
var _bau := SurfaceTool.new()
var _glas := SurfaceTool.new()
const SCHEIBE := Color("56728b")
var _typ: String
var l: float
var b: float
var g: float
var lack: Color

static func profil(typ: String) -> Dictionary:
	var d: Array = TYPEN[typ]
	var achsen := []
	for x in [d[3],d[4]]:
		achsen.append({"u":0.5-x/d[0],"r":d[5]})
	return {"laenge":d[0],"halbe_breite":[d[1],d[1]],"dach":[d[2],d[2]],
		"raeder":achsen,"gurt":d[6],"windschutz":[0.5-d[7]/d[0],0.4],"heckscheibe":[0.9,1.0]}

static func kennzeichen(eltern: Node3D, typ: String, nr: int) -> void:
	var l: float = TYPEN[typ][0]*0.5
	for s in [-1,1]:
		var schild := Label3D.new()
		schild.text = "LL  %s %03d" % [char(65+nr%26),nr%1000]
		schild.modulate = Color("20232a")
		schild.outline_size = 0
		schild.font_size = 52
		schild.pixel_size = 0.00153
		schild.position = Vector3((l+0.077)*s,0.472 if typ in ["stadtbus","lkw"] else 0.392,-0.019*s)
		schild.rotation.y = s*PI/2
		schild.visibility_range_end = 22
		eltern.add_child(schild)

static func beschrifte(eltern: Node3D, firma: String) -> void:
	for s in [-1,1]:
		var text := Label3D.new()
		text.text = firma
		text.font_size = 64
		text.pixel_size = minf(0.0044,0.046/firma.length())
		text.outline_size = 0
		text.modulate = BLAU
		text.position = Vector3(-1.04,1.59,0.998*s)
		text.rotation.y = PI if s<0 else 0.0
		text.visibility_range_end = 65
		eltern.add_child(text)

func baue(typ: String, farbe: Color) -> ArrayMesh:
	var d: Array = TYPEN[typ]
	l = d[0]*0.5
	b = d[1]
	g = d[6]
	lack = Color("f1efe1") if typ=="stadtbus" else farbe
	_typ = typ
	_bau.begin(Mesh.PRIMITIVE_TRIANGLES)
	_glas.begin(Mesh.PRIMITIVE_TRIANGLES)
	var guertel := g
	if typ=="city": g-=0.15
	if typ=="transporter": g-=0.16
	_unterbau(d,typ=="lkw")
	g=guertel
	match typ:
		"city": _stadtflitzer()
		"transporter": _kasten()
		"lkw": _laster()
		"stadtbus": _linienbus()
	# Innenverkleidung und Sitze hinter den transparenten Scheiben.
	var sitz: float = d[7]-1.19
	if typ=="transporter":
		_leiste(0.346,1.56,0,0.06,1.16,b*1.966,Color("454c53"))
		for i in 7:
			_leiste(0.387,1.616,(i-3)*0.24,0.034,0.871,0.051,Color("555e65"))
	if typ=="city":
		_leiste(-1.045,0.899,0,0.173,0.398,1.304,Color("303841"))
		for s in [-1,1]:
			_leiste(-1.036,1.136,s*0.41,0.125,0.163,0.225,GUMMI)
	_leiste(sitz+0.12,g-0.067,0,1.64,0.13,1.92*b,GUMMI)
	for s in [-1,1]:
		var z: float = (b+0.013)*0.405*s
		var hub := 0.163 if typ in ["stadtbus","lkw"] else 0.0
		_leiste(sitz-0.184,g+0.033+hub*0.5,z,0.15,0.521+hub,0.432,Color("373d46"))
		_leiste(sitz-0.187,g+0.301+hub,z,0.125,0.169,0.25,Color("303842"))
	if typ=="stadtbus":
		for i in 7:
			_leiste(-4.01+i*0.81,g+0.157,-0.72,0.18,0.65,0.781,Color("224058"))
			_leiste(-4.01+i*0.81,g+0.478,-0.72,0.052,0.049,0.76,Color("edb346"))
	_front(d[8],typ)
	var fuss: float = l if typ in ["lkw","stadtbus"] else d[7]
	var neigung: float = {"city":1.21,"transporter":0.673,"lkw":0.17,"stadtbus":0.08}[typ]
	for s in [-1,1]:
		_leiste(fuss-neigung*0.053+0.012,g+0.053,b*s*0.395,0.029,0.022,b*0.706,GUMMI)
		_leiste(fuss-neigung*0.022+0.012,g+0.022,b*s*0.716,0.058,0.057,0.029,GUMMI)
	_bau.index()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shader/flotte.gdshader")
	_bau.set_material(mat)
	var netz := _bau.commit()
	var glasmat := ShaderMaterial.new()
	glasmat.shader = preload("res://shader/flottenglas.gdshader")
	_glas.set_material(glasmat)
	_glas.index()
	_glas.commit(netz)
	return netz

func _blech(a: Vector3, e: Vector3, c: Vector3, d: Vector3, farbe: Color) -> void:
	var n := (e-a).cross(c-a).normalized()
	if farbe==SCHEIBE:
		_glas.set_normal(n)
		for p in [a,c,e,a,d,c]:
			_glas.add_vertex(p)
		return
	var art := 0
	if farbe==GLAS: art=1
	elif farbe==ROT: art=2
	elif farbe==GELB: art=3
	elif farbe==LED: art=4
	elif farbe==GUMMI: art=5
	_bau.set_uv(Vector2(art,signf(a.z+c.z)))
	_bau.set_color(farbe.srgb_to_linear())
	_bau.set_normal(n)
	for p in [a,c,e,a,d,c]:
		_bau.add_vertex(p)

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

# Zwei horizontale, an den Ecken abgeschrägte Querschnitte verbinden.
# Vector4 = Heck, Bug, Höhe, halbe Breite.
func _ring(q: Vector4) -> Array:
	var r := 0.194 if q.y==l else 0.105
	return [Vector3(q.x+r,q.z,q.w),Vector3(q.y-r,q.z,q.w),
		Vector3(q.y,q.z,q.w-r),Vector3(q.y,q.z,r-q.w),
		Vector3(q.y-r,q.z,-q.w),Vector3(q.x+r,q.z,-q.w),
		Vector3(q.x,q.z,r-q.w),Vector3(q.x,q.z,q.w-r)]

# Viertelkreis zwischen Stirn und Flanke, mit stetigen Ecknormalen.
func _ecke(a: Vector3, b1: Vector3, c: Vector3, d: Vector3, f: Color) -> void:
	var seitlich := absf(a.z)>absf(b1.z)
	var x := a
	var y := c
	for i in range(1,7):
		var w := i*PI/12.0
		var u := Vector3(sin(w),0,1-cos(w)) if seitlich else Vector3(1-cos(w),0,sin(w))
		var nx := a+(b1-a)*u
		var ny := c+(d-c)*u
		_blech(x,nx,ny,y,f)
		x=nx
		y=ny

func _band(unten: Vector4, oben: Vector4, farbe: Color, front: Color, heck: Color, deckel:=false) -> void:
	var a := _ring(unten)
	var e := _ring(oben)
	for i in 8:
		var j: int = (i+1)%8
		var f := front if i==2 else (heck if i==6 else farbe)
		if i%2==1:
			_ecke(a[i],a[j],e[i],e[j],f)
		elif i==2 and front==GLAS:
			_blech(a[i],a[j],e[j],e[i],SCHEIBE)
		elif i%4==0 and front==GLAS and _typ=="stadtbus":
			_blech(a[i],a[j],e[j],e[i],SCHEIBE)
		elif i%4==0 and front==GLAS:
			# Seitliche Öffnung und hintere Blechwand teilen sich eine Ebene.
			var grenze: float = {"city":-1.54,"transporter":0.405,"lkw":1.37}[_typ]
			var links: Vector3 = a[0] if i==0 else a[5]
			var rechts: Vector3 = a[1] if i==0 else a[4]
			var hoch: Vector3 = e[0] if i==0 else e[5]
			var vorn: Vector3 = e[1] if i==0 else e[4]
			var lo := Vector3(grenze,links.y,links.z)
			var hi := Vector3(maxf(grenze,hoch.x+0.065),hoch.y,hoch.z)
			if i==0:
				_blech(links,lo,hi,hoch,farbe)
				_blech(lo,rechts,vorn,hi,SCHEIBE)
			else:
				_blech(lo,links,hoch,hi,farbe)
				_blech(rechts,lo,hi,vorn,SCHEIBE)
		else:
			_blech(a[i],a[j],e[j],e[i],f)
	if deckel:
		for i in 8:
			var m := Vector3((oben.x+oben.y)*0.5,oben.z+0.034,0)
			var j := (i+1)%8
			if i%2==0:
				_blech(e[i],e[j],m,m,farbe)
			else:
				_ecke(e[i],e[j],m,m,farbe)

func _rand(x: float, y: float, ende: float, h: float, s: int, f: Color) -> void:
	var a := Vector3(x,y,s*b)
	var e := Vector3(ende,h,s*b)
	var oben := Vector3(x,g,s*b)
	var rechts := Vector3(ende,g,s*b)
	if s>0: _blech(a,e,rechts,oben,f)
	else: _blech(e,a,oben,rechts,f)
	var innen := Vector3(0,0,-s*0.34)
	if s>0: _blech(e,a,a+innen,e+innen,GUMMI)
	else: _blech(a,e,e+innen,a+innen,GUMMI)

func _unterbau(d: Array, lkw: bool) -> void:
	var r: float = d[5]
	var fuss := r*0.6
	_leiste(0,(g+fuss)*0.5,0,l*2-0.22,g-fuss,b*2-0.66,GUMMI)
	for s: int in [-1,1]:
		var start := -l+0.194
		for x: float in [d[4],d[3]]:
			var f := GUMMI if lkw and x<0 else lack
			var radius := r+0.065
			if lkw and x>0:
				_rand(start,fuss,1.12,fuss,s,GUMMI)
				start=1.12
			_rand(start,fuss,x-radius,fuss,s,f)
			var alt := Vector2(x-radius,fuss)
			var saumbeginn := Vector3(alt.x-0.029,fuss,s*(b+0.007))
			for i in 14:
				var winkel := PI*float(i)/12.0
				var p := Vector2(x-radius*cos(winkel),r+radius*sin(winkel))
				if i==13: p=Vector2(x+radius,fuss)
				_rand(alt.x,alt.y,p.x,p.y,s,f)
				var a := Vector3(alt.x,alt.y,s*(b+0.007))
				var e := Vector3(p.x,p.y,a.z)
				var saumende := e+Vector3(p.x-x,maxf(p.y-r,0.0),0).normalized()*0.029
				if s>0: _blech(a,e,saumende,saumbeginn,GUMMI)
				else: _blech(e,a,saumbeginn,saumende,GUMMI)
				saumbeginn=saumende
				alt=p
			start=x+radius
		_rand(start,fuss,l-0.194,fuss,s,lack)
		_leiste((d[3]+d[4])*0.5,fuss+0.046,s*b,d[3]-d[4]-2*(r+0.08),0.092,0.024,GUMMI)
	for i in [1,2,3,5,6,7]:
		var a := _ring(Vector4(-l,l,fuss,b))
		var e := _ring(Vector4(-l,l,g,b))
		var j: int = (i+1)%8
		var ton := GUMMI if lkw and i>=5 else lack
		if i%2==1: _ecke(a[i],a[j],e[i],e[j],ton)
		else: _blech(a[i],a[j],e[j],e[i],ton)

func _rahmen(x: float, x_oben: float, h: float, z: float, w: float, breite: float) -> void:
	for s in [-1,1]:
		var a := Vector3(x,g,z*s)
		var c := Vector3(x_oben,h,w*s)
		var k := Vector3.RIGHT*breite
		if s>0: _blech(a,a+k,c+k,c,GUMMI)
		else: _blech(a+k,a,c,c+k,GUMMI)

func _dach(unten: Vector4, oben: Vector4, f: Color) -> void:
	var alt := unten
	for i in range(1,6):
		var winkel := i*PI/10.0
		var neu := unten.lerp(oben,1-cos(winkel))
		neu.z = lerpf(unten.z,oben.z,sin(winkel))
		_band(alt,neu,f,f,f,i==5)
		alt=neu

func _spiegel(x: float,y: float,h: float) -> void:
	for s in [-1,1]:
		_leiste(x,y,s*(b+0.04),0.075,0.046,0.22,GUMMI)
		_leiste(x,y+h*0.37,s*(b+0.136),0.128,h,0.164,GUMMI)
		_leiste(x-0.066,y+h*0.37,s*(b+0.136),0.008,h*0.81,0.134,ALU)

func _stadtflitzer() -> void:
	var a := Vector4(-l,l,g-0.15,b)
	var e := Vector4(-l,1.08,g,b-0.018)
	var buckel := a.lerp(e,0.19)
	buckel.z += 0.062
	_band(a,buckel,lack,lack,lack)
	_band(buckel,e,lack,lack,lack)
	var dach := Vector4(-1.39,0.39,1.46,0.687)
	_band(e,dach,GUMMI,GLAS,GLAS)
	_rahmen(-0.525,-0.54,1.46,0.821,0.691,0.091)
	_rahmen(0.948,0.258,1.46,0.821,0.691,0.034)
	_dach(dach,Vector4(-1.31,0.31,1.54,0.61),GUMMI)
	_leiste(-1.42,1.466,0,0.29,0.05,1.39,GUMMI)
	for s in [-1,1]:
		_leiste(-0.5,0.51,s*b,0.013,0.44,0.008,GUMMI)
		_leiste(-0.31,0.719,s*b,0.17,0.036,0.038,ALU)
	_leiste(-l-0.012,0.676,0,0.035,0.051,1.16,GUMMI)
	_leiste(-l-0.038,0.677,0,0.028,0.028,0.216,ALU)
	_spiegel(0.78,0.91,0.128)

func _kasten() -> void:
	var a := Vector4(-l,l,g-0.16,b)
	var e := Vector4(-l,2.04,g,b)
	var buckel := a.lerp(e,0.19)
	buckel.z += 0.062
	_band(a,buckel,lack,lack,lack)
	_band(buckel,e,lack,lack,lack)
	var dach := Vector4(-l,1.36,2.13,b)
	_band(e,dach,lack,GLAS,lack)
	_dach(dach,Vector4(-2.48,1.25,2.28,0.89),lack)
	_rahmen(1.9,1.22,2.13,b+0.004,b+0.004,0.04)
	_rahmen(0.4,0.4,2.13,b+0.004,b+0.004,0.054)
	for s in [-1,1]:
		_leiste(-1.045,1.21,s*b,2.74,0.118,0.012,BLAU)
		_leiste(-1.045,1.106,s*b,2.74,0.034,0.012,Color("e78535"))
		for x in [-1.27,0.324]:
			_leiste(x,1.26,s*b,0.014,1.69,0.009,GUMMI)
			_leiste(x+0.17,0.98,s*b,0.21,0.05,0.047,GUMMI)
		_leiste(-1.94,0.94,s*b,1.06,0.034,0.024,ALU)
		_leiste(-l-0.012,1.566,s*0.415,0.03,0.82,0.764,GLAS)
	_leiste(-l,1.24,0,0.02,1.87,0.022,GUMMI)
	for s in [-1,1]:
		for y in [0.603,1.954]:
			_leiste(-l-0.03,y,0.814*s,0.057,0.094,0.091,ALU)
		_leiste(-l-0.022,1.079,0.21*s,0.057,0.065,0.237,GUMMI)
	_leiste(-l-0.022,2.072,0,0.044,0.052,0.46,ROT)
	_spiegel(1.72,1.22,0.31)

func _laster() -> void:
	var a := Vector4(1.12,l,g,b)
	var e := Vector4(1.12,3.12,2.42,b)
	_band(a,e,lack,GLAS,lack)
	_dach(e,Vector4(1.22,3.0,2.61,1.02),lack)
	_rahmen(3.062,2.974,2.42,b+0.004,b+0.004,0.042)
	_rahmen(1.37,1.37,2.42,b+0.004,b+0.004,0.054)
	_leiste(-1.13,2.24,0,4.34,1.76,2*b,Color("edece4"))
	for s in [-1,1]:
		for y in [1.38,3.086]:
			_leiste(-1.13,y,b*s,4.37,0.066,0.045,ALU)
		for i in 11:
			_leiste(-3.24+i*0.42,2.23,s*b,0.021,1.67,0.017,Color("cccfc9"))
		_leiste(-1.13,1.61,s*(b+0.014),4.33,0.39,0.014,BLAU)
		_leiste(-1.13,1.889,s*(b+0.014),4.33,0.084,0.014,Color("e79a33"))
		_leiste(-l-0.04,2.16,0.51*s,0.071,1.81,0.049,ALU)
		for y in [1.504,2.16,2.84]:
			_leiste(-l-0.032,y,0.968*s,0.068,0.097,0.23,ALU)
		_leiste(-l-0.097,1.61,0.34*s,0.055,0.054,0.41,GUMMI)
		for y in [0.49,0.71]:
			_leiste(-0.1,y,s*b,2.18,0.12,0.047,ALU)
		for y in [0.36,0.56]:
			_leiste(2.99,y,s*b,0.49,0.085,0.06,GUMMI)
		_leiste(1.48,1.22,s*b,0.185,0.06,0.04,GUMMI)
	_leiste(-l,2.17,0,0.04,1.83,0.022,GUMMI)
	_spiegel(3.03,1.69,0.53)

func _linienbus() -> void:
	var a := Vector4(-l,l,g,b)
	var e := Vector4(-l,4.47,2.84,b)
	_band(a,e,GUMMI,GLAS,GUMMI)
	_dach(e,Vector4(-4.49,4.36,2.98,1.1),lack)
	_leiste(-0.55,3.06,0,3.17,0.16,1.75,ALU)
	_leiste(-l,2.025,0,0.02,1.28,2.038,GLAS)
	for s in [-1,1]:
		_leiste(0,1.105,s*b,8.96,0.194,0.018,BLAU)
		_leiste(0,0.949,s*b,8.96,0.054,0.018,Color("15aaba"))
		for i in 7:
			var x := -3.84+1.26*i
			if i<6: _leiste(x+0.63,2.03,s*b,0.069,1.62,0.023,GUMMI)
			_leiste(x,2.76,s*b,1.26,0.173,0.024,GUMMI)
			_leiste(x,2.37,s*b,1.21,0.029,0.024,GUMMI)
		for i in 6:
			_leiste(-3.87,0.456+0.064*i,s*b,0.87,0.036,0.03,GUMMI)
		for i in 8:
			_leiste(-1.883+0.22*i,3.067,s*0.876,0.169,0.08,0.016,GUMMI)
		_leiste(-l-0.025,2.748,0.854*s,0.04,0.059,0.203,ROT)
	_leiste(-l,1.1,0,0.035,0.183,2.14,BLAU)
	for x in [-0.06,3.81]:
		_leiste(x,1.466,b+0.018,1.24,2.347,0.034,GUMMI)
		for s in [-1,1]:
			_leiste(x+s*0.3,1.493,b+0.04,0.521,2.16,0.021,GLAS)
			_leiste(x+s*0.3,1.22,b+0.056,0.521,0.041,0.018,ALU)
	_leiste(4.5,2.624,0,0.082,0.351,2.172,GUMMI)
	_spiegel(4.31,2.12,0.37)

# Geschlossene Kontur einer Leuchte oder eines Lufteinlasses, in der YZ-Ebene.
func _blende(x: float, y: float, z: float, ry: float, rz: float, f: Color, exponent:=0.56, schraeg:=0.0) -> void:
	var m := Vector3(x,y,z)
	var alt := m+Vector3(0,ry,0)
	for i in range(1,25):
		var w := i*TAU/24
		var v := signf(sin(w))*pow(absf(sin(w)),exponent)
		var u := signf(cos(w))*pow(absf(cos(w)),exponent)
		var neu := m+Vector3(0,ry*u+v*schraeg,rz*v)
		_blech(m,alt,neu,neu,f)
		alt=neu

func _front(y: float, typ: String) -> void:
	var gross := typ in ["lkw","stadtbus"]
	var z := b-0.299
	var grill: float = {"lkw":0.56,"transporter":0.305,"stadtbus":0.123,"city":0.191}[typ]
	var mitte: float = {"lkw":1.015,"transporter":0.747,"stadtbus":0.61,"city":0.545}[typ]
	var breite := z-0.204
	if typ=="stadtbus":
		_blende(l+0.004,1.068,0,0.13,b-0.103,BLAU,0.31)
	elif typ=="lkw":
		_blende(l+0.004,1.019,0,0.316,b-0.252,GUMMI,0.32)
	elif typ=="transporter":
		_blende(l+0.005,0.784,0,0.182,b-0.154,GUMMI,0.35)
	_blende(l+0.009,mitte,0,grill*0.55,breite,ALU)
	_blende(l+0.014,mitte,0,grill*0.50,breite-0.012,GUMMI)
	var rippen: int = {"lkw":5,"transporter":3,"stadtbus":1,"city":2}[typ]
	for i in rippen:
		_blende(l+0.019,mitte+grill*(0.5-(i+0.5)/rippen),0,0.009,breite*(0.87-0.12*absf(1.0-(2.0*i+1)/rippen)),ALU)
	_blende(l+0.022,mitte,0,0.052,0.061,ALU,1.0)
	_blende(l+0.024,mitte,0,0.039,0.047,BLAU,1.0)
	for s in [-1,1]:
		var neigung: float = 0.057*s if typ=="transporter" else 0.0
		var form := 0.96 if typ=="city" else 0.39
		_blende(l+0.008,y,z*s,0.106,0.179,GUMMI,form,neigung)
		_blende(l+0.012,y,z*s,0.091,0.163,ALU,form,neigung)
		_blende(l+0.016,y,z*s,0.078,0.149,Color("34424c"),form,neigung)
		if gross:
			_blende(l+0.022,y-0.038,z*s,0.011,0.132,LED,0.31)
		for i in [-1,1]:
			var ort: float = (z+i*0.061)*s
			var h_linse: float = y+i*absf(neigung)*0.38+(0.023 if gross else 0.0)
			_blende(l+0.02,h_linse,ort,0.049,0.049,ALU,1.0)
			_blende(l+0.023,h_linse,ort,0.038,0.038,Color("435465"),1.0)
			_blende(l+0.026,h_linse,ort,0.024,0.024,LED,1.0)
		_blende(l+0.027,y+absf(neigung),(z+0.138)*s,0.041,0.016,GELB)
		_blende(l+0.009,0.457 if gross else 0.401,z*s,0.036,0.109,GUMMI)
		_blende(l+0.014,0.457 if gross else 0.401,z*s,0.013,0.075,LED)
		var h := 0.55 if typ=="transporter" else 0.171
		_leiste(-l,y,(b-0.213)*s,0.053,h,0.19,ROT)
		_leiste(-l-0.027,y-0.026,(b-0.213)*s,0.019,0.047,0.189,GELB)
	for s in [-1,1]:
		var kenn := 0.472 if gross else 0.392
		_leiste((l+0.029)*s,kenn,0,0.052,0.133,0.512,GUMMI)
		_leiste((l+0.076)*s,kenn,0.215*s,0.009,0.103,0.041,BLAU)
		if s<0:
			_leiste(-l,0.342 if gross else 0.282,0,0.088,0.117,b*1.65,GUMMI)
		else:
			_blende(l+0.013,0.347 if gross else 0.292,0,0.067,b-0.112,GUMMI,0.37)
			_blende(l+0.017,0.314 if gross else 0.266,0,0.009,b-0.164,ALU,0.62)
		_leiste((l+0.052)*s,0.472 if gross else 0.392,0,0.043,0.107,0.475,Color("eceada"))
