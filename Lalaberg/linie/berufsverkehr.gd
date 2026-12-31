extends "res://linie/begegnung.gd"
## Freie Fahrt. Die Autos fahren auf geschlossenen Runden mit versetzten
## Spuren. Entscheidungen mit zehn Hertz, flüssige Fahrt im Physiktakt.
const TAKT := 0.1
const SPUR := 2.34
const BODEN := -0.14
const ACHSE := -6.14
const REICHWEITE := 330.0
const STADT := preload("res://linie/stadt.gd")
const MUSTER := 16

class Fahrer:
	var kurs: Curve3D
	var meter:=0.0
	var runde:=0.0
	var ort:=Vector3.ZERO
	var vor:=Vector3.FORWARD
	var zuletzt:=Vector3.ZERO
	var ausgang:=Vector3.FORWARD
	var tempo:=0.0
	var ziel:=0.0
	var grenze:=100.0
	var faktor:=1.0
	var halb:=2.3
	var nummer:=0
	var modell:=0
	var gesperrt:=false
	var karre: StaticBody3D
	var bremslicht: MeshInstance3D
	func punkt(vorlauf: float) -> Vector3:
		return kurs.sample_baked(fposmod(meter+vorlauf,runde))

var sichtbar:=0
var bewegt:=0
var wartend:=0
var _fahrer: Array[Fahrer]=[]
var _umfeld: Array[Fahrer]=[]
var _typen: Array[Mesh]=[]
var _lichter: Array[Mesh]=[]
var _formen: Array[BoxShape3D]=[]
var _warte:=0.0
var _zuletzt:=Vector3.INF
var _wagenort:=Vector3.INF
var _wagenachse:=Vector3.RIGHT
var _busort:=Vector3.INF
var _spielort:=Vector3.INF
const Alltag:=preload("res://linie/alltag.gd")
var radwege:Alltag

func aufbauen() -> void:
	_stoff.vertex_color_use_as_albedo=true
	_stoff.vertex_color_is_srgb=true
	_stoff.roughness=0.32
	_stoff.metallic=0.14
	_stoff.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
	_stoff.cull_mode=BaseMaterial3D.CULL_DISABLED
	_netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in MUSTER: _muster(i)
	# Die große Nordrunde bindet den Bahnhof, das Kosthaus und den
	# Wendeplatz der Gießerei ein. Die übrigen Ringe fahren quer dazu.
	_nordrunde()
	var x: Array=STADT.QUER
	var z: Array=STADT.ACHSEN
	_ring(x[0],x[10],z[1],z[2],38)
	_ring(x[0],x[9],z[2],z[3],34)
	_ring(x[1],x[3],z[0],z[4],19)
	_ring(x[2],x[6],z[1],z[4],21,true)
	_ring(x[5],x[7],z[0],z[3],16)
	_ring(x[8],x[10],z[0],z[4],17,true)
	_ring(-1200,-1130,-5076.14,-4536.14,13,true)
	_ring(-1200,-1130,-4786.14,-4536.14,6)

# Umlaufende Querschnitte mit ausgeformten Ecken. Die getönten Scheiben
# bleiben Teil desselben Netzes wie Blech, Fahrgastzelle und Räder.
func _profil(b: float,vorn: float,hinten: float,y: float,r: float) -> PackedVector3Array:
	var ring:=PackedVector3Array()
	for i in 4:
		var x: float=b-r if i==0 or i==3 else r-b
		var z:=hinten-r if i<2 else vorn+r
		for j in 4:
			var a: float=(i+j/3.0)*PI/2
			ring.append(Vector3(x+r*cos(a),y,z+r*sin(a)))
	return ring

func _blech(a: Vector3,b: Vector3,c: Vector3,d: Vector3,n: Vector3,unten: Color,oben: Color) -> void:
	var norm:=(b-a).cross(d-a).normalized()
	var rueck:=norm.dot(n)<0.0
	_netz.set_normal(-norm if rueck else norm)
	_netz.set_color(unten)
	_netz.add_vertex(a)
	if rueck:
		_netz.add_vertex(b)
		_netz.set_color(oben)
		_netz.add_vertex(c)
		_netz.add_vertex(c)
		_netz.add_vertex(d)
	else:
		_netz.set_color(oben)
		_netz.add_vertex(c)
		_netz.set_color(unten)
		_netz.add_vertex(b)
		_netz.set_color(oben)
		_netz.add_vertex(d)
		_netz.add_vertex(c)
	_netz.set_color(unten)
	_netz.add_vertex(a)

