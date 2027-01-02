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
const CHROM := Color("c8d0d2")
const REFLEX := Color("a8202c")   ## Rueckstrahler: rot, leuchtet aber nicht selbst
const TIEF := Color("0b0d10")
const SPIEGEL := Color("6f7f8a")
const ECKE := 0.16   ## Radius der senkrechten Kanten, oben wie unten gleich
const LACK := Color(1.0,0.0,1.0)   ## Platzhalter: die Wagenfarbe setzt das Material
static var _fertig := {}   ## Netzdaten je Typ, unabhaengig von der Farbe
var _orte := PackedVector3Array()
var _normalen := PackedVector3Array()
var _farben := PackedColorArray()
var _arten := PackedVector2Array()
var _gebrochen := true   ## Kanten der Quader anfasen (innen aus)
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
	if typ=="stadtbus":
		var ziel := Label3D.new()
		ziel.text = "%d  %s" % [1+nr%4,["Hauptplatz","Bahnhof","Schongauer Straße","Klinikum"][nr%4]]
		ziel.modulate = Color(1.0,0.55,0.08)
		ziel.outline_size = 0
		ziel.font_size = 64
		ziel.pixel_size = 0.0029
		ziel.position = Vector3(4.549,2.632,0)
		ziel.rotation.y = PI/2
		ziel.visibility_range_end = 60
		eltern.add_child(ziel)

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
	if not _fertig.has(typ):
		_fertig[typ] = _netzdaten(typ)
	var netz := ArrayMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shader/flotte.gdshader")
	mat.set_shader_parameter("lack",Color("f1efe1") if typ=="stadtbus" else farbe)
	mat.set_shader_parameter("abnutzung",{"city":0.45,"transporter":0.8,"lkw":1.0,"stadtbus":0.6}[typ])
	var glasmat := ShaderMaterial.new()
	glasmat.shader = preload("res://shader/flottenglas.gdshader")
	for k in 2:
		netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_fertig[typ][k])
		netz.surface_set_material(k,[mat,glasmat][k])
	return netz

func _netzdaten(typ: String) -> Array:
	var d: Array = TYPEN[typ]
	l = d[0]*0.5
	b = d[1]
	g = d[6]
	lack = LACK
	_typ = typ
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
	_anbauteile(d)
	# Innenverkleidung und Sitze hinter den transparenten Scheiben.
	_gebrochen = false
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
	_gebrochen = true
	_front(d[8],typ)
	var fuss: float = l if typ in ["lkw","stadtbus"] else d[7]
	var neigung: float = {"city":1.21,"transporter":0.673,"lkw":0.17,"stadtbus":0.08}[typ]
	for s in [-1,1]:
		_leiste(fuss-neigung*0.053+0.012,g+0.053,b*s*0.395,0.029,0.022,b*0.706,GUMMI)
		_leiste(fuss-neigung*0.022+0.012,g+0.022,b*s*0.716,0.058,0.057,0.029,GUMMI)
	_glas.index()
	return [_geglaettet(),_glas.commit_to_arrays()]

# Normalen ueber flache Knicke hinweg mitteln (Rundungen glatt, Kanten scharf).
func _geglaettet() -> Array:
	var gruppen := {}
	for i in _orte.size():
		var k := Vector3i((_orte[i]*2000.0).round())
		if not gruppen.has(k): gruppen[k] = PackedInt32Array()
		gruppen[k].append(i)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in _orte.size():
		var n := Vector3.ZERO
		for j: int in gruppen[Vector3i((_orte[i]*2000.0).round())]:
			if _normalen[i].dot(_normalen[j])>0.78: n += _normalen[j]
		st.set_normal(n.normalized())
		st.set_color(_farben[i])
		st.set_uv(_arten[i])
		st.add_vertex(_orte[i])
	st.index()
	return st.commit_to_arrays()

func _blech(a: Vector3, e: Vector3, c: Vector3, d: Vector3, farbe: Color, nummer := 0) -> void:
	var n := (e-a).cross(c-a).normalized()
	if farbe==SCHEIBE:
		# Dieselbe Kennung für Trefferprüfung und Shader. Klarglas der Leuchten bleibt 0.
		_glas.set_uv(Vector2(nummer,0))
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
	elif farbe==ALU or farbe==CHROM: art=6
	elif farbe==TIEF: art=7
	elif farbe==SPIEGEL: art=8
	var ton := farbe.srgb_to_linear()
	ton.a = 0.0 if farbe==LACK else 1.0
	for tri: Array in [[a,c,e],[a,d,c]]:
		# Faecher liefern entartete Haelften: weglassen, sie stoeren die Normalen.
		if ((tri[1] as Vector3)-tri[0]).cross(tri[2]-tri[0]).length_squared()<1e-14: continue
		for p: Vector3 in tri:
			_orte.append(p)
			_normalen.append(n if n!=Vector3.ZERO else (tri[2]-tri[0] as Vector3).cross(tri[1]-tri[0]).normalized())
			_farben.append(ton)
			_arten.append(Vector2(art,signf(a.z+c.z)))

# Viereck mit der Vorderseite nach aussen, gleich in welchem Umlauf es kommt.
func _fl(a: Vector3, e: Vector3, c: Vector3, d: Vector3, aussen: Vector3, f: Color) -> void:
	if (e-a).cross(c-a).dot(aussen)+(c-a).cross(d-a).dot(aussen)<0.0: _blech(a,d,c,e,f)
	else: _blech(a,e,c,d,f)

