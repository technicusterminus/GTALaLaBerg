extends Node3D
## Werkring. Lokale Bauachsen: +Z schaut auf die Straße, +X nach rechts.
## Jede Baugruppe bündelt Mauern, Profile, Glas und Dächer in einem Netz.

const BLAU := Color("#304950")
const OXID := Color("#874e3d")
const KALK := Color("#c7c2ae")
const GELB := Color("#e3ac43")
const EISEN := Color("#263238")
const ZINK := Color("#677979")
const OBEN := Vector3.UP

# Die vierte Farbkomponente ist die Materialkennung, kein Transparenzwert.
const STOFF := """
shader_type spatial;
varying vec3 ort;
varying vec3 achse;
void vertex(){
	ort = VERTEX;
	achse = NORMAL;
}
void fragment(){
	vec3 farbe = COLOR.rgb;
	float typ = COLOR.a;
	float rau = 0.81;
	vec2 wand = vec2(abs(achse.x)>0.6 ? ort.z : ort.x,ort.y);
	vec2 pixel = fwidth(wand);
	float nah = 1.0-smoothstep(0.055,0.19,max(pixel.x,pixel.y));
	float licht = 0.0;
	if (typ>0.95 && abs(achse.y)<0.2){
		vec2 ziegel = wand*vec2(2.85,7.6);
		ziegel.x += 0.5*mod(floor(ziegel.y),2.0);
		vec2 z = floor(ziegel);
		float brand = fract(52.982*fract(dot(z,vec2(0.06711,0.00584))));
		vec2 rand = min(fract(ziegel),1.0-fract(ziegel));
		float fuge = 1.0-smoothstep(0.016,0.115,min(rand.x*2.7,rand.y));
		farbe *= 1.0+nah*(brand-0.5)*0.32;
		farbe = mix(farbe,vec3(0.60,0.52,0.44),nah*fuge*0.68);
	} else if (typ>0.70 && typ<0.92){
		farbe *= 1.0+0.11*nah*cos(wand.x*34.0);
		rau = 0.53;
	} else if (typ<0.37){
		rau = 0.22;
		if(typ<0.12){
			licht = 0.65;
		} else {
			farbe += vec3(0.13,0.16,0.18)*smoothstep(0.10,0.68,-VIEW.y);
		}
	}
	farbe *= mix(0.67,1.0,smoothstep(0.0,1.1,ort.y));
	if (!OUTPUT_IS_SRGB){ farbe = pow(farbe,vec3(2.2)); }
	ALBEDO = farbe;
	ROUGHNESS = rau;
	EMISSION = farbe*licht;
}
"""
var stoff := ShaderMaterial.new()
var netz := SurfaceTool.new()
var bau := Transform3D.IDENTITY
var zufall := RandomNumberGenerator.new()


func _ready() -> void:
	zufall.seed = 1908
	var shader := Shader.new()
	shader.code = STOFF
	stoff.shader = shader
	netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Die erste Gerade. Rechts das Stammwerk, gegenüber die Spedition.
	_halle(-85,48,-90,32,20,7.9,3,OXID,"RIEDL   /   SERVICE")
	_halle(-84,90,-90,35,23,11,1,KALK,"MOTORWERKE")
	_tor()
	_turm(-72,15)
	_buendel("Motorenhof")
	_halle(-84,-29,-90,52,32,10,0,OXID,"WESTWERK   •   1912")
	_halle(-81,-87,-90,38,26,8.5,2,ZINK,"HALLE   03")
	_kamin(-47,-58,44)
	_kamin(-36,-58,35)
	_buendel("Giesserei")
	_halle(-118,85,90,44,28,8,2,BLAU,"MURR  &  FRACHT")
	_halle(-115,35,90,42,19,12,1,Color("#9a5d46"),"SPEDITION")
	_halle(-121,-23,90,54,30,9,0,Color("#72433a"),"WENDEL   NUTZBAU")
	_halle(-116,-87,90,42,33,7,3,Color("#8d958c"),"WAGENPFLEGE")
	_buendel("Spedition")
	# Nordkurve und Güterufer.
	_halle(-101,-180,0,46,22,12,0,OXID,"KRAFTWERK")
	_kamin(-111,-207,49)
	_halle(-43,-172,0,49,26,7,2,BLAU,"ANNAHME")
	_halle(28,-177,0,68,31,9,0,Color("#99563c"),"WESTWERK   II")
	_silos(82,-196)
	_buendel("Nordkai")
	_halle(-33,-133,180,51,21,6,2,ZINK,"LAGER   05")
	_halle(26,-133,180,46,26,10,1,OXID,"KIESGOLD")
	_halle(79,-74,90,66,21,8.6,0,Color("#955542"),"KABELWERK")
	_silos(55,-7)
	_halle(84,46,90,49,30,8,2,BLAU,"GÜTERUFER")
	_halle(81,93,90,28,19,11,1,KALK,"WERKSFUNK")
	_buendel("Hafen")
	_halle(35,133,0,49,21,8,0,OXID,"RIEDL   /   MONTAGE")
	_halle(-26,132,0,52,31,8,2,BLAU,"AUSGABE")
	_halle(-92,180,180,58,22,9,0,Color("#7f4739"),"PAPIERWERK")
	_halle(-26,174,180,48,20,8.5,1,KALK,"LECHKANTE")
	_halle(40,181,180,62,23,7,2,ZINK,"DRUCKEREI")
	_buendel("Suedtor")


