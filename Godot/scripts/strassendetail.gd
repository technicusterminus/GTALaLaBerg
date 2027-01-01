extends Node
## Kleinkram am Straßenrand: Tonnen, Verteilerkästen, Kisten, Kartons, Säcke und Kleinmüll.
## Große Teile lehnen an echten Hauswänden: Ein Strahl vom Straßennetz sucht die Wand, danach
## müssen Boden, Türen, Fahrbahn und Platzbedarf passen. Kleinmüll liegt an der Bordkante.
## Was kein Fundament hat, fliegt beim Anfahren weg.

## Breite, Höhe, Tiefe und Sichtweite. "fest" bleibt beim Anfahren stehen.
const ARTEN := {
	"Tonne": [Vector3(0.52,0.98,0.60),115.0,false],
	"Verteiler": [Vector3(1.04,1.22,0.36),170.0,true],
	"Kiste": [Vector3(0.60,0.30,0.40),95.0,false],
	"Gemuesekiste": [Vector3(0.60,0.36,0.40),95.0,false],
	"Karton": [Vector3(0.52,0.40,0.40),95.0,false],
	"Kartonstapel": [Vector3(1.0,0.86,0.34),100.0,false],
	"Sack": [Vector3(0.52,0.56,0.46),95.0,false],
	"Becher": [Vector3(0.09,0.09,0.12),36.0,false],
	"Dose": [Vector3(0.07,0.07,0.12),36.0,false],
	"Papier": [Vector3(0.22,0.04,0.28),42.0,false],
	"Blatt": [Vector3(0.10,0.02,0.10),30.0,false],
}
const KLEIN := ["Becher","Dose","Papier","Blatt"]
const TONNE := [Color("#33373a"),Color("#33373a"),Color("#5a3d25"),Color("#2b5a87"),Color("#3f6a3a")]
const KISTE := [Color("#2f6b3c"),Color("#2f6b3c"),Color("#a63a2a"),Color("#33363a"),Color("#2f5d8c"),Color("#c08a2c")]
const SACK := [Color("#d9b82e"),Color("#d9b82e"),Color("#2a2c2e"),Color("#8d9497")]
const PAPIER := [Color("#d8d4c6"),Color("#c9c3ae"),Color("#b9d0d8"),Color("#d7b9a0")]
const LAUB := [Color("#7d6a2c"),Color("#8d5426"),Color("#66722e"),Color("#a58436")]
const SCHRITT := 8.0
var scheibe_us := 500
const FELD := 12.0

var stadt: Stadt
var polizei: Polizei
var gestellt := {}
var auftraege_aktiv := 0
var felder := {}          # Vector2i -> {Kennung -> Angaben} der umwerfbaren Teile
var umgeworfen := {}      # Kennung -> true, damit nach dem Neuladen nichts zurückspringt
static var _netze := {}
static var _stoff: ShaderMaterial
var _plaetze := {}


func _ready() -> void:
	if stadt == null or polizei == null:
		return
	var knoten := polizei.netz_knoten()
	var kanten := polizei.netz_kanten()
	for i in range(0,kanten.size()-1,2):
		var a := knoten[kanten[i]]
		var b := knoten[kanten[i+1]]
		var flach := (b-a).slide(Vector3.UP)
		var laenge := flach.length()
		if laenge < 5.0:
			continue
		var quer := flach.cross(Vector3.UP)/laenge
		var s := 2.0+_h(a.x,a.z)*3.0
		while s < laenge-1.5:
			var p := a.lerp(b,s/laenge)
			for seite: float in [-1.0,1.0]:
				var k := stadt.sektor_an(p+quer*seite*5.0)
				if not _plaetze.has(k):
					_plaetze[k] = []
				_plaetze[k].append([p,quer*seite])
			s += SCHRITT
	stadt.sektor_bereit.connect(_sektor_bereit)


static func _h(a: float, b: float) -> float:
	return fposmod(sin(a*12.9898+b*78.233)*43758.5453,1.0)


func _sektor_bereit(id: String) -> void:
	var wurzel := stadt.wurzel_von(id)
	if wurzel != null and _plaetze.has(wurzel.get_meta(&"index")):
		stadt.vormerken(wurzel,90.0,_stelle.bind(wurzel))


func _stelle(wurzel: Node3D) -> void:
	auftraege_aktiv += 1
	await _ausfuehren(wurzel)
	auftraege_aktiv -= 1


func _lebt(wurzel) -> bool:
	return is_instance_valid(wurzel) and wurzel.is_inside_tree() and not wurzel.is_queued_for_deletion()


func _ausfuehren(wurzel: Node3D) -> void:
	# Türen und Ladenfronten entstehen über viele Bilder verteilt. Ohne Zeitgrenze warten: Auf
	# einem ausgelasteten Rechner standen nach einer Minute sonst Tonnen vor späteren Türen.
	for i in 3:
		await get_tree().physics_frame
	while _lebt(wurzel) and not (wurzel.has_meta(&"fassaden_fertig") and wurzel.has_meta(&"laeden_fertig")):
		await get_tree().physics_frame
	if not _lebt(wurzel):
		return
	var tueren: Dictionary = wurzel.get_meta(&"zugangsraster",{})
	var raum := wurzel.get_world_3d().direct_space_state
	var k: Vector2i = wurzel.get_meta(&"index")
	var lagen := {}
	var belegt: Array[Vector3] = []
	var beginn := Time.get_ticks_usec()
	for platz: Array in _plaetze[k]:
		if Time.get_ticks_usec()-beginn >= scheibe_us:
			# Erst ein Bild fertigstellen. Bei zwei oder drei Physikschritten
			# pro Bild sonst dieselbe Zeit mehrfach fürs Nachladen ausgeben.
			await get_tree().process_frame
			await get_tree().physics_frame
			if not _lebt(wurzel):
				return
			raum = wurzel.get_world_3d().direct_space_state
			beginn = Time.get_ticks_usec()
		_kleinmuell(wurzel,raum,platz[0],platz[1],lagen)
		_an_der_wand(wurzel,raum,k,platz[0],platz[1],tueren,belegt,lagen)
	await _uebernimm(wurzel,lagen,beginn)
	if not _lebt(wurzel):
		return
	if "--detailorte" in OS.get_cmdline_user_args():
		for art: String in lagen:
			for i in lagen[art].size():
				if not art in KLEIN or i%7 == 0:
					print("DETAIL %s %s %.1f %.1f %.1f %.2f %.2f" % [wurzel.name,art,lagen[art][i][0].origin.x,
							lagen[art][i][0].origin.y,lagen[art][i][0].origin.z,lagen[art][i][0].basis.z.x,lagen[art][i][0].basis.z.z])