func _leiste(x: float,y: float,z: float,l: float,h: float,t: float,farbe: Color) -> void:
	var mitte := Vector3(x,y,z)
	var halb := Vector3(l,h,t)*0.5
	var kurz := minf(l,minf(h,t))
	if _gebrochen and kurz>=0.028 and farbe!=SCHEIBE:
		_klotz(mitte,halb,minf(kurz*0.24,0.014),farbe)
		return
	for i in 3:
		var u := Basis.IDENTITY[(i+1)%3]*halb[(i+1)%3]
		var v := Basis.IDENTITY[(i+2)%3]*halb[(i+2)%3]
		for seite in [-1,1]:
			var m := mitte+Basis.IDENTITY[i]*halb[i]*float(seite)
			var a := u*float(seite)
			_blech(m-a-v,m+a-v,m+a+v,m-a+v,farbe)

# Quader mit gefasten Kanten: erst die Fase faengt das Licht.
func _klotz(m: Vector3, h: Vector3, r: float, f: Color) -> void:
	var k := h-Vector3.ONE*r
	for i in 3:
		var j := (i+1)%3
		var o := (i+2)%3
		var ei: Vector3 = Basis.IDENTITY[i]
		var ej: Vector3 = Basis.IDENTITY[j]
		var eo: Vector3 = Basis.IDENTITY[o]
		for s: float in [-1.0,1.0]:
			var mi := m+ei*h[i]*s
			_fl(mi-ej*k[j]-eo*k[o],mi+ej*k[j]-eo*k[o],mi+ej*k[j]+eo*k[o],mi-ej*k[j]+eo*k[o],ei*s,f)
			# Fase zwischen den Seiten i und j, laengs o.
			for t: float in [-1.0,1.0]:
				var p := m+ei*h[i]*s+ej*k[j]*t
				var q := m+ei*k[i]*s+ej*h[j]*t
				_fl(p-eo*k[o],p+eo*k[o],q+eo*k[o],q-eo*k[o],ei*s+ej*t,f)
	for x: float in [-1.0,1.0]:
		for y: float in [-1.0,1.0]:
			for z: float in [-1.0,1.0]:
				var v := Vector3(x,y,z)
				var c := m+v*k
				var e := c+Vector3(0,0,z*r)
				_fl(c+Vector3(x*r,0,0),c+Vector3(0,y*r,0),e,e,v,f)

func _rohr(a: Vector3, e: Vector3, r: float, f: Color, n:=8, kappen:=true) -> void:
	var w := (e-a).normalized()
	var u := w.cross(Vector3.UP if absf(w.y)<0.9 else Vector3.RIGHT).normalized()
	var v := w.cross(u)
	var alt := u*r
	for i in range(1,n+1):
		var neu := (u*cos(TAU*i/n)+v*sin(TAU*i/n))*r
		_fl(a+alt,a+neu,e+neu,e+alt,alt+neu,f)
		if kappen:
			_fl(a,a+alt,a+neu,a+neu,-w,f)
			_fl(e,e+alt,e+neu,e+neu,w,f)
		alt=neu

# Linienzug aus Rohren.
func _zug(punkte: Array, r: float, f: Color, n:=6) -> void:
	for i in punkte.size()-1:
		_rohr(punkte[i],punkte[i+1],r,f,n)

# Gewoelbte Kappe oder (h negativ) Reflektorschale; d zeigt nach vorn oder hinten.
func _kuppel(m: Vector3, d: float, r: float, h: float, f: Color, ry:=1.0) -> void:
	for ring in 3:
		var r0 := r*cos(ring*PI/6)
		var r1 := r*cos((ring+1)*PI/6)
		var x0 := h*sin(ring*PI/6)*d
		var x1 := h*sin((ring+1)*PI/6)*d
		for i in 14:
			var w0 := TAU*i/14
			var w1 := TAU*(i+1)/14
			_fl(m+Vector3(x0,sin(w0)*r0*ry,cos(w0)*r0),m+Vector3(x0,sin(w1)*r0*ry,cos(w1)*r0),
				m+Vector3(x1,sin(w1)*r1*ry,cos(w1)*r1),m+Vector3(x1,sin(w0)*r1*ry,cos(w0)*r1),Vector3(d,0,0),f)

func _kontur(ry: float, rz: float, exponent: float, schraeg: float, n:=24) -> PackedVector3Array:
	var p := PackedVector3Array()
	for i in n:
		var w := i*TAU/n
		var v := signf(sin(w))*pow(absf(sin(w)),exponent)
		p.append(Vector3(0,ry*signf(cos(w))*pow(absf(cos(w)),exponent)+v*schraeg,rz*v))
	return p

# Aufgesetzter Rahmen mit Wandstaerke: aussen, Stirn und innen.
func _fassung(m: Vector3, d: float, ry: float, rz: float, dicke: float, hoch: float, f: Color, exponent:=0.56, schraeg:=0.0) -> void:
	var a := _kontur(ry,rz,exponent,schraeg)
	var i0 := _kontur(ry-dicke,rz-dicke,exponent,schraeg)
	var h := Vector3(hoch*d,0,0)
	for i in a.size():
		var j := (i+1)%a.size()
		var k := (a[i]+a[j])*0.5
		_fl(m+a[i],m+a[j],m+a[j]*0.985+h,m+a[i]*0.985+h,k,f)
		_fl(m+a[i]*0.985+h,m+a[j]*0.985+h,m+i0[j]+h,m+i0[i]+h,Vector3(d,0,0),f)
		_fl(m+i0[i],m+i0[j],m+i0[j]+h,m+i0[i]+h,-k,f)

