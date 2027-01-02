extends Brueckenmodell
## Sommeransicht des Inselbads. Umrisse und Standorte aus OpenStreetMap,
## mit dem DOP des Projekts abgeglichen. Die Außenkanten folgen der Spielkollision.
const DATEN := preload("res://strecke/inselbad.json")
const STAHL := "#aab8b7"
const HOLZ := "#947450"
const LACK := "#386866"
const PLATZMITTE := Vector3(-265,0,-134)
const LAENGS := Vector3(0.77002156,0,0.63801786)
const QUER := Vector3(0.63801786,0,-0.77002156)
const ALTWEGE := ["Road","Markierung","Bordstein","Sidewalk","Gehweg"]
var _teile := {}
var _lage := Transform3D.IDENTITY
var _ortsteil: Node3D
var _einbauten := StaticBody3D.new()


## Der Import hat den Fußweg am Bad als Fahrbahn mit beidseitigen Bordsteinen
## extrudiert. Nur die zu diesen Abschnitten gehörenden Kollisionsdreiecke
## im Vorplatz ausschneiden. Das Gelände darunter bleibt begehbar.
static func merke_wege(punkte: PackedVector3Array,idx: PackedInt32Array,kandidaten: Dictionary) -> void:
	for i in range(0,idx.size(),3):
		var a := punkte[idx[i]]
		var b := punkte[idx[i+1]]
		var c := punkte[idx[i+2]]
		var lo := a.min(b).min(c)
		var hi := a.max(b).max(c)
		if hi.x< -291 or lo.x> -243 or hi.z< -159 or lo.z> -112:
			continue
		kandidaten[Vector3i(((a+b+c)*100.0).round())]=true


# Die alten Geländedreiecke liegen teils nur Zentimeter unter dem Wasser.
# Zuerst die konvexen Teile aus dem Gelände ausschneiden. Das erhält auch
# beim eingezogenen Rand des Wellenbeckens den trockenen Streifen daneben.
static func _ausschnitte() -> Array:
	var teile := []
	for d: Dictionary in DATEN.data.becken.values():
		var umriss := PackedVector2Array()
		for p: Array in d.ecken:
			umriss.append(Vector2(p[0],p[1]))
		for teil: PackedVector2Array in Geometry2D.decompose_polygon_in_convex(umriss):
			var kontur: Array[Plane] = []
			var mitte := Vector2.ZERO
			var rect := Rect2(teil[0], Vector2.ZERO)
			for punkt in teil:
				mitte += punkt / teil.size()
				rect = rect.expand(punkt)
			for i in teil.size():
				var a := teil[i]
				var k := teil[(i+1)%teil.size()]-a
				var n := k.orthogonal().normalized()
				if n.dot(mitte-a) > 0.0: n = -n
				kontur.append(Plane(Vector3(n.x,0,n.y),n.dot(a)))
			teile.append([rect,kontur,float(d.pegel)])
	return teile


static func _schneide_becken(dreieck: PackedVector3Array, rest: PackedVector3Array, teile: Array, start: int) -> void:
	var a := dreieck[0]
	var b := dreieck[1]
	var c := dreieck[2]
	var feld := Rect2(Vector2(a.x,a.z),Vector2.ZERO).expand(Vector2(b.x,b.z)).expand(Vector2(c.x,c.z))
	for i in range(start,teile.size()):
		var grenzen: Rect2 = teile[i][0]
		var h: float = teile[i][2]
		if not grenzen.intersects(feld) or minf(a.y,minf(b.y,c.y)) > h+0.25 or maxf(a.y,maxf(b.y,c.y)) < h-4.5:
			continue
		var innen := dreieck
		for e: Plane in teile[i][1]:
			if innen.size()<3: break
			var aussen := Geometry3D.clip_polygon(innen,-e)
			for j in range(1,aussen.size()-1):
				if (aussen[j]-aussen[0]).cross(aussen[j+1]-aussen[0]).length_squared() < 0.00000001:
					continue
				_schneide_becken(PackedVector3Array([aussen[0],aussen[j],aussen[j+1]]),rest,teile,i+1)
			innen = Geometry3D.clip_polygon(innen,e)
		return
	rest.append_array(dreieck)


