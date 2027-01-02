extends Brueckenmodell
const DATEN := preload("res://strecke/rueckweg.json")
const EINSCHNITT := preload("res://strecke/einschnitt.json")
const STAHL := "#777c78"

# Unveränderte Dreiecke behalten ihre Indizes; nur am Gleisrand kommen
# zugeschnittene Dreiecke hinzu. Dieselben Schnitte gelten für die Physik.
static func _indices(idx: PackedInt32Array,weg: Array) -> PackedInt32Array:
	var neu := PackedInt32Array()
	var j := 0
	for i in range(0,idx.size(),3):
		if j<weg.size() and i==int(weg[j])*3:
			j+=1
		else:
			neu.append(idx[i])
			neu.append(idx[i+1])
			neu.append(idx[i+2])
	return neu

# Ecken des vorhandenen Bahnsteigdachs im Stadtmodell. Der LoD-Import zieht
# an dieser Dachkontur bis zum Boden geschlossene Schuppenwände ein.
const DACHKONTUR := [Vector2(-441.96,186.22),Vector2(-438.30,183.89),
	Vector2(-422.78,208.29),Vector2(-417.88,216.15),
	Vector2(-402.26,240.95),Vector2(-405.88,243.45)]

static func _dachkante(p: Vector3) -> bool:
	if p.x < -442.1 or p.x > -402.1 or p.z < 183.7 or p.z > 243.6:
		return false
	var xz := Vector2(p.x,p.z)
	for ecke: Vector2 in DACHKONTUR:
		if xz.distance_squared_to(ecke)<0.008:
			return true
	return false

# Das Dach liegt seit der Geländekorrektur bei 10,99 m (davor 11,14 m), eine zweite Wandlage bei 10,77 m.
static func _schuppenwand(a: Vector3,b: Vector3,c: Vector3) -> bool:
	return _dachkante(a) and minf(a.y,minf(b.y,c.y))<6 and maxf(a.y,maxf(b.y,c.y))>10.5 \
			and _dachkante(b) and _dachkante(c)

static func _oeffne_bahnsteig(e: Dictionary,abschnitte: Array,flaechen: PackedVector3Array) -> PackedVector3Array:
	for i in abschnitte.size():
		if e.abschnitte[i].a != "WandSchuppen":
			continue
		var teil: Dictionary = abschnitte[i]
		var p: PackedVector3Array = teil.pos
		var idx: PackedInt32Array = teil.idx
		var weg := []
		for j in range(0,idx.size(),3):
			if _schuppenwand(p[idx[j]],p[idx[j+1]],p[idx[j+2]]):
				weg.append(j/3)
		if not weg.is_empty():
			teil.idx = _indices(idx,weg)
	var boden := PackedVector3Array()
	for j in range(0,flaechen.size(),3):
		if not _schuppenwand(flaechen[j],flaechen[j+1],flaechen[j+2]):
			boden.append(flaechen[j])
			boden.append(flaechen[j+1])
			boden.append(flaechen[j+2])
	return boden

static func schnitt(e: Dictionary,abschnitte: Array,flaechen: PackedVector3Array) -> PackedVector3Array:
	var patches: Dictionary=EINSCHNITT.data
	if not patches.has(e.id):
		return _oeffne_bahnsteig(e,abschnitte,flaechen) if e.id=="S_N1_P0" else flaechen
	var patch: Dictionary=patches[e.id]
	# Der Einschnitt adressiert Abschnitte ueber ihre Nummer. Passt die Flaechenart nicht,
	# stammt er aus einer aelteren Umwandlung und wuerde fremde Objekte zerschneiden.
	for k: String in patch.mesh:
		if k.to_int() >= abschnitte.size() or e.abschnitte[k.to_int()].a != patch.mesh[k].get("art",""):
			push_error("Bahneinschnitt veraltet (%s, Abschnitt %s): python Tools/baue_bahneinschnitt.py" % [e.id,k])
			return flaechen
	for k: String in patch.mesh:
		var a: Dictionary=abschnitte[k.to_int()]
		var teile: Dictionary=patch.mesh[k]
		var pos: PackedVector3Array=a.pos
		var idx := _indices(a.idx,teile.weg)
		for p: Array in teile.neu:
			idx.append(pos.size())
			pos.append(Vector3(p[0],p[1],p[2]))
		a.pos=pos
		a.idx=idx
	var boden := PackedVector3Array()
	var j := 0
	var weg: Array=patch.kollision.weg
	for i in range(0,flaechen.size(),3):
		if j<weg.size() and i==int(weg[j])*3:
			j+=1
		else:
			boden.append(flaechen[i])
			boden.append(flaechen[i+1])
			boden.append(flaechen[i+2])
	for p: Array in patch.kollision.neu:
		boden.append(Vector3(p[0],p[1],p[2]))
	return _oeffne_bahnsteig(e,abschnitte,boden) if e.id=="S_N1_P0" else boden