# Klarglas vor einer Leuchte, leicht gewoelbt.
func _lichtscheibe(m: Vector3, ry: float, rz: float, exponent: float, schraeg: float) -> void:
	var a := _kontur(ry,rz,exponent,schraeg)
	for i in a.size():
		var j := (i+1)%a.size()
		var mitte := Vector3(0.012,0,0)
		_blech(m+a[i],m+a[j],m+mitte,m+mitte,SCHEIBE)

# Zwei horizontale, an den Ecken abgeschrägte Querschnitte verbinden.
# Vector4 = Heck, Bug, Höhe, halbe Breite.
func _ring(q: Vector4) -> Array:
	var r := ECKE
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
			_blech(a[i],a[j],e[j],e[i],SCHEIBE,1)
		elif i==6 and front==GLAS and heck==GLAS:
			_blech(a[i],a[j],e[j],e[i],SCHEIBE,2)
		elif i==6 and front==GLAS and _typ in ["stadtbus","transporter"]:
			_heckfenster(unten,oben,heck)
		elif i%4==0 and front==GLAS and _typ=="stadtbus":
			_busseite(unten,oben,1 if i==0 else -1)
		elif i%4==0 and front==GLAS:
			# Seitliche Öffnung und hintere Blechwand teilen sich eine Ebene.
			var grenze: float = {"city":-1.54,"transporter":0.405,"lkw":1.37}[_typ]
			var links: Vector3 = a[0] if i==0 else a[5]
			var rechts: Vector3 = a[1] if i==0 else a[4]
			var hoch: Vector3 = e[0] if i==0 else e[5]
			var vorn: Vector3 = e[1] if i==0 else e[4]
			var lo := Vector3(grenze,links.y,links.z)
			var hi := Vector3(maxf(grenze,hoch.x+0.065),hoch.y,hoch.z)
			var nummer := 4 if i==0 else 5
			_fl(links,lo,hi,hoch,Vector3.BACK*signf(lo.z),farbe)
			if _typ=="city":
				# Die B-Säule läuft oben leicht nach hinten.
				var mitte := Vector3(-0.525,lo.y,lo.z)
				var mitte_oben := Vector3(-0.54,hi.y,hi.z)
				_seitenscheibe(lo,mitte,mitte_oben,hi,nummer+2)
				lo = mitte+Vector3.RIGHT*0.091
				hi = mitte_oben+Vector3.RIGHT*0.091
				_fl(mitte,lo,hi,mitte_oben,Vector3.BACK*signf(lo.z),GUMMI)
			_seitenscheibe(lo,rechts,vorn,hi,nummer)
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

func _seitenscheibe(a: Vector3, e: Vector3, c: Vector3, d: Vector3, nummer: int) -> void:
	if a.z>0: _blech(a,e,c,d,SCHEIBE,nummer)
	else: _blech(e,a,d,c,SCHEIBE,nummer)

# Heckscheiben anstelle der geschlossenen Rückwand. Die Türfuge und die
# seitlichen Streifen bleiben auch nach dem Bruch Teil der Karosserie.
func _heckfenster(unten: Vector4, oben: Vector4, blech: Color) -> void:
	var bus := _typ=="stadtbus"
	var aussen := unten.w-ECKE
	var glas := 1.019 if bus else 0.794
	var fuss := 1.385 if bus else 1.161
	var kopf := 2.665 if bus else 1.969
	_heckfeld(-aussen,aussen,unten.z,fuss,blech)
	_heckfeld(-aussen,aussen,kopf,oben.z,blech)
	_heckfeld(-aussen,-glas,fuss,kopf,blech)
	_heckfeld(glas,aussen,fuss,kopf,blech)
	if bus:
		_heckfeld(-glas,glas,fuss,kopf,SCHEIBE,2)
	else:
		_heckfeld(-glas,-0.036,fuss,kopf,SCHEIBE,2)
		_heckfeld(-0.036,0.036,fuss,kopf,blech)
		_heckfeld(0.036,glas,fuss,kopf,SCHEIBE,3)

func _heckfeld(z0: float, z1: float, y0: float, y1: float, ton: Color, nummer := 0) -> void:
	_blech(Vector3(-l,y0,z0),Vector3(-l,y0,z1),Vector3(-l,y1,z1),Vector3(-l,y1,z0),ton,nummer)

