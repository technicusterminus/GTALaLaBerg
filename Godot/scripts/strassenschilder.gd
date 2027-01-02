extends Node
## Straßennamen an den echten Ecken, Verkehrszeichen aus dem Straßengraphen, Gullys am Bord und
## Kanaldeckel in der Fahrbahn. Standorte und Tafel stammen aus Tools/baue_strassenschilder.py.
## Alles in einem Feld ist ein Netz mit einem Material, also ein Zeichenaufruf. Wird ein Pfosten
## umgefahren, entsteht das Netz seines Feldes neu.

const FELD := 90.0
const SICHT := 150.0
const DECKELFELD := 45.0
const DECKELSICHT := 48.0
const JE_PUNKT := 0.0031          ## Meter je Bildpunkt der Tafel bei Namensschildern
const WAND_HOCH := 3.72             ## über den Ladengesimsen, unter den Fenstern im ersten Stock
const NAME_HOCH := 56.0*JE_PUNKT
## Größe der Kachel in Metern und Höhe der Mitte über dem Boden.
const MASSE := {"205":[1.02,2.52],"306":[0.60,2.62],"267":[0.62,2.45],"357":[0.60,2.45]}

var stadt: Stadt
var polizei: Polizei
var scheibe_us := 500
var auftraege_aktiv := 0
var gestellt := {"Name":0,"Wandname":0,"Zeichen":0,"Gully":0,"Deckel":0}
var pfosten := {}                 ## Vector2i -> Kennung -> Eintrag, für das Umfahren
var umgefallen := {}
var _ecken := {}
var _zeichen := {}
var _deckel := {}
var _feld := {}
var _tafel := Vector2.ONE
static var _stoff: ShaderMaterial


func _ready() -> void:
	if stadt == null or polizei == null:
		return
	var plan = JSON.parse_string(FileAccess.get_file_as_string("res://strecke/strassenschilder.json"))
	if plan == null:
		push_warning("strecke/strassenschilder.json fehlt: Tools/baue_strassenschilder.py ausführen")
		return
	_tafel = Vector2(plan.tafel[0],plan.tafel[1])
	for name: String in plan.feld:
		var f: Array = plan.feld[name]
		_feld[name] = Rect2(f[0],f[1],f[2],f[3])
	for e: Array in plan.ecken:
		_merke(_ecken,Vector3(e[0],0,e[1]),e)
	for z: Array in plan.zeichen:
		_merke(_zeichen,Vector3(z[1],0,z[2]),z)
	var knoten := polizei.netz_knoten()
	var kanten := polizei.netz_kanten()
	for i in range(0,kanten.size()-1,2):
		var a := knoten[kanten[i]]
		var b := knoten[kanten[i+1]]
		var flach := (b-a).slide(Vector3.UP)
		var laenge := flach.length()
		if laenge < 3.0:
			continue
		var laengs := flach/laenge
		var s := _h(a.x,b.z)*26.0
		while s < laenge-1.0:
			var p := a.lerp(b,s/laenge)
			_merke(_deckel,p,[p,laengs,_h(p.x,p.z)])
			s += 26.0
	stadt.sektor_bereit.connect(_sektor_bereit)


func _merke(ziel: Dictionary, p: Vector3, wert: Array) -> void:
	var k := stadt.sektor_an(p)
	if not ziel.has(k):
		ziel[k] = []
	ziel[k].append(wert)


static func _h(a: float, b: float) -> float:
	return fposmod(sin(a*17.317+b*59.113)*43758.5453,1.0)


func _sektor_bereit(id: String) -> void:
	var wurzel := stadt.wurzel_von(id)
	if wurzel == null:
		return
	var k: Vector2i = wurzel.get_meta(&"index")
	if _ecken.has(k) or _zeichen.has(k):
		stadt.vormerken(wurzel,SICHT,_auftrag.bind(wurzel,_stelle_schilder))
	if _deckel.has(k):
		stadt.vormerken(wurzel,DECKELSICHT,_auftrag.bind(wurzel,_lege_deckel))