static func freier_platz(p: PackedVector3Array,kandidaten: Dictionary) -> PackedVector3Array:
	var teile := _ausschnitte()
	var bad: Rect2 = teile[0][0]
	for teil: Array in teile:
		bad = bad.merge(teil[0])
	var ergebnis := PackedVector3Array()
	var ebenen := [Plane(LAENGS,PLATZMITTE+LAENGS*16.5),Plane(-LAENGS,PLATZMITTE-LAENGS*21.5),
		Plane(QUER,PLATZMITTE+QUER*6.7),Plane(-QUER,PLATZMITTE-QUER*10.4)]
	for i in range(0,p.size(),3):
		var a := p[i]
		var b := p[i+1]
		var c := p[i+2]
		if maxf(a.x,maxf(b.x,c.x)) >= bad.position.x and minf(a.x,minf(b.x,c.x)) <= bad.end.x and \
				maxf(a.z,maxf(b.z,c.z)) >= bad.position.y and minf(a.z,minf(b.z,c.z)) <= bad.end.y:
			_schneide_becken(PackedVector3Array([a,b,c]),ergebnis,teile,0)
			continue
		if not kandidaten.has(Vector3i(((a+b+c)*100.0).round())):
			ergebnis.append(a)
			ergebnis.append(b)
			ergebnis.append(c)
			continue
		var innen := PackedVector3Array([a,b,c])
		for e: Plane in ebenen:
			if innen.is_empty():
				break
			var rest := Geometry3D.clip_polygon(innen,-e)
			for j in range(1,rest.size()-1):
				ergebnis.append(rest[0])
				ergebnis.append(rest[j])
				ergebnis.append(rest[j+1])
			innen=Geometry3D.clip_polygon(innen,e)
	return ergebnis


func baue(sektor: Node3D,platzmaterial: Material) -> void:
	var d: Dictionary=DATEN.data
	_ortsteil=Node3D.new()
	_ortsteil.name="Inselbad"
	sektor.add_child(_ortsteil)
	_einbauten.name="Einbauten"
	_ortsteil.add_child(_einbauten)
	_anschluesse(d.anschluesse,platzmaterial)
	for art: String in d.becken:
		_becken(art,d.becken[art])
	_kasse(_punkt(d.kasse))
	_vorplatz(d.vorplatzgruen)
	for reihe: Array in d.radreihen:
		for i in reihe.size():
			_radplatz(_punkt(reihe[i]),i,reihe.size())
	_strand(d)
	var betrieb := preload("res://scripts/badbetrieb.gd").new()
	_ortsteil.add_child(betrieb)
	betrieb.oeffne(d)
	for farbe: String in _teile:
		var m := _material(farbe,0.35,0.54) if farbe==STAHL else _material(farbe)
		_sammelnetz(_ortsteil,_teile[farbe],m)
		(_ortsteil.get_child(-1) as MultiMeshInstance3D).visibility_range_end=175
	for i in d.wege.size():
		var route := PackedVector3Array()
		for p: Array in d.wege[i]:
			route.append(_punkt(p)+Vector3.UP*0.04)
		var gast := Passant.new()
		gast.name="Badegast%d"%i
		gast.farbe=143+i*9
		gast.tempo_ms=1.12+0.09*i
		gast.halt_am_ziel=Vector2(2.5,6.0)
		gast.weg.setze(route,false)
		gast.weg.bewege(2.2+i*2.1)
		gast.add_to_group("inselbad_gaeste")
		_ortsteil.add_child(gast)


func _punkt(p: Array) -> Vector3:
	return Vector3(p[0],p[1],p[2])


func _teil(t: Transform3D,ton: String) -> void:
	if not _teile.has(ton):
		var gruppe: Array[Transform3D]=[]
		_teile[ton]=gruppe
	_teile[ton].append(_lage*t)


func _box(p: Vector3,masse: Vector3,ton: String) -> void:
	_teil(Transform3D(Basis.from_scale(masse),p),ton)


func _rohr(a: Vector3,b: Vector3,d: float,ton: String) -> void:
	_teil(_stab(a,b,d,d),ton)


