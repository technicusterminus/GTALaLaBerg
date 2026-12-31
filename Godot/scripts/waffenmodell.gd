extends RefCounted
## Eigene Silhouetten. Alle Konturen beziehen sich auf die Griffmitte.
## Die Werkstoffe teilen sich zwei Flächen, auch bei vielen kleinen Beschlägen.
const STAHL := Color("63717d")
const BLAU := Color("394552")
const KANTE := Color("9ea9ad")
const FUGE := Color("20232b")
const GUMMI := Color("313539")
const NUSS := Color("924e2c")
const SAND := Color("a48964")
const SALBEI := Color("71755a")
const LINSEN := Color("308698")
const ENDE := [Vector2(20,7.7), Vector2(42,8.5), Vector2(65,8.2), Vector2(51,12),
	Vector2(89,9), Vector2(64,8.7), Vector2(30,8.4), Vector2(22,7.7)]
const KURZ := [0,6,7]
static var _bestand := {}
static var _korn: Texture2D
var _metall := SurfaceTool.new()
var _matt := SurfaceTool.new()


static func muendung(art: int) -> Vector3:
	var p: Vector2 = ENDE[art]
	return Vector3(0,p.y,-p.x)*.01


static func netz(art: int) -> ArrayMesh:
	if not _bestand.has(art):
		var bau = new()
		_bestand[art] = bau._erstelle(art)
	return _bestand[art]


func _erstelle(art: int) -> ArrayMesh:
	_metall.begin(Mesh.PRIMITIVE_TRIANGLES)
	_matt.begin(Mesh.PRIMITIVE_TRIANGLES)
	_griff(art)
	var ende: Vector2 = ENDE[art]
	match art:
		0,7: _pistole(ende,art==7)
		6: _revolver(ende)
		3: _werfer(ende)
		_: _gewehr(ende,art)
	var modell := ArrayMesh.new()
	if _korn==null:
		# Dasselbe feine Korn auf allen Teilen, ohne Texturwechsel im Modell.
		var rau := FastNoiseLite.new()
		rau.noise_type = FastNoiseLite.TYPE_SIMPLEX
		rau.frequency = .32
		rau.fractal_octaves = 2
		var bild := rau.get_seamless_image(128,128)
		var daten := bild.get_data()
		for i in daten.size():
			daten[i] = 217+int(daten[i]*.149)
		bild = Image.create_from_data(128,128,false,Image.FORMAT_L8,daten)
		bild.generate_mipmaps()
		_korn = ImageTexture.create_from_image(bild)
	for st: SurfaceTool in [_metall,_matt]:
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.albedo_texture = _korn
		mat.metallic = .58 if st==_metall else .04
		mat.roughness = .33 if st==_metall else .73
		st.set_material(mat)
		st.index()
		st.commit(modell)
	return modell


func _punkt(st: SurfaceTool, p: Vector3, n: Vector3) -> void:
	st.set_normal(n)
	var uv := Vector2(p.z,p.y)
	if absf(n.y)>.7: uv.y = p.x
	elif absf(n.z)>.7: uv.x = p.x
	st.set_uv(uv*.08)
	st.add_vertex(p*.01)


# Umlaufende Querschnitte mit angeschrägten Kanten, im Uhrzeigersinn gezeichnet.
func _band(st: SurfaceTool, a: PackedVector3Array, b: PackedVector3Array, rund := false) -> void:
	for i in a.size():
		var j := (i+1)%a.size()
		var n := (b[i]-a[i]).cross(a[j]-a[i]).normalized()
		var links := n
		var rechts := n
		if rund:
			links = (b[i]-a[i]).cross(a[j]-a[i-1]).normalized()
			rechts = (b[j]-a[j]).cross(a[(j+1)%a.size()]-a[i]).normalized()
		_punkt(st,a[i],links)
		_punkt(st,a[j],rechts)
		_punkt(st,b[i],links)
		_punkt(st,b[i],links)
		_punkt(st,a[j],rechts)
		_punkt(st,b[j],rechts)