# Unabhängige Kontrolle am fertigen Netz für den Rauchtest.
func _tueren(wurzel: Node3D) -> PackedVector3Array:
	var aus := PackedVector3Array()
	for kind in wurzel.get_children():
		if kind is MultiMeshInstance3D and (kind.name.begins_with("Fassade_tuer") or kind.name.begins_with("Fassade_portal")
				or kind.name.begins_with("Fassade_laden")):
			for i in kind.multimesh.instance_count:
				aus.append(kind.multimesh.get_instance_transform(i).origin)
	return aus


static func _strahl(raum: PhysicsDirectSpaceState3D, von: Vector3, bis: Vector3) -> Dictionary:
	return raum.intersect_ray(PhysicsRayQueryParameters3D.create(von,bis,1))


static func _vor_tuer(raster: Dictionary, p: Vector3) -> bool:
	var von := Fassadendetail.zugangsfeld(p-Vector3(2,0,2))
	var bis := Fassadendetail.zugangsfeld(p+Vector3(2,0,2))
	for x in range(von.x,bis.x+1):
		for z in range(von.y,bis.y+1):
			var feld := Vector2i(x,z)
			if raster.has(feld):
				for t: Vector3 in raster[feld]:
					if absf(t.y-p.y) < 3.5 and Vector2(t.x-p.x,t.z-p.z).length() < 2.0:
						return true
	return false