func _fest(p: Vector3,masse: Vector3) -> void:
	var form := BoxShape3D.new()
	form.size=masse
	var koll := CollisionShape3D.new()
	koll.shape=form
	koll.transform=_lage*Transform3D(Basis.IDENTITY,p)
	_einbauten.add_child(koll)


func _text(titel: String,p: Vector3,groesse: float,tinte := Color("#f8f1de")) -> void:
	var label := Label3D.new()
	label.text=titel
	label.font_size=56
	label.pixel_size=groesse/56.0
	label.modulate=tinte
	label.outline_size=0
	label.transform=_lage*Transform3D(Basis.IDENTITY,p)
	label.visibility_range_end=75
	_ortsteil.add_child(label)


func _anschluesse(streifen: Array,platzmaterial: Material) -> void:
	var oberflaeche := SurfaceTool.new()
	oberflaeche.begin(Mesh.PRIMITIVE_TRIANGLES)
	for band: Array in streifen:
		for i in range(1,band.size()):
			var a := _punkt(band[i-1][0])
			var b := _punkt(band[i][0])
			var c := _punkt(band[i][1])
			var d := _punkt(band[i-1][1])
			if (b-a).cross(c-a).y<0.0:
				_viereck(oberflaeche,a,b,c,d)
			else:
				_viereck(oberflaeche,a,d,c,b)
	_belag(oberflaeche,platzmaterial,"Gehweganschluesse")


func _belag(flaeche: SurfaceTool,material: Material,titel: String) -> void:
	flaeche.generate_normals()
	var mesh := flaeche.commit()
	var boden := _modell(_ortsteil,mesh,material)
	boden.name=titel
	var physik := StaticBody3D.new()
	var koll := CollisionShape3D.new()
	var form := mesh.create_trimesh_shape()
	form.backface_collision=true
	koll.shape=form
	physik.add_child(koll)
	boden.add_child(physik)


func _becken(art: String,d: Dictionary) -> void:
	_lage=Transform3D.IDENTITY
	var h := float(d.pegel)
	var umgang := SurfaceTool.new()
	umgang.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring: Array=d.ring
	for i in ring.size():
		var a: Array=ring[i]
		var b: Array=ring[(i+1)%ring.size()]
		var innen := Vector3(a[0],h,a[1])
		var ende := Vector3(b[0],h,b[1])
		var na := Vector3(a[2],0,a[3])
		var nb := Vector3(b[2],0,b[3])
		var aussen := innen+na*2.0
		var ziel := ende+nb*2.0
		aussen.y=a[4]+0.035
		ziel.y=b[4]+0.035
		_viereck(umgang,innen,ende,ende+nb*0.55,innen+na*0.55)
		_viereck(umgang,innen+na*0.55,ende+nb*0.55,ziel,aussen)
		_teil(_stab(innen.lerp(innen+na*0.13,0.5)+Vector3.UP*0.012,ende+nb*0.065+Vector3.UP*0.012,0.13,0.040),STAHL)
	_belag(umgang,_material("#c4c3b6"),art+"Umgang")
	var polygon := PackedVector2Array()
	for p: Array in d.ecken:
		polygon.append(Vector2(p[0],p[1]))
	var wasser := SurfaceTool.new()
	wasser.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wanne := PackedVector3Array()
	var tiefe := 0.38 if art=="Kinder" else (3.85 if art=="Springer" else 1.95)
	for j in Geometry2D.triangulate_polygon(polygon):
		wasser.set_normal(Vector3.UP)
		wasser.add_vertex(Vector3(polygon[j].x,h-0.085,polygon[j].y))
		wanne.append(Vector3(polygon[j].x,h-tiefe,polygon[j].y))
	# Eine geschlossene Wanne hält auch unter der Treppe und bei der Landung
	# nach einem Sprung. Der Umgang bleibt der einzige begehbare obere Rand.
	for i in polygon.size():
		var p := polygon[i]
		var q := polygon[(i+1)%polygon.size()]
		var a := Vector3(p.x,h,p.y)
		var b := Vector3(q.x,h,q.y)
		var t := Vector3.DOWN*tiefe
		wanne.append_array(PackedVector3Array([a,b,b+t,a,b+t,a+t]))
	var form := ConcavePolygonShape3D.new()
	form.set_faces(wanne)
	form.backface_collision = true
	var koll := CollisionShape3D.new()
	koll.shape = form
	_einbauten.add_child(koll)
	var mat := ShaderMaterial.new()
	mat.shader=preload("res://shader/badewasser.gdshader")
	mat.set_shader_parameter("welle",1.0 if art=="Wellen" else 0.0)
	mat.set_shader_parameter("sportbecken",art=="Sport")
	_modell(_ortsteil,wasser.commit(),mat).name=art+"Wasser"
	if art=="Sport":
		_bahnen(polygon,h)