func _deckel(st: SurfaceTool, a: PackedVector3Array, vorn: bool) -> void:
	for i in range(1,a.size()-1):
		var b := a[i if vorn else i+1]
		var c := a[i+1 if vorn else i]
		var n := (c-a[0]).cross(b-a[0]).normalized()
		_punkt(st,a[0],n)
		_punkt(st,b,n)
		_punkt(st,c,n)


func _form(st: SurfaceTool, farbe: Color, von: float, bis: float, y: float, breite: float,
		hoehe: float, fase := .35, neigung := 0.0, x := 0.0) -> void:
	var w := breite*.5
	var h := hoehe*.5
	var f := minf(fase,minf(w,h)*.8)
	var rot := Basis(Vector3.RIGHT,neigung)
	var mitte := Vector3(x,y,-(von+bis)*.5)
	var a := PackedVector3Array()
	var b := PackedVector3Array()
	for p: Vector2 in [Vector2(w,f-h),Vector2(w,h-f),Vector2(w-f,h),Vector2(f-w,h),
			Vector2(-w,h-f),Vector2(-w,f-h),Vector2(f-w,-h),Vector2(w-f,-h)]:
		a.append(mitte+rot*Vector3(p.x,p.y,(bis-von)*.5))
		b.append(mitte+rot*Vector3(p.x,p.y,(von-bis)*.5))
	st.set_color(farbe)
	_band(st,a,b)
	_deckel(st,a,false)
	_deckel(st,b,true)


func _ring(vor: float, y: float, radius: float) -> PackedVector3Array:
	var a := PackedVector3Array()
	for i in 20:
		var winkel := TAU*i/20.0
		a.append(Vector3(cos(winkel)*radius,y+sin(winkel)*radius,-vor))
	return a


func _rund(farbe: Color, von: float, bis: float, y: float, r: float, ende := 0.0, offen := false) -> void:
	var radius := r if ende==0.0 else ende
	var a := _ring(von,y,r)
	var b := _ring(bis,y,radius)
	_metall.set_color(farbe)
	_band(_metall,a,b,true)
	_deckel(_metall,a,false)
	if offen:
		var innen := _ring(bis,y,radius*.61)
		_metall.set_color(KANTE)
		_band(_metall,b,innen)
		var tief := _ring(bis-minf(1.6,(bis-von)*.9),y,radius*.58)
		_matt.set_color(Color("0c1015"))
		_band(_matt,innen,tief,true)
		_deckel(_matt,tief,true)
	else:
		_deckel(_metall,b,true)


func _griff(art: int) -> void:
	var farbe := NUSS if art in [2,6] else GUMMI
	var winkel := -.28 if art==6 else -.19
	_form(_matt,farbe,-3.3,3.3,0,4.1,12.6,1.1,winkel)
	_form(_matt,FUGE,-4.75,2.4,-6.15,4.4,1.1,.38,winkel)
	for i in 8:
		var y := 1.65-i*.91
		_form(_matt,farbe.lightened(.11),-2.45-y*winkel,1.7-y*winkel,y,4.28,.25,.1,winkel)
	# Freier Durchbruch unter dem Gehäuse, mit gebogenem Abzug.
	_form(_metall,BLAU,2.65,8,0.2,1.7,.58,.21)
	_form(_metall,BLAU,7.5,8.2,2.6,1.7,5,.22,-.15)
	_form(_metall,KANTE,4.55,5.25,3.7,.95,2.6,.24,.28)
	_form(_metall,STAHL,4.45,5.04,2,.95,1.45,.2,-.37)


func _visier(von: float, bis: float, y: float) -> void:
	for x: float in [-1.12,1.12]:
		_form(_metall,BLAU,von,von+1.6,y+.37,.8,1.0,.13,0,x)
		_form(_matt,Color("dcd3ab"),von-.05,von+.1,y+.52,.35,.34,.1,0,x)
	_form(_metall,FUGE,bis-1.6,bis,y+.32,.73,1.0,.17)
	_form(_matt,Color("f89a49"),bis-1.7,bis-1.54,y+.54,.4,.4,.12)