func _auftrag(wurzel: Node3D, arbeit: Callable) -> void:
	auftraege_aktiv += 1
	# Die Kollision des Sektors steht erst nach einigen Physikschritten.
	for i in 3:
		await get_tree().physics_frame
	if _lebt(wurzel):
		await arbeit.call(wurzel)
	auftraege_aktiv -= 1


func _lebt(wurzel) -> bool:
	return is_instance_valid(wurzel) and wurzel.is_inside_tree() and not wurzel.is_queued_for_deletion()


static func _strahl(raum: PhysicsDirectSpaceState3D, von: Vector3, bis: Vector3) -> Dictionary:
	return raum.intersect_ray(PhysicsRayQueryParameters3D.create(von,bis,1))


# --- Schilder ----------------------------------------------------------------------------

func _stelle_schilder(wurzel: Node3D) -> void:
	var k: Vector2i = wurzel.get_meta(&"index")
	var liste: Array = _ecken.get(k,[])+_zeichen.get(k,[])
	var neu: Array[Dictionary] = []
	# Tafeln an Hauswänden weichen Rohren, Erkern und Läden aus. Die müssen dafür schon hängen.
	var teile := PackedVector3Array()
	var rohre := PackedVector3Array()
	if liste.any(func(z: Array) -> bool: return z[0] is float and _altstadt(z[0],z[1])):
		while _lebt(wurzel) and not (wurzel.has_meta(&"fassaden_fertig") and wurzel.has_meta(&"laeden_fertig")):
			await get_tree().physics_frame
		if not _lebt(wurzel):
			return
		for kind in wurzel.get_children():
			if kind is MultiMeshInstance3D and kind.name.begins_with("Fassade_") and not kind.name.begins_with("Fassade_gurt") \
					and not kind.name.begins_with("Fassade_rinne"):
				for i in kind.multimesh.instance_count:
					var o: Vector3 = kind.multimesh.get_instance_transform(i).origin
					if kind.name.begins_with("Fassade_rohr"):
						rohre.append(o)
					else:
						teile.append(o)
	var beginn := Time.get_ticks_usec()
	for z: Array in liste:
		if Time.get_ticks_usec()-beginn >= scheibe_us:
			await get_tree().process_frame
			await get_tree().physics_frame
			if not _lebt(wurzel):
				return
			beginn = Time.get_ticks_usec()
		var raum := wurzel.get_world_3d().direct_space_state
		if z[0] is float and _altstadt(z[0],z[1]):
			for i: int in [4,7]:
				var tafel := _an_hauswand(raum,Vector3(z[0],0,z[1]),z[i],Vector3(z[i+1],0,z[i+2]).normalized(),teile,rohre)
				if not tafel.is_empty():
					neu.append(tafel)
			continue
		var eintrag := _ecke(wurzel,raum,z,neu) if z[0] is float else _verkehrszeichen(wurzel,raum,z,neu)
		if not eintrag.is_empty() and not umgefallen.has(eintrag.id):
			neu.append(eintrag)
	var halt := StaticBody3D.new()
	halt.name = "Schilderkoerper"
	wurzel.add_child(halt)
	var felder := {}
	for e in neu:
		var zelle := Vector2i(floori(e.fuss.x/FELD),floori(e.fuss.z/FELD))
		if not felder.has(zelle):
			felder[zelle] = []
		felder[zelle].append(e)
	for zelle: Vector2i in felder:
		# Netz und Pfosten einer Zelle immer zusammen freigeben.
		if Time.get_ticks_usec()-beginn >= scheibe_us:
			await get_tree().process_frame
			await get_tree().physics_frame
			if not _lebt(wurzel):
				return
			beginn = Time.get_ticks_usec()
		var inst := MeshInstance3D.new()
		inst.name = "Schilder_%d_%d" % [zelle.x,zelle.y]
		inst.position = felder[zelle][0].fuss
		inst.mesh = _netz(felder[zelle],inst.position)
		inst.visibility_range_end = SICHT
		wurzel.add_child(inst)
		for e: Dictionary in felder[zelle]:
			gestellt[{"name":"Name","wand":"Wandname","zeichen":"Zeichen"}[e.teile[0][0]]] += 1
			e.inst = inst
			e.gruppe = felder[zelle]
			if e.hoch == 0.0:
				continue
			var form := CollisionShape3D.new()
			var rohr := CylinderShape3D.new()
			rohr.radius = 0.04
			rohr.height = 2.6
			form.shape = rohr
			form.position = e.fuss+Vector3.UP*1.3
			halt.add_child(form)
			e.form = form
			var feld := _raster(e.fuss)
			if not pfosten.has(feld):
				pfosten[feld] = {}
			pfosten[feld][e.id] = e
	if "--detailorte" in OS.get_cmdline_user_args():
		for e in neu:
			var vor: Vector3 = e.teile[0][2]
			print("SCHILD %s %s %.1f %.1f %.1f %.2f %.2f" % [wurzel.name,str(e.teile[0][1]).replace(" ","_"),
					e.fuss.x,e.fuss.y,e.fuss.z,vor.x,vor.z])