func _band(a: PackedVector3Array,b: PackedVector3Array,f: Color,glas:=false) -> void:
	for i in 16:
		var j: int=(i+1)%16
		var n:=(a[j]-a[i]).cross(Vector3.UP)
		var scheibe:=glas and i%4==3
		_blech(a[i],a[j],b[j],b[i],-n,Color(Color("152834"),0.31) if scheibe else f,Color(Color("7795a2"),0.52) if scheibe else f)

func _deckel(a: PackedVector3Array,f: Color) -> void:
	var mitte:=a[0].lerp(a[8],0.5)
	_netz.set_normal(Vector3.UP)
	_netz.set_color(f)
	for i in 16:
		_netz.add_vertex(mitte)
		_netz.add_vertex(a[i])
		_netz.add_vertex(a[(i+1)%16])

func _rolle(x: float,z: float,d: float,r: float) -> void:
	var m:=Vector3(x,r,z)
	var n:=Vector3.RIGHT*d
	var schwarz:=Color("0d0f12")
	var mantel:=Color("171a1f")
	var alu:=Color("a7b2b7")
	var bremse:=Color("303840")
	for j in 16:
		var u:=Vector3.UP.rotated(Vector3.RIGHT,j*TAU/16)*r
		var v:=Vector3.UP.rotated(Vector3.RIGHT,(j+1)*TAU/16)*r
		_blech(m+u-n*0.19,m+v-n*0.19,m+v,m+u,u+v,schwarz,mantel)
		_blech(m+u,m+v,m+n*0.024+v*0.89,m+n*0.024+u*0.89,n,schwarz,mantel)
		var p:=m+n*0.024
		_blech(p+u*0.89,p+v*0.89,p+v*0.64,p+u*0.64,n,mantel,schwarz)
		_blech(p+u*0.64,p+v*0.64,p+v*0.56,p+u*0.56,n,alu,Color("5d6668"))
		p=m+n*0.013
		_blech(p+u*0.57,p+v*0.57,p+v*0.14,p+u*0.14,n,alu if j%2==0 else bremse,alu if j%2==0 else schwarz)
		_blech(p+u*0.14,p+v*0.14,p,p,n,alu,bremse)
		if u.y> -0.03 and v.y> -0.03:
			_blech(m+u*1.03,m+v*1.03,m+v*1.17,m+u*1.17,n,schwarz,mantel)

func _kabine(i: int,hoehe: float,vorn: float,farbe: String) -> void:
	var p:=Vector3(-0.355,hoehe-0.31,vorn+0.33)
	var fell: String=["885446","c17d53","925d38","b99168"][i%4]
	for d: float in [-1,1]:
		var sitz:=Vector3(d*0.37,p.y-0.155,p.z+0.185)
		_block(sitz,0.51,0.48,0.15,"343537",0.78)
		_block(sitz+Vector3.UP*0.245,0.31,0.18,0.14,"28282a",0.83)
	_block(p-Vector3.UP*0.201,0.42,0.28,0.236,farbe,0.83)
	_block(p,0.22,0.206,0.215,fell,1.15)
	_block(p+Vector3(0,0.118,0),0.25,0.062,0.232,fell,0.70)
	_block(p+Vector3(0,-0.032,-0.134),0.105,0.068,0.076,"dbac80",0.94)
	_block(p+Vector3(0,-0.014,-0.173),0.049,0.034,0.03,"221719")
	for d: float in [-1,1]:
		_block(p+Vector3(0.096*d,0.128,0),0.074,0.091,0.09,fell,0.78)
		_block(p+Vector3(0.054*d,0.021,-0.115),0.025,0.036,0.025,"1d1618")
		_block(p+Vector3(0.156*d,-0.146,-0.124),0.077,0.088,0.244,farbe)
	_block(p+Vector3(0,-0.142,-0.253),0.346,0.041,0.061,"14191f")