# Sieben Felder je Seite, jedes mit zwei getrennten Scheiben. An den beiden
# Einstiegen teilen sich die Türflügel das Feld statt Haupt- und Klappfenster.
func _busseite(unten: Vector4, oben: Vector4, seite: int) -> void:
	var z := unten.w*seite
	for i in 7:
		var nummer := (17 if seite>0 else 3)+2*i
		var x := -3.84+1.26*i
		var x0 := unten.x+ECKE if i==0 else x-0.63
		var x1 := unten.y-ECKE if i==6 else x+0.63
		var oben_x := oben.y-ECKE if i==6 else x1
		if seite>0 and i in [3,6]:
			var tuer := -0.06 if i==3 else 3.81
			# Die vordere Tür läuft oben schräg unter den Dachholm.
			var unten_rechts := lerpf(x1,oben_x,inverse_lerp(unten.z,oben.z,1.24))
			var oben_rechts := lerpf(x1,oben_x,inverse_lerp(unten.z,oben.z,2.573))
			var fuss := [x0,tuer-0.56,tuer-0.04,tuer+0.04,minf(tuer+0.56,unten_rechts-0.03),unten_rechts]
			var kopf := [x0,tuer-0.56,tuer-0.04,tuer+0.04,minf(tuer+0.56,oben_rechts-0.03),oben_rechts]
			_blech(Vector3(x0,unten.z,z),Vector3(x1,unten.z,z),
				Vector3(unten_rechts,1.24,z),Vector3(x0,1.24,z),GUMMI)
			for k in 5:
				var fenster := k==1 or k==3
				_blech(Vector3(fuss[k],1.24,z),Vector3(fuss[k+1],1.24,z),
					Vector3(kopf[k+1],2.573,z),Vector3(kopf[k],2.573,z),
					SCHEIBE if fenster else GUMMI,nummer if k==1 else nummer+1)
			_blech(Vector3(x0,2.573,z),Vector3(oben_rechts,2.573,z),
				Vector3(oben_x,oben.z,z),Vector3(x0,oben.z,z),GUMMI)
			continue
		var mitte := lerpf(x1,oben_x,inverse_lerp(unten.z,oben.z,2.37))
		_seitenscheibe(Vector3(x0,unten.z,z),Vector3(x1,unten.z,z),
			Vector3(mitte,2.37,z),Vector3(x0,2.37,z),nummer)
		_seitenscheibe(Vector3(x0,2.37,z),Vector3(mitte,2.37,z),
			Vector3(oben_x,oben.z,z),Vector3(x0,oben.z,z),nummer+1)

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
		var start := -l+ECKE
		for x: float in [d[4],d[3]]:
			var f := GUMMI if lkw and x<0 else lack
			var radius := r+0.065
			if lkw and x<0:
				# Offenes Fahrgestell: nur ein Kotfluegel ueber dem Hinterrad.
				for i in 12:
					var w0 := PI*(i-0.6)/10.8
					var w1 := PI*(i+0.4)/10.8
					var k0 := Vector3(x-radius*cos(w0),r+radius*sin(w0),s*b)
					var k1 := Vector3(x-radius*cos(w1),r+radius*sin(w1),s*b)
					var tief := Vector3(0,0,-s*0.34)
					var auf := (k0+k1)*0.5-Vector3(x,r,s*b)
					var dick := auf.normalized()*0.02
					_fl(k0+dick,k1+dick,k1+dick+tief,k0+dick+tief,auf,GUMMI)
					_fl(k0,k1,k1+tief,k0+tief,-auf,GUMMI)
					_fl(k0,k1,k1+dick,k0+dick,Vector3(0,0,s),GUMMI)
				continue
			if lkw: start=1.12
			_rand(start,fuss,x-radius,fuss,s,f)
			var alt := Vector2(x-radius,fuss)
			var vor := Vector3(0,0,s*0.027)
			var saumbeginn := Vector3(alt.x,fuss,s*b)
			for i in 14:
				var winkel := PI*float(i)/12.0
				var p := Vector2(x-radius*cos(winkel),r+radius*sin(winkel))
				if i==13: p=Vector2(x+radius,fuss)
				_rand(alt.x,alt.y,p.x,p.y,s,f)
				# Radlaufleiste: Innenkante, Stirn und zum Blech abfallende Schraege.
				var saum := Vector3(p.x,p.y,s*b)
				var weg := Vector3(p.x-x,maxf(p.y-r,0.0),0).normalized()
				var weg0 := Vector3(alt.x-x,maxf(alt.y-r,0.0),0).normalized()
				if weg0.length()<0.5: weg0=weg
				_fl(saumbeginn,saum,saum+vor,saumbeginn+vor,-weg,GUMMI)
				_fl(saumbeginn+vor,saum+vor,saum+vor+weg*0.03,saumbeginn+vor+weg0*0.03,vor,GUMMI)
				_fl(saumbeginn+vor+weg0*0.03,saum+vor+weg*0.03,saum+weg*0.056,saumbeginn+weg0*0.056,vor+weg*0.01,GUMMI)
				saumbeginn=saum
				alt=p
			start=x+radius
		_rand(start,fuss,l-ECKE,fuss,s,lack)
		if not lkw: _leiste((d[3]+d[4])*0.5,fuss+0.046,s*b,d[3]-d[4]-2*(r+0.1),0.092,0.05,GUMMI)
	for i in ([1,2,3] if lkw else [1,2,3,5,6,7]):
		var a := _ring(Vector4(-l,l,fuss,b))
		var e := _ring(Vector4(-l,l,g,b))
		var j: int = (i+1)%8
		var ton := lack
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
		var m := Vector3(x,y+h*0.37,s*(b+0.136))
		for k in ([0.0] if h<0.2 else [-0.32,0.32]):
			_rohr(Vector3(x+0.02,y+h*(0.37+k)*0.9,s*(b-0.02)),m+Vector3(0.02,h*k,-s*0.05),0.013,GUMMI,6)
		_leiste(m.x,m.y,m.z,0.1,h,0.164,GUMMI)
		# Vorn gewoelbte Schale, hinten eingelassenes Glas.
		_leiste(m.x+0.048,m.y,m.z,0.034,h*0.82,0.126,lack if h<0.35 else GUMMI)
		_leiste(m.x-0.051,m.y+(h*0.11 if h>0.2 else 0.0),m.z,0.008,h*(0.62 if h>0.2 else 0.8),0.134,SPIEGEL)
		if h>0.2: _leiste(m.x-0.051,m.y-h*0.34,m.z,0.008,h*0.22,0.134,SPIEGEL)
		_leiste(m.x+0.05,m.y-h*0.2,m.z+s*0.066,0.05,0.026,0.03,GELB)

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
		_griff(-0.3,0.66,s)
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
			_griff(x+0.19,0.98,s)
		_leiste(-1.94,0.94,s*b,1.06,0.034,0.024,ALU)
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
		for z in [0.2,0.74]:
			_rohr(Vector3(-l-0.045,1.37,z*s),Vector3(-l-0.045,3.06,z*s),0.015,ALU,8)
			for y in [1.45,1.9,2.4,2.98]:
				_leiste(-l-0.034,y,z*s,0.05,0.05,0.075,ALU)
			_leiste(-l-0.07,1.66,(z-0.07)*s,0.02,0.035,0.19,ALU)
		for y in [1.504,2.16,2.84]:
			_leiste(-l-0.032,y,0.968*s,0.068,0.097,0.23,ALU)
		for y in [0.46,0.70]:
			_leiste(-0.02,y,s*(b-0.012),2.26,0.1,0.03,ALU)
		for x in [-0.86,0.0,0.86]:
			_leiste(x,0.78,s*(b-0.04),0.05,0.84,0.03,GUMMI)
		for y in [0.36,0.56]:
			_leiste(2.99,y,s*b,0.49,0.085,0.06,GUMMI)
	_leiste(-l,2.17,0,0.04,1.83,0.022,GUMMI)
	_spiegel(3.03,1.69,0.53)