static func _raster(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/12.0),floori(p.z/12.0))


static func _altstadt(x: float, z: float) -> bool:
	return Vector2(x,z).distance_to(Moebel.ALTSTADT_MITTE) < Moebel.ALTSTADT_R


## In der Altstadt reicht das Pflaster von Haus zu Haus. Dort hängt der Name an der Hauswand,
## wenige Meter hinter der Ecke und parallel zur Straße.
func _an_hauswand(raum: PhysicsDirectSpaceState3D, p: Vector3, name: String, laengs: Vector3,
		teile: PackedVector3Array, rohre: PackedVector3Array) -> Dictionary:
	var halb: float = _feld[name].size.x*JE_PUNKT*0.5
	for weit: float in [5.0,6.0,7.0,8.0,9.0,10.5,12.0,14.0]:
		var mitte := _strahl(raum,p+laengs*weit+Vector3.UP*150.0,p+laengs*weit-Vector3.UP*60.0)
		if mitte.is_empty() or mitte.normal.y < 0.85:
			continue
		for seite: float in [1.0,-1.0]:
			var aus := laengs.cross(Vector3.UP)*seite
			var von: Vector3 = mitte.position+Vector3.UP*WAND_HOCH
			var wand := _strahl(raum,von,von+aus*11.0)
			if wand.is_empty() or absf(wand.normal.y) > 0.08 or wand.normal.dot(aus) > -0.86:
				continue
			var n: Vector3 = wand.normal.slide(Vector3.UP).normalized()
			var x := Vector3.UP.cross(n)
			var ort: Vector3 = wand.position
			# Am Hauptplatz verdeckt eine vorgesetzte Front die Wand.
			if HauptplatzDaten.hat_eigene_front(Vector2(ort.x,ort.z),Vector2(x.x,x.z)):
				continue
			# Die Wand muss die ganze Tafel tragen und auch darunter bis zum Boden reichen.
			var traegt := true
			for e: Vector2 in [Vector2(-halb-0.15,0.15),Vector2(halb+0.15,0.15),Vector2(-halb-0.15,-0.15),
					Vector2(halb+0.15,-0.15),Vector2(0,-2.2)]:
				var q: Vector3 = ort+x*e.x+Vector3.UP*e.y
				var t := _strahl(raum,q+n*0.6,q-n*0.3)
				if t.is_empty() or absf((t.position-ort).dot(n)) > 0.03:
					traegt = false
					break
			for o in teile:
				if traegt and absf(o.y-ort.y) < 0.75 and absf((o-ort).dot(n)) < 0.8 and absf((o-ort).dot(x)) < halb+0.75:
					traegt = false
			for o in rohre:
				if traegt and absf((o-ort).dot(n)) < 0.4 and absf((o-ort).dot(x)) < halb+0.15:
					traegt = false
			if traegt:
				return {"id":Vector3i((ort*10.0).round()),"fuss":ort-Vector3.UP*WAND_HOCH,"hoch":0.0,
						"teile":[["wand",name,n,WAND_HOCH]]}
	return {}