func _an_der_wand(wurzel: Node3D, raum: PhysicsDirectSpaceState3D, k: Vector2i, p: Vector3, aus: Vector3,
		tueren: Dictionary, belegt: Array[Vector3], lagen: Dictionary) -> void:
	var w := _h(p.x*1.37+aus.x*3.1,p.z*0.83+aus.z*5.7)
	var altstadt := Vector2(p.x,p.z).distance_to(Strassenmoebel.ALTSTADT_MITTE) < Strassenmoebel.ALTSTADT_R
	var gruppe := ""
	for teil: Array in ([[0.17,"tonnen"],[0.24,"kisten"],[0.31,"kartons"],[0.36,"saecke"],[0.41,"kasten"]] if altstadt
			else [[0.20,"tonnen"],[0.23,"kisten"],[0.26,"kartons"],[0.32,"saecke"],[0.40,"kasten"]]):
		if w < teil[0]:
			gruppe = teil[1]
			break
	if gruppe.is_empty() or Klinikum.auf_vorplatz(p+aus*6.0) or Klinikum.in_ausfahrt(p+aus*6.0):
		return
	var von := p+aus*1.5+Vector3.UP*1.15
	var wand := _strahl(raum,von,von+aus*11.0)
	if wand.is_empty() or absf(wand.normal.y) > 0.12 or wand.normal.dot(aus) > -0.75:
		return
	var n: Vector3 = wand.normal.slide(Vector3.UP).normalized()
	var x := Vector3.UP.cross(n)
	var fuss: Vector3 = wand.position
	if stadt.sektor_an(fuss+n*0.4) != k:
		return
	# Geländer, Mauern und Zäune sind keine Hauswand: Sie enden unter 2,6 m.
	var oben := _strahl(raum,fuss+n*0.9+Vector3.UP*1.6,fuss-n*0.9+Vector3.UP*1.6)
	if oben.is_empty() or absf(oben.normal.y) > 0.12:
		return
	# Die Wand muss die ganze Gruppe tragen, sonst ragt sie über die Hausecke.
	for seite: float in [-1.15,1.15]:
		var t := _strahl(raum,fuss+n*0.8+x*seite,fuss-n*0.35+x*seite)
		if t.is_empty() or absf((t.position-fuss).dot(n)) > 0.12:
			return
	var y := _boden(wurzel,raum,fuss+n*0.35,p.y)
	if not is_finite(y):
		return
	# Vor der Gruppe bleiben 90 cm Gehweg frei, erst dann darf die Fahrbahn beginnen.
	for ort: Vector3 in [fuss+n*1.5,fuss+n*0.9+x*1.1,fuss+n*0.9-x*1.1,fuss+n*0.3]:
		if Gras.auf_fahrbahn(wurzel,Vector3(ort.x,y,ort.z)):
			return
	if _vor_tuer(tueren,Vector3(fuss.x,y,fuss.z)):
		return
	for b in belegt:
		if b.distance_to(fuss) < 4.5:
			return
	var form := BoxShape3D.new()
	form.size = Vector3(2.3,0.7,0.62)
	var frage := PhysicsShapeQueryParameters3D.new()
	frage.shape = form
	frage.transform = Transform3D(Basis(x,Vector3.UP,n),Vector3(fuss.x,y+0.62,fuss.z)+n*0.42)
	if not raum.intersect_shape(frage,1).is_empty():
		return
	belegt.append(fuss)
	fuss.y = y
	var z := RandomNumberGenerator.new()
	z.seed = hash(Vector2i(roundi(fuss.x*10),roundi(fuss.z*10)))
	var basis := Basis(x,Vector3.UP,n)
	var teile := {}
	match gruppe:
		"tonnen":
			var zahl := z.randi_range(1,3)
			for i in zahl:
				var g := 1.0 if z.randf() < 0.6 else 1.13
				var dreh := Basis(Vector3.UP,z.randf_range(-0.13,0.13))
				_lege(teile,"Tonne",Transform3D(basis*dreh.scaled(Vector3.ONE*g),
						fuss+n*(0.42+z.randf()*0.05)+x*((i-(zahl-1)*0.5)*0.72)),TONNE[z.randi()%TONNE.size()],z.randf())
		"kasten":
			_lege(teile,"Verteiler",Transform3D(basis,fuss+n*0.25),
					[Color("#8f9690"),Color("#a7a492"),Color("#767d78")][z.randi()%3],0.35+0.65*z.randf())
		"kisten":
			var farbe: Color = KISTE[z.randi()%KISTE.size()]
			for i in z.randi_range(2,3):
				var hoch := z.randi_range(1,4)
				for j in hoch:
					var voll := j == hoch-1 and z.randf() < 0.45
					_lege(teile,"Gemuesekiste" if voll else "Kiste",Transform3D(basis*Basis(Vector3.UP,z.randf_range(-0.06,0.06)),
							fuss+n*(0.30+z.randf()*0.02)+x*((i-1)*0.68)+Vector3.UP*j*0.285),farbe,z.randf()*0.7)
		"kartons":
			_lege(teile,"Kartonstapel",Transform3D(basis,fuss+n*0.25-x*0.45),Color("#a27c50"),z.randf()*0.6)
			for i in z.randi_range(0,2):
				_lege(teile,"Karton",Transform3D(basis*Basis(Vector3.UP,z.randf_range(-0.35,0.35)),
						fuss+n*0.36+x*0.55+Vector3.UP*i*0.38),Color("#b08a5c").darkened(z.randf()*0.18),z.randf()*0.6)
		"saecke":
			var farbe: Color = SACK[z.randi()%SACK.size()]
			for i in z.randi_range(2,4):
				var g := z.randf_range(0.82,1.12)
				_lege(teile,"Sack",Transform3D(basis*Basis(Vector3.UP,z.randf()*TAU).scaled(Vector3(g,g*z.randf_range(0.85,1.05),g)),
						fuss+n*z.randf_range(0.36,0.44)+x*(i*0.53-0.8)),farbe,z.randf()*0.5)
	# Kein Teil darf mit einer Ecke auf der Fahrbahn stehen. Sonst fällt die ganze Gruppe weg.
	for art: String in teile:
		for teil: Array in teile[art]:
			for ecke: Vector2 in [Vector2(-0.5,-0.5),Vector2(0.5,-0.5),Vector2(-0.5,0.5),Vector2(0.5,0.5)]:
				if Gras.auf_fahrbahn(wurzel,teil[0]*Vector3(ecke.x*ARTEN[art][0].x,0,ecke.y*ARTEN[art][0].z)):
					belegt.pop_back()
					return
	for art: String in teile:
		if not lagen.has(art):
			lagen[art] = []
		lagen[art].append_array(teile[art])


## Fester Boden etwa auf Straßenhöhe, sonst INF.
func _boden(wurzel: Node3D, raum: PhysicsDirectSpaceState3D, ort: Vector3, y: float) -> float:
	var t := _strahl(raum,Vector3(ort.x,y+1.6,ort.z),Vector3(ort.x,y-1.6,ort.z))
	if t.is_empty() or absf(t.position.y-y) > 0.8 or t.normal.y < 0.965:
		return INF
	return t.position.y


## Papier, Becher, Dosen und Laub sammeln sich in der Rinne an der Bordkante.
func _kleinmuell(wurzel: Node3D, raum: PhysicsDirectSpaceState3D, p: Vector3, aus: Vector3, lagen: Dictionary) -> void:
	var w := _h(p.x*0.91-aus.z*2.3,p.z*1.19+aus.x*4.1)
	if w > 0.42:
		return
	# Letzter Punkt auf der Fahrbahn vom Netz nach außen. Das Netz liegt nicht überall mittig.
	var rand := -1.0
	for i in range(2,17):
		var q := p+aus*i*0.5
		if Gras.auf_fahrbahn(wurzel,q):
			rand = i*0.5
		elif rand > 0.0:
			break
	if rand < 1.0 or rand > 7.5:
		return
	var z := RandomNumberGenerator.new()
	z.seed = hash(Vector2i(roundi(p.x*10),roundi(p.z*10)))+int(aus.x*50.0)
	var laengs := aus.cross(Vector3.UP)
	for i in z.randi_range(2,6):
		var ort := p+aus*(rand+z.randf_range(-0.18,0.75))+laengs*z.randf_range(-1.6,1.6)
		var t := _strahl(raum,Vector3(ort.x,p.y+1.2,ort.z),Vector3(ort.x,p.y-1.2,ort.z))
		if t.is_empty() or t.normal.y < 0.9 or absf(t.position.y-p.y) > 0.6:
			continue
		var wahl := z.randf()
		var art := "Blatt" if wahl < 0.52 else ("Papier" if wahl < 0.82 else ("Becher" if wahl < 0.92 else "Dose"))
		var farbe: Color = LAUB[z.randi()%4] if art == "Blatt" else PAPIER[z.randi()%4]
		if art == "Dose":
			farbe = [Color("#a02a24"),Color("#9da3a6"),Color("#2f5d8c")][z.randi()%3]
		var neige := Quaternion(Vector3.UP,t.normal) if t.normal.y < 0.9999 else Quaternion.IDENTITY
		for j in (3 if art == "Blatt" else 1):
			var versatz := Vector3(z.randf_range(-0.2,0.2),0.004*(j+1),z.randf_range(-0.2,0.2))*(1.0 if art == "Blatt" else 0.1)
			versatz.y = 0.004*(j+1)
			_lege(lagen,art,Transform3D(Basis(neige)*Basis(Vector3.UP,z.randf()*TAU).scaled(Vector3.ONE*z.randf_range(0.8,1.2)),
					t.position+versatz),farbe,z.randf()*0.4)


