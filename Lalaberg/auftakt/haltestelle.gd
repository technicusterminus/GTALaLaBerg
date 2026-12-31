extends Node3D
## Frühfahrt am Kosthaus. Der Bordstein liegt auf y=0, die Fahrbahn 14 cm tiefer.
## Die Kulisse bleibt ortsfest. Türen, Räder und Fritzi sind Kinder des Wagens.

const GELB := Color("f6ae33")
const LACK := Color("138789")
const PETROL := Color("10535d")
const RAHMEN := Color("203440")
const GUMMI := Color("172028")
const CHROM := Color("c2d4d0")
const CREME := Color("fff0ca")
const GLAS := Color(Color("88cbd5"), 0.16)
const WEISS := Color("fff8e9")
const HERBST := Color("d95935")
const ASPHALT := Color("737578")
const ZIEGEL := Color("a74e39")
const LAUB := Color("648946")
const HOLZ := Color("915936")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const ACHSEN := [-0.77, 4.10]
const RADIUS := 0.5
const EINSTIEG := -2.40

var bus: Node3D
var anzeigen: Array[Label3D]=[]
var _raeder: Array[Node3D] = []
var _fluegel: Array[Node3D] = []
var _kopf: Node3D
var _bewegung: Tween
var _zufall := RandomNumberGenerator.new()
var _netz := SurfaceTool.new()
var _scheiben := SurfaceTool.new()
var _glasstoff := StandardMaterial3D.new()
var _matt := StandardMaterial3D.new()
var _glanz := StandardMaterial3D.new()


func baue() -> void:
	_zufall.seed = 618
	for stoff: StandardMaterial3D in [_glasstoff, _matt, _glanz]:
		stoff.vertex_color_use_as_albedo = true
		stoff.vertex_color_is_srgb = true
	_matt.roughness = 0.88
	_glanz.roughness = 0.32
	_glanz.metallic = 0.13
	_glasstoff.roughness = 0.14
	_glasstoff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glasstoff.cull_mode = BaseMaterial3D.CULL_DISABLED
	_netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	_scheiben.begin(Mesh.PRIMITIVE_TRIANGLES)
	bus = Node3D.new()
	bus.name = "Frühfahrt"
	add_child(bus)
	_karosserie()
	_innenraum()
	_buendeln(bus, "Überlandbus", _glanz, true)
	_fritzi()
	_fahrwerk()
	_einstieg()
	_strasse()
	_buendeln(self, "Haltestellenbucht", _matt)
	_gegenueber()
	_buendeln(self, "Kosthäuser", _matt)
	_gruen()
	_buendeln(self, "Vorgärten", _matt)


func tuer(offen: bool) -> void:
	if _bewegung and _bewegung.is_valid():
		_bewegung.kill()
	_bewegung = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for i in 2:
		var winkel := (1 - 2 * i) * 1.49 if offen else 0.0
		_bewegung.tween_property(_fluegel[i], "rotation:y", winkel, 0.56)
	_bewegung.tween_property(_kopf, "rotation:y", -0.22 if offen else -1.42, 0.48)


func rollen(meter: float) -> void:
	for rad in _raeder:
		rad.rotate_z(meter / RADIUS)


# Pro Baugruppe ein undurchsichtiges Netz und nur bei Bedarf Glas.
func _buendeln(ort: Node3D, titel: String, stoff: Material, verglast := false) -> void:
	var teil := MeshInstance3D.new()
	teil.name = titel
	teil.mesh = _netz.commit()
	teil.material_override = stoff
	ort.add_child(teil)
	_netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	if verglast:
		var glas := MeshInstance3D.new()
		glas.name = "Fensterglas"
		glas.mesh = _scheiben.commit()
		glas.material_override = _glasstoff
		glas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ort.add_child(glas)
		_scheiben.begin(Mesh.PRIMITIVE_TRIANGLES)


func _wand(a: Vector3, b: Vector3, c: Vector3, d: Vector3, farbe: Color) -> void:
	var st := _netz if farbe.a == 1.0 else _scheiben
	st.set_color(farbe)
	st.set_normal((b-a).cross(c-a).normalized())
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)
	if c != d and d != a:
		st.add_vertex(a)
		st.add_vertex(d)
		st.add_vertex(c)


func _block(p: Vector3, mass: Vector3, farbe: Color, basis := Basis.IDENTITY) -> void:
	var h := mass * 0.5
	for i in 3:
		var u: Vector3 = basis[(i+1)%3] * h[(i+1)%3]
		var v: Vector3 = basis[(i+2)%3] * h[(i+2)%3]
		for s: float in [-1, 1]:
			var m: Vector3 = p + basis[i] * h[i] * s
			_wand(m-u*s-v, m+u*s-v, m+u*s+v, m-u*s+v, farbe)


func _stab(a: Vector3, b: Vector3, d: float, farbe: Color, tiefe := 0.0) -> void:
	var achse := (b-a).normalized()
	var lot := (Z if absf(achse.z)<0.95 else Y).cross(achse).normalized()
	_block((a+b)*0.5, Vector3(a.distance_to(b),d,tiefe if tiefe>0 else d), farbe, Basis(achse,lot,achse.cross(lot)))


func _rohr(a: Vector3, b: Vector3, r: float, farbe: Color, n := 12, ende := -1.0) -> void:
	var achse := (b-a).normalized()
	var u := (Y if absf(achse.y)<0.95 else X).cross(achse).normalized()
	var v := achse.cross(u)
	var h := r if ende<0 else ende
	var k := u
	for i in n:
		var l := u*cos(TAU*(i+1)/n) + v*sin(TAU*(i+1)/n)
		_wand(a+k*r, a+l*r, b+l*h, b+k*h, farbe)
		_wand(a, a+l*r, a+k*r, a+k*r, farbe)
		_wand(b, b+k*h, b+l*h, b+l*h, farbe)
		k = l


func _oval(p: Vector3, r: Vector3, farbe: Color, n := 10, basis := Basis.IDENTITY) -> void:
	# Breitengrade, mit nur einem Dreieck pro Segment an den Polen.
	var ringe := n >> 1
	var alt: Array[Vector3] = []
	for j in ringe+1:
		var breitengrad := PI*j/ringe - PI/2
		var neu: Array[Vector3] = []
		for i in n:
			var u := X*cos(TAU*i/n) - Z*sin(TAU*i/n)
			neu.append(p + basis*(r*(u*cos(breitengrad) + Y*sin(breitengrad))))
		if j>0:
			for i in n:
				var k := (i+1)%n
				if j==1:
					_wand(alt[i],neu[k],neu[i],neu[i],farbe)
				elif j==ringe:
					_wand(alt[i],alt[k],neu[k],neu[k],farbe)
				else:
					_wand(alt[i],alt[k],neu[k],neu[i],farbe)
		alt = neu