func _ecke(wurzel: Node3D, raum: PhysicsDirectSpaceState3D, z: Array, neu: Array[Dictionary]) -> Dictionary:
	var a := Vector3(z[5],0,z[6]).normalized()
	var b := Vector3(z[8],0,z[9]).normalized()
	var aus := Vector3(z[2],0,z[3])
	# Erst die Ecke zwischen den beiden Straßen, dann die übrigen drei.
	for richtung: Vector3 in [aus,-aus,(a-b).normalized(),(b-a).normalized()]:
		var fuss := _am_rand(wurzel,raum,Vector3(z[0],0,z[1]),richtung,13.0,neu)
		if not fuss.is_finite():
			continue
		var teile := [["name",z[4],a,2.52+NAME_HOCH*0.5],["name",z[7],b,2.335+NAME_HOCH*0.5]]
		if _tafeln_frei(raum,fuss,teile):
			return {"id":Vector3i((fuss*10.0).round()),"fuss":fuss,"teile":teile,"hoch":2.33}
	return {}


func _verkehrszeichen(wurzel: Node3D, raum: PhysicsDirectSpaceState3D, z: Array, neu: Array[Dictionary]) -> Dictionary:
	var mitte := Vector3(z[1],0,z[2])
	var aus := Vector3(z[3],0,z[4]).normalized()
	var vor := Vector3(z[5],0,z[6]).normalized()
	var teile := [["zeichen",z[0],vor,MASSE[z[0]][1]]]
	# An einer Hausecke auch entlang derselben Straßenseite Platz suchen.
	for versatz: float in [0.0,0.65,-0.65,1.3,-1.3]:
		if versatz != 0.0 and not _altstadt(mitte.x,mitte.z):
			break
		var fuss := _am_rand(wurzel,raum,mitte+vor*versatz,aus,8.0,neu)
		if not fuss.is_finite() or not _tafeln_frei(raum,fuss,teile):
			continue
		var blick: Vector3 = fuss+Vector3.UP*teile[0][3]
		if not _strahl(raum,blick+vor*6.0,blick+vor*0.1).is_empty():
			continue
		return {"id":Vector3i((fuss*10.0).round()),"fuss":fuss,"teile":teile,"hoch":2.86}
	return {}


## Ein Auto oder Passant auf Ebene 1 kann den Wandstrahl kurz verdecken.
## Nur die dauerhafte Gebäudekollision des eigenen Sektors trägt das Schild.
static func _wandtreffer(wurzel: Node3D, raum: PhysicsDirectSpaceState3D, von: Vector3, bis: Vector3) -> Dictionary:
	var strahl := PhysicsRayQueryParameters3D.create(von,bis,1)
	var uebergehen: Array[RID] = []
	for i in 5:
		var t := raum.intersect_ray(strahl)
		if t.is_empty():
			break
		var koerper := t.collider as StaticBody3D
		# AnimatableBody3D erbt selbst von StaticBody3D.
		if koerper and not koerper is AnimatableBody3D and koerper.get_parent() == wurzel:
			var form := koerper.shape_owner_get_owner(koerper.shape_find_owner(t.shape)) as CollisionShape3D
			if form and form.shape is ConcavePolygonShape3D:
				return t
		uebergehen.append(t.rid)
		strahl.exclude = uebergehen
	return {}


static func _gassenrand(wurzel: Node3D, raum: PhysicsDirectSpaceState3D, fuss: Vector3) -> bool:
	if not _altstadt(fuss.x,fuss.z):
		return true
	var brust := fuss+Vector3.UP*1.4
	for w in 16:
		var aus := Vector3(cos(w*TAU/16.0),0,sin(w*TAU/16.0))
		var t := _wandtreffer(wurzel,raum,brust,brust+aus*1.5)
		if t.is_empty() or absf(t.normal.y) > 0.15:
			continue
		# Eine breite, senkrechte Fläche von einem einzelnen Pfosten unterscheiden.
		var n: Vector3 = t.normal
		var quer := Vector3.UP.cross(n).normalized()
		var breit := true
		for seite: float in [-0.40,0.40]:
			var p: Vector3 = t.position+quer*seite+Vector3.UP*0.40
			var rand := _wandtreffer(wurzel,raum,p+n*0.20,p-n*0.20)
			if rand.is_empty() or rand.rid != t.rid or rand.normal.dot(n) < 0.90:
				breit = false
				break
		if breit:
			return true
	return false