func _lege(lagen: Dictionary, art: String, t: Transform3D, farbe: Color, alter: float) -> void:
	if not art in KLEIN and umgeworfen.has(_kennung(t.origin)):
		return
	if not lagen.has(art):
		lagen[art] = []
	var linear := farbe.srgb_to_linear()
	linear.a = alter
	lagen[art].append([t,linear])


static func _kennung(p: Vector3) -> Vector3i:
	return Vector3i((p*20.0).round())


func _uebernimm(wurzel: Node3D, lagen: Dictionary, beginn: int) -> void:
	var halt := StaticBody3D.new()
	halt.name = "Strassendetailkoerper"
	# Die Wurzel besitzt den Körper auch beim Abbruch. Ein Feld und
	# seine Formen werden gemeinsam im selben Physikschritt sichtbar.
	wurzel.add_child(halt)
	# Godot misst die Sichtweite bis zur Mitte des Netzes, deshalb kleine Felder.
	var gruppen := {}
	for art: String in lagen:
		var zelle := clampf(ARTEN[art][1]*0.6,40.0,90.0)
		for teil: Array in lagen[art]:
			if Time.get_ticks_usec()-beginn >= scheibe_us:
				await get_tree().process_frame
				await get_tree().physics_frame
				if not _lebt(wurzel):
					return
				beginn = Time.get_ticks_usec()
			var k := [art,floori(teil[0].origin.x/zelle),floori(teil[0].origin.z/zelle)]
			if not gruppen.has(k):
				gruppen[k] = []
			gruppen[k].append(teil)
	for k: Array in gruppen:
		if Time.get_ticks_usec()-beginn >= scheibe_us:
			await get_tree().process_frame
			await get_tree().physics_frame
			if not _lebt(wurzel):
				return
			beginn = Time.get_ticks_usec()
		var art: String = k[0]
		var liste: Array = gruppen[k]
		var masse: Vector3 = ARTEN[art][0]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = netz(art)
		mm.instance_count = liste.size()
		var inst := MultiMeshInstance3D.new()
		for i in liste.size():
			var t: Transform3D = liste[i][0]
			mm.set_instance_transform(i,t)
			mm.set_instance_custom_data(i,liste[i][1])
			if art in KLEIN:
				continue
			var form := CollisionShape3D.new()
			var kasten := BoxShape3D.new()
			var g := t.basis.get_scale()
			kasten.size = masse*g
			form.shape = kasten
			form.transform = Transform3D(t.basis.orthonormalized(),t.origin+Vector3.UP*masse.y*g.y*0.5)
			halt.add_child(form)
			if not ARTEN[art][2]:
				var feld := Vector2i(floori(t.origin.x/FELD),floori(t.origin.z/FELD))
				if not felder.has(feld):
					felder[feld] = {}
				felder[feld][_kennung(t.origin)] = {"inst":inst,"i":i,"t":t,"form":form,"art":art,"farbe":liste[i][1]}
		inst.multimesh = mm
		inst.name = "Strassendetail_%s_%d_%d" % k
		inst.visibility_range_end = ARTEN[art][1]+12.0
		if art in KLEIN or art in ["Karton","Kiste"]:
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wurzel.add_child(inst)
		gestellt[art] = int(gestellt.get(art,0))+liste.size()


func _physics_process(delta: float) -> void:
	if felder.is_empty():
		return
	for a: Auto in get_tree().get_nodes_in_group("spielerauto"):
		var v := a.linear_velocity.slide(Vector3.UP)
		if v.length_squared() < 4.0:
			continue
		var mitte := Vector2i(floori(a.global_position.x/FELD),floori(a.global_position.z/FELD))
		for x in range(mitte.x-1,mitte.x+2):
			for z in range(mitte.y-1,mitte.y+2):
				var feld: Dictionary = felder.get(Vector2i(x,z),{})
				for id: Vector3i in feld.keys():
					var d: Dictionary = feld[id]
					if not is_instance_valid(d.inst):
						feld.erase(id)
						continue
					var p := a.to_local(d.t.origin)
					if p.y < -1.5 or p.y > 1.6 or absf(p.x) > a.halbe_huelle.x+0.32 or absf(p.z) > a.halbe_huelle.z+0.34+v.length()*delta*2.0:
						continue
					if v.dot(d.t.origin-a.global_position) > 0.0:
						feld.erase(id)
						_wirf(d,id,v)