func _linienbus() -> void:
	var a := Vector4(-l,l,g,b)
	var e := Vector4(-l,4.47,2.84,b)
	_band(a,e,GUMMI,GLAS,GUMMI)
	_dach(e,Vector4(-4.49,4.36,2.98,1.1),lack)
	_leiste(-0.55,3.06,0,3.17,0.16,1.75,ALU)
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
		_leiste(x,0.756,b+0.018,1.24,0.927,0.034,GUMMI)
		_leiste(x,2.606,b+0.018,1.24,0.067,0.034,GUMMI)
		_leiste(x,1.90,b+0.018,0.080,1.36,0.034,GUMMI)
		for s in [-1,1]:
			_leiste(x+s*0.59,1.90,b+0.018,0.060,1.36,0.034,GUMMI)
			_leiste(x+s*0.3,0.8165,b+0.04,0.521,0.807,0.021,GLAS)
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
	_kuppel(Vector3(l+0.018,mitte,0),1.0,0.062,0.022,CHROM,0.88)
	_kuppel(Vector3(l+0.034,mitte,0),1.0,0.044,0.012,BLAU,0.88)
	_fassung(Vector3(l,mitte,0),1.0,grill*0.55+0.004,breite+0.004,0.014,0.034,CHROM)
	for s in [-1,1]:
		var neigung: float = 0.057*s if typ=="transporter" else 0.0
		var form := 0.96 if typ=="city" else 0.39
		var ort := Vector3(l,y,z*float(s))
		# Scheinwerfer: Gehaeuse, dunkler Grund, zwei Reflektorschalen mit Linse, Klarglas.
		_fassung(ort,1.0,0.106,0.179,0.017,0.052,GUMMI,form,neigung)
		_fassung(ort,1.0,0.091,0.163,0.006,0.056,CHROM,form,neigung)
		_blende(l+0.006,y,z*s,0.088,0.16,Color("1d252b"),form,neigung)
		for i in [-1,1]:
			var lage := Vector3(l+0.04,y+i*absf(neigung)*0.38+(0.018 if gross else 0.0),(z-0.012+i*0.062)*s)
			_kuppel(lage,1.0,0.05,-0.031,CHROM)
			_kuppel(lage-Vector3(0.028,0,0),1.0,0.026,0.02,LED)
		_leiste(l+0.03,y-0.066+absf(neigung)*0.2,z*s,0.026,0.011,0.21,LED)
		_leiste(l+0.032,y+absf(neigung),(z+0.138)*s,0.03,0.07,0.02,GELB)
		_lichtscheibe(ort+Vector3(0.053,0,0),0.087,0.158,form,neigung)
		# Nebelleuchte im tiefen Schacht.
		var tiefe := 0.457 if gross else 0.401
		_blende(l+0.005,tiefe,z*s,0.05,0.12,TIEF)
		_fassung(Vector3(l,tiefe,z*s),1.0,0.054,0.124,0.012,0.03,GUMMI)
		_kuppel(Vector3(l+0.02,tiefe,(z+0.02)*s),1.0,0.034,-0.014,CHROM)
		_kuppel(Vector3(l+0.009,tiefe,(z+0.02)*s),1.0,0.02,0.014,LED)
		# Rueckleuchte aus Gehaeuse und vier Kammern.
		var h := 0.55 if typ=="transporter" else 0.2
		var zr: float = (b-0.213)*s
		_leiste(-l-0.01,y,zr,0.05,h+0.03,0.215,GUMMI)
		var kammern := [ROT,GELB,LED,ROT]
		for i in 4:
			var ho := h/4.0
			_leiste(-l-0.04,y+h*0.5-ho*(i+0.5),zr,0.034,ho-0.008,0.188,kammern[i])
	for s in [-1,1]:
		var kenn := 0.472 if gross else 0.392
		_leiste((l+0.029)*s,kenn,0,0.052,0.133,0.512,GUMMI)
		_leiste((l+0.076)*s,kenn,0.215*s,0.009,0.103,0.041,BLAU)
		if s<0:
			_leiste(-l-0.03,0.342 if gross else 0.282,0,0.13,0.15,b*1.8,GUMMI)
			_leiste(-l-0.098,0.35 if gross else 0.29,0,0.012,0.05,b*1.7,TIEF)
			for k in [-1,1]:
				_leiste(-l-0.1,0.35 if gross else 0.29,k*b*0.72,0.014,0.045,0.11,REFLEX)
		else:
			var yu := 0.347 if gross else 0.292
			_fassung(Vector3(l,yu,0),1.0,0.085,b-0.10,0.028,0.05,GUMMI,0.37)
			_blende(l+0.006,yu,0,0.067,b-0.112,TIEF,0.37)
			for k in range(-5,6):
				_leiste(l+0.014,yu,k*(b-0.17)/6.0,0.02,0.1,0.012,GUMMI)
			_blende(l+0.017,0.347 if gross else 0.292,0,0.007,b-0.15,ALU,0.62)
		_leiste((l+0.052)*s,0.472 if gross else 0.392,0,0.043,0.107,0.475,Color("eceada"))