## Vom Punkt auf der Fahrbahn nach außen bis 45 cm hinter die Kante. INF, wenn dort kein Platz ist.
func _am_rand(wurzel: Node3D, raum: PhysicsDirectSpaceState3D, p: Vector3, aus: Vector3, weit: float,
		neu: Array[Dictionary]) -> Vector3:
	var mitte := _strahl(raum,p+Vector3.UP*150.0,p-Vector3.UP*60.0)
	if mitte.is_empty() or mitte.normal.y < 0.9:
		return Vector3.INF
	p.y = mitte.position.y
	var auf := false
	var s := 0.0
	while s < weit:
		s += 0.25
		var q := p+aus*s
		var t := _strahl(raum,q+Vector3.UP*1.6,q-Vector3.UP*1.6)
		if t.is_empty():
			return Vector3.INF
		if Gras.auf_fahrbahn(wurzel,t.position):
			auf = true
			continue
		if not auf:
			continue
		var fuss := q+aus*0.45
		# Auf Ebene 1 sind auch Fahrzeuge und Personen unterwegs. Nur eine
		# dauerhafte Dreiecksfläche des Sektors trägt den Pfosten. Eine zweite
		# kurze Probe schützt vor überlappenden Rändern und fremden Aufbauten.
		t = _wandtreffer(wurzel,raum,fuss+Vector3.UP*1.6,fuss-Vector3.UP*1.6)
		if t.is_empty() or t.normal.y < 0.94 or absf(t.position.y-p.y) > 0.7:
			return Vector3.INF
		fuss.y = t.position.y
		var auflage := _strahl(raum,fuss+Vector3.UP*0.5,fuss-Vector3.UP*0.3)
		if auflage.is_empty() or auflage.rid!=t.rid or absf(auflage.position.y-fuss.y)>0.02:
			return Vector3.INF
		# Auch eine Kreuzung außerhalb der Altstadt kann ihren Pfosten
		# bis zu 13,45 m nach innen auf das Pflaster verschieben.
		if not _gassenrand(wurzel,raum,fuss):
			return Vector3.INF
		# Ein schmaler Streifen zwischen zwei Fahrbahnen ist kein Gehweg.
		for w in 8:
			if Gras.auf_fahrbahn(wurzel,fuss+Vector3(cos(w*PI*0.25),0,sin(w*PI*0.25))*0.32):
				return Vector3.INF
		for e in neu:
			if e.fuss.distance_to(fuss) < 1.2:
				return Vector3.INF
		var form := CylinderShape3D.new()
		form.radius = 0.16
		form.height = 2.3
		var frage := PhysicsShapeQueryParameters3D.new()
		frage.shape = form
		frage.transform.origin = fuss+Vector3.UP*1.4
		return fuss if raum.intersect_shape(frage,1).is_empty() else Vector3.INF
	return Vector3.INF


## Die Tafel darf in keiner Hauswand, Laterne oder Ampel stecken.
func _tafeln_frei(raum: PhysicsDirectSpaceState3D, fuss: Vector3, teile: Array) -> bool:
	for t: Array in teile:
		var form := BoxShape3D.new()
		var breit: float = _feld[t[1]].size.x*JE_PUNKT if t[0] == "name" else MASSE[t[1]][0]
		form.size = Vector3(breit+0.1,0.3,0.14)
		var frage := PhysicsShapeQueryParameters3D.new()
		frage.shape = form
		var vor: Vector3 = t[2]
		if t[0] == "name":
			vor = vor.cross(Vector3.UP)
		frage.transform = Transform3D(Basis(Vector3.UP.cross(vor),Vector3.UP,vor),fuss+Vector3.UP*t[3])
		if not raum.intersect_shape(frage,1).is_empty():
			return false
	return true