## Fällt um, rutscht in Fahrtrichtung und bleibt liegen.
func _wirf(d: Dictionary, id: Vector3i, v: Vector3) -> void:
	umgeworfen[id] = true
	d.form.set_deferred("disabled",true)
	var mm: MultiMesh = d.inst.multimesh
	mm.set_instance_transform(d.i,Transform3D(Basis.from_scale(Vector3.ONE*0.00001),d.t.origin-Vector3.UP*3.0))
	var teil := MultiMeshInstance3D.new()
	var eins := MultiMesh.new()
	eins.transform_format = MultiMesh.TRANSFORM_3D
	eins.use_custom_data = true
	eins.mesh = mm.mesh
	eins.instance_count = 1
	eins.set_instance_transform(0,Transform3D.IDENTITY)
	eins.set_instance_custom_data(0,d.farbe)
	teil.multimesh = eins
	teil.visibility_range_end = 95.0
	d.inst.add_child(teil)
	teil.global_transform = d.t
	var masse: Vector3 = ARTEN[d.art][0]
	var zufall := RandomNumberGenerator.new()
	zufall.seed = hash(id)
	var weite := clampf(v.length()*0.28,0.6,5.5)*zufall.randf_range(0.75,1.2)
	var hin := v.normalized().rotated(Vector3.UP,zufall.randf_range(-0.45,0.45))
	var ziel: Vector3 = d.t.origin+hin*weite
	# Nicht durch Wände werfen und auf dem wirklichen Boden enden lassen.
	var raum: PhysicsDirectSpaceState3D = teil.get_world_3d().direct_space_state
	var stopp := _strahl(raum,d.t.origin+Vector3.UP*0.7,ziel+Vector3.UP*0.7+hin*0.5)
	if not stopp.is_empty() and stopp.normal.y < 0.7:
		ziel = stopp.position-hin*0.6
	var grund := _strahl(raum,ziel+Vector3.UP*2.0,ziel-Vector3.UP*4.0)
	ziel.y = (grund.position.y if not grund.is_empty() else d.t.origin.y)+masse.z*0.45
	var achse := Vector3.UP.cross(hin).normalized()
	var lage := Quaternion(achse,PI*0.5)*Quaternion(d.t.basis.orthonormalized())
	var dauer := clampf(weite*0.16,0.28,0.75)
	var hoch: float = 0.12+weite*0.10
	var start: Vector3 = d.t.origin
	var beginn := Quaternion(d.t.basis.orthonormalized())
	var g: Vector3 = d.t.basis.get_scale()
	var flug := teil.create_tween()
	flug.tween_method(func(s: float) -> void:
		var ort := start.lerp(ziel,s)+Vector3.UP*sin(s*PI)*hoch
		teil.global_transform = Transform3D(Basis(beginn.slerp(lage,minf(1.0,s*1.25))).scaled_local(g),ort),0.0,1.0,dauer)


# --- Netze -------------------------------------------------------------------------------

static func netz(art: String) -> Mesh:
	if not _netze.has(art):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		match art:
			"Tonne": _tonne(st)
			"Verteiler": _verteiler(st)
			"Kiste": _kiste(st,false)
			"Gemuesekiste": _kiste(st,true)
			"Karton": _karton(st)
			"Kartonstapel": _kartonstapel(st)
			"Sack": _sack(st)
			"Papierkorb": _papierkorb(st)
			"Becher": _liegend(st,0.034,0.045,0.115,Color("#e4ded0"),0.35)
			"Dose": _liegend(st,0.033,0.033,0.115,Color("#a9adb0"),1.0)
			"Papier": _papier(st)
			"Blatt": _blatt(st)
		if _stoff == null:
			_stoff = ShaderMaterial.new()
			_stoff.shader = preload("res://shader/strassendetail.gdshader")
		st.set_material(_stoff)
		st.index()
		_netze[art] = st.commit()
	return _netze[art]


static func _ton(farbe: Color, anteil := 0.0) -> Color:
	var c := farbe.srgb_to_linear()
	c.a = anteil
	return c


## Mantel über Rechtecke mit gerundeten Ecken. Ring: [y, Breite, Tiefe, Radius, Farbe, Versatz z].
static func _mantel(st: SurfaceTool, ringe: Array, deckel := true, boden := false) -> void:
	var punkte := []
	var richtungen := []
	for r: Array in ringe:
		var reihe := PackedVector3Array()
		var aus := PackedVector3Array()
		for ecke in 4:
			var sx: float = [1.0,-1.0,-1.0,1.0][ecke]
			var sz: float = [1.0,1.0,-1.0,-1.0][ecke]
			for j in 3:
				var winkel := (ecke+j*0.5)*PI*0.5
				var d := Vector3(cos(winkel),0,sin(winkel))
				reihe.append(Vector3(sx*(r[1]*0.5-r[3]),r[0],sz*(r[2]*0.5-r[3])+(r[5] if r.size() > 5 else 0.0))+d*r[3])
				aus.append(d)
		punkte.append(reihe)
		richtungen.append(aus)
	for i in ringe.size()-1:
		var steigung: float = (ringe[i][1]-ringe[i+1][1])*0.5/maxf(0.001,absf(ringe[i+1][0]-ringe[i][0]))
		for j in 12:
			var k := (j+1)%12
			for e: Array in [[i,j],[i,k],[i+1,k],[i,j],[i+1,k],[i+1,j]]:
				st.set_color(ringe[e[0]][4] if ringe[i][4] == ringe[i+1][4] else ringe[i+1][4])
				st.set_normal((richtungen[e[0]][e[1]]+Vector3.UP*clampf(steigung,-3.0,3.0)).normalized())
				st.add_vertex(punkte[e[0]][e[1]])
	for ende: Array in ([[ringe.size()-1,Vector3.UP]] if deckel else [])+([[0,Vector3.DOWN]] if boden else []):
		var reihe: PackedVector3Array = punkte[ende[0]]
		st.set_color(ringe[ende[0]][4])
		st.set_normal(ende[1])
		for j in range(1,11):
			for q in [reihe[0],reihe[j],reihe[j+1]]:
				st.add_vertex(q)