func _schrift(ort: Node3D, inhalt: String, p: Vector3, groesse: float, farbe: Color, winkel := 0.0) -> void:
	var schild := Label3D.new()
	if ort==bus and inhalt.begins_with("06:18"): anzeigen.append(schild)
	schild.text = inhalt
	schild.position = p
	schild.rotation.y = winkel
	schild.modulate = farbe
	schild.font_size = 100
	schild.pixel_size = groesse/100.0
	schild.outline_size = 0
	schild.double_sided = false
	schild.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	ort.add_child(schild)

func zielwechsel(zurueck: bool) -> void:
	for schild in anzeigen:
		schild.text="26   MOOSRAIN" if zurueck else "06:18  Eisenried"


# Eingefasste Scheibe mit abgerundeten Ecken. Außenmaß rechteckig, innen
# konzentrische Ringe für Lack, Dichtgummi und den zurückgesetzten Glasrand.
func _fenster(p: Vector3, b: float, h: float, lack: Color, basis := Basis.IDENTITY) -> void:
	var u := basis.x
	var v := basis.y
	var n := basis.z
	var r := minf(0.16,b*0.28)
	var rahmen := minf(0.08,b*0.12)
	var rand: Array[Vector3] = []
	var aussen: Array[Vector3] = []
	var innen: Array[Vector3] = []
	for i in 4:
		var ecke := u*(b/2)*(1 if i==0 or i==3 else -1) + v*(h/2)*(1 if i<2 else -1)
		var m := ecke - r*(u*(1 if i==0 or i==3 else -1) + v*(1 if i<2 else -1))
		for j in 5:
			var w := PI*(i+j/4.0)/2
			var d := u*cos(w) + v*sin(w)
			rand.append(p+ecke)
			aussen.append(p+m+d*(r-rahmen*0.57)+n*0.008)
			innen.append(p+m+d*(r-rahmen)-n*0.009)
	for i in rand.size():
		var k := (i+1)%rand.size()
		if rand[i]==rand[k]:
			_wand(rand[i],aussen[k],aussen[i],aussen[i],lack)
		else:
			_wand(rand[i],rand[k],aussen[k],aussen[i],lack)
		_wand(aussen[i],aussen[k],innen[k],innen[i],GUMMI)
		_wand(p-n*0.009,innen[i],innen[k],innen[k],GLAS)
		_wand(rand[i]-n*0.045,innen[i],innen[k],rand[k]-n*0.045,RAHMEN)


func _karosserie() -> void:
	# Viertelkreisförmige Eckpfosten verbinden die Stirnseiten mit den
	# Seitenwänden. Die Dachkante zieht sich über der Regenrinne ein.
	var alt: Array[Vector3] = []
	for profil: Vector3 in [Vector3(2.54,0.28,0), Vector3(2.59,0.31,0), Vector3(2.79,0.30,0),
			Vector3(2.81,0.33,0), Vector3(2.84,0.33,0), Vector3(2.89,0.29,0),
			Vector3(2.96,0.20,0), Vector3(3.00,0.08,0)]:
		var neu: Array[Vector3] = []
		for i in 4:
			var mitte := Vector3(6.15 if i==0 or i==3 else -3.56, profil.x, -1.33 if i<2 else -3.27)
			for k in 6:
				var w := PI*(i+k/5.0)/2
				neu.append(mitte + (X*cos(w)+Z*sin(w))*profil.y)
		if not alt.is_empty():
			var farbe := CREME if profil.x>2.84 else (CHROM if profil.x>2.8 else GELB)
			for j in neu.size():
				var k := (j+1)%neu.size()
				_wand(alt[j],neu[j],neu[k],alt[k],farbe)
		alt = neu
	for i in alt.size():
		var k := (i+1)%alt.size()
		_wand(Vector3(1.295,3,-2.3),alt[k],alt[i],alt[i],CREME)
		_wand(Vector3(1.295,2.54,-2.3),alt[i]-Y*0.46,alt[k]-Y*0.46,alt[k]-Y*0.46,CREME)
	for x: float in [-0.12,3.54]:
		_block(Vector3(x,3.03,-2.3),Vector3(1.10,0.06,1.10),CHROM)
		_block(Vector3(x,3.074,-2.3),Vector3(0.94,0.045,0.96),CREME)
	for s: float in [-1,1]:
		var z := -2.30+1.25*s
		var basis := Basis(X*s,Y,Z*s)
		# Auf der Fahrerseite reicht die Fensterreihe bis zum Cockpit.
		if s<0:
			_blech(-3.56,-1.7,s)
			_fenster(Vector3(-2.63,1.94,z),1.86,1.20,CREME,basis)
		else:
			_blech(-3.56,-3.1,s)
			_fenster(Vector3(-3.33,1.94,z),0.46,1.20,CREME)
		for j in 5:
			var m := Vector3(-0.915+j*1.57,1.94,z)
			_fenster(m,1.57,1.20,CREME,basis)
			_block(m+Y*0.30,Vector3(1.43,0.035,0.037),RAHMEN)
			_block(m+Y*0.318+Z*0.014*s,Vector3(1.43,0.013,0.028),CHROM)
			_block(m+Y*0.41,Vector3(0.025,0.19,0.04),RAHMEN)
			_block(m-X*0.74,Vector3(0.095,1.20,0.102),CREME)
			var a := m+Z*0.005*s
			_wand(a-X*0.6-Y*0.49,a-X*0.44-Y*0.49,a+X*0.05+Y*0.51,a-X*0.11+Y*0.51,Color(Color("d4f7ff"),0.087))
		_blech(-1.70,-1.39,s)
		_blech(-0.15,3.48,s)
		_blech(4.72,6.15,s)
		for achse: float in ACHSEN:
			_radkasten(achse,s)
		# Wartungsklappen und Lüftungslamellen am Heck.
		for x: float in [0.16,1.62,3.08,5.02]:
			_block(Vector3(x,0.499,z+0.006*s),Vector3(0.014,0.625,0.014),PETROL)
			_block(Vector3(x+0.13,0.69,z+0.013*s),Vector3(0.132,0.036,0.022),CHROM)
		for i in 7:
			_block(Vector3(5.58,0.324+0.061*i,z+0.015*s),Vector3(0.62,0.027,0.037),PETROL)
		for x: float in [-1.52,0.33,3.23,5.93]:
			_block(Vector3(x,0.27,z+0.02*s),Vector3(0.12,0.063,0.028),GELB)
		_stirnseite(s)
	# Die seitliche Zielanzeige sitzt hinter der Tür unter der Regenrinne.
	_block(Vector3(-0.33,2.67,-1.004),Vector3(2.60,0.268,0.045),CHROM)
	_block(Vector3(-0.33,2.67,-0.976),Vector3(2.53,0.244,0.03),GUMMI)
	_schrift(bus,"06:18   EISENRIED",Vector3(-0.33,2.67,-0.951),0.225,Color("ffdb83"))
	_schrift(bus,"L A L A B E R G",Vector3(1.84,1.116,-1.029),0.22,PETROL)
	_rohr(Vector3(0.73,1.12,-1.046),Vector3(0.73,1.12,-1.019),0.161,PETROL,32)
	_wand(Vector3(0.594,1.056,-1.014),Vector3(0.782,1.056,-1.014),Vector3(0.70,1.214,-1.014),Vector3(0.70,1.214,-1.014),CREME)
	_wand(Vector3(0.714,1.056,-1.011),Vector3(0.864,1.056,-1.011),Vector3(0.786,1.169,-1.011),Vector3(0.786,1.169,-1.011),GELB)
	_schrift(bus,"W E R K B U S",Vector3(1.61,0.526,-1.019),0.212,CREME)
	_schrift(bus,"26",Vector3(-1.536,1.108,-1.021),0.145,PETROL)
	# Spiegelarm und der etwas schiefe Spiegel mit warmem Küchenfenster.
	_stab(Vector3(-3.61,2.53,-1.14),Vector3(-3.92,2.62,-0.78),0.049,RAHMEN)
	_stab(Vector3(-3.92,2.62,-0.78),Vector3(-3.91,2.34,-0.78),0.04,RAHMEN)
	var spiegel := Basis(Y,0.49)*Basis(Z,0.13)
	var mitte := Vector3(-3.92,2.19,-0.78)
	_block(mitte,Vector3(0.26,0.395,0.09),RAHMEN,spiegel)
	_block(mitte+spiegel.z*0.047,Vector3(0.222,0.354,0.015),Color("8da5ac"),spiegel)
	_block(mitte+spiegel.z*0.058,Vector3(0.14,0.20,0.012),Color("ffd890"),spiegel)
	_block(mitte+spiegel.z*0.07,Vector3(0.012,0.20,0.009),HOLZ,spiegel)
	_block(mitte+spiegel.z*0.07+Y*0.031,Vector3(0.14,0.014,0.009),HOLZ,spiegel)