func _stift(vor: float, y: float, x: float) -> void:
	for seite: float in [-1,1]:
		_form(_metall,FUGE,vor-.43,vor+.43,y,.22,.85,.23,0,seite*x)
		_form(_metall,KANTE,vor-.28,vor+.28,y,.17,.56,.12,0,seite*(x+.09))
		_form(_metall,BLAU,vor-.19,vor+.19,y,.08,.12,.02,.4,seite*(x+.18))


func _pistole(p: Vector2, schnell: bool) -> void:
	var deck := BLAU if schnell else STAHL
	_form(_matt,SAND if schnell else GUMMI,-3.5,p.x-2,5.45,4.45,2.36,.62)
	_form(_metall,deck,-3.9,p.x-.7,p.y,4.02,3.66,.72)
	_form(_metall,KANTE,-3.35,p.x-1,p.y-1.18,4.08,.16,.05)
	_form(_metall,FUGE,4.7,10.2,8.55,3.99,2.1,.36)
	_form(_metall,KANTE,5.15,9.98,8.6,4.03,1.72,.35)
	for i in 7:
		var z := -3.32+i*.72
		_form(_metall,BLAU if not schnell else STAHL,z,z+.26,7.94,4.11,2.12,.11,-.26)
	_rund(BLAU,p.x-1,p.x,p.y,1.24,1.08,true)
	_visier(-3.45,p.x-1.45,9.5)
	_stift(3.6,5.22,2.18)
	_form(_metall,STAHL,-1,2.4,5.33,4.76,.72,.28)
	for z: float in [10.5,11.6,12.7]:
		_form(_matt,FUGE,z,z+.43,4.38,4.42,.51,.12,.21)
	if schnell:
		_form(_metall,STAHL,-4.99,1.35,-8.22,3.65,4.5,.51,-.19)
		_form(_matt,GUMMI,-5.7,1.3,-10.51,4.4,1.55,.46,-.19)
		for i in 4:
			_form(_metall,FUGE,12+i*1.72,13+i*1.72,8.8,4.06,.78,.2)


func _revolver(p: Vector2) -> void:
	_form(_metall,STAHL,-3.2,11.4,6.83,4.23,5.34,.73)
	_form(_metall,KANTE,0,11.7,10.35,3.55,1.55,.42)
	_form(_metall,BLAU,-4.4,-2,9.18,1.3,4,.28,.53)
	_rund(KANTE,1.3,10.3,7.57,3.22)
	for i in 6:
		var a := i*TAU/6.0
		_form(_metall,STAHL,3.45,10.36,7.57+sin(a)*2.89,.88,1.15,.42,0,cos(a)*2.89)
	_rund(STAHL,10.1,p.x,p.y,1.64,1.44,true)
	_form(_metall,KANTE,10,p.x-.25,9.88,1.75,1.07,.23)
	_form(_metall,BLAU,10,p.x-2,6.53,2.2,1.98,.65)
	_visier(-.8,p.x-.6,10.88)


func _werfer(p: Vector2) -> void:
	_form(_metall,BLAU,-3,28,5.2,5.1,3.25,.84)
	_rund(SALBEI,-29,49,p.y,6.35)
	_rund(BLAU,-36,-27,p.y,9.7,6.65)
	_rund(STAHL,47,p.x,p.y,7.26,7.04,true)
	for z: float in [-28,-12,-8,11,32,37,42]:
		_rund(BLAU,z,z+1.2,p.y,6.76)
	_form(_matt,SAND,13,31,3.52,6.1,5,1.62)
	_form(_metall,BLAU,2,7,20.0,2.1,5.89,.35)
	_rund(STAHL,-3,12,23,2.2)
	_rund(LINSEN,-3.25,-3,23,1.73)