# Alles, was einen Nutzwagen im Alltag ausmacht: Beschlaege, Leitungen, Tritte, Leuchten.
func _anbauteile(d: Array) -> void:
	var r: float = d[5]
	for s: int in [-1,1]:
		# Schmutzfaenger hinter jedem Rad, Seitenmarkierung, seitliche Blinker.
		for x: float in [d[3],d[4]]:
			_leiste(x-r-0.13,r*0.62,s*(b-0.15),0.014,r*0.86,0.26,GUMMI)
		if _typ!="city":
			for x: float in [d[3]-r-0.35,(d[3]+d[4])*0.5,d[4]+r+0.35]:
				_leiste(x,r*0.6+0.14,s*(b+0.006),0.1,0.034,0.03,GELB)
		_leiste(d[3]+r+0.16,g-0.23,s*(b+0.002),0.075,0.03,0.022,GELB)
	match _typ:
		"city": _beschlag_city()
		"transporter": _beschlag_transporter()
		"lkw": _beschlag_lkw()
		"stadtbus": _beschlag_bus()

# Tuergriff: dunkle Mulde, Buegel und Schliesszylinder.
func _griff(x: float, y: float, s: int) -> void:
	_leiste(x,y,s*b,0.2,0.07,0.006,TIEF)
	_leiste(x,y+0.008,s*(b+0.022),0.17,0.026,0.02,CHROM)
	for k in [-1,1]: _leiste(x+k*0.074,y+0.008,s*(b+0.009),0.024,0.026,0.024,CHROM)
	_leiste(x+0.112,y,s*(b+0.003),0.018,0.018,0.008,ALU)

# Spalt um ein Blechteil: vier dunkle Linien.
func _fuge(x0: float, x1: float, y0: float, y1: float, s: int) -> void:
	for x in [x0,x1]: _leiste(x,(y0+y1)*0.5,s*b,0.009,y1-y0,0.005,TIEF)
	for y in [y0,y1]: _leiste((x0+x1)*0.5,y,s*b,x1-x0,0.009,0.005,TIEF)

func _beschlag_city() -> void:
	for s: int in [-1,1]:
		_fuge(-0.5,0.71,0.31,0.73,s)
		_leiste(0.1,0.45,s*(b+0.004),1.12,0.055,0.022,GUMMI)
		_leiste(0.1,0.478,s*(b+0.012),1.1,0.008,0.012,CHROM)
		# Zierleiste unter den Scheiben, Tankklappe rechts.
		_leiste(-0.3,0.755,s*(b-0.002),2.3,0.014,0.012,CHROM)
		# Dachreling.
		_zug([Vector3(-1.15,1.5,s*0.6),Vector3(-1.08,1.575,s*0.6),Vector3(0.08,1.575,s*0.6),Vector3(0.16,1.5,s*0.6)],0.013,CHROM)
	# Haubenspalt, Scheibenwischer hinten, Antenne, dritte Bremsleuchte, Auspuff.
	_leiste(-1.45,1.44,0,0.03,0.022,0.3,ROT)
	_rohr(Vector3(-1.78,0.95,0.0),Vector3(-1.67,1.14,0.31),0.008,GUMMI,5)
	_rohr(Vector3(-1.2,1.53,0),Vector3(-1.42,1.74,0),0.004,GUMMI,5)
	_kuppel(Vector3(-l-0.02,0.92,0),-1.0,0.045,0.014,CHROM)
	_rohr(Vector3(-l+0.15,0.2,-0.5),Vector3(-l-0.12,0.2,-0.5),0.028,CHROM,12)
	_rohr(Vector3(-l-0.121,0.2,-0.5),Vector3(-l-0.122,0.2,-0.5),0.022,TIEF,12)