func _bahnen(p: PackedVector2Array,h: float) -> void:
	var a := Vector3(p[0].x,h,p[0].y)
	var b := Vector3(p[1].x,h,p[1].y)
	var quer := Vector3(p[3].x-p[0].x,0,p[3].y-p[0].y)
	var breite := quer.length()
	var achse := a.direction_to(b)
	var bahn := Basis(achse,Vector3.UP,achse.cross(Vector3.UP))
	for i in 8:
		var start := a+quer*((i+0.5)/8)
		_lage=Transform3D(bahn,start-achse*0.50)
		_box(Vector3(0,0.22,0),Vector3(0.34,0.44,0.35),STAHL)
		_box(Vector3(0,0.47,0),Vector3(0.70,0.082,0.58),"#346b84")
	_lage=Transform3D.IDENTITY
	for i in range(1,8):
		var start := a+quer*(i/8.0)-Vector3.UP*0.060
		for j in 92:
			var l := start+achse*a.distance_to(b)*(j/92.0)
			var r := start+achse*a.distance_to(b)*((j+1)/92.0)
			var ton := "#b75747" if j<9 or j>=83 else ("#e7dcb9" if j%4<2 else "#497990")
			_teil(_stab(l,r,0.083,0.077),ton)
	# Ein- und Ausstieg im Winkel der südlichen Stirnseite.
	_lage=Transform3D(bahn,b+quer*(1.0-0.85/breite))
	for j in 8:
		var oberkante := -j*0.17
		var mitte := Vector3(-0.19-j*0.37,oberkante-0.1,0)
		_box(mitte,Vector3(0.38,0.20,1.0),"#a9b8b3")
		_fest(mitte,Vector3(0.38,0.20,1.0))
	for z: float in [-0.55,0.55]:
		_rohr(Vector3(-0.2,0,z),Vector3(-0.2,0.76,z),0.04,STAHL)
		_rohr(Vector3(-0.2,0.76,z),Vector3(-2.9,-0.52,z),0.04,STAHL)