func _blech(links: float, rechts: float, s: float) -> void:
	var p := Vector3((links+rechts)/2,0,-2.3+s*1.208)
	var b := rechts-links
	_block(p+Y*0.755,Vector3(b,1.17,0.084),LACK)
	_block(p+Y*0.206,Vector3(b,0.094,0.112),PETROL)
	_block(p+Y*0.294,Vector3(b,0.019,0.117),CHROM)
	_gurt(links,rechts,s)


func _gurt(links: float, rechts: float, s: float) -> void:
	var p := Vector3((links+rechts)/2,0,-2.3+s*1.211)
	var b := rechts-links
	_block(p+Y*1.115,Vector3(b,0.45,0.098),GELB)
	_block(p+Y*0.88,Vector3(b,0.055,0.129),CREME)
	_block(p+Y*0.814,Vector3(b,0.025,0.129),CHROM)
	_block(p+Y*1.34,Vector3(b,0.041,0.137),CHROM)


func _radkasten(x: float, s: float) -> void:
	var m := Vector3(x,0.36,-2.3+s*1.25)
	var n := Z*s
	# Der Zierstreifen steigt über der Achse mit der Radaussparung an.
	for i in 24:
		var u := X*s*cos(PI*i/24) + Y*sin(PI*i/24)
		var v := X*s*cos(PI*(i+1)/24) + Y*sin(PI*(i+1)/24)
		var a := m+u*0.62
		var b := m+v*0.62
		var c := Vector3(a.x,0.8015+0.21*u.y*u.y*u.y*u.y,a.z)
		var d := Vector3(b.x,0.8015+0.21*v.y*v.y*v.y*v.y,b.z)
		_wand(b,a,c,d,LACK)
		_wand(d,c,c+Y*0.025,d+Y*0.025,CHROM)
		_wand(d+Y*0.025,c+Y*0.025,c+Y*0.051,d+Y*0.051,LACK)
		_wand(d+Y*0.051,c+Y*0.051,c+Y*0.106,d+Y*0.106,CREME)
		_wand(d+Y*0.106,c+Y*0.106,Vector3(a.x,1.34,a.z),Vector3(b.x,1.34,b.z),GELB)
		_wand(m+u*0.576+n*0.025,m+u*0.62,m+v*0.62,m+v*0.576+n*0.025,PETROL)
		_wand(m+u*0.576+n*0.025,m+v*0.576+n*0.025,m+v*0.576-n*0.17,m+u*0.576-n*0.17,GUMMI)
	for k: float in [-1,1]:
		_block(m+X*k*0.598-Y*0.09,Vector3(0.044,0.18,0.05),PETROL)
	_block(m+Y*0.98,Vector3(1.24,0.041,0.057),CHROM)