func _gewehr(p: Vector2, art: int) -> void:
	var mp := art==1
	var holz := art==2
	var fern := art==4
	var schaft := NUSS if holz else (SALBEI if fern else (GUMMI if mp else SAND))
	var hinten := -18.0 if mp else -27.0
	var ende := 31.0 if mp else (47.0 if holz else 43.0)
	_form(_metall,BLAU,hinten,-1.7,7.48,4.29,4.22,1.4)
	_form(_matt,schaft,hinten,hinten+13.8,7.23,5.57,5.74,1.53)
	_form(_matt,GUMMI,hinten-1.9,hinten+.3,4.4,5.74,11.94,1.35,-.11)
	_form(_matt,schaft,hinten+.3,hinten+3.15,3.34,5.3,8.52,1.24,-.15)
	_form(_matt,schaft,hinten+.9,hinten+13.4,2.82,3.63,2.47,.74,-.45)
	_form(_matt,schaft.darkened(.21),hinten+2.55,hinten+11.89,6.85,5.64,1.94,.55)
	_stift(hinten+3.8,6.86,2.8)
	_form(_metall,FUGE,-4.75,-3.3,7.67,5.69,6.33,1.3)
	_form(_metall,BLAU,-4.4,19.5,7.62,5.54,7.7,1.53)
	_form(_metall,STAHL,-4.1,19.85,9.52,5.61,4.03,.96)
	_form(_metall,FUGE,5,14,9.59,5.75,1.84,.64)
	_form(_metall,KANTE,5.35,9.32,9.6,5.92,1.32,.37)
	_stift(-1.85,6.58,2.76)
	_stift(15.34,6.58,2.76)
	_form(_metall,STAHL,.49,4.7,6.33,5.94,.93,.35,-.24)
	_rund(STAHL,16,p.x-2,p.y,1.65,1.2)
	_rund(BLAU,p.x-5,p.x,p.y,1.85,1.81,true)
	if holz:
		_rund(BLAU,16,p.x-7,5.06,1.64)
	else:
		var h := 10.0 if fern else 16.0
		_form(_metall,STAHL,9.8,17.4,5-h*.5,4.44,h,.75,-.13)
		for i in 3:
			_form(_metall,BLAU,10.4+2*i,11.2+2*i,4.85-h*.5,4.58,h-2,.35,-.13)
		_form(_matt,GUMMI,8.58,16.54,5-h,4.68,1.75,.39,-.13)
	_form(_matt,schaft,17.5,ende,6.85,6.23,7.42,1.57)
	_form(_metall,BLAU,ende-.6,ende+.46,6.85,6.28,7.5,1.55)
	_form(_metall,BLAU,17.32,18.42,6.85,6.29,7.5,1.55)
	for i in range(19,int(ende)-1,2):
		_form(_matt,schaft.darkened(.18),i,i+.54,5.49,6.38,4.51,1.18)
		if not holz: _form(_matt,FUGE,i,i+1.5,8.52,6.26,1.06,.31)
	if fern:
		for z: float in [1,15]:
			_form(_metall,BLAU,z,z+2,13,3.21,4.67,.68)
			_rund(STAHL,z,z+2,16.34,3.52)
		_rund(BLAU,-8,18,16.34,2.82)
		_rund(BLAU,18,25,16.34,2.82,4.38)
		_rund(STAHL,25,29.3,16.34,4.38)
		_rund(LINSEN,29.3,29.44,16.34,3.82)
		_rund(STAHL,-12,-6.2,16.34,3.6)
		_rund(LINSEN,-12.1,-12,16.34,2.95)
		_form(_metall,BLAU,7.5,11,19.34,3.59,3.66,1.1)
	else:
		_visier(-2,p.x-5.3,11.41)
		_form(_metall,BLAU,p.x-7.33,p.x-5.2,10.41,1.44,2.92,.34)
	if not holz:
		for i in range(-2,17,2):
			_form(_metall,BLAU,i,i+1.39,11.71,3.77,.77,.24)