func _beschlag_transporter() -> void:
	for s: int in [-1,1]:
		_fuge(0.42,1.52,0.36,1.08,s)
		# Laufschiene der Schiebetuer, gepraegte Sicken, Rammschutz, Tankklappe.
		_leiste(-1.1,1.80,s*(b+0.002),1.9,0.03,0.02,GUMMI)
		for y in [1.42,1.94]:
			_leiste(-0.97,y,s*(b+0.001),2.5,0.018,0.014,lack)
		_leiste(-0.2,0.56,s*(b+0.008),2.0,0.1,0.036,GUMMI)
		for k in 3: _leiste(-l+0.19,0.7+k*0.028,s*(b+0.002),0.16,0.012,0.012,GUMMI)
		# Regenrinne und Scharniere der Heckfluegel.
		_rohr(Vector3(-2.42,2.145,s*(b-0.012)),Vector3(1.2,2.145,s*(b-0.012)),0.012,GUMMI,6)
		for y in [0.75,1.35,1.9]:
			_rohr(Vector3(-l-0.03,y-0.05,s*(b-0.04)),Vector3(-l-0.03,y+0.05,s*(b-0.04)),0.017,ALU,8)
			_leiste(-l-0.016,y,s*(b-0.12),0.03,0.05,0.15,ALU)
		# Heckscheiben mit Gummirahmen, Wischer.
		for y in [1.15,1.98]: _leiste(-l-0.018,y,s*0.415,0.034,0.022,0.8,GUMMI)
		for z in [0.025,0.805]: _leiste(-l-0.018,1.566,s*z,0.034,0.85,0.022,GUMMI)
		_rohr(Vector3(-l-0.045,1.18,s*0.4),Vector3(-l-0.045,1.52,s*0.2),0.008,GUMMI,5)
	_fuge(-2.28,-2.12,0.98,1.14,1)
	# Sicken auf dem Dach.
	for z in [-0.55,-0.275,0.0,0.275,0.55]:
		_leiste(-0.75,2.305,z,3.1,0.016,0.05,lack)
	# Dachtraeger mit Leiter und Rohrkasten, vom Betrieb zerkratzt.
	for x in [-2.0,-1.15,-0.3,0.55]:
		_leiste(x,2.42,0,0.05,0.035,1.7,ALU)
		for s in [-1,1]: _leiste(x,2.33,s*0.8,0.06,0.17,0.035,GUMMI)
	for s in [-1,1]: _rohr(Vector3(-2.2,2.44,s*0.83),Vector3(0.75,2.44,s*0.83),0.016,ALU,8)
	for z in [0.12,0.5]: _leiste(-0.75,2.475,z,2.9,0.065,0.026,ALU)
	for i in 10: _rohr(Vector3(-2.05+i*0.29,2.475,0.12),Vector3(-2.05+i*0.29,2.475,0.5),0.013,ALU,6)
	_rohr(Vector3(-2.1,2.52,-0.42),Vector3(0.5,2.52,-0.42),0.07,Color("8c8f8a"),14)
	for x in [-1.7,-0.1]: _leiste(x,2.52,-0.42,0.035,0.155,0.155,GUMMI)
	# Scheibenwaschduesen, Haubenspalt, Rueckfahrkamera, Anhaengerkupplung, Trittbrett.
	for s in [-1,1]: _leiste(2.14,1.135,s*0.4,0.03,0.02,0.035,GUMMI)
	_leiste(-l-0.05,2.02,0,0.05,0.04,0.07,TIEF)
	_rohr(Vector3(-l,0.36,0),Vector3(-l-0.19,0.36,0),0.026,GUMMI,8)
	_kuppel(Vector3(-l-0.19,0.40,0),-1.0,0.028,0.028,CHROM)
	_leiste(-l-0.12,0.37,0,0.16,0.03,1.3,GUMMI)