func _muster(i: int) -> void:
	var bus:=i%5==2
	var klein:=i%3==0
	var kombi:=bus or klein or i%3==1
	var l:=5.32 if bus else (3.77 if klein else 4.65)
	var b:=1.95 if bus else 1.79
	var h:=2.04 if bus else (1.55 if kombi else 1.43)
	var farbe: String=FARBEN[i%8]
	var lack:=Color(farbe)
	var rand:=lack.darkened(0.24)
	var gummi:=Color("171f28")
	var x:=0.5*b
	var z:=0.5*l
	var rad:=0.353 if bus else 0.326
	var vorne:=-l*(0.39 if bus else 0.293)
	var hinten:=l*(0.46 if bus else (0.445 if kombi else 0.36))
	var stirn:=-l*(0.30 if bus else (0.145 if klein else 0.129))
	var heck:=l*(0.439 if bus else (0.348 if kombi else 0.205))
	var brust:=1.07 if bus else 0.93
	var a:=_profil(x-0.09,-z+0.12,z-0.12,0.197,0.23)
	var folge: Array[PackedVector3Array]=[
		_profil(x-0.048,-z+0.01,z-0.013,0.318,0.193),
		_profil(x-0.022,-z-0.02,z+0.02,0.418,0.176),
		_profil(x-0.015,-z,z,0.49,0.171),
		_profil(x,-z+0.034,z-0.04,0.758,0.174),
		_profil(x-0.038,-z+0.119,z-0.116,0.819,0.178),
		_profil(x-0.071,vorne,hinten,brust,0.161),
		_profil(x-0.075,vorne+0.013,hinten-0.012,brust+0.032,0.156)]
	var lacke: Array[Color]=[gummi,rand,Color("38414a"),lack,lack.lightened(0.085),lack,gummi]
	for j in folge.size():
		_band(a,folge[j],lacke[j])
		a=folge[j]
	_deckel(a,Color("272d35"))
	var rb:=x-(0.129 if bus else 0.205)
	var dach:=_profil(rb,stirn,heck,h-0.104,0.117)
	_band(a,dach,rand,true)
	var krone:=_profil(rb-0.056,stirn+0.066,heck-0.055,h-0.03,0.15)
	var oben:=_profil(rb-0.154,stirn+0.228,heck-0.186,h,0.178)
	_band(dach,krone,lack)
	_band(krone,oben,lack.lightened(0.07))
	_deckel(oben,lack)
	_kabine(i,h,stirn,"305458" if i%2==0 else "924135")
	# Eingerahmter Kühler, eingefasste Leuchten, kurze Stoßfänger und Kennzeichen.
	_block(Vector3(0,0.613,-z+0.004),0.749,0.213,0.079,"1a2427",1.17)
	for j in 3: _block(Vector3(0,0.556+j*0.057,-z-0.04),0.691,0.018,0.021,"747f82")
	_block(Vector3(0,0.62,z-0.003),0.613,0.188,0.052,"283237")
	for d: float in [-1,1]:
		_block(Vector3(0,0.413 if d<0 else 0.611,d*(z+0.037)),0.48,0.118,0.032,"e7e6d9")
		_block(Vector3(0,0.416 if d<0 else 0.614,d*(z+0.055)),0.28,0.052,0.009,"293543")
		var sx:=d*x
		var p:=Vector3(sx*0.663,0.655,-z+0.035)
		_block(p,0.383,0.194,0.119,"293741",1.05)
		_block(p-Vector3.BACK*0.064,0.316,0.138,0.029,"ffe2a5",1.04)
		_block(p+Vector3(d*0.174,0,-0.063),0.05,0.138,0.025,"ec8b26")
		_block(p+Vector3(0,0.047,-0.086),0.315,0.027,0.011,"fffcea")
		_block(Vector3(sx*0.69,0.646,z-0.027),0.34,0.179,0.136,"841b23")
		_block(Vector3(sx*0.69,0.695,z+0.051),0.298,0.048,0.019,"d34125")
		_block(Vector3(sx*0.69,0.586,z+0.049),0.255,0.038,0.021,"e1cfad")
		_block(Vector3(sx*0.69,0.382,-z-0.019),0.156,0.053,0.025,"cecabb")
		_block(Vector3(sx,0.993,vorne+0.254),0.211,0.126,0.158,farbe,0.74)
		_block(Vector3(sx,0.988,vorne+0.344),0.156,0.088,0.024,"60818a")
		for j in (2 if kombi else 1):
			var m:=stirn+0.765+j*0.88
			var unten:=Vector3(d*(x-0.069),brust+0.03,m)
			var obenrum:=Vector3(d*(rb+0.005),h-0.098,m+0.043)
			var v:=Vector3.BACK*(0.044 if j==0 else 0.035)
			_blech(unten-v,unten+v,obenrum+v,obenrum-v,Vector3.RIGHT*d,gummi,gummi)
			_block(Vector3(d*(x-0.026),0.82,m-0.147),0.043,0.039,0.169,"b3bebf")
			_block(Vector3(sx,0.593,m),0.009,0.401,0.016,"383538")
		_block(Vector3(sx,0.383,0),0.034,0.067,l*0.396,"292f36")
		_block(Vector3(sx,0.799,0),0.019,0.025,l*0.51,"949da4")
		if kombi: _block(Vector3(rb*0.83*d,h+0.004,(stirn+heck)/2),0.041,0.051,heck-stirn-0.19,"393e46")
		for q: float in [-1,1]:
			_rolle(sx+0.014*d,l*0.305*q,d,rad)
	_netz.index()
	_typen.append(_netz.commit())
	_netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	for d: float in [-1,1]:
		_block(Vector3(d*b*0.345,0.662,l/2+0.072),0.30,0.085,0.022,"ff391b")
	var licht:=StandardMaterial3D.new()
	licht.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	licht.albedo_color=Color("ff3219")
	_netz.set_material(licht)
	_lichter.append(_netz.commit())
	_netz.begin(Mesh.PRIMITIVE_TRIANGLES)
	var form:=BoxShape3D.new()
	form.size=Vector3(b,1.25,l)
	_formen.append(form)