# --- Gullys und Kanaldeckel --------------------------------------------------------------

func _lege_deckel(wurzel: Node3D) -> void:
	var felder := {}
	var beginn := Time.get_ticks_usec()
	for d: Array in _deckel[wurzel.get_meta(&"index")]:
		if Time.get_ticks_usec()-beginn >= scheibe_us:
			await get_tree().process_frame
			await get_tree().physics_frame
			if not _lebt(wurzel):
				return
			beginn = Time.get_ticks_usec()
		var raum := wurzel.get_world_3d().direct_space_state
		var p: Vector3 = d[0]
		var laengs: Vector3 = d[1]
		var quer := laengs.cross(Vector3.UP)*(1.0 if d[2] < 0.5 else -1.0)
		var rand := -1.0
		for i in range(2,33):
			if Gras.auf_fahrbahn(wurzel,p+quer*i*0.25):
				rand = i*0.25
			elif rand > 0.0:
				break
		if rand < 1.2 or rand > 7.5:
			continue
		_deckelstueck(wurzel,raum,p+quer*(rand-0.22),laengs,"gully",0.5,felder)
		# In der Altstadt zeichnet der Belag selbst Schachtdeckel.
		if d[2] > 0.25 and d[2] < 0.75 and Vector2(p.x,p.z).distance_to(Moebel.ALTSTADT_MITTE) > Moebel.ALTSTADT_R:
			_deckelstueck(wurzel,raum,p+quer*rand*0.35+laengs*5.0,laengs.rotated(Vector3.UP,d[2]*9.0),"deckel",0.80,felder)
	for zelle: Vector2i in felder:
		# Auch die fertigen Netze auf mehrere Bilder verteilen.
		if Time.get_ticks_usec()-beginn >= scheibe_us:
			await get_tree().process_frame
			await get_tree().physics_frame
			if not _lebt(wurzel):
				return
			beginn = Time.get_ticks_usec()
		var inst := MeshInstance3D.new()
		inst.name = "Kanaldeckel_%d_%d" % [zelle.x,zelle.y]
		var werte := _leer()
		for e: Array in felder[zelle]:
			_vieleck(werte,e[0]-felder[zelle][0][0],e[1],e[2],_umriss(e[3]),e[4],_feld[e[3]],0.5)
		inst.position = felder[zelle][0][0]
		inst.mesh = _fertig(werte)
		inst.visibility_range_end = DECKELSICHT
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wurzel.add_child(inst)
		if "--detailorte" in OS.get_cmdline_user_args():
			for e: Array in felder[zelle]:
				print("DECKEL %s %.1f %.1f %.1f %.2f %.2f" % [e[3],e[0].x,e[0].y,e[0].z,e[1].x,e[1].z])


func _deckelstueck(wurzel: Node3D, raum: PhysicsDirectSpaceState3D, ort: Vector3, laengs: Vector3, art: String,
		gross: float, felder: Dictionary) -> void:
	var t := _strahl(raum,ort+Vector3.UP*1.2,ort-Vector3.UP*1.2)
	if t.is_empty() or t.normal.y < 0.96 or not Gras.auf_fahrbahn(wurzel,t.position):
		return
	var n: Vector3 = t.normal
	var x := laengs.slide(n).normalized()
	var y := n.cross(x)
	# Alle vier Ecken müssen auf derselben Ebene der Fahrbahn liegen.
	for e: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		var q: Vector3 = t.position+(x*e.x+y*e.y)*gross*0.45
		var u := _strahl(raum,q+n*0.3,q-n*0.3)
		if u.is_empty() or absf((u.position-t.position).dot(n)) > 0.012:
			return
	var zelle := Vector2i(floori(ort.x/DECKELFELD),floori(ort.z/DECKELFELD))
	if not felder.has(zelle):
		felder[zelle] = []
	felder[zelle].append([t.position+n*0.009,x,y,art,gross])
	gestellt["Gully" if art == "gully" else "Deckel"] += 1