func _buendel(titel: String) -> void:
	var teil := MeshInstance3D.new()
	teil.name = titel
	teil.mesh = netz.commit()
	teil.material_override = stoff
	add_child(teil)
	netz = SurfaceTool.new()
	netz.begin(Mesh.PRIMITIVE_TRIANGLES)


func _wand(a: Vector3,b: Vector3,c: Vector3,d: Vector3,farbe: Color,typ := 0.5) -> void:
	netz.set_normal(bau.basis*((b-a).cross(c-a)).normalized())
	netz.set_color(Color(farbe,typ))
	netz.add_vertex(bau*a)
	netz.add_vertex(bau*c)
	netz.add_vertex(bau*b)
	if c==d:
		return
	netz.add_vertex(bau*a)
	netz.add_vertex(bau*d)
	netz.add_vertex(bau*c)


func _block(p: Vector3, mass: Vector3, farbe: Color, typ := 0.5) -> void:
	var x := Vector3.RIGHT*mass.x*0.5
	var y := OBEN*mass.y*0.5
	var z := Vector3.BACK*mass.z*0.5
	for i: float in [-1.0,1.0]:
		var a := p+z*i
		_wand(a-x*i-y,a+x*i-y,a+x*i+y,a-x*i+y,farbe,typ)
		a = p+x*i
		_wand(a+z*i-y,a-z*i-y,a-z*i+y,a+z*i+y,farbe,typ)
		a = p+y*i
		_wand(a-x+z*i,a+x+z*i,a+x-z*i,a-x-z*i,farbe,typ)


func _tafel(p: Vector3,b: float,h: float,wort: String,grund := BLAU,tinte := KALK) -> void:
	_block(p,Vector3(b,h,0.16),grund)
	var schrift := Label3D.new()
	schrift.text = wort
	schrift.font_size = 92
	schrift.pixel_size = minf(h*0.0074,b/(wort.length()*74.0))
	schrift.modulate = tinte
	schrift.outline_size = 0
	schrift.double_sided = false
	schrift.transform = bau.translated_local(p+Vector3.BACK*0.099)
	add_child(schrift)


func _fenster(x: float,y: float,b: float,h: float) -> void:
	var warm := zufall.randf()<0.18
	var glas := Color("#ffbb68") if warm else Color("#385263").lightened(zufall.randf()*0.13)
	var p := Vector3(x,y,0.055)
	_block(p,Vector3(b+0.19,h+0.22,0.15),EISEN)
	var a := Vector3(b*0.5,0,0)
	var v := OBEN*h*0.5
	p.z = 0.14
	_wand(p-a-v,p+a-v,p+a+v,p-a+v,glas,0.05 if warm else 0.25)
	_block(p+Vector3(0,h*0.19,0.025),Vector3(b,0.074,0.065),EISEN)
	for i: float in [-0.18,0.18]:
		_block(p+Vector3(b*i,0,0.02),Vector3(0.073,h,0.07),EISEN)
	_block(p-v-OBEN*0.105,Vector3(b+0.36,0.15,0.35),KALK)