func _setzen(f: Fahrer) -> void:
	f.karre=StaticBody3D.new()
	f.karre.collision_mask=0
	f.karre.collision_layer=0
	add_child(f.karre)
	var schutz:=CollisionShape3D.new()
	schutz.position.y=0.80
	schutz.shape=_formen[f.modell]
	f.karre.add_child(schutz)
	var auto:=MeshInstance3D.new()
	auto.mesh=_typen[f.modell]
	auto.material_override=_stoff
	f.karre.add_child(auto)
	f.bremslicht=MeshInstance3D.new()
	f.bremslicht.mesh=_lichter[f.modell]
	f.bremslicht.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.karre.add_child(f.bremslicht)

func _besetzen(k: Curve3D,n: int) -> void:
	var laenge:=k.get_baked_length()
	for i in n:
		var f:=Fahrer.new()
		f.kurs=k
		f.runde=laenge
		f.nummer=_fahrer.size()
		f.modell=(f.nummer*7+floori(f.nummer/5.0))%MUSTER
		f.halb=_formen[f.modell].size.z*0.5
		f.faktor=0.93+sin(f.nummer*2.33)*0.064
		f.meter=(i+0.41+0.235*sin(i*3.47+n))*laenge/n
		f.ort=f.punkt(0)
		f.vor=(f.punkt(1)-f.punkt(-1)).normalized()
		f.tempo=_reise(f)
		f.ziel=f.tempo
		_fahrer.append(f)

func _gerade(k: Curve3D,von: Vector3,bis: Vector3,ziel:=true) -> void:
	if absf(absf(von.z-ACHSE)-SPUR)<0.02 and absf(von.z-bis.z)<0.01 and von.x*bis.x<0:
		# Die parkenden Fahrzeuge der 102 stehen in den Haltebuchten.
		# In beiden Richtungen zur Straßenmitte ausscheren.
		var richtung:=signf(bis.x-von.x)
		for j in 17:
			var x:=6.0+richtung*(j-8)*5
			var abstand:=lerpf(1.23,SPUR,smoothstep(15,39,absf(x-6)))
			k.add_point(Vector3(x,BODEN,ACHSE+richtung*abstand))
	if ziel: k.add_point(bis)