static func _quader(st: SurfaceTool, mitte: Vector3, masse: Vector3, farbe: Color, dreh := Basis.IDENTITY) -> void:
	st.set_color(farbe)
	for achse in 3:
		for s: float in [-1.0,1.0]:
			var n := Vector3.ZERO
			n[achse] = s
			var u := Vector3.ZERO
			u[(achse+1)%3] = 1.0
			var v := n.cross(u)
			st.set_normal(dreh*n)
			for q: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,-1),Vector2(1,1),Vector2(-1,1)]:
				st.add_vertex(mitte+dreh*((n+u*q.x+v*q.y)*masse*0.5))


static func _tonne(st: SurfaceTool) -> void:
	var korpus := _ton(Color("#34383b"),0.55)
	var deckel := _ton(Color("#34383b"),1.0)
	_mantel(st,[[0.05,0.38,0.40,0.05,korpus],[0.16,0.40,0.42,0.06,korpus],[0.84,0.47,0.51,0.06,korpus]],false,true)
	_mantel(st,[[0.84,0.50,0.54,0.06,korpus],[0.89,0.50,0.54,0.06,korpus]],true,true)
	_mantel(st,[[0.89,0.52,0.57,0.07,deckel,0.01],[0.915,0.52,0.57,0.07,deckel,0.01],[0.955,0.44,0.44,0.07,deckel,-0.01],[0.97,0.32,0.30,0.06,deckel,-0.02]])
	_quader(st,Vector3(0,0.925,0.30),Vector3(0.22,0.025,0.05),deckel)
	for x: float in [-0.17,0.17]:
		_quader(st,Vector3(x,0.87,-0.295),Vector3(0.035,0.05,0.09),korpus)
	_quader(st,Vector3(0,0.875,-0.33),Vector3(0.42,0.032,0.032),korpus)
	for x: float in [-0.215,0.215]:
		_rad(st,Vector3(x,0.10,-0.205),0.10,0.05)
	_quader(st,Vector3(0,0.10,-0.205),Vector3(0.40,0.022,0.022),_ton(Color("#777b7e")))
	# Aufkleber der Abfuhr und die Rippen vorne.
	_quader(st,Vector3(0.09,0.66,0.246),Vector3(0.11,0.075,0.006),_ton(Color("#d9d6c9")),Basis(Vector3.RIGHT,0.066))
	for x: float in [-0.12,0.0,0.12]:
		_quader(st,Vector3(x,0.36,0.232),Vector3(0.018,0.34,0.012),korpus,Basis(Vector3.RIGHT,0.066))


static func _rad(st: SurfaceTool, mitte: Vector3, r: float, breite: float) -> void:
	for i in 12:
		var a := Vector3(0,cos(i*TAU/12.0),sin(i*TAU/12.0))
		var b := Vector3(0,cos((i+1)*TAU/12.0),sin((i+1)*TAU/12.0))
		var x := Vector3.RIGHT*breite*0.5
		st.set_color(_ton(Color("#17181a")))
		for q: Array in [[a,-x],[b,-x],[b,x],[a,-x],[b,x],[a,x]]:
			st.set_normal(q[0])
			st.add_vertex(mitte+q[0]*r+q[1])
		for s: float in [-1.0,1.0]:
			st.set_normal(Vector3.RIGHT*s)
			st.set_color(_ton(Color("#4a4d50")))
			for q: Vector3 in [Vector3.ZERO,a*r,b*r]:
				st.add_vertex(mitte+q+x*s)


static func _verteiler(st: SurfaceTool) -> void:
	var blech := _ton(Color("#8f9690"),0.92)
	var fuge := _ton(Color("#2c2f2d"))
	_mantel(st,[[-0.05,1.0,0.32,0.01,_ton(Color("#8a867c"))],[0.10,1.0,0.32,0.01,_ton(Color("#8a867c"))]])
	_mantel(st,[[0.10,0.98,0.30,0.02,blech],[1.13,0.98,0.30,0.02,blech]],false)
	_mantel(st,[[1.13,1.05,0.37,0.02,blech],[1.17,1.05,0.37,0.02,blech],[1.22,0.98,0.29,0.03,blech]],true,true)
	# Zwei Türen mit Fugen, Griffmulde, Lüftungsschlitzen und Typenschild.
	for x: float in [-0.47,0.0,0.47]:
		_quader(st,Vector3(x,0.62,0.150),Vector3(0.010,0.98,0.006),fuge)
	for y: float in [0.135,1.105]:
		_quader(st,Vector3(0,y,0.150),Vector3(0.94,0.010,0.006),fuge)
	_quader(st,Vector3(0.06,0.66,0.156),Vector3(0.035,0.15,0.016),fuge)
	for i in 5:
		for x: float in [-0.235,0.235]:
			_quader(st,Vector3(x,0.95+i*0.026,0.150),Vector3(0.24,0.010,0.007),fuge)
	_quader(st,Vector3(-0.235,0.80,0.152),Vector3(0.12,0.055,0.005),_ton(Color("#d5d2c5")))
	# Reste abgerissener Zettel.
	_quader(st,Vector3(0.27,0.71,0.152),Vector3(0.17,0.21,0.004),_ton(Color("#c4bda8")),Basis(Vector3.BACK,0.05))
	_quader(st,Vector3(0.31,0.67,0.155),Vector3(0.09,0.08,0.004),_ton(Color("#9f5b48")),Basis(Vector3.BACK,-0.11))