func _stirnseite(s: float) -> void:
	var m := Vector3(-3.84 if s<0 else 6.43,0,-2.3)
	var basis := Basis(-Z*s,Y,X*s)
	_fenster(m+Y*1.94,1.94,1.20,CREME,basis)
	_block(m+Y*1.94,Vector3(0.062,1.20,0.05),CREME)
	if s<0:
		_block(m+Y*2.664-X*0.04,Vector3(0.06,0.263,1.85),GUMMI)
		_schrift(bus,"06:18  Eisenried",m+Y*2.664-X*0.079,0.201,CREME,-PI/2)
		for k: float in [-0.46,0.46]:
			var p := m-X*0.027+Z*k
			_stab(p+Y*1.38+Z*0.13,p+Y*1.66-Z*0.24,0.022,GUMMI)
			_stab(p+Y*1.44+Z*0.26,p+Y*1.73-Z*0.38,0.027,GUMMI)
		for i in 5:
			_block(m+Y*(0.422+i*0.068)-X*0.018,Vector3(0.046,0.034,0.77),CHROM)
	else:
		_block(m+Y*2.663+X*0.042,Vector3(0.06,0.286,1.91),GUMMI)
		_schrift(bus,"06:18  Eisenried",m+Y*2.663+X*0.084,0.197,CREME,PI/2)
		_schrift(bus,"L A L A B E R G",m+Y*1.117+X*0.059,0.162,PETROL,PI/2)
		_block(m+Y*0.62+X*0.055,Vector3(0.045,0.164,0.83),CREME)
		_schrift(bus,"LA  •  WB  26",m+Y*0.62+X*0.081,0.123,RAHMEN,PI/2)
	_block(m-X*0.034*s+Y*0.532,Vector3(0.068,0.724,1.94),LACK)
	_block(m-X*0.026*s+Y*1.11,Vector3(0.082,0.46,1.94),GELB)
	_block(m+Y*0.88,Vector3(0.06,0.055,1.94),CREME)
	_block(m+Y*0.29,Vector3(0.165,0.183,2.26),GUMMI)
	_block(m+Y*0.337,Vector3(0.18,0.046,2.31),CHROM)
	for k: float in [-1,1]:
		var a := m+Z*k*0.754+Y*0.61
		_rohr(a,a+X*s*0.06,0.145,CHROM,24)
		_rohr(a+X*s*0.062,a+X*s*0.09,0.116,CREME if s<0 else HERBST,24)
		_rohr(a+Y*0.41,a+Y*0.41+X*s*0.047,0.064,HERBST,16)
		var ecke := m+Z*k*0.97-X*s*0.28
		for i in 6:
			var u := X*s*cos(i*PI/12)+Z*k*sin(i*PI/12)
			var v := X*s*cos((i+1)*PI/12)+Z*k*sin((i+1)*PI/12)
			if k*s<0:
				var t := u
				u=v
				v=t
			var unten := ecke+Y*0.17
			for h: float in [0.86,0.907,1.34,2.54]:
				var oben := ecke+Y*h
				var farbe := LACK if h<0.90 else (GELB if h==1.34 else CREME)
				_wand(unten+u*0.28,oben+u*0.28,oben+v*0.28,unten+v*0.28,farbe)
				unten=oben


func _innenraum() -> void:
	_block(Vector3(1.31,0.327,-2.46),Vector3(9.70,0.30,1.66),GUMMI)
	_block(Vector3(2.28,0.49,-2.3),Vector3(7.84,0.10,2.38),Color("5a6062"))
	_block(Vector3(-2.61,0.49,-2.724),Vector3(2.16,0.10,1.552),Color("676568"))
	_block(Vector3(-3.39,0.49,-1.62),Vector3(0.52,0.10,1.04),RAHMEN)
	_block(Vector3(-3.50,1.02,-2.53),Vector3(0.46,0.44,1.72),RAHMEN)
	_block(Vector3(-3.35,1.23,-2.53),Vector3(0.27,0.09,1.67),PETROL)
	# Einstieg mit drei sichtbaren Trittkanten und Handläufen.
	for i in 3:
		var p := Vector3(EINSTIEG,0.18+i*0.18,-1.20-i*0.30)
		_block(p-Y*0.09,Vector3(1.43,0.18,0.31),RAHMEN.lightened(i*0.055))
		_block(p+Z*0.131,Vector3(1.43,0.029,0.055),GELB)
	for s: float in [-1,1]:
		var p := Vector3(EINSTIEG+0.625*s,0.35,-1.64)
		_rohr(p,p+Y*1.05,0.03,GELB)
		_rohr(p+Y*1.05,p+Y*1.13-Z*0.40,0.03,GELB)
		_rohr(p+Y*1.13-Z*0.40,p+Y*2.19-Z*0.40,0.03,GELB)
		_rohr(Vector3(-1.43,2.37,-2.3+0.52*s),Vector3(5.82,2.37,-2.3+0.52*s),0.025,GELB)
	for x: float in ACHSEN:
		for s: float in [-1,1]:
			_block(Vector3(x,0.72,-2.30+0.996*s),Vector3(1.21,0.40,0.41),RAHMEN)
	_sitz(-2.35,-2.84,PETROL)
	for i in 7:
		var x := -1.02 + i*1.10
		_sitz(x,-1.68,Color("3a6176"))
		_sitz(x,-2.93,Color("3a6176"))
		if i%2==0:
			_rohr(Vector3(x+0.34,0.55,-2.11),Vector3(x+0.34,2.53,-2.11),0.025,GELB)
	# Der Ersatzmann sitzt schon vorn. Weiter hinten sitzen die Pendler.
	_fahrgast(Vector3(-0.99,1.79,-1.70),Color("c8845c"),Color("73865a"),Color("553429"),true)
	_fahrgast(Vector3(0.21,1.75,-2.94),Color("b76e48"),HERBST,Color("39252a"),false)
	_fahrgast(Vector3(1.29,1.78,-1.75),Color("e8ad7b"),Color("834061"),Color("d4be97"),false)
	_fahrgast(Vector3(3.43,1.73,-2.90),Color("ecc49c"),PETROL,Color("7d5031"),false)
	_fahrgast(Vector3(4.53,1.81,-1.68),Color("945e44"),Color("b36332"),Color("292132"),true)


func _sitz(x: float,z: float,farbe: Color) -> void:
	var m := Vector3(x,0.94,z)
	_block(m-Y*0.23,Vector3(0.17,0.39,0.28),RAHMEN)
	_block(m,Vector3(0.69,0.144,0.74),farbe)
	_block(m+Vector3(0.30,0.30,0),Vector3(0.133,0.74,0.74),farbe,Basis(Z,-0.10))
	_block(m+Vector3(0.335,0.634,0),Vector3(0.15,0.093,0.755),CHROM)