func _kasse(p: Vector3) -> void:
	_lage=Transform3D(Basis(Vector3.UP,2.395),p)
	# Die helle Eingangsspange rahmt die zurückgesetzte Kasse und die Glastüren.
	var weiss := "#dfddd2"
	var metall := "#575c63"
	# Im Foto liegt über dem Glasportal eine durchlaufende Galerie im Schatten.
	_box(Vector3(0,4.59,0.42),Vector3(17.1,1.76,0.16),"#4c5050")
	_box(Vector3(0,3.86,1.0),Vector3(17.4,0.40,1.72),weiss)
	_box(Vector3(0,5.65,1.05),Vector3(17.66,0.16,1.92),weiss)
	for x: float in [-8.35,-4.16,0.00,4.16,8.35]:
		_box(Vector3(x,4.78,1.50),Vector3(0.23,1.66,0.26),weiss)
	for y: float in [4.21,4.36,4.52]:
		_box(Vector3(0,y,1.69),Vector3(17.22,0.031,0.046),metall)
	for i in 14:
		_box(Vector3(-8.34+i*1.28,4.29,1.70),Vector3(0.035,0.51,0.04),metall)
	_box(Vector3(0,2.19,0.0),Vector3(11.8,3.75,0.42),weiss)
	_fest(Vector3(0,2.19,0.0),Vector3(11.8,3.75,0.42))
	for seite: float in [-1.0,1.0]:
		_box(Vector3(seite*4.52,2.65,0.23),Vector3(2.74,0.66,0.08),"#35484b")
		for j in 3:
			_box(Vector3(seite*(3.5+j*0.94),2.65,0.28),Vector3(0.047,0.69,0.065),metall)
		_box(Vector3(seite*4.52,3.13,0.35),Vector3(2.78,0.09,0.50),weiss)
	_box(Vector3(0,2.32,0.26),Vector3(5.80,2.67,0.10),"#3e4947")
	_box(Vector3(0,1.93,0.34),Vector3(5.64,1.80,0.08),"#bba784")
	# Podest, vier Blockstufen und seitliche Rampe bis zum Platzgefälle.
	_box(Vector3(0,0.45,1.32),Vector3(6.30,1.06,2.24),"#b9b7ac")
	_fest(Vector3(0,0.45,1.32),Vector3(6.30,1.06,2.24))
	for i in 4:
		var h := 0.98-0.13*(i+1)
		var m := Vector3(-0.95,h*0.5,2.44+(i+0.5)*0.48)
		_box(m,Vector3(4.40,h,0.48),"#a9a79e")
		_box(m+Vector3(0,h*0.5-0.014,0.226),Vector3(4.40,0.028,0.032),"#d0cbbc")
		_fest(m,Vector3(4.40,h,0.48))
	var a := Vector3(2.20,0.98,2.44)
	var b := Vector3(2.20,0.78,6.12)
	var rampe := _stab(a-Vector3.UP*0.06,b-Vector3.UP*0.06,1.90,0.12)
	_teil(rampe,"#aba99f")
	var form := CollisionShape3D.new()
	var kasten := BoxShape3D.new()
	kasten.size=rampe.basis.get_scale()
	form.shape=kasten
	form.transform=_lage*Transform3D(rampe.basis.orthonormalized(),rampe.origin)
	_einbauten.add_child(form)
	for x: float in [-3.05,1.24,3.10]:
		var ende := 4.45 if x<0 else 6.05
		var h := 0.46 if x<0 else 0.78
		for j in 5:
			var f := j/4.0
			var fuss := Vector3(x,lerpf(0.98,h,f),lerpf(2.34,ende,f))
			_rohr(fuss,fuss+Vector3.UP*0.95,0.040,metall)
		for hoehe: float in [0.48,0.95]:
			_rohr(Vector3(x,0.98+hoehe,2.34),Vector3(x,h+hoehe,ende),0.048,metall)
	# Transparente Seitenscheiben, Durchgang in der Mitte und hinterleuchtete Blende.
	for x: float in [-2.82,-1.70,0.10,1.57,2.83]:
		_box(Vector3(x,2.27,1.45),Vector3(0.055,2.56,0.07),metall)
	for daten: Vector2 in [Vector2(-2.25,1.06),Vector2(2.18,1.18)]:
		var glas := _quader(_ortsteil,_lage*Vector3(daten.x,2.30,1.45),Vector3(daten.y,2.46,0.035),_material("#87b4b5"))
		glas.rotation.y=2.395
		var material := glas.material_override as StandardMaterial3D
		material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color=Color(0.60,0.79,0.80,0.25)
		_box(Vector3(daten.x,1.99,1.49),Vector3(daten.y,0.12,0.018),weiss)
	_box(Vector3(-0.81,1.88,1.30),Vector3(1.73,0.13,0.44),"#aebaba")
	_box(Vector3(-0.81,1.42,1.17),Vector3(1.73,0.85,0.12),"#8c8f84")
	_box(Vector3(-1.40,2.05,1.18),Vector3(0.32,0.25,0.12),"#34454a")
	_box(Vector3(0.44,1.62,0.87),Vector3(0.22,1.20,0.36),metall)
	_box(Vector3(0.44,2.24,0.89),Vector3(0.19,0.045,0.26),"#5cae94")
	for x: float in [-2.52,-2.00]:
		_box(Vector3(x,2.54,1.50),Vector3(0.39,0.54,0.018),"#f1eee3")
		_box(Vector3(x,2.62,1.52),Vector3(0.34,0.23,0.012),"#5794a4" if x< -2.4 else "#c38557")
	_box(Vector3(0,3.58,1.04),Vector3(6.40,0.14,2.22),weiss)
	_box(Vector3(0,3.62,2.12),Vector3(6.48,0.46,0.12),weiss)
	_text("Willkommen im Inselbad",Vector3(0,3.62,2.20),0.315,Color("#263d46"))
	_box(Vector3(2.18,2.42,1.52),Vector3(0.92,0.83,0.04),"#f3eddf")
	_text("INSELBAD",Vector3(2.18,2.68,1.55),0.13,Color("#2b6472"))
	_text("Eintritt",Vector3(2.18,2.45,1.55),0.10,Color("#29434a"))
	for i in 3:
		_box(Vector3(2.16,2.30-i*0.062,1.55),Vector3(0.62-i*0.075,0.020,0.01),"#8d9b98")
	for x: float in [-1.26,1.06]:
		_box(Vector3(x,3.49,1.25),Vector3(0.80,0.033,0.16),"#fff0ce")