static func _kiste(st: SurfaceTool, voll: bool) -> void:
	var c := _ton(Color("#2f6b3c"),1.0)
	_quader(st,Vector3(0,0.014,0),Vector3(0.56,0.018,0.36),c)
	for i in 3:
		var y: float = [0.045,0.135,0.262][i]
		var hoch: float = [0.055,0.055,0.050][i]
		for s: float in [-1.0,1.0]:
			_quader(st,Vector3(0,y,s*0.19),Vector3(0.60,hoch,0.014),c)
			_quader(st,Vector3(s*0.293,y,0),Vector3(0.014,hoch,0.37),c)
	for sx: float in [-1.0,1.0]:
		for sz: float in [-1.0,1.0]:
			_quader(st,Vector3(sx*0.283,0.145,sz*0.181),Vector3(0.034,0.285,0.034),c)
		_quader(st,Vector3(sx*0.12,0.145,0.192),Vector3(0.022,0.28,0.013),c)
		_quader(st,Vector3(sx*0.12,0.145,-0.192),Vector3(0.022,0.28,0.013),c)
	if not voll:
		return
	var z := RandomNumberGenerator.new()
	z.seed = 41
	var frucht := [Color("#b5402b"),Color("#c8922f"),Color("#6d8a35")]
	_quader(st,Vector3(0,0.215,0),Vector3(0.54,0.04,0.35),_ton(Color("#4d4a25")))
	for i in 28:
		var m := Vector3((i%7-3)*0.079,0.255+z.randf()*0.02,(i/7-1.5)*0.084)
		_kugel(st,m,z.randf_range(0.038,0.046),_ton(frucht[(i%7)/3].darkened(z.randf()*0.2)))


static func _kugel(st: SurfaceTool, mitte: Vector3, r: float, farbe: Color) -> void:
	st.set_color(farbe)
	var oben := Vector3.UP
	for i in 6:
		var a := Vector3(cos(i*TAU/6.0),0,sin(i*TAU/6.0))
		var b := Vector3(cos((i+1)*TAU/6.0),0,sin((i+1)*TAU/6.0))
		var a2 := (a+oben*0.95).normalized()
		var b2 := (b+oben*0.95).normalized()
		for q: Vector3 in [a,b,b2,a,b2,a2,a2,b2,oben]:
			st.set_normal(q)
			st.add_vertex(mitte+q*r)


static func _karton(st: SurfaceTool) -> void:
	var c := _ton(Color("#a98353"),1.0)
	var innen := _ton(Color("#6e5233"))
	_mantel(st,[[0.0,0.50,0.38,0.004,c],[0.36,0.50,0.38,0.004,c]],false,true)
	_quader(st,Vector3(0,0.33,0),Vector3(0.485,0.004,0.365),innen)
	for s: float in [-1.0,1.0]:
		_quader(st,Vector3(0,0.385,s*0.225),Vector3(0.49,0.004,0.13),c,Basis(Vector3.RIGHT,s*0.45))
		_quader(st,Vector3(s*0.30,0.375,0),Vector3(0.15,0.004,0.37),c,Basis(Vector3.BACK,s*0.30))
	_quader(st,Vector3(0,0.18,0.1915),Vector3(0.055,0.36,0.003),_ton(Color("#c4a874")))


## Gefaltete Kartons, an die Wand gelehnt und mit Schnur gebündelt.
static func _kartonstapel(st: SurfaceTool) -> void:
	var z := RandomNumberGenerator.new()
	z.seed = 7
	for i in 9:
		var hoch := z.randf_range(0.58,0.84)
		var breit := z.randf_range(0.66,0.98)
		var dreh := Basis(Vector3.RIGHT,-0.22)*Basis(Vector3.BACK,z.randf_range(-0.045,0.045))
		_quader(st,Vector3(z.randf_range(-0.03,0.03),0,-0.02+i*0.021)+dreh*Vector3(0,hoch*0.5,0),Vector3(breit,hoch,0.015),
				_ton(Color("#a98353").darkened(z.randf()*0.24).lightened(z.randf()*0.10),0.35),dreh)
	for x: float in [-0.2,0.2]:
		_quader(st,Vector3(x,0.32,0.098),Vector3(0.008,0.62,0.006),_ton(Color("#e2dcc8")),Basis(Vector3.RIGHT,-0.22))


static func _sack(st: SurfaceTool) -> void:
	var c := _ton(Color("#d9b82e"),1.0)
	var ringe := [[0.0,0.30],[0.03,0.42],[0.10,0.50],[0.18,0.525],[0.26,0.50],[0.34,0.42],[0.40,0.31],[0.45,0.14],[0.48,0.07],[0.52,0.13],[0.55,0.16]]
	var punkte := []
	for i in ringe.size():
		var reihe := PackedVector3Array()
		for j in 24:
			var w := j*TAU/24.0
			var falte: float = 1.0+0.075*sin(j*2.7+i*1.3)+0.055*sin(j*4.9-i*2.1)
			reihe.append(Vector3(cos(w)*ringe[i][1]*0.5*falte,ringe[i][0]+0.012*sin(j*1.9+i),sin(w)*ringe[i][1]*0.46*falte))
		punkte.append(reihe)
	st.set_color(c)
	for i in ringe.size()-1:
		for j in 24:
			var k := (j+1)%24
			var a: Vector3 = punkte[i][j]
			var b: Vector3 = punkte[i][k]
			var d: Vector3 = punkte[i+1][k]
			var e: Vector3 = punkte[i+1][j]
			# Flächennormalen lassen die Folie knittern.
			for drei: Array in [[a,b,d],[a,d,e]]:
				var n: Vector3 = (drei[2]-drei[0]).cross(drei[1]-drei[0]).normalized()
				if n.dot(Vector3(drei[0].x,0,drei[0].z)) < 0.0:
					n = -n
				st.set_normal((n+Vector3(drei[0].x,0.1,drei[0].z).normalized()*1.5).normalized())
				for q: Vector3 in drei:
					st.add_vertex(q)