# Die Stützpunkte des Gleises laufen von Süd nach Nord mit abnehmendem Z.
# So lässt sich ein Straßenmöbel bereits bei der Platzierung dem Gleis zuordnen.
static func im_lichtraum(ort: Vector3, radius: float) -> bool:
	var gleis: Array = DATEN.data.gleis
	var ende := gleis.size()-1
	if ort.z > gleis[0][2] or ort.z < gleis[ende][2]:
		return false
	var start := 0
	while ende-start > 1:
		var mitte := (start+ende) >> 1
		if gleis[mitte][2] > ort.z:
			start = mitte
		else:
			ende = mitte
	var a := Vector3(gleis[start][0],gleis[start][1],gleis[start][2])
	var b := Vector3(gleis[ende][0],gleis[ende][1],gleis[ende][2])
	var p := a.lerp(b,inverse_lerp(a.z,b.z,ort.z))
	var querabstand := absf(ort.x-p.x)*absf(Vector2(b.x-a.x,b.z-a.z).normalized().y)
	return querabstand < 1.55+radius and ort.y < p.y+3.85 and ort.y+6.0 > p.y


func baue(sektor: Node3D,index: Vector2i) -> void:
	var d: Dictionary=DATEN.data
	if EINSCHNITT.data.get(String(sektor.name),{}).has("bett"):
		_bahnbett(sektor,EINSCHNITT.data[String(sektor.name)].bett)
	if index == Vector2i(-1,0):
		_bahnhofbahnsteig(sektor,d.gleis)
	if index==Vector2i(-2,-1):
		_wartehaus(sektor)
		zugang_fruehlingsweg(sektor,d.weg)
	var schienen: Array[Transform3D]=[]
	var schwellen: Array[Transform3D]=[]
	var rost: Array[Transform3D]=[]
	var holz: Array[Transform3D]=[]
	var metall: Array[Transform3D]=[]
	var grau: Array[Transform3D]=[]
	var vorher := Vector3.ZERO
	var station := 0.0
	var naechste_schwelle := 0.32
	for i in d.gleis.size():
		var p := _punkt(d.gleis[i])
		if i==0:
			vorher=p
			continue
		var strecke := vorher.distance_to(p)
		var hier := _sektor((p+vorher)*0.5)==index
		if hier:
			var n := vorher.direction_to(p).cross(Vector3.UP).normalized()
			for seite: int in [-1,1]:
				var rand := n*seite*0.7175
				schienen.append(_stab(vorher+rand+Vector3.UP*0.12,p+rand+Vector3.UP*0.12,0.069,0.041))
				rost.append(_stab(vorher+rand+Vector3.UP*0.064,p+rand+Vector3.UP*0.064,0.041,0.085))
			while naechste_schwelle<station+strecke:
				var mitte := vorher.lerp(p,(naechste_schwelle-station)/strecke)
				schwellen.append(_stab(mitte-n*1.27,mitte+n*1.27,0.24,0.115))
				naechste_schwelle+=0.65
		else:
			naechste_schwelle+=maxi(0,ceili((station+strecke-naechste_schwelle)/0.65))*0.65
		station+=strecke
		vorher=p
	for eintrag: Array in d.mobiliar:
		var p := _punkt(eintrag[0])
		if _sektor(p)!=index:
			continue
		var basis := Basis(Vector3.UP,eintrag[1])
		var lage := Transform3D(basis,p)
		match String(eintrag[2]):
			"bank":
				for z: float in [-0.16,0.0,0.16]:
					holz.append(lage*Transform3D(Basis.from_scale(Vector3(1.75,0.065,0.14)),Vector3(0,0.45,z)))
				for x: float in [-0.60,0.60]:
					metall.append(lage*_stab(Vector3(x,0.02,0),Vector3(x,0.43,0),0.12,0.26))
				holz.append(lage*Transform3D(Basis.from_scale(Vector3(1.75,0.15,0.06)),Vector3(0,0.77,0.22)))
				for x: float in [-0.6,0.6]:
					metall.append(lage*_stab(Vector3(x,0.36,0.20),Vector3(x,0.79,0.22),0.05,0.06))
			"poller":
				for x: float in [-0.38,0.38]:
					metall.append(lage*_stab(Vector3(x,0,0),Vector3(x,0.75,0),0.052,0.052))
				metall.append(lage*_stab(Vector3(-0.38,0.75,0),Vector3(0.38,0.75,0),0.052,0.052))
			"wegstein":
				# Niedriger Wegstein, auch dort geeignet, wo Baumkronen den Weg überdecken.
				grau.append(lage*Transform3D(Basis.from_scale(Vector3(0.29,0.62,0.22)),Vector3(0,0.28,0)))
			"leuchte":
				metall.append(lage*_stab(Vector3.ZERO,Vector3(0,3.92,0),0.079,0.079))
				metall.append(lage*_stab(Vector3(0,3.9,0),Vector3(0,4.04,-0.50),0.065,0.065))
				grau.append(lage*Transform3D(Basis.from_scale(Vector3(0.26,0.11,0.56)),Vector3(0,4.04,-0.53)))
	for pack: Array in [[schienen,STAHL],[rost,"#76533e"],[schwellen,"#847b6b"],[holz,"#9b7854"],[metall,"#555f60"],[grau,"#a2a195"]]:
		if not pack[0].is_empty():
			_sammelnetz(sektor,pack[0],_material(pack[1]))
	for schild: Array in [
		[Vector3(-465,4.479,-284),0.68,"Herbstweg",1.04],
		[Vector3(-543,13.988,-466),1.25,"Frühlingsweg",1.26],
		[Vector3(-437.45,8.39,190.2),0.49,"Landsberg (Lech)",2.48],
		[Vector3(-560,11.65,-442),-1.31,"Landsberg (Lech) Schule",2.72],
		[Vector3(-1618,27.247,-50),0.22,"Bgm.-Dr.-Hartmann-Straße",2.28]]:
		var p: Vector3=schild[0]
		if _sektor(p)!=index:
			continue
		var tafel := Node3D.new()
		tafel.position=p
		tafel.rotation.y=schild[1]
		sektor.add_child(tafel)
		_quader(tafel,Vector3(0,1.13,0),Vector3(0.056,2.26,0.056),_material(STAHL))
		_quader(tafel,Vector3(0,2.40,0),Vector3(schild[3],0.265,0.056),_material("#2d4d73"))
		for seite: int in [-1,1]:
			var text := Label3D.new()
			text.text=schild[2]
			text.rotation.y=PI if seite<0 else 0.0
			text.position=Vector3(0,2.40,seite*0.034)
			text.font_size=50
			text.pixel_size=0.00295
			text.outline_size=0
			text.visibility_range_end=65
			tafel.add_child(text)