func _rolltor(x: float,b: float) -> void:
	_block(Vector3(x,2.38,0.09),Vector3(b+0.38,4.76,0.32),EISEN)
	_block(Vector3(x,2.19,0.24),Vector3(b,4.37,0.08),BLAU)
	for i in 12:
		_block(Vector3(x,0.21+i*0.354,0.29),Vector3(b,0.036,0.035),ZINK)
	for i in 4:
		_block(Vector3(x+(i-1.5)*b*0.238,2.52,0.31),Vector3(b*0.205,0.43,0.06),Color("#8fa4a0"),0.25)
	for i: float in [-1.0,1.0]:
		var p := Vector3(x+i*(b*0.5+0.15),0.54,0.66)
		_block(p,Vector3(0.16,1.08,0.16),GELB)
		_block(p+OBEN*0.21,Vector3(0.17,0.19,0.17),EISEN)
	_block(Vector3(x,4.78,0.66),Vector3(b+0.89,0.22,1.55),BLAU)
	_block(Vector3(x,4.64,0.98),Vector3(1.58,0.083,0.18),Color("#ffe6ba"),0.05)


func _halle(x: float,z: float,winkel: float,b: float,t: float,h: float,art: int,farbe: Color,titel: String) -> void:
	bau = Transform3D(Basis(OBEN,deg_to_rad(winkel)),Vector3(x,0,z))
	var mitte := Vector3(0,0,-t/2)
	_block(mitte+OBEN*h/2,Vector3(b,h,t),farbe,0.82 if art==2 else (0.50 if farbe==KALK else 1.0))
	_block(mitte+OBEN*0.39,Vector3(b+0.29,0.78,t+0.29),ZINK)
	_block(mitte+OBEN*h,Vector3(b+0.61,0.34,t+0.61),EISEN)
	var anzahl := roundi(b/(7.3 if art>=2 else 4.3))
	var schritt := b/anzahl
	for i in anzahl:
		var u := (i+0.5)*schritt-b/2
		if art>=2:
			_rolltor(u,schritt*0.71)
		elif art==1:
			_fenster(u,2.4,schritt*0.60,1.98)
			_fenster(u,h-3.54,schritt*0.60,2.34)
		else:
			_fenster(u,h*0.44,schritt*0.73,h*0.49)
	for i in anzahl+1:
		var u := i*schritt-b/2
		_block(Vector3(u,h*0.5,0.073),Vector3(0.39,h,0.37),farbe.darkened(0.18),0.50 if art>=1 else 1.0)
		if i%4==0:
			_block(Vector3(u+0.16,h*0.5,0.32),Vector3(0.11,h,0.12),ZINK)
	_tafel(Vector3(0,h-1.11,0.43),minf(b-2,1.07*titel.length()),1.52,titel,GELB if art==3 else BLAU,EISEN if art==3 else KALK)
	var front := bau
	# Der seitliche Lichteinfall fällt schon vor der Kurve auf.
	for s: float in [-1.0,1.0]:
		bau = front.translated_local(Vector3(s*b/2,0,-t/2)).rotated_local(OBEN,s*PI/2)
		for j in floori(t/4.5):
			_fenster(-t/2+2.6+j*4.5,h*0.55,2.85,2.56)
	bau = front
	if art!=0:
		_block(mitte+Vector3(b*0.21,h+0.63,0),Vector3(4.5,1.15,3.8),ZINK)
		return
	var n := roundi(b/8)
	var breite := b/n
	for i in n:
		var a := Vector3(i*breite-b/2,h+0.16,0)
		var oben := a+Vector3(breite*0.79,3.2,0)
		var k := a+Vector3.RIGHT*breite
		var r := Vector3.FORWARD*t
		_wand(a,oben,oben+r,a+r,BLAU,0.8)
		_wand(oben,k,k+r,oben+r,Color("#819999"),0.25)
		_wand(a,k,oben,oben,farbe,1.0)
		_wand(k+r,a+r,oben+r,oben+r,farbe,1.0)
		_block(oben+r/2,Vector3(0.27,0.16,t+0.52),ZINK)