func _beschlag_lkw() -> void:
	# Rahmen und Querlenker unter dem Koffer.
	for s: int in [-1,1]:
		_leiste(-1.13,1.27,s*0.42,4.3,0.16,0.08,GUMMI)
		for x in [-2.9,-1.1,-0.2,0.7]: _leiste(x,1.31,s*0.75,0.07,0.08,0.72,GUMMI)
		# Positionsleuchten oben am Koffer, Konturmarkierung, Eckprofile mit Nieten.
		for x in [-3.2,0.94]:
			_leiste(x,3.02,s*(b+0.02),0.07,0.045,0.026,GELB)
			_leiste(x+(0.06 if x>0 else -0.06),2.24,s*b,0.06,1.7,0.036,ALU)
			for k in 9: _leiste(x+(0.06 if x>0 else -0.06),1.46+k*0.195,s*(b+0.02),0.018,0.018,0.012,CHROM)
		for k in 14: _leiste(-3.1+k*0.3,1.435,s*(b+0.018),0.2,0.045,0.01,REFLEX if k%2 else Color("f3f0ea"))
		# Fahrerhaus: Tuer, Haltestange, beleuchtete Tritte, Sonnenblende-Halter.
		_fuge(1.66,2.94,0.98,1.36,s)
		_griff(1.82,1.2,s)
		_zug([Vector3(1.36,1.5,s*b),Vector3(1.36,1.5,s*(b+0.05)),Vector3(1.36,2.25,s*(b+0.05)),Vector3(1.36,2.25,s*b)],0.014,CHROM)
		for k in 3: _leiste(1.42,0.36+k*0.2,s*(b-0.05),0.36,0.03,0.12,ALU)
		_kuppel(Vector3(2.99,2.6,s*0.62),1.0,0.05,0.05,GELB)
		# Presslufthorn auf dem Dach.
		_rohr(Vector3(2.2,2.68,s*0.3),Vector3(2.72,2.68,s*0.3),0.02,CHROM,8)
		_kuppel(Vector3(2.76,2.68,s*0.3),1.0,0.05,-0.06,CHROM)
	# Sonnenblende ueber der Frontscheibe.
	_leiste(3.16,2.44,0,0.22,0.03,2.02,GUMMI)
	# Links Tank mit Spannbaendern, rechts Batteriekasten und Luftkessel.
	_rohr(Vector3(0.12,0.74,-0.88),Vector3(1.02,0.74,-0.88),0.22,ALU,18)
	for x in [0.3,0.84]: _rohr(Vector3(x-0.02,0.74,-0.88),Vector3(x+0.02,0.74,-0.88),0.227,GUMMI,18)
	_rohr(Vector3(0.9,0.92,-0.94),Vector3(0.9,1.0,-0.97),0.045,TIEF,10)
	_leiste(0.68,0.78,0.9,0.62,0.42,0.36,GUMMI)
	_leiste(0.68,1.0,0.9,0.66,0.03,0.4,ALU)
	for x in [-0.62,-0.2]: _rohr(Vector3(x-0.18,0.82,0.92),Vector3(x+0.18,0.82,0.92),0.13,ALU,14)
	_leiste(-0.5,0.8,-0.92,0.7,0.36,0.34,Color("3c4248"))
	_leiste(-0.5,0.8,-1.098,0.12,0.07,0.02,CHROM)
	# Auspuff mit Hitzeschild hinter dem Fahrerhaus, Spiralleitungen zum Koffer.
	_rohr(Vector3(1.08,1.5,-0.95),Vector3(1.08,2.9,-0.95),0.05,ALU,12)
	for i in 3:
		var alt := Vector3(1.115,1.75,-0.3+i*0.14)
		for k in range(1,25):
			var w := k*PI/3.0
			var neu := Vector3(1.09+0.018*sin(w),1.75+k*0.024,-0.3+i*0.14+0.022*cos(w))
			_rohr(alt,neu,0.006,[ROT,GELB,TIEF][i],4,false)
			alt=neu
	# Kuehlaggregat an der Stirnwand ueber dem Dach.
	_leiste(1.16,2.86,0,0.26,0.4,1.5,Color("e6e4dc"))
	for k in 7: _leiste(1.295,2.74+k*0.04,0,0.016,0.016,1.2,GUMMI)
	# Unterfahrschutz und Ladebordwand-Scharniere am Heck.
	_leiste(-l-0.02,0.5,0,0.09,0.12,2.1,ALU)
	for s in [-1,1]:
		_leiste(-l+0.08,0.86,s*0.6,0.09,0.75,0.08,GUMMI)
		_leiste(-l-0.07,0.5,s*0.95,0.02,0.09,0.16,REFLEX)
		for x in [0.5,0.9]: _leiste(-l-0.03,3.085,s*x,0.04,0.03,0.07,ROT)

func _beschlag_bus() -> void:
	for s: int in [-1,1]:
		# Klappfenster mit Griff, Dachrinne, Wartungsklappen mit Vierkantschloss.
		for i in 7: _leiste(-3.84+1.26*i,2.42,s*(b+0.018),0.09,0.03,0.02,ALU)
		_rohr(Vector3(-4.35,2.87,s*(b-0.02)),Vector3(4.2,2.87,s*(b-0.02)),0.014,GUMMI,6)
		for x: float in [-1.5,-0.55,1.1]:
			if s>0 and x>-1.0 and x<0.7: continue
			_fuge(x-0.4,x+0.4,0.42,0.86,s)
			for k in [-1,1]: _kuppelseite(Vector3(x+k*0.33,0.78,s*b),s,0.016)
		for x in [-4.3,4.3]: _leiste(x,2.8,s*(b-0.01),0.07,0.04,0.03,GELB)
		_leiste(-l-0.02,1.5,s*(b-0.12),0.03,0.2,0.05,ROT)
	# Dachlueken, Klimagitter, Antennenfuss.
	for x in [-3.2,2.6]:
		_leiste(x,3.0,0,0.8,0.06,0.7,ALU)
		_leiste(x,3.035,0,0.66,0.03,0.56,Color("cfd3d1"))
	for x in [-1.5,-0.55,0.4]:
		_rohr(Vector3(x,3.14,0),Vector3(x,3.156,0),0.3,TIEF,20)
		for k in 5: _leiste(x,3.163,(k-2)*0.1,0.56,0.012,0.014,ALU)
	_rohr(Vector3(1.6,2.98,0),Vector3(1.5,3.28,0),0.006,GUMMI,5)
	# Motorklappe hinten mit Lamellen und Griff, Rangierkamera, grosse Wischer.
	for k in 8: _leiste(-l-0.012,0.80+k*0.032,0,0.02,0.015,1.3,TIEF)
	_leiste(-l-0.02,1.21,0,0.03,0.03,0.3,ALU)
	_leiste(-l-0.03,2.9,0,0.06,0.05,0.09,TIEF)
	for s in [-1,1]:
		_rohr(Vector3(l+0.03,1.25,s*0.35),Vector3(l-0.01,1.95,s*0.72),0.012,GUMMI,6)
		_rohr(Vector3(l+0.035,1.36,s*0.71),Vector3(l-0.02,2.4,s*0.72),0.009,GUMMI,5)
	# Haltewunschtaster neben den Tueren.
	for x in [-0.76,3.13]:
		_kuppelseite(Vector3(x,1.45,b+0.004),1,0.035)

func _kuppelseite(m: Vector3, s: int, r: float) -> void:
	_rohr(m,m+Vector3(0,0,s*0.01),r,CHROM,10)
	_rohr(m+Vector3(0,0,s*0.01),m+Vector3(0,0,s*0.013),r*0.6,TIEF,8)