func _pflasterflaeche(netz: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
	# Die Fugen laufen durchgehend parallel zum Gleis, auch über den Rampenknick.
	var laengs := Vector2(0.528,0.849)
	for p: Vector3 in [a,b,c,a,c,d]:
		var xz := Vector2(p.x+425.691,p.z-216.884)
		netz.set_uv(Vector2(xz.dot(laengs),xz.dot(laengs.orthogonal()))/2.4)
		netz.add_vertex(p)


func _bahnsteigausstattung(sektor: Node3D, gleis: Array) -> void:
	var holz: Array[Transform3D] = []
	var eisen: Array[Transform3D] = []
	var hell: Array[Transform3D] = []
	for i: int in [3,9]:
		var p := _punkt(gleis[i])
		var entlang := p.direction_to(_punkt(gleis[i+1]))
		entlang.y = 0
		entlang = entlang.normalized()
		var quer := entlang.cross(Vector3.UP)
		var boden := p+Vector3.UP*0.58+quer*4.67
		for j in 5:
			var brett := boden+quer*(0.095*j-0.18)+Vector3.UP*0.47
			holz.append(_stab(brett-entlang*1.06,brett+entlang*1.06,0.084,0.052))
		for j in 3:
			var brett := boden+quer*(0.21+j*0.020)+Vector3.UP*(0.66+j*0.092)
			holz.append(_stab(brett-entlang*1.06,brett+entlang*1.06,0.048,0.078))
		for d: float in [-0.72,0.72]:
			var fuss := boden+entlang*d
			eisen.append(_stab(fuss-quer*0.19,fuss-quer*0.16+Vector3.UP*0.45,0.05,0.055))
			eisen.append(_stab(fuss+quer*0.15,fuss+quer*0.26+Vector3.UP*0.91,0.05,0.055))
			eisen.append(_stab(fuss-quer*0.20+Vector3.UP*0.42,fuss+quer*0.20+Vector3.UP*0.42,0.057,0.055))
		var block := StaticBody3D.new()
		sektor.add_child(block)
		block.transform = Transform3D(Basis.looking_at(entlang),boden+Vector3.UP*0.39)
		var kasten := BoxShape3D.new()
		kasten.size = Vector3(0.48,0.78,2.12)
		var form := CollisionShape3D.new()
		form.shape = kasten
		block.add_child(form)
	# Dicke der sichtbaren Traufe und gefalzte Untersicht des schmalen Bahnsteigdachs.
	var a := (DACHKONTUR[0]+DACHKONTUR[1])*0.5 as Vector2
	var b := (DACHKONTUR[4]+DACHKONTUR[5])*0.5 as Vector2
	var start := Vector3(a.x,10.98,a.y)
	var ziel := Vector3(b.x,10.98,b.y)
	var quer := start.direction_to(ziel).cross(Vector3.UP)
	hell.append(_stab(start-Vector3.UP*0.042,ziel-Vector3.UP*0.042,4.29,0.085))
	for d: float in [-2.15,2.15]:
		eisen.append(_stab(start+quer*d,ziel+quer*d,0.060,0.19))
	for j in 54:
		var punkt := start.lerp(ziel,(j+0.5)/54.0)-Vector3.UP*0.091
		eisen.append(_stab(punkt-quer*2.13,punkt+quer*2.13,0.019,0.016))
	_sammelnetz(sektor,holz,_material("#a78460"))
	_sammelnetz(sektor,eisen,_material("#61706f"))
	_sammelnetz(sektor,hell,_material("#c4c6b9"))


func _bahnhofbahnsteig(sektor: Node3D, gleis: Array) -> void:
	# Gleis 1: östliche Bahnsteigkante, mit einer flachen Rampe an beiden Enden.
	var deck := SurfaceTool.new()
	deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leitstreifen: Array[Transform3D] = []
	var rippen: Array[Transform3D] = []
	var vorher := PackedVector3Array()
	for i in 17:
		var p := _punkt(gleis[i])
		var n := p.direction_to(_punkt(gleis[i+1])).cross(Vector3.UP).normalized()
		var h := 0.58 * clampf(mini(i,16-i)/2.0,0,1)
		var kante := p+n*1.75+Vector3.UP*h
		var rand := p+n*5.15+Vector3.UP*h
		var reihe := PackedVector3Array([kante,rand])
		if i > 0:
			_pflasterflaeche(deck,vorher[0],vorher[1],rand,kante)
			for paar: Array in [[vorher[0],kante],[rand,vorher[1]]]:
				var a: Vector3 = paar[0]
				var b: Vector3 = paar[1]
				_viereck(deck,a,b,b-Vector3.UP*0.85,a-Vector3.UP*0.85)
			var streifen := n*0.36+Vector3.UP*0.012
			leitstreifen.append(_stab(vorher[0]+streifen,kante+streifen,0.30,0.019))
			for r in 6:
				var steg := streifen+n*(r-2.5)*0.046+Vector3.UP*0.013
				rippen.append(_stab(vorher[0]+steg,kante+steg,0.018,0.012))
		vorher = reihe
	deck.generate_normals()
	var mesh := deck.commit()
	var pflaster := _material("#ffffff",0.91)
	pflaster.albedo_texture = preload("res://strecke/rb69_betonpflaster.png")
	pflaster.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var objekt := _modell(sektor,mesh,pflaster)
	_bahnsteigausstattung(sektor,gleis)
	var profil := mesh.create_trimesh_shape()
	profil.backface_collision = true
	var form := CollisionShape3D.new()
	form.shape = profil
	var body := StaticBody3D.new()
	objekt.add_child(body)
	body.add_child(form)
	_sammelnetz(sektor,leitstreifen,_material("#c5bdab"))
	_sammelnetz(sektor,rippen,_material("#e5dfce"))
	var stuetzen: Array[Transform3D] = []
	var lampen: Array[Transform3D] = []
	var anfang: Vector2 = (DACHKONTUR[0]+DACHKONTUR[1])*0.5
	var ende: Vector2 = (DACHKONTUR[4]+DACHKONTUR[5])*0.5
	var dachachse := Vector3(ende.x-anfang.x,0,ende.y-anfang.y).normalized()
	for i in 8:
		var xz := anfang.lerp(ende,(i+0.5)/8.0)
		var kopf := Vector3(xz.x,10.94,xz.y)
		stuetzen.append(_stab(kopf-Vector3.UP*6.0,kopf,0.13,0.13))
		var quer := dachachse.cross(Vector3.UP)*1.94
		stuetzen.append(_stab(kopf-quer,kopf+quer,0.12,0.16))
		var licht := kopf+quer*0.56-Vector3.UP*0.055
		lampen.append(_stab(licht+dachachse*1.20,licht-dachachse*1.20,0.14,0.05))
	_sammelnetz(sektor,stuetzen,_material("#626f70"))
	_sammelnetz(sektor,lampen,_material("#efe9d6"))


func zugang_fruehlingsweg(sektor: Node3D,weg: Array) -> void:
	# Der Fußweg steigt auf der Ostseite über dem Bahnsteig zum Steg an.
	var deck := SurfaceTool.new()
	var mauer := SurfaceTool.new()
	deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	mauer.begin(Mesh.PRIMITIVE_TRIANGLES)
	var innen := PackedVector3Array()
	var aussen := PackedVector3Array()
	var gelaender: Array[Transform3D]=[]
	for i in range(1,weg.size()-1):
		var p := _punkt(weg[i])
		if p.z> -444.0 or p.z< -466.0 or p.x< -555.0 or p.x> -543.0:
			continue
		var richtung := _punkt(weg[i-1]).direction_to(_punkt(weg[i+1]))
		var n := Vector3(-richtung.z,0,richtung.x).normalized()*0.81
		innen.append(p-n+Vector3.UP*0.035)
		aussen.append(p+n+Vector3.UP*0.035)
	for i in range(1,innen.size()):
		var a := innen[i-1]
		var b := innen[i]
		var c := aussen[i]
		var d := aussen[i-1]
		_viereck(deck,a,b,c,d)
		for seite in [[a,b],[c,d]]:
			var v: Vector3=seite[0]
			var w: Vector3=seite[1]
			_viereck(mauer,v,w,w-Vector3.UP*2.82,v-Vector3.UP*2.82)
		gelaender.append(_stab(a+Vector3.UP*0.99,b+Vector3.UP*0.99,0.052,0.045))
		gelaender.append(_stab(a+Vector3.UP*0.50,b+Vector3.UP*0.50,0.032,0.030))
		gelaender.append(_stab(a,a+Vector3.UP*0.99,0.050,0.047))
	deck.generate_normals()
	mauer.generate_normals()
	var mesh := deck.commit()
	var boden := _modell(sektor,mesh,_material("#aa9f88"))
	boden.name="ZugangFruehlingsweg"
	var body := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var profil := mesh.create_trimesh_shape()
	profil.backface_collision=true
	form.shape=profil
	body.add_child(form)
	boden.add_child(body)
	for i in range(1,innen.size()):
		var a := innen[i-1]
		var b := innen[i]
		var profil_zaun := _stab(a+Vector3.UP*0.49,b+Vector3.UP*0.49,0.063,0.98)
		var handlauf := CollisionShape3D.new()
		var zaun := BoxShape3D.new()
		zaun.size=profil_zaun.basis.get_scale()
		handlauf.shape=zaun
		handlauf.transform=Transform3D(profil_zaun.basis.orthonormalized(),profil_zaun.origin)
		body.add_child(handlauf)
	_modell(sektor,mauer.commit(),_material("#a49e8d"))
	_sammelnetz(sektor,gelaender,_material("#627176"))


func _wartehaus(sektor: Node3D) -> void:
	var ort := Node3D.new()
	ort.name="WartehausSchule"
	ort.position=Vector3(-558.55,11.50,-449.0)
	ort.rotation.y=-1.31
	sektor.add_child(ort)
	var blau := _material("#58748d",0.55,0.30)
	var aluminium := _material("#9ba8aa",0.45,0.40)
	var glas := _material("#8db5bb")
	glas.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glas.albedo_color=Color(0.55,0.73,0.77,0.26)
	_quader(ort,Vector3(0,2.48,0),Vector3(4.94,0.15,1.52),blau)
	for x: float in [-2.30,0,2.30]:
		_quader(ort,Vector3(x,1.19,-0.63),Vector3(0.07,2.53,0.07),blau)
	for x: float in [-1.15,1.15]:
		_quader(ort,Vector3(x,1.26,-0.63),Vector3(2.22,2.10,0.040),glas)
		_quader(ort,Vector3(x,1.40,-0.59),Vector3(2.22,0.032,0.021),aluminium)
	for x: float in [-2.30,2.30]:
		_quader(ort,Vector3(x,1.18,0.58),Vector3(0.063,2.51,0.063),blau)
		_quader(ort,Vector3(x,1.26,0),Vector3(0.040,2.10,1.18),glas)
	_quader(ort,Vector3(0.55,0.49,-0.28),Vector3(2.64,0.09,0.44),aluminium)
	for x: float in [-0.39,1.51]:
		_quader(ort,Vector3(x,0.24,-0.28),Vector3(0.09,0.56,0.27),blau)
	_quader(ort,Vector3(-1.52,1.48,-0.58),Vector3(0.86,1.08,0.085),aluminium)
	_quader(ort,Vector3(-1.52,1.48,-0.525),Vector3(0.76,0.96,0.025),_material("#efe9cb"))
	for i in 11:
		_quader(ort,Vector3(-1.53,1.82-i*0.065,-0.507),Vector3(0.63,0.016,0.01),blau)
	var collision := StaticBody3D.new()
	ort.add_child(collision)
	for seite in [Vector4(0,-0.63,4.68,0.07),Vector4(-2.30,0,0.07,1.23),Vector4(2.30,0,0.07,1.23)]:
		var wand := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size=Vector3(seite.z,2.43,seite.w)
		wand.shape=box
		wand.position=Vector3(seite.x,1.20,seite.y)
		collision.add_child(wand)
	for p: Vector3 in [Vector3(-565.9,12.46,-421.8),Vector3(-555.7,11.33,-458.4)]:
		_quader(sektor,p+Vector3.UP*2.43,Vector3(0.093,4.97,0.093),aluminium)
		_quader(sektor,p+Vector3(-0.44,4.86,0),Vector3(0.96,0.095,0.19),blau)


func _bahnbett(sektor: Node3D,profile: Array) -> void:
	var flaeche := SurfaceTool.new()
	flaeche.begin(Mesh.PRIMITIVE_TRIANGLES)
	for paar: Array in profile:
		var a: Array=paar[0]
		var b: Array=paar[1]
		var rampe: bool=a[6][0]-a[2][0]>1.05 or b[6][0]-b[2][0]>1.05
		for i in range(1,a.size()):
			var farbe := Color("#897966")
			if i==1 or i==7:
				farbe=Color("#817951")
			elif rampe and i in [3,4,6]:
				farbe=Color("#a39b8b")
			elif rampe and i==5:
				farbe=Color("#ded8b7")
			flaeche.set_color(farbe.srgb_to_linear())
			_viereck(flaeche,_punkt(a[i-1]),_punkt(b[i-1]),_punkt(b[i]),_punkt(a[i]))
	flaeche.generate_normals()
	var mesh := flaeche.commit()
	var mat := ShaderMaterial.new()
	mat.shader=preload("res://shader/stegbelag.gdshader")
	mat.set_shader_parameter("gleisbett",true)
	var netz := _modell(sektor,mesh,mat)
	netz.name="Bahneinschnitt"
	var body := StaticBody3D.new()
	var form := CollisionShape3D.new()
	var grund := mesh.create_trimesh_shape()
	grund.backface_collision=true
	form.shape=grund
	body.add_child(form)
	netz.add_child(body)

func _punkt(p: Array) -> Vector3:
	return Vector3(p[0],p[1],p[2])

func _sektor(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/500),floori(p.z/500))