func _ring(li: float,re: float,oben: float,unten: float,n: int,andersherum:=false) -> void:
	var ecken: Array[Vector3]=[Vector3(li,BODEN,oben),Vector3(re,BODEN,oben),Vector3(re,BODEN,unten),Vector3(li,BODEN,unten)]
	if andersherum: ecken.reverse()
	var k:=Curve3D.new()
	k.bake_interval=1.0
	var start:=Vector3.ZERO
	var letzte:=Vector3.ZERO
	for i in 4:
		var rein:=(ecken[i]-ecken[(i+3)%4]).normalized()
		var raus:=(ecken[(i+1)%4]-ecken[i]).normalized()
		var r:=8.95 if andersherum else 4.27
		var m:=ecken[i]+(rein+raus).cross(Vector3.UP)*SPUR-rein*r+raus*r
		var anfang:=m-raus*r
		if i==0:
			start=anfang
			k.add_point(start)
		else: _gerade(k,letzte,anfang)
		for j in range(1,11):
			var a:=PI*j/20
			letzte=m+r*(rein*sin(a)-raus*cos(a))
			k.add_point(letzte)
	_gerade(k,letzte,start)
	_besetzen(k,n)

func _nordrunde() -> void:
	var k:=Curve3D.new()
	k.bake_interval=1.0
	_bogen(k,-1183,-23.14,17-SPUR,PI/2,PI)
	for s in range(400,5101,5):
		k.add_point(Vector3(Kurs.achse(s)+SPUR,BODEN,ACHSE-s))
	_bogen(k,-1200,ACHSE-5150,15,0,-PI)
	for s in range(5100,399,-5):
		k.add_point(Vector3(Kurs.achse(s)-SPUR,BODEN,ACHSE-s))
	_bogen(k,-1183,-23.14,17+SPUR,PI,PI/2)
	_gerade(k,Vector3(-1183,BODEN,ACHSE+SPUR),Vector3(152,BODEN,ACHSE+SPUR),false)
	_bogen(k,152,ACHSE+8,8-SPUR,-PI/2,0)
	_bogen(k,168,ACHSE+192,8+SPUR,PI,PI/2)
	_bogen(k,212,ACHSE+192,8+SPUR,PI/2,0)
	_bogen(k,212,ACHSE+8,8+SPUR,0,-PI/2)
	_gerade(k,Vector3(212,BODEN,ACHSE-SPUR),k.get_point_position(0))
	_besetzen(k,106)

func _reise(f: Fahrer) -> float:
	var s:=-f.ort.z+ACHSE
	var land:=smoothstep(390,650,s)*(1.0-smoothstep(4050,4370,s))
	var v:=lerpf(12.9,20.3,land)
	if s>5020: v=7.8
	elif s>4350: v=10.4
	elif s<375 and absf(f.ort.z-ACHSE)>20 and absf(f.ort.x+1200)>5: v=10.5
	if absf(f.ort.x-6)<45 and absf(f.ort.z-ACHSE)<6: v=9.0
	# Vor engen Abzweigen bereits auf der Geraden vom Gas gehen.
	var spaeter:=(f.punkt(22)-f.punkt(16)).normalized()
	if f.vor.dot(spaeter)<0.89: v=minf(v,6.0)
	return v*f.faktor

func _stopp(f: Fahrer,p: Vector3,halb: float,breite: float) -> void:
	if not p.is_finite(): return
	var d:=p-f.ort
	d.y=0
	if d.length_squared()>75*75: return
	var vor:=d.dot(f.vor)
	if vor<=0: return
	# Den Fahrweg abtasten, damit Fahrzeuge auf der benachbarten Spur
	# oder hinter einer Kurve nicht als Hindernis auf der Geraden gelten.
	var probe:=f.punkt(vor)
	var seitlich:=absf((p-probe).dot(f.vor.cross(Vector3.UP)))
	if seitlich>breite: return
	var luft:=vor-f.halb-halb
	f.ziel=minf(f.ziel,sqrt(7.2*maxf(0,luft-1.82)))
	# Bei einem plötzlich einbiegenden Wagen darf auch der nächste
	# Physiktakt die verbleibende Lücke nicht überfahren.
	f.grenze=minf(f.grenze,maxf(0,luft-0.42)/TAKT)