func _fahrgast(p: Vector3,haut: Color,jacke: Color,haar: Color,muetze: bool) -> void:
	var blick := Basis(Y,-0.74)
	var v := blick.z
	var u := blick.x
	_oval(p-Y*0.495,Vector3(0.252,0.35,0.317),jacke)
	_rohr(p-Y*0.45,p-Y*0.06,0.109,haut)
	_oval(p-Y*0.239,Vector3(0.23,0.09,0.247),CREME,10)
	_oval(p,Vector3(0.198,0.234,0.211),haut,12)
	_oval(p+Y*0.096-v*0.045,Vector3(0.223,0.193,0.202),haar,12)
	for k: float in [-1,1]:
		_oval(p+u*0.197*k,Vector3(0.05,0.073,0.059),haut,8)
		_oval(p+u*0.076*k+v*0.196,Vector3(0.02,0.029,0.018),GUMMI,8)
	_oval(p+v*0.203-Y*0.037,Vector3(0.051,0.044,0.037),haut.lightened(0.10),8)
	_stab(p+v*0.185-Y*0.117-u*0.04,p+v*0.185-Y*0.117+u*0.04,0.011,haar)
	if muetze:
		_oval(p+Y*0.164,Vector3(0.24,0.127,0.247),PETROL,12)
		_oval(p+Y*0.119+v*0.132,Vector3(0.244,0.03,0.238),RAHMEN,12,blick)
		_oval(p-Y*0.135,Vector3(0.168,0.115,0.161),haar,10)
	else:
		_oval(p-v*0.19+Y*0.16,Vector3(0.134,0.128,0.142),haar,10)


func _fritzi() -> void:
	var p := Vector3(-2.467,1.86,-2.84)
	var mantel := Color("255a72")
	var fell := Color("bf7138")
	var ohr := Color("743d27")
	_oval(p-Y*0.564,Vector3(0.246,0.378,0.355),mantel,16)
	_oval(p-Y*0.301,Vector3(0.226,0.106,0.258),HERBST,12)
	_oval(p-Y*0.366+Z*0.217,Vector3(0.092,0.126,0.07),HERBST,10)
	_block(p-Y*0.497+Z*0.326,Vector3(0.124,0.066,0.017),GELB)
	# Das geneigte Lenkrad reicht oberhalb des Armaturenbretts ins Blickfeld.
	var lenkrad := p-X*0.581-Y*0.442
	var ebene := Basis(Z,-0.85)
	_rohr(lenkrad-ebene.y*0.51,lenkrad,0.051,RAHMEN)
	for i in 20:
		var u := ebene.x*cos(TAU*i/20) + Z*sin(TAU*i/20)
		var v := ebene.x*cos(TAU*(i+1)/20) + Z*sin(TAU*(i+1)/20)
		_stab(lenkrad+u*0.294,lenkrad+v*0.294,0.042,GUMMI)
		if i%5==0:
			_stab(lenkrad,lenkrad+u*0.294,0.032,CHROM)
	for s: float in [-1,1]:
		var arm := p+Z*0.26*s-Y*0.48
		var pfote := lenkrad+Z*0.286*s
		_rohr(arm,pfote,0.112,mantel,12,0.079)
		_oval(pfote,Vector3(0.101,0.096,0.096),fell)
	_buendeln(bus,"Fahrerin",_matt)
	_kopf = Node3D.new()
	_kopf.name = "Fritzi Kern"
	_kopf.position = p
	_kopf.rotation.y = -0.22
	bus.add_child(_kopf)
	_oval(Vector3.ZERO,Vector3(0.318,0.337,0.302),fell,20)
	_oval(Y*0.01+Z*0.262,Vector3(0.076,0.249,0.063),CREME,12)
	for s: float in [-1,1]:
		_oval(Vector3(s*0.315,-0.005,-0.01),Vector3(0.124,0.279,0.145),ohr,14,Basis(Z,0.18*s))
		_oval(Vector3(s*0.136,0.040,0.246),Vector3(0.083,0.102,0.063),WEISS,14)
		_oval(Vector3(s*0.128,0.033,0.298),Vector3(0.047,0.063,0.028),GUMMI,12)
		_oval(Vector3(s*0.128-0.017,0.06,0.322),Vector3.ONE*0.014,WEISS,8)
		_oval(Vector3(s*0.145,0.164,0.232),Vector3(0.081,0.019,0.021),ohr,10,Basis(Z,-s*0.15))
	_oval(Vector3(0,-0.121,0.271),Vector3(0.215,0.138,0.177),CREME,16)
	_oval(Vector3(0,-0.062,0.422),Vector3(0.102,0.065,0.076),GUMMI,14)
	_oval(Vector3(-0.026,-0.030,0.482),Vector3(0.025,0.009,0.015),CHROM,8)
	for s: float in [-1,1]:
		_stab(Vector3(0,-0.176,0.433),Vector3(0.074*s,-0.187,0.414),0.013,ohr)
		_stab(Vector3(0.074*s,-0.187,0.414),Vector3(0.115*s,-0.165,0.41),0.013,ohr)
	_oval(Y*0.292,Vector3(0.337,0.132,0.332),mantel,20)
	_rohr(Y*0.221,Y*0.275,0.304,RAHMEN,24)
	_oval(Y*0.223+Z*0.18,Vector3(0.286,0.027,0.254),RAHMEN,18)
	_rohr(Y*0.309+Z*0.317,Y*0.309+Z*0.345,0.049,GELB,12)
	_buendeln(_kopf,"Schirmmütze und Schlappohren",_matt)