func _vorplatz(standorte: Array) -> void:
	var busch := Moebel.modell("Strauch")
	var pflanzen := {"Strauch":[]}
	for i in standorte.size():
		_lage=Transform3D(Basis(Vector3.UP,2.395),_punkt(standorte[i]))
		_box(Vector3(0,0.20,0),Vector3(1.20,0.40,0.64),HOLZ)
		_box(Vector3(0,0.405,0),Vector3(1.12,0.03,0.57),"#5f5348")
		_fest(Vector3(0,0.20,0),Vector3(1.20,0.40,0.64))
		if busch!=null:
			var grenzen := busch.get_aabb()
			var basis := Basis(Vector3.UP,i*0.45).scaled_local(Vector3(1.03,0.5+0.10*(i%3),0.60)/grenzen.size)
			var fuss := Vector3(grenzen.get_center().x,grenzen.position.y,grenzen.get_center().z)
			pflanzen.Strauch.append(_lage*Transform3D(basis,Vector3.UP*0.41-basis*fuss))
	if not pflanzen.Strauch.is_empty():
		Moebel.stelle_modelle(_ortsteil,pflanzen,100)


func _radplatz(p: Vector3,i: int,anzahl: int) -> void:
	_lage=Transform3D(Basis(Vector3.UP,-0.44),p)
	for z: float in [-0.37,0.37]:
		_rohr(Vector3(0,-0.07,z),Vector3(0,0.72,z),0.045,STAHL)
	_rohr(Vector3(0,0.72,-0.37),Vector3(0,0.72,0.37),0.045,STAHL)
	_fest(Vector3(0,0.37,0),Vector3(0.045,0.74,0.79))
	if (i+anzahl)%3==0:
		return
	var ton: String=["#486678","#9f5d4f","#425a4c","#a58d5c"][(i+anzahl)%4]
	_lage=_lage.translated_local(Vector3(0.19,0.0,0.05*(i%4)))
	_fest(Vector3(0,0.47,0),Vector3(0.13,0.76,1.58))
	for z: float in [-0.58,0.52]:
		var mitte := Vector3(0,0.35,z)
		for j in 16:
			var a := Vector3(0,cos(j*TAU/16),sin(j*TAU/16))
			var b := Vector3(0,cos((j+1)*TAU/16),sin((j+1)*TAU/16))
			_rohr(mitte+a*0.33,mitte+b*0.33,0.047,"#363937")
			if j%2==0:
				_rohr(mitte,mitte+a*0.315,0.011,STAHL)
	var tretlager := Vector3(0,0.36,-0.10)
	var sattel := Vector3(0,0.88,-0.26)
	var kopf := Vector3(0,0.78,0.37)
	for rad: Vector3 in [Vector3(0,0.35,-0.58),kopf,sattel]:
		_rohr(tretlager,rad,0.042,ton)
	_rohr(sattel,Vector3(0,0.35,-0.58),0.032,ton)
	_rohr(sattel,kopf,0.041,ton)
	_rohr(Vector3(0,0.35,0.52),kopf+Vector3.UP*0.20,0.034,STAHL)
	_rohr(kopf+Vector3(-0.23,0.20,0),kopf+Vector3(0.23,0.20,0),0.035,STAHL)
	_box(sattel+Vector3.UP*0.025,Vector3(0.16,0.068,0.23),"#473c34")