func _nachbar(f: Fahrer,g: Fahrer) -> void:
	var d:=g.ort-f.ort
	if d.length_squared()>65*65: return
	var vor:=d.dot(f.vor)
	var parallel:=f.vor.dot(g.vor)
	if parallel>0.72:
		if vor<0 or absf(d.dot(f.vor.cross(Vector3.UP)))>2.37: return
		var luecke:=vor-f.halb-g.halb-1.58
		var limit:=sqrt(maxf(0,7.2*luecke+g.tempo*g.tempo))
		limit=minf(limit,maxf(0,luecke*0.87))
		f.ziel=minf(f.ziel,limit)
		f.grenze=minf(f.grenze,maxf(0,luecke+1.10)/TAKT)
	elif parallel> -0.72:
		# Bei Querverkehr räumt der nähere Wagen die Kreuzung zuerst.
		# Eine eindeutige Rangfolge löst den Fall gleichzeitiger Ankunft.
		var teiler:=f.vor.cross(g.vor).y
		var eigen:=d.cross(g.vor).y/teiler
		var fremd:=d.cross(f.vor).y/teiler
		if eigen<0.1 or fremd< -4.7 or fremd>42.0: return
		if fremd>eigen+0.2 or (absf(eigen-fremd)<=0.2 and f.nummer<g.nummer): return
		if fremd>5 and g.tempo<0.25: return
		if eigen/maxf(1.0,f.tempo)>fremd/maxf(1.0,g.tempo)+1.55 and g.tempo>4: return
		f.ziel=minf(f.ziel,sqrt(maxf(0,7.2*(eigen-g.halb-f.halb-1.28))))

func _radverkehr(f:Fahrer) -> void:
	# Abstand zum Fahrrad halten. An der Querung entscheidet die Zeit bis
	# zum Schnittpunkt, damit vorbeifahrende Räder keine Vollbremsung auslösen.
	if not radwege or f.ort.distance_squared_to(_spielort)>216*216: return
	for rad:Alltag.Tour in radwege.touren:
		var d:=rad.modell.position-f.ort
		if d.length_squared()>47*47: continue
		var vor:=d.dot(f.vor)
		if vor<0: continue
		var richtung:=-rad.modell.basis.z
		var quer:=f.vor.cross(richtung).y
		if absf(quer)<0.42:
			if absf(d.dot(f.vor.cross(Vector3.UP)))>1.64: continue
			var luecke:=vor-f.halb-2.72
			var v:=maxf(0,rad.tempo*f.vor.dot(richtung))
			f.ziel=minf(f.ziel,sqrt(maxf(0,7.2*luecke+v*v)))
			f.grenze=minf(f.grenze,maxf(0,luecke+1.12)/TAKT)
		else:
			var ziel:=d.cross(richtung).y/quer
			var radweg:=d.cross(f.vor).y/quer
			if ziel<0 or radweg< -2.0 or radweg>18: continue
			if radweg>2 and radweg/maxf(0.1,rad.tempo)>ziel/maxf(4,f.tempo)+1.08: continue
			f.ziel=minf(f.ziel,sqrt(maxf(0,7.2*(ziel-f.halb-1.52))))

func _tempo(f: Fahrer) -> void:
	f.tempo=move_toward(f.tempo,f.ziel,TAKT*(2.18 if f.ziel>f.tempo else 6.4))
	f.tempo=minf(f.tempo,f.grenze)
	f.grenze=100.0
	if f.ziel<=0.01 and f.tempo<0.04: f.tempo=0.0

func _ausblenden(f: Fahrer) -> void:
	if f.karre!=null and f.karre.visible:
		f.karre.hide()
		f.karre.collision_layer=0

func parken() -> void:
	for f in _umfeld: _ausblenden(f)
	_umfeld.clear()
	sichtbar=0
	bewegt=0
	wartend=0
	_zuletzt=Vector3.INF
	_warte=0.0

func _besetzt(f: Fahrer,p: Vector3,halb: float,breite: float) -> bool:
	if not p.is_finite(): return false
	var d:=p-f.ort
	return absf(d.dot(f.vor))<halb+f.halb and absf(d.dot(f.vor.cross(Vector3.UP)))<breite