func _tor() -> void:
	bau = Transform3D(Basis(OBEN,-PI/2),Vector3(-83,0,17))
	for s: float in [-1.0,1.0]:
		_block(Vector3(6*s,3.3,0),Vector3(1.05,6.6,1.05),OXID,1.0)
		_block(Vector3(6*s,6.65,0),Vector3(1.31,0.2,1.31),KALK)
		for j in 17:
			_block(Vector3(s*(6.55+j*0.43),1.2,0),Vector3(0.084,2.4,0.1),BLAU)
		_block(Vector3(10*s,1.98,0),Vector3(7,0.11,0.13),BLAU)
	_tafel(Vector3(0,5.83,0),11.31,1.49,"WESTWERK   •   TOR 1")
	_block(Vector3(0,1.02,0.06),Vector3(10.98,0.15,0.14),KALK)
	for i in 11:
		_block(Vector3(i-5,1.02,0.06),Vector3(0.42,0.168,0.16),Color("#b6422c"))
	bau = bau.translated_local(Vector3(9.4,0,1.79))
	_block(Vector3(0,1.68,-2),Vector3(4.6,3.36,4),KALK)
	_block(Vector3(0,3.36,-2),Vector3(5.43,0.31,4.92),BLAU)
	_fenster(0,1.94,3.72,1.68)
	bau = Transform3D(Basis(OBEN,-0.36),Vector3(-83.4,0,67))
	for s: float in [-1.0,1.0]:
		_block(Vector3(s*1.95,1.93,0),Vector3(0.15,3.86,0.17),BLAU)
	_tafel(Vector3(0,3.07,0.17),5.08,1.47,"WESTWERK",GELB,EISEN)
	_tafel(Vector3(0,1.9,0.17),5.08,0.82,"TOR 1    •    45 m")


func _ring(y: float,h: float,unten: float,oben: float,c: Color,typ := 0.5) -> void:
	var a := OBEN*y
	var b := OBEN*(y+h)
	for i in 24:
		var l := Vector3.BACK.rotated(OBEN,i*TAU/24)
		var r := Vector3.BACK.rotated(OBEN,(i+1)*TAU/24)
		_wand(a+l*unten,a+r*unten,b+r*oben,b+l*oben,c,typ)


func _turm(x: float,z: float) -> void:
	bau = Transform3D(Basis.IDENTITY,Vector3(x,0,z))
	_ring(0,22,4.25,3.55,OXID,1.0)
	_ring(0,1.3,4.45,4.45,ZINK)
	_ring(21,3,3.56,6.45,KALK)
	_ring(24,7,6.43,6.43,OXID,1.0)
	_ring(23.86,0.47,6.73,6.73,BLAU)
	_ring(30.65,0.52,6.89,6.89,KALK)
	_ring(31.17,4.48,7.15,0.39,BLAU)
	_ring(35.63,1.83,0.4,0.01,GELB)
	for i in 16:
		bau = Transform3D(Basis(OBEN,TAU*i/16),Vector3(x,0,z))
		_block(Vector3(0,15,3.83),Vector3(0.87,4,0.22),EISEN)
		_block(Vector3(0,27.46,6.36),Vector3(1.31,3.73,0.31),KALK)
		_block(Vector3(0,27.49,6.54),Vector3(1.05,3.31,0.11),GELB if i%5==1 else EISEN,0.08 if i%5==1 else 0.25)
		_block(Vector3(0,27.28,6.61),Vector3(1.1,0.13,0.1),KALK)


func _kamin(x: float,z: float,h: float) -> void:
	bau = Transform3D(Basis.IDENTITY,Vector3(x,0,z))
	_ring(0,h,2.58,1.34,OXID,1.0)
	for i in 3:
		_ring(h-2-i*3.4,1.52,1.45+i*0.11,1.42+i*0.11,KALK)
	_ring(h-0.18,0.45,1.55,1.55,EISEN)


func _silos(x: float,z: float) -> void:
	for i in 3:
		bau = Transform3D(Basis.IDENTITY,Vector3(x+(i-1)*11,0,z))
		_ring(0,23,5,5,KALK)
		_ring(17,2,5.07,5.07,BLAU)
		_ring(20,0.66,5.07,5.07,GELB)
		_ring(23,2,5,0.46,ZINK)
		_block(Vector3(0,25.17,0),Vector3(11.02,0.76,1.74),BLAU)