# --- Netzbau -----------------------------------------------------------------------------

static func _leer() -> Dictionary:
	return {"p":PackedVector3Array(),"n":PackedVector3Array(),"uv":PackedVector2Array(),"c":PackedColorArray(),"i":PackedInt32Array()}


static func _umriss(art: String) -> PackedVector2Array:
	match art:
		"205":
			# Spitzen leicht gekappt, wie die gerundeten Ecken des Blechs.
			var aus := PackedVector2Array()
			var ecken := [Vector2(0.067,0.135),Vector2(0.933,0.135),Vector2(0.5,0.885)]
			for i in 3:
				aus.append(ecken[i].lerp(ecken[(i+2)%3],0.055))
				aus.append(ecken[i].lerp(ecken[(i+1)%3],0.055))
			return aus
		"267", "deckel":
			var aus := PackedVector2Array()
			var r := 0.488 if art == "267" else 0.432
			for i in 20:
				aus.append(Vector2(0.5,0.5)+Vector2.from_angle(i*TAU/20.0)*r)
			return aus
	return PackedVector2Array([Vector2(0.004,0.004),Vector2(0.996,0.004),Vector2(0.996,0.996),Vector2(0.004,0.996)])


## Ebene Fläche: x nach rechts und hoch nach oben aus Sicht des Betrachters.
func _vieleck(w: Dictionary, mitte: Vector3, x: Vector3, hoch: Vector3, umriss: PackedVector2Array, gross: float,
		feld: Rect2, glanz: float, seiten := 1.0, rueck := false) -> void:
	var n := x.cross(hoch)
	var erste: int = w.p.size()
	for u in umriss:
		w.p.append(mitte+x*(u.x-0.5)*gross*seiten-hoch*(u.y-0.5)*gross)
		w.n.append(-n if rueck else n)
		w.uv.append((feld.position+(Vector2(0.5,0.5) if rueck else u)*feld.size)/_tafel)
		w.c.append(Color(glanz,0,0))
	for i in range(1,umriss.size()-1):
		if rueck:
			w.i.append_array([erste,erste+i+1,erste+i])
		else:
			w.i.append_array([erste,erste+i,erste+i+1])


func _rohr(w: Dictionary, fuss: Vector3, radius: float, unten: float, oben: float) -> void:
	var grau: Rect2 = _feld.grau
	var erste: int = w.p.size()
	for i in 7:
		var r := Vector3(cos(i*TAU/6.0),0,sin(i*TAU/6.0))
		for y: float in [unten,oben]:
			w.p.append(fuss+r*radius+Vector3.UP*y)
			w.n.append(r)
			w.uv.append(grau.get_center()/_tafel)
			w.c.append(Color(0.9,0,0))
	for i in 6:
		var a := erste+i*2
		w.i.append_array([a,a+1,a+3,a,a+3,a+2])


func _netz(eintraege: Array, ursprung: Vector3) -> ArrayMesh:
	var w := _leer()
	for e: Dictionary in eintraege:
		var fuss: Vector3 = e.fuss-ursprung
		if e.hoch > 0.0:
			_rohr(w,fuss,0.03,-0.15,e.hoch)
		for t: Array in e.teile:
			var mitte: Vector3 = fuss+Vector3.UP*t[3]
			if t[0] == "wand":
				var feld: Rect2 = _feld[t[1]]
				_vieleck(w,mitte+t[2]*0.03,Vector3.UP.cross(t[2]),Vector3.UP,_umriss(""),NAME_HOCH,feld,0.6,
						feld.size.x/feld.size.y)
			elif t[0] == "name":
				var vor: Vector3 = t[2].cross(Vector3.UP)
				var feld: Rect2 = _feld[t[1]]
				for s: float in [-1.0,1.0]:
					_vieleck(w,mitte+vor*s*0.011,Vector3.UP.cross(vor*s),Vector3.UP,_umriss(""),NAME_HOCH,feld,0.6,
							feld.size.x/feld.size.y)
			else:
				var vor: Vector3 = t[2]
				var x := Vector3.UP.cross(vor)
				var hoch := Vector3.UP
				if t[1] == "306":
					x = x.rotated(vor,PI*0.25)
					hoch = hoch.rotated(vor,PI*0.25)
				var gross: float = MASSE[t[1]][0]
				_vieleck(w,mitte+vor*0.038,x,hoch,_umriss(t[1]),gross,_feld[t[1]],0.6)
				_vieleck(w,mitte+vor*0.032,x,hoch,_umriss(t[1]),gross,_feld.grau,0.8,1.0,true)
		if e.teile[0][0] == "name":
			_rohr(w,fuss,0.012,e.hoch,2.52+NAME_HOCH)
	return _fertig(w)