func _fahrwerk() -> void:
	# Weicher Kontaktschatten unter dem Unterboden und den Reifen.
	# Die Sonnenrichtung und der lange Schlagschatten kommen aus der Szene.
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * vec2(11.25, 3.2);
	float d = length(max(abs(p) - vec2(4.41, 0.79), vec2(0.0)));
	float achse = min(abs(p.x + 2.065), abs(p.x - 2.805));
	float rad = length(vec2(achse, abs(p.y) - 1.06));
	ALBEDO = vec3(0.032, 0.041, 0.059);
	ALPHA = 0.59 * (1.0 - smoothstep(0.0, 0.81, d))
	      + 0.38 * (1.0 - smoothstep(0.12, 0.50, rad));
}
"""
	var boden := PlaneMesh.new()
	boden.size = Vector2(11.25,3.2)
	var kontakt := MeshInstance3D.new()
	var unterboden := ShaderMaterial.new()
	unterboden.shader = shader
	kontakt.position = Vector3(1.295,-0.121,-2.30)
	kontakt.mesh = boden
	kontakt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kontakt.material_override = unterboden
	bus.add_child(kontakt)
	# Ein kompletter Radsatz pro Achse, beide Instanzen teilen das Netz.
	for s: float in [-1,1]:
		var m := Z*s*1.21
		_rohr(m-Z*0.32*s,m-Z*0.048*s,RADIUS,GUMMI,36)
		_rohr(m-Z*0.05*s,m,RADIUS,GUMMI,36,0.456)
		_rohr(m,m+Z*0.014*s,0.362,Color("30373b"),36)
		_rohr(m+Z*0.018*s,m+Z*0.031*s,0.311,CHROM,36)
		_rohr(m+Z*0.034*s,m+Z*0.048*s,0.267,PETROL,32)
		_rohr(m+Z*0.061*s,m+Z*0.105*s,0.132,CHROM,24,0.108)
		_rohr(m+Z*0.106*s,m+Z*0.111*s,0.068,GELB,20)
		for j in 8:
			var u := X*cos(TAU*j/8)+Y*sin(TAU*j/8)
			_rohr(m+u*0.212+Z*0.042*s,m+u*0.212+Z*0.052*s,0.036,GUMMI,10)
			_rohr(m+u*0.151+Z*0.042*s,m+u*0.151+Z*0.059*s,0.018,CHROM,6)
	var paar := _netz.commit()
	_netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in ACHSEN:
		var reifen := MeshInstance3D.new()
		reifen.position = Vector3(x,0.36,-2.3)
		reifen.mesh = paar
		reifen.material_override = _glanz
		bus.add_child(reifen)
		_raeder.append(reifen)


func _einstieg() -> void:
	for s: float in [1,-1]:
		var fluegel := Node3D.new()
		bus.add_child(fluegel)
		fluegel.position = Vector3(EINSTIEG-0.70*s,0,-1.05)
		fluegel.rotation.y = 1.49*s
		_fluegel.append(fluegel)
		var m := X*0.35*s
		_fenster(m+Y*1.73,0.70,1.62,RAHMEN)
		_fenster(m+Y*0.55,0.70,0.74,RAHMEN)
		for k: float in [0.026,0.674]:
			_block(Vector3(k*s,1.36,-0.02),Vector3(0.052,2.36,0.06),GUMMI)
		_block(m+Y*0.92,Vector3(0.70,0.103,0.068),GUMMI)
		_block(m+Y*0.92+Z*0.036,Vector3(0.641,0.056,0.02),GELB)
		_block(m+Y*0.21,Vector3(0.70,0.06,0.07),CHROM)
		_rohr(Vector3(0.565*s,1.02,-0.055),Vector3(0.565*s,1.77,-0.055),0.021,GELB)
		_buendeln(fluegel,"Glastür",_glanz,true)


func _strasse() -> void:
	_block(Vector3(0,-0.23,-6.14),Vector3(94,0.18,10.88),ASPHALT)
	_block(Vector3(0,-0.147,2.31),Vector3(94,0.25,5.62),Color("857b70"))
	_block(Vector3(0,-0.135,-14.5),Vector3(94,0.26,6.12),Color("c7baa5"))
	_block(Vector3(0,-0.20,-27),Vector3(94,0.28,23),Color("89955b"))
	for i in range(-32,33):
		_block(Vector3(i*1.1,-0.09,-0.608),Vector3(1.09,0.18,0.184),Color("e4d7c0"))
		_block(Vector3(i*1.1,-0.09,-11.44),Vector3(1.09,0.18,0.232),Color("ded1bb"))
	for i in range(-10,11):
		_block(Vector3(i*4.5,-0.138,-7.53),Vector3(2.62,0.006,0.117),WEISS)
		_block(Vector3(i*4.5,-0.138,-4.18),Vector3(1.12,0.006,0.108),CREME)
	for i in 12:
		var x := i*1.33-7
		_stab(Vector3(x,-0.133,-1.035),Vector3(x+1.33,-0.133,-3.78),0.008,CREME,0.099)
	for i in 9:
		_block(Vector3(-12.2,-0.137,-1.60-i*1.14),Vector3(2.92,0.007,0.534),CREME)
	for x: float in [-6.75,2.71,10.41]:
		var schacht := Vector3(x,-0.132,-0.98)
		_block(schacht,Vector3(0.61,0.015,0.461),RAHMEN)
		for j in 9:
			_block(schacht+X*(j-4)*0.064,Vector3(0.029,0.02,0.413),ASPHALT)
	# Die nahe Fläche besteht aus leicht unterschiedlich gefärbten Platten.
	for j in 10:
		for i in range(-27,28):
			var x := (i+0.5*(j%2))*0.85
			var p := Vector3(x,-0.01,-0.228+j*0.575)
			var farbe := Color("c5b7a3").lerp(Color("ac9f92"), _zufall.randf())
			if j==0:
				farbe = Color("efe2bf")
			_block(p,Vector3(0.838,0.020,0.564),farbe)
	for j in 6:
		_block(Vector3(0,0.006,-0.441+j*0.078),Vector3(16,0.012,0.028),Color("fff0ca"))
	for i in 12:
		_block(Vector3(EINSTIEG-0.545+i*0.10,0.006,0.35),Vector3(0.045,0.012,0.578),Color("fff0ca"))
	# Haltestellenmast und Fahrplan stehen am linken Ende der Bucht.
	var m := Vector3(-5.41,0,-0.285)
	var gruen := Color("187145")
	_rohr(m,m+Y*0.155,0.169,RAHMEN,12,0.105)
	_rohr(m,m+Y*2.75,0.057,gruen)
	for i in 3:
		_rohr(m+Y*(0.25+i*0.28),m+Y*(0.391+i*0.28),0.061,GELB)
	_rohr(m+Y*2.71-Z*0.06,m+Y*2.71+Z*0.052,0.427,gruen,40)
	_rohr(m+Y*2.71+Z*0.055,m+Y*2.71+Z*0.066,0.374,Color("ffdb43"),40)
	for s: float in [-1,1]:
		_block(m+Y*2.71+X*0.127*s+Z*0.072,Vector3(0.095,0.45,0.02),gruen)
	_block(m+Y*2.71+Z*0.074,Vector3(0.25,0.092,0.019),gruen)
	_block(m+Y*2.111,Vector3(1.25,0.30,0.14),gruen)
	_block(m+Y*2.111+Z*0.076,Vector3(1.201,0.251,0.018),CREME)
	_schrift(self,"Kosthaus",m+Y*2.111+Z*0.10,0.21,RAHMEN)
	_block(m+Y*1.439+Z*0.079,Vector3(0.57,0.701,0.111),RAHMEN)
	_block(m+Y*1.439+Z*0.139,Vector3(0.516,0.65,0.019),WEISS)
	_schrift(self,"06:18",m+Y*1.63+Z*0.161,0.143,PETROL)
	for i in 8:
		_block(m+Y*(1.507-i*0.048)+Z*0.155,Vector3(0.42,0.016,0.013),gruen if i%3==0 else CHROM)
	# Der Hofzugang bleibt bis zur Kante des Spielbereichs frei.
	var pfosten := Vector3(4.571,0,0.71)
	_block(pfosten+Y*0.902,Vector3(0.195,1.804,0.195),HOLZ)
	_block(pfosten+Y*1.815,Vector3(0.246,0.059,0.246),RAHMEN)
	_block(pfosten+Y*1.37+Z*0.106,Vector3(1.026,0.567,0.086),CREME)
	_block(pfosten+Y*1.37+Z*0.159,Vector3(0.98,0.52,0.035),Color("1c5278"))
	_schrift(self,"102",pfosten+Vector3(-0.15,1.37,0.19),0.302,WEISS)
	_block(pfosten+Vector3(0.261,1.37,0.186),Vector3(0.232,0.048,0.017),WEISS)
	for s: float in [-1,1]:
		_stab(pfosten+Vector3(0.289,1.37+0.102*s,0.194),pfosten+Vector3(0.391,1.37,0.194),0.042,WEISS)
	_bank(Vector3(-7.35,0,0.821))
	_bank(Vector3(3.2,0,-11.93))


func _bank(p: Vector3) -> void:
	for s: float in [-1,1]:
		var ende := p+X*0.809*s
		_block(ende+Y*0.22,Vector3(0.1,0.44,0.445),PETROL)
		_block(ende+Y*0.663-Z*0.215,Vector3(0.07,0.55,0.075),PETROL)
	for k in 4:
		_block(p+Y*0.447+Z*(0.125*k-0.182),Vector3(2.16,0.053,0.101),HOLZ.lightened(0.08))
	for k in 3:
		_block(p+Y*(0.652+k*0.122)-Z*0.16,Vector3(2.16,0.101,0.054),HOLZ)


func _gegenueber() -> void:
	# Bunte Putzgiebel, die alte Kantine unter einer provisorischen Plane.
	_haus(-27.7,-16.3,9.3,3,Color("ddbd85"),PETROL)
	_haus(-17.2,-15.8,9.9,2,Color("aec3af"),ZIEGEL)
	_haus(-7.3,-17.2,8.99,2,Color("efc494"),Color("427984"),true)
	_haus(3.15,-16.2,9.59,3,Color("f7dfb4"),Color("50695c"))
	_haus(13.13,-16.8,9.39,3,Color("d99b7a"),RAHMEN)
	_haus(24.6,-16.1,10.1,2,Color("e6c579"),PETROL)
	for x: float in [-12.4,8.28]:
		var p := Vector3(x,0,-12.1)
		_rohr(p,p+Y*4.06,0.075,PETROL,12,0.047)
		_rohr(p,p+Y*0.5,0.14,PETROL,12,0.11)
		_rohr(p+Y*4.01,p+Y*4.08,0.23,RAHMEN,8)
		_rohr(p+Y*4.08,p+Y*4.56,0.152,Color("ffdb8d"),6,0.242)
		_rohr(p+Y*4.56,p+Y*4.81,0.315,RAHMEN,8,0.059)


func _haus(x: float,z: float,b: float,etagen: int,putz: Color,laden: Color,kantine := false) -> void:
	var p := Vector3(x,0,z)
	var h := 0.5+etagen*2.84
	var spitze := p+Y*(h+b*0.333)
	var dach := Color("528394") if kantine else ZIEGEL
	_block(p+Vector3(0,h/2,-5),Vector3(b,h,10),putz)
	_block(p+Vector3(0,0.22,0.051),Vector3(b,0.44,0.15),putz.darkened(0.25))
	_wand(p-X*b/2+Y*h,p+X*b/2+Y*h,spitze,spitze,putz)
	_block(p+Y*h,Vector3(b+0.09,0.14,0.226),CREME)
	_block(p+Y*3.04,Vector3(b+0.06,0.119,0.23),putz.lightened(0.31))
	_block(spitze-Vector3(-2,0.189,2.53),Vector3(0.8,2.4,0.94),Color("a7735f"))
	_block(spitze-Vector3(-2,-0.97,2.53),Vector3(0.932,0.18,1.03),RAHMEN)
	_rohr(spitze-Y*1.72,spitze-Y*1.72+Z*0.07,0.49,CREME,20)
	_rohr(spitze-Y*1.72+Z*0.076,spitze-Y*1.72+Z*0.095,0.392,RAHMEN,20)
	_block(spitze-Y*1.72+Z*0.11,Vector3(0.059,0.791,0.031),CREME)
	_block(spitze-Y*1.72+Z*0.11,Vector3(0.791,0.056,0.031),CREME)
	for s: float in [-1,1]:
		var ecke := p+X*(b/2+0.307)*s+Y*(h-0.202)
		_stab(ecke-Z*4.91,spitze-Z*4.91,0.24,dach,10.72)
		_stab(ecke+Z*0.491,spitze+Z*0.491,0.251,HOLZ,0.131)
		_stab(ecke+Z*0.581,spitze+Z*0.581,0.078,CREME,0.067)
		var rohr := p+X*(b/2-0.142)*s+Z*0.188
		_rohr(rohr,rohr+Y*h,0.061,Color("766e5b"),8)
		for j in 13:
			var a := ecke.lerp(spitze,j/13.0)+Y*0.151
			_stab(a+Z*0.49,a-Z*10.1,0.052,dach.lightened(0.12))
		for j in 6:
			var a := p+X*(b/2-0.333)*s+Y*(0.79+0.39*j)
			_block(a,Vector3(0.419 if j%2==0 else 0.59,0.362,0.132),putz.lightened(0.25))
	for j in etagen:
		for i in 3:
			var m := p+Vector3((i-1)*b*0.321,1.745+2.848*j,0)
			if i==1 and j==0:
				_haustuer(m-Y*1.745,laden)
				continue
			_wohnfenster(m,laden,j==0 or i!=1)
		if j==0 and kantine:
			_block(p+Y*2.883+Z*0.29,Vector3(4.518,0.555,0.093),PETROL)
			_schrift(self,"WERKKANTINE",p+Y*2.884+Z*0.355,0.428,CREME)
	if kantine:
		# Bahnen der notdürftigen Dachabdeckung über der Giebelseite.
		for i in 8:
			var a := p+X*((i-3.5)*b/8)
			var laenge := _zufall.randf_range(0.46,0.91)
			var blau := dach.lightened(0.049*(i%3))
			_block(a+Y*(h-laenge/2)+Z*0.24,Vector3(b/8,laenge,0.048),blau)
			_stab(a+Y*(h-laenge)+Z*0.29,a+Y*(h-laenge-0.24)+X*0.32+Z*0.19,0.043,HOLZ)
			_block(a+Y*(h-laenge/2)+Z*0.274-X*b/16,Vector3(0.029,laenge,0.026),CHROM)


func _haustuer(p: Vector3, laden: Color) -> void:
	_block(p+Y*1.24,Vector3(1.75,2.48,0.22),CREME)
	_block(p+Y*1.18+Z*0.124,Vector3(1.531,2.36,0.16),laden)
	for s: float in [-1,1]:
		_block(p+Vector3(s*0.368,1.703,0.22),Vector3(0.536,1.042,0.074),Color("f3cc8f"))
		_block(p+Vector3(s*0.368,0.682,0.22),Vector3(0.536,0.709,0.074),laden.darkened(0.21))
	_block(p+Vector3(0.17,1.091,0.285),Vector3(0.188,0.039,0.082),GELB)
	for i in 2:
		_block(p+Vector3(0,0.056+i*0.11,0.408-i*0.17),Vector3(2.15,0.112,0.851-i*0.30),Color("bfb2a3"))


func _wohnfenster(p: Vector3,laden: Color,mit_laden: bool) -> void:
	var glas := Color("f3cc8f") if _zufall.randf()<0.25 else Color("476375")
	_block(p,Vector3(1.42,1.93,0.21),CREME)
	_block(p+Z*0.117,Vector3(1.207,1.738,0.067),RAHMEN)
	_block(p+Z*0.154,Vector3(1.107,1.629,0.022),glas)
	_block(p+Z*0.176,Vector3(0.062,1.682,0.038),WEISS)
	_block(p+Z*0.176+Y*0.295,Vector3(1.121,0.065,0.038),WEISS)
	_block(p+Z*0.114-Y*0.98,Vector3(1.67,0.121,0.487),CREME)
	if mit_laden:
		for s: float in [-1,1]:
			var m := p+X*0.99*s+Z*0.095
			_block(m,Vector3(0.5,1.789,0.071),laden)
			for k in 6:
				_block(m+Y*(k-2.5)*0.263+Z*0.039,Vector3(0.375,0.204,0.041),laden.darkened(0.16))
	if _zufall.randf()<0.46:
		_block(p-Y*0.81+Z*0.283,Vector3(1.27,0.233,0.326),ZIEGEL)
		for j in 5:
			var blatt := p+X*(j-2)*0.23-Y*0.672+Z*0.338
			_oval(blatt,Vector3(0.183,0.125,0.146),LAUB,6)
			_oval(blatt+Y*_zufall.randf_range(0.02,0.128)+Z*0.101,Vector3.ONE*0.096,HERBST if j%2==0 else WEISS,6)


func _gruen() -> void:
	for x: float in [-25.2,-17.2,-7.3,3.15,13.13,24.6]:
		for s: float in [-1,1]:
			var p := Vector3(x+2.861*s,0,-13.528)
			_block(p-Z*1.12,Vector3(3.21,0.189,2.476),Color("738143"))
			_block(p+Y*0.159,Vector3(3.311,0.334,0.234),Color("b19779"))
			for j in 11:
				_block(p+Vector3((j-5)*0.302,0.619,0),Vector3(0.159,0.748,0.1),HOLZ)
			for j in 2:
				_block(p+Y*(0.389+0.433*j)-Z*0.083,Vector3(3.288,0.094,0.103),HOLZ)
			for j in 6:
				var ort := p+Vector3((j-2.5)*0.52,0.672,-0.432)
				_oval(ort,Vector3(0.46,_zufall.randf_range(0.391,0.68),0.445),LAUB.darkened(_zufall.randf_range(0.0,0.29)),8)
	for x: float in [-22.4,-12.97,-2.116,7.53,17.92,27.89]:
		var p := Vector3(x,0,-14.169)
		var h := _zufall.randf_range(3.013,4.59)
		_rohr(p,p+Y*h,0.234,Color("684d37"),9,0.142)
		for j in 7:
			var ast := X*cos(TAU*j/7)+Z*sin(TAU*j/7)
			var knospe := p+Y*(h+_zufall.randf_range(0.139,1.419))+ast*_zufall.randf_range(0.995,1.675)
			_rohr(p+Y*h*0.566,knospe,0.099,HOLZ,7,0.041)
			_oval(knospe,Vector3(1.415,1.483,1.554),LAUB.darkened(_zufall.randf_range(0.04,0.34)),10)
			_oval(knospe+Y*0.81-ast*0.38,Vector3(1.12,1.381,1.261),LAUB.lightened(_zufall.randf_range(0.04,0.16)),10)
		_oval(p+Y*(h+2.01),Vector3(1.55,1.529,1.422),Color("9dac4e"),10)
	for ort: Vector3 in [Vector3(-5.96,0,1.32),Vector3(5.62,0,0.77),Vector3(5.617,0,1.54)]:
		_rohr(ort,ort+Y*0.44,0.24,ZIEGEL,14,0.339)
		_rohr(ort+Y*0.44,ort+Y*0.495,0.36,Color("c67343"),14)
		_rohr(ort+Y*0.494,ort+Y*0.501,0.323,Color("553426"),14)
		for j in 11:
			var blatt := X*cos(TAU*j/11)+Z*sin(TAU*j/11)
			var spitze := ort+blatt*_zufall.randf_range(0.156,0.335)+Y*_zufall.randf_range(0.648,0.894)
			_rohr(ort+blatt*0.115+Y*0.49,spitze,0.019,LAUB,6)
			_oval(spitze-Y*0.136,Vector3(0.173,0.077,0.145),LAUB.darkened(_zufall.randf_range(0.0,0.25)),8)
			_oval(spitze,Vector3(0.083,0.076,0.079),HERBST if j%2==0 else GELB,8)
	# Einzelne abgefallene Blätter sammeln sich neben den Pflanzkübeln.
	for i in 47:
		var x := _zufall.randf_range(-6.34,-3.45) if i%2==0 else _zufall.randf_range(2.53,6.54)
		var p := Vector3(x,0.008,_zufall.randf_range(0.18,3.74))
		var u := X.rotated(Y,_zufall.randf()*TAU)
		var v := u.cross(Y)
		_wand(p-u*0.089,p+v*0.035,p+u*0.072,p-v*0.037,Color("ad7439") if i%3==0 else Color("a99f51"))