## Runder Papierkorb am Pfosten, für die Bänke in strassenmoebel.gd.
static func _papierkorb(st: SurfaceTool) -> void:
	var c := _ton(Color("#2f3a35"),0.0)
	var dunkel := _ton(Color("#0e100f"))
	_rohr(st,Vector3(0,0,-0.23),0.026,1.02,c,8)
	var ringe := [[0.28,0.155],[0.30,0.170],[0.76,0.195],[0.785,0.208],[0.80,0.200]]
	for i in ringe.size()-1:
		for j in 18:
			var a := Vector3(cos(j*TAU/18.0),0,sin(j*TAU/18.0))
			var b := Vector3(cos((j+1)*TAU/18.0),0,sin((j+1)*TAU/18.0))
			st.set_color(dunkel if i == 1 and j%3 == 0 else c)
			for q: Array in [[a,i],[b,i],[b,i+1],[a,i],[b,i+1],[a,i+1]]:
				st.set_normal(q[0])
				st.add_vertex(q[0]*ringe[q[1]][1]+Vector3.UP*ringe[q[1]][0])
	for j in 18:
		for e: Array in [[0.74,0.19,dunkel,Vector3.UP],[0.28,0.155,c,Vector3.DOWN]]:
			st.set_color(e[2])
			st.set_normal(e[3])
			for q: Vector3 in [Vector3.ZERO,Vector3(cos(j*TAU/18.0),0,sin(j*TAU/18.0)),Vector3(cos((j+1)*TAU/18.0),0,sin((j+1)*TAU/18.0))]:
				st.add_vertex(q*e[1]+Vector3.UP*e[0])
	_quader(st,Vector3(0,0.70,-0.205),Vector3(0.10,0.05,0.05),c)
	_quader(st,Vector3(0,0.40,-0.195),Vector3(0.10,0.05,0.07),c)
	_quader(st,Vector3(0.06,0.76,0.05),Vector3(0.13,0.10,0.02),_ton(Color("#cfc9b8")),Basis(Vector3(0.5,0.4,0.7).normalized(),0.8))


static func _rohr(st: SurfaceTool, fuss: Vector3, r: float, hoch: float, farbe: Color, seiten: int) -> void:
	st.set_color(farbe)
	for j in seiten:
		var a := Vector3(cos(j*TAU/seiten),0,sin(j*TAU/seiten))
		var b := Vector3(cos((j+1)*TAU/seiten),0,sin((j+1)*TAU/seiten))
		var u := Vector3.UP*hoch
		for q: Array in [[a,Vector3.ZERO],[b,Vector3.ZERO],[b,u],[a,Vector3.ZERO],[b,u],[a,u]]:
			st.set_normal(q[0])
			st.add_vertex(fuss+q[0]*r+q[1])
		st.set_normal(Vector3.UP)
		for q: Vector3 in [Vector3.ZERO,a*r,b*r]:
			st.add_vertex(fuss+u+q)


## Liegender Becher oder liegende Dose.
static func _liegend(st: SurfaceTool, r0: float, r1: float, lang: float, farbe: Color, anteil: float) -> void:
	for j in 9:
		var a := Vector3(0,cos(j*TAU/9.0),sin(j*TAU/9.0))
		var b := Vector3(0,cos((j+1)*TAU/9.0),sin((j+1)*TAU/9.0))
		var m := Vector3.UP*r1
		var x := Vector3.RIGHT*lang*0.5
		st.set_color(_ton(farbe,anteil))
		for q: Array in [[a,r0,-x],[b,r0,-x],[b,r1,x],[a,r0,-x],[b,r1,x],[a,r1,x]]:
			st.set_normal(q[0])
			st.add_vertex(m+q[0]*q[1]+q[2])
		st.set_normal(Vector3.LEFT)
		for q: Vector3 in [Vector3.ZERO,a*r0,b*r0]:
			st.add_vertex(m+q-x)
		st.set_normal(Vector3.RIGHT)
		st.set_color(_ton(farbe.darkened(0.45)))
		for q: Vector3 in [Vector3.ZERO,a*r1,b*r1]:
			st.add_vertex(m+q+x*0.86)


static func _papier(st: SurfaceTool) -> void:
	st.set_color(_ton(Color("#d8d4c6"),1.0))
	var hoch := [[0.004,0.022,0.006],[0.016,0.005,0.030],[0.003,0.018,0.012]]
	for i in 2:
		for j in 2:
			var e := []
			for q: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
				e.append(Vector3((i+q.x-1)*0.10,hoch[i+q.x][j+q.y],(j+q.y-1)*0.13))
			for drei: Array in [[e[0],e[1],e[2]],[e[0],e[2],e[3]]]:
				var n: Vector3 = (drei[2]-drei[0]).cross(drei[1]-drei[0]).normalized()
				st.set_normal(n if n.y > 0.0 else -n)
				for p: Vector3 in drei:
					st.add_vertex(p)


static func _blatt(st: SurfaceTool) -> void:
	st.set_color(_ton(Color("#7d6a2c"),1.0))
	var umriss := [Vector2(0,-0.055),Vector2(0.026,-0.018),Vector2(0.021,0.022),Vector2(0,0.05),Vector2(-0.021,0.022),Vector2(-0.026,-0.018)]
	for i in 6:
		var a: Vector2 = umriss[i]
		var b: Vector2 = umriss[(i+1)%6]
		st.set_normal(Vector3(a.x*6.0,1,0).normalized())
		for q: Vector3 in [Vector3(0,0.002,0),Vector3(a.x,absf(a.x)*0.4+0.003,a.y),Vector3(b.x,absf(b.x)*0.4+0.003,b.y)]:
			st.add_vertex(q)