static func _fertig(w: Dictionary) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = w.p
	a[Mesh.ARRAY_NORMAL] = w.n
	a[Mesh.ARRAY_TEX_UV] = w.uv
	a[Mesh.ARRAY_COLOR] = w.c
	a[Mesh.ARRAY_INDEX] = w.i
	var netz := ArrayMesh.new()
	netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	if _stoff == null:
		_stoff = ShaderMaterial.new()
		_stoff.shader = preload("res://shader/strassenschild.gdshader")
		_stoff.set_shader_parameter("tafel",load("res://texturen/strassenschilder.png"))
	netz.surface_set_material(0,_stoff)
	return netz


# --- Umfahren ----------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if pfosten.is_empty():
		return
	for a: Auto in get_tree().get_nodes_in_group("spielerauto"):
		var v := a.linear_velocity.slide(Vector3.UP)
		if v.length_squared() < 9.0:
			continue
		var mitte := _raster(a.global_position)
		for x in range(mitte.x-1,mitte.x+2):
			for z in range(mitte.y-1,mitte.y+2):
				var feld: Dictionary = pfosten.get(Vector2i(x,z),{})
				for id: Vector3i in feld.keys():
					var e: Dictionary = feld[id]
					if not is_instance_valid(e.inst):
						feld.erase(id)
						continue
					var p := a.to_local(e.fuss)
					if p.y < -1.8 or p.y > 1.2 or absf(p.x) > a.halbe_huelle.x+0.12+v.length()*delta*2.0 \
							or absf(p.z) > a.halbe_huelle.z+0.12+v.length()*delta*2.0:
						continue
					if v.dot(e.fuss-a.global_position) > 0.0:
						_faelle(e,v)


## Knickt am Fuß in Fahrtrichtung um und bleibt bis zum Spielende liegen.
func _faelle(e: Dictionary, v: Vector3) -> Node3D:
	umgefallen[e.id] = true
	var feld: Dictionary = pfosten.get(_raster(e.fuss),{})
	feld.erase(e.id)
	e.form.set_deferred("disabled",true)
	e.gruppe.erase(e)
	var inst: MeshInstance3D = e.inst
	inst.mesh = _netz(e.gruppe,inst.position) if not e.gruppe.is_empty() else null
	var liegt := MeshInstance3D.new()
	liegt.name = "Umgefahren"
	liegt.mesh = _netz([e],e.fuss)
	liegt.position = e.fuss
	liegt.visibility_range_end = SICHT
	inst.get_parent().add_child(liegt)
	var hin := v.normalized()
	# Nicht in den Boden drücken: am Hang entsprechend weniger oder weiter kippen.
	var raum := liegt.get_world_3d().direct_space_state
	var spitze: Vector3 = e.fuss+hin*2.4
	var grund := _strahl(raum,spitze+Vector3.UP*2.0,spitze-Vector3.UP*2.0)
	var steigt: float = 0.0 if grund.is_empty() else atan2(grund.position.y-e.fuss.y,2.4)
	var ziel := deg_to_rad(82.0)-clampf(steigt,-0.4,1.0)
	var achse := Vector3.UP.cross(hin).normalized()
	liegt.create_tween().tween_method(func(s: float) -> void:
		liegt.basis = Basis(achse,ziel*s),0.0,1.0,clampf(4.5/v.length(),0.16,0.6)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return liegt