func _strand(d: Dictionary) -> void:
	_lage=Transform3D(Basis(Vector3.UP,1.5),_punkt(d.tafel))
	for x: float in [-0.55,0.55]:
		_box(Vector3(x,0.96,0),Vector3(0.088,1.99,0.088),HOLZ)
	_box(Vector3(0,1.43,0.03),Vector3(1.32,0.88,0.10),LACK)
	_text("LECHSTRAND",Vector3(0,1.68,0.086),0.147)
	_text("Kiesufer  ·  Inselbad",Vector3(0,1.43,0.087),0.083)
	for i in 4:
		_box(Vector3(-0.28+i*0.17,1.20,0.087),Vector3(0.17,0.03,0.016),"#bad5cf")
	for ort: Array in d.strandbank:
		_lage=Transform3D(Basis(Vector3.UP,-1.0),_punkt(ort))
		for x: float in [-0.61,0.61]:
			_box(Vector3(x,0.21,0),Vector3(0.105,0.43,0.43),STAHL)
		for z: float in [-0.17,0.0,0.17]:
			_box(Vector3(0,0.46,z),Vector3(1.81,0.06,0.14),HOLZ)
		for x: float in [-0.61,0.61]:
			_box(Vector3(x,0.62,0.22),Vector3(0.053,0.52,0.05),STAHL)
		_box(Vector3(0,0.78,0.22),Vector3(1.82,0.16,0.055),HOLZ)
		_fest(Vector3(0,0.235,0),Vector3(1.82,0.47,0.48))
	var lagen := {"Strauch":[]}
	var busch := Moebel.modell("Strauch")
	if busch!=null:
		var box := busch.get_aabb()
		for i: int in d.ufergruen.size():
			var ort := _punkt(d.ufergruen[i])
			var skala := Vector3(1.35+0.36*(i%3),0.63+0.20*(i%4),1.32)/box.size
			var basis := Basis(Vector3.UP,i*1.85).scaled_local(skala)
			lagen.Strauch.append(Transform3D(basis,ort-basis*Vector3(box.get_center().x,box.position.y,box.get_center().z)))
		Moebel.stelle_modelle(_ortsteil,lagen,150)
	var baeume := {}
	for i: int in d.baeume.size():
		var art: String=["Baum_Ahorn","Baum_Birke","Baum_Linde"][i%3]
		var netz := Moebel.modell(art)
		if netz==null:
			continue
		var box := netz.get_aabb()
		var h := 5.8+0.65*(i%6)
		var w := h*(0.46 if i%3==1 else 0.65)
		var basis := Basis(Vector3.UP,i*2.11).scaled_local(Vector3(w,h,w)/box.size)
		if not baeume.has(art):
			baeume[art]=[]
		var fuss := Vector3(box.get_center().x,box.position.y,box.get_center().z)
		baeume[art].append(Transform3D(basis,_punkt(d.baeume[i])-basis*fuss))
	Moebel.stelle_modelle(_ortsteil,baeume,225)
	_liegetuecher(d.wiese)


## Schmale Stoffbahnen folgen auch auf der geneigten Wiese dem Geländeverlauf.
func _liegetuecher(tuecher: Array) -> void:
	var stoff := SurfaceTool.new()
	stoff.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in tuecher.size():
		var reihen: Array=tuecher[i]
		var farbe: Color=[Color("#af7665"),Color("#759493"),Color("#a6966e"),Color("#79879f")][i%4]
		for j in range(1,reihen.size()):
			var garn := Color("#e3d7b9") if j==2 or j==reihen.size()-2 else farbe
			stoff.set_color(garn.srgb_to_linear())
			for k in range(1,reihen[j].size()):
				var a := _punkt(reihen[j-1][k-1])
				var b := _punkt(reihen[j-1][k])
				var c := _punkt(reihen[j][k])
				var d := _punkt(reihen[j][k-1])
				_viereck(stoff,a,b,c,d)
	stoff.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	var modell := _modell(_ortsteil,stoff.commit(),material)
	modell.name="Badetuecher"
	modell.position.y=0.012
	modell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