func _entscheiden(sprung: bool) -> void:
	_umfeld.clear()
	for f in _fahrer:
		var abstand:=f.ort.distance_squared_to(_spielort)
		if abstand>395*395:
			_ausblenden(f)
			f.gesperrt=false
			f.meter=fposmod(f.meter+maxf(f.tempo,10.0)*TAKT,f.runde)
			f.ort=f.punkt(0)
			continue
		if sprung or abstand>REICHWEITE*REICHWEITE:
			f.vor=(f.punkt(1.24)-f.punkt(-1.24)).normalized()
			# Nie nach einem Reset, Laden oder Ortswechsel in den
			# Spieler oder in einen schon besetzten Stellplatz setzen.
			f.gesperrt=_besetzt(f,_spielort,3.8,3.75) or _besetzt(f,_wagenort,3,2.24) or _besetzt(f,_busort,6.6,2.46)
			if not f.gesperrt:
				for g in _umfeld:
					if _besetzt(f,g.ort,g.halb+1.6,2.22):
						f.gesperrt=true
						break
		if f.gesperrt:
			_ausblenden(f)
			f.meter=fposmod(f.meter+10.0*TAKT,f.runde)
			f.ort=f.punkt(0)
			continue
		f.ziel=_reise(f)
		var laengs:=absf(_wagenachse.dot(f.vor))
		var quer:=absf(_wagenachse.dot(f.vor.cross(Vector3.UP)))
		_stopp(f,_wagenort,2.48*laengs+quer,1.15+laengs+2.48*quer)
		if _spielort.distance_squared_to(_wagenort)>1.0: _stopp(f,_spielort,0.42,1.52)
		_stopp(f,_busort,6.45,2.40)
		_umfeld.append(f)

	for f in _umfeld:
		_radverkehr(f)
		for g in _umfeld:
			if f!=g: _nachbar(f,g)
	for f in _umfeld:
		_tempo(f)
		f.zuletzt=f.ort
		f.ausgang=f.vor
		f.meter=fposmod(f.meter+f.tempo*TAKT,f.runde)
		f.ort=f.punkt(0)
		f.vor=(f.punkt(1.24)-f.punkt(-1.24)).normalized()
		if f.ort.distance_squared_to(_spielort)>REICHWEITE*REICHWEITE:
			_ausblenden(f)
			continue
		if f.karre==null: _setzen(f)
		f.karre.show()
		f.bremslicht.visible=f.tempo>f.ziel+0.22 or f.tempo<0.31

func fahren(dt: float,ort: Vector3,wagen: Vector3,bus: Vector3) -> void:
	var sprung:=not _zuletzt.is_finite() or _zuletzt.distance_squared_to(ort)>16 or _wagenort.distance_squared_to(wagen)>16
	if sprung:
		_wagenachse=Vector3.RIGHT
	elif wagen.is_finite():
		var weg:=Vector3(wagen.x-_wagenort.x,0,wagen.z-_wagenort.z)
		if weg.length_squared()>0.0001: _wagenachse=weg.normalized()
	_zuletzt=ort
	_spielort=ort
	_wagenort=wagen
	_busort=bus
	_warte+=dt
	if sprung or _warte+0.000001>=TAKT:
		_warte=0.0 if sprung else maxf(0.0,_warte-TAKT)
		_entscheiden(sprung)
	sichtbar=0
	bewegt=0
	wartend=0
	var t:=clampf(_warte/TAKT,0,1)
	for f in _umfeld:
		if f.karre==null or not f.karre.visible: continue
		var p:=f.zuletzt.lerp(f.ort,t)
		var richtung:=f.ausgang.lerp(f.vor,t).normalized()
		f.karre.transform=Transform3D(Basis.looking_at(richtung),p)
		var ebene:=2 if p.distance_squared_to(ort)<70*70 else 0
		if f.karre.collision_layer!=ebene: f.karre.collision_layer=ebene
		sichtbar+=1
		if f.tempo>0.3: bewegt+=1
		else: wartend+=1

func bremsprobe() -> bool:
	# Mit demselben Abstandsregler von 46 km/h hinter dem Riedl
	# zum Stillstand kommen und nach seiner Abfahrt wieder losfahren.
	var f:=Fahrer.new()
	f.kurs=Curve3D.new()
	f.kurs.add_point(Vector3.ZERO)
	f.kurs.add_point(Vector3.FORWARD*120)
	f.runde=f.kurs.get_baked_length()
	f.tempo=12.8
	for i in 100:
		f.ziel=12.8
		_stopp(f,Vector3.FORWARD*37,2.48,2.15)
		_tempo(f)
		f.meter+=f.tempo*TAKT
		f.ort=f.punkt(0)
	var luecke:=37-f.meter-f.halb-2.48
	var steht:=f.tempo<0.01 and luecke>1.0 and luecke<2.0
	for i in 20:
		f.ziel=12.8
		_tempo(f)
	print("BERUFSVERKEHR Abstand ",luecke," m, nach Freigabe ",f.tempo," m/s")
	return steht and f.tempo>4
