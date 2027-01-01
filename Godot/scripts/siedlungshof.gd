class_name Siedlungshof
extends Node
## Das Abstandsgrün der Nachkriegssiedlung in der Katharinenvorstadt (Danziger, Breslauer,
## Königsberger Straße): Zwischen den Mehrfamilienhäusern liegen offene Rasenhöfe. Dort
## stehen Wäschespinnen und Teppichstangen, an den Hauswänden Mülltonnenhäuschen, auf dem
## freien Rasen alte Linden, Birken und Fichten. Ein Raster mit Zufallsversatz sucht je
## Sektor Rasenpunkte und misst per Strahl den Abstand zur nächsten Hauswand.

const GEBIET := Rect2(-1110.0, 470.0, 680.0, 880.0)   # x, z, Breite, Tiefe
const RASTER := 7.0
const BELEGUNG := 0.30
const BAUMARTEN := ["Baum_Linde", "Baum_Linde", "Baum_Birke", "Baum_Fichte", "Baum_Ahorn"]

var stadt: Stadt
var gestellt := {"waesche": 0, "teppich": 0, "tonnen": 0, "baeume": 0, "hecken_m": 0}
## Sektoren, deren Hof noch gesucht wird (der Fotomodus wartet darauf).
var offen := 0
var _punkte := {}   # Vector2i Sektor -> Array[Vector2]
var _metall: StandardMaterial3D
var _holz: StandardMaterial3D
var _leine: StandardMaterial3D
var _spinne: ArrayMesh
var _stange: ArrayMesh
var _haeuschen: ArrayMesh
var _laub: ShaderMaterial
var _zaunholz: BoxMesh
## Liguster, Hainbuche, Thuja, Buchs (sorte aus dem Heckenplan des Konverters).
const HECKENLAUB := [Color("#55753b"), Color("#667a3c"), Color("#3b5631"), Color("#4a6a34")]
const HECKENBREITE := [0.75, 0.85, 0.95, 0.6]


func _ready() -> void:
	if stadt == null:
		return
	for p in _hofpunkte():
		var k := stadt.sektor_an(Vector3(p.x, 0.0, p.y))
		if not _punkte.has(k):
			_punkte[k] = []
		_punkte[k].append(p)
	stadt.sektor_bereit.connect(_sektor_bereit)


## Oberhalb der letzten Belegungsgrenze entsteht bei keinem Wandabstand
## ein Objekt. Diese Punkte brauchen beim Nachladen keine Strahlentests.
static func _hofpunkte() -> PackedVector2Array:
	var auswahl := PackedVector2Array()
	var x := GEBIET.position.x
	while x < GEBIET.end.x:
		var z := GEBIET.position.y
		while z < GEBIET.end.y:
			var p := Vector2(x + (_h(x, z) - 0.5) * RASTER * 0.8, z + (_h(z, x) - 0.5) * RASTER * 0.8)
			if _belegung(p) < BELEGUNG:
				auswahl.append(p)
			z += RASTER
		x += RASTER
	return auswahl


static func _belegung(p: Vector2) -> float:
	return _h(p.x * 0.71, p.y * 1.37)


static func _h(a: float, b: float) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233) * 43758.5453, 1.0)


func _sektor_bereit(id: String) -> void:
	var wurzel := stadt.wurzel_von(id)
	if wurzel == null or not wurzel.has_meta("index"):
		return
	var k: Vector2i = wurzel.get_meta("index")
	# Strahlen erst im Vorlauf der jeweiligen Sichtweite auswerten.
	var hecken: Array = stadt._eintraege.get(k, {}).get("hecken", [])
	if not hecken.is_empty():
		stadt.vormerken(wurzel,220.0,_hecken.bind(wurzel,hecken))
	if _punkte.has(k):
		stadt.vormerken(wurzel,500.0,_hof.bind(wurzel,k))


func _hof(wurzel: Node3D, k: Vector2i) -> void:
	offen += 1
	await _stelle(wurzel, k, _punkte[k])
	offen -= 1


func _stelle(wurzel: Node3D, k: Vector2i, punkte: Array) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_instance_valid(wurzel):
		return
	var raum := wurzel.get_world_3d().direct_space_state
	var datenbaeume: Array = stadt.baeume_von(k)
	var waesche: Array[Transform3D] = []
	var teppich: Array[Transform3D] = []
	var tonnen: Array[Transform3D] = []
	var lagen := {}
	for art: String in BAUMARTEN:
		lagen[art] = []
	var strahl := PhysicsRayQueryParameters3D.new()
	strahl.collision_mask = 1
	var richtungen := PackedVector3Array()
	for i in 12:
		richtungen.append(Vector3(cos(i * TAU / 12.0), 0.0, sin(i * TAU / 12.0)) * 14.0)
	var beginn := Time.get_ticks_usec()
	for p: Vector2 in punkte:
		if Time.get_ticks_usec() - beginn > 1000:
			await get_tree().process_frame
			await get_tree().physics_frame
			if not is_instance_valid(wurzel) or not wurzel.is_inside_tree():
				return
			raum = wurzel.get_world_3d().direct_space_state
			beginn = Time.get_ticks_usec()
		# Unter dem Altbau liegt noch die Rasenfläche aus dem Gelände.
		# Sie ist auch vor dem Laden der einzelnen Innenwände kein Hof.
		if k == Katharinenschule.SEKTOR and Katharinenschule.befestigt(Vector3(p.x,0,p.y)):
			continue
		var boden := _rasen(raum, wurzel, p, strahl)
		if not is_finite(boden.y):
			continue
		var wand := _naechste_wand(raum, boden, strahl, richtungen)
		var abstand: float = wand[0]
		var normal: Vector3 = wand[1]
		if abstand < 1.8:
			continue
		var w := _belegung(p)
		var dreh := Basis(Vector3.UP, _h(p.y, p.x) * TAU)
		if abstand < 6.5:
			if w < 0.13 and not Rect2(-1050,750,32,39).has_point(p):
				waesche.append(Transform3D(dreh, boden))
			elif w < 0.22 and abstand < 4.5:
				# Häuschen an die Wand gerückt, Öffnung zum Hof.
				var an_wand := boden - normal * (abstand - 0.8)
				var basis := Basis.looking_at(normal, Vector3.UP)
				tonnen.append(Transform3D(basis, Vector3(an_wand.x, boden.y, an_wand.z)))
		elif w < 0.07:
			# Die schmalen Grünstreifen am Danziger Platz sind keine Wäschehöfe.
			if Rect2(-1060, 745, 95, 100).has_point(p):
				continue
			teppich.append(Transform3D(dreh, boden))
		elif _frei_von_baeumen(datenbaeume, p, 6.0):
			var art: String = BAUMARTEN[int(_h(p.x, p.y * 0.3) * BAUMARTEN.size()) % BAUMARTEN.size()]
			var g := lerpf(0.85, 1.35, _h(p.y * 0.9, p.x))
			lagen[art].append(Transform3D(dreh.scaled(Vector3.ONE * g), boden - Vector3.UP * 0.1))
	if not is_instance_valid(wurzel):
		return
	_bauteile()
	gestellt["waesche"] += _multi(wurzel, _spinne, waesche, 140.0)
	gestellt["teppich"] += _multi(wurzel, _stange, teppich, 120.0)
	gestellt["tonnen"] += _multi(wurzel, _haeuschen, tonnen, 140.0)
	gestellt["baeume"] += Moebel.stelle_modelle(wurzel, lagen, 500.0)


## Rasenpunkt: Bodenstrahl trifft flach, nicht auf Dach (darunter läge noch Boden),
## nicht auf Fahrbahn, Gehweg oder Platz.
func _rasen(raum: PhysicsDirectSpaceState3D, wurzel: Node3D, p: Vector2, strahl: PhysicsRayQueryParameters3D) -> Vector3:
	var leer := Vector3(p.x, INF, p.y)
	strahl.from = Vector3(p.x, 200.0, p.y)
	strahl.to = Vector3(p.x, -50.0, p.y)
	var t := raum.intersect_ray(strahl)
	if t.is_empty() or t["normal"].y < 0.92:
		return leer
	var hit: Vector3 = t["position"]
	strahl.from = hit - Vector3.UP * 0.3
	strahl.to = hit - Vector3.UP * 40.0
	if not raum.intersect_ray(strahl).is_empty():
		return leer
	if Gras.auf_fahrbahn(wurzel, hit):
		return leer
	return hit


## Abstand und Außennormale der nächsten Wand in 12 Richtungen bis 14 m.
func _naechste_wand(raum: PhysicsDirectSpaceState3D, boden: Vector3, q: PhysicsRayQueryParameters3D, richtungen: PackedVector3Array) -> Array:
	var bester := [INF, Vector3.FORWARD]
	var von := boden + Vector3.UP * 1.4
	q.from = von
	for delta in richtungen:
		q.to = von + delta
		var t := raum.intersect_ray(q)
		if t.is_empty() or absf(t["normal"].y) > 0.3:
			continue
		var d := von.distance_to(t["position"])
		if d < bester[0]:
			bester = [d, Vector3(t["normal"].x, 0.0, t["normal"].z).normalized()]
			if d < 1.8: # Auch eine nähere Wand würde den Standort ausschließen.
				break
	return bester


func _frei_von_baeumen(baeume: Array, p: Vector2, abstand: float) -> bool:
	for b: Array in baeume:
		if Vector2(b[0], b[2]).distance_squared_to(p) < abstand * abstand:
			return false
	return true


func _multi(wurzel: Node3D, netz: Mesh, lagen: Array[Transform3D], sicht: float) -> int:
	if lagen.is_empty():
		return 0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = netz
	mm.instance_count = lagen.size()
	for i in lagen.size():
		mm.set_instance_transform(i, lagen[i])
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.visibility_range_end = sicht
	wurzel.add_child(inst)
	return lagen.size()


func _bauteile() -> void:
	if _spinne != null:
		return
	_metall = StandardMaterial3D.new()
	_metall.albedo_color = Color("#8d9290")
	_metall.metallic = 0.6
	_metall.roughness = 0.45
	_leine = StandardMaterial3D.new()
	_leine.albedo_color = Color("#e4e1d6")
	_leine.roughness = 0.8
	_holz = StandardMaterial3D.new()
	_holz.albedo_color = Color("#6e5238")
	_holz.roughness = 0.9
	# Wäschespinne: Standrohr, vier schräge Arme, drei Leinenringe.
	_spinne = ArrayMesh.new()
	var rohr: Array = [[Vector3(0.05, 1.85, 0.05), Vector3(0, 0.92, 0), Basis()]]
	var leinen: Array = []
	for i in 4:
		var winkel := i * PI * 0.5 + PI * 0.25
		var arm := Basis(Vector3.UP, winkel) * Basis(Vector3.FORWARD, -0.16)
		rohr.append([Vector3(1.55, 0.035, 0.035), Vector3(cos(winkel) * 0.78, 1.74, -sin(winkel) * 0.78), arm])
	for radius: float in [0.55, 0.9, 1.25]:
		var hoehe := 1.86 - radius * 0.16
		for i in 4:
			var mitte := Basis(Vector3.UP, i * PI * 0.5) * Vector3(radius * 0.7071, hoehe, 0)
			leinen.append([Vector3(0.012, 0.012, radius * 1.4142), mitte, Basis(Vector3.UP, i * PI * 0.5)])
	_kaesten(_spinne, rohr, _metall)
	_kaesten(_spinne, leinen, _leine)
	# Teppichstange: zwei Pfosten, Querholm, grün gestrichen.
	_stange = ArrayMesh.new()
	var gruen := StandardMaterial3D.new()
	gruen.albedo_color = Color("#2f4a36")
	gruen.roughness = 0.6
	_kaesten(_stange, [[Vector3(0.06, 1.6, 0.06), Vector3(-1.1, 0.8, 0), Basis()],
			[Vector3(0.06, 1.6, 0.06), Vector3(1.1, 0.8, 0), Basis()],
			[Vector3(2.32, 0.05, 0.05), Vector3(0, 1.58, 0), Basis()]], gruen)
	# Mülltonnenhäuschen aus Holzlatten mit Pultdach; vorne zwei Flügeltüren.
	_haeuschen = ArrayMesh.new()
	var latten: Array = []
	for i in 9:
		var y := 0.08 + i * 0.145
		latten.append([Vector3(2.6, 0.11, 0.03), Vector3(0, y, 0.66), Basis()])
		latten.append([Vector3(0.03, 0.11, 1.3), Vector3(-1.29, y, 0), Basis()])
		latten.append([Vector3(0.03, 0.11, 1.3), Vector3(1.29, y, 0), Basis()])
		latten.append([Vector3(1.25, 0.11, 0.03), Vector3(-0.64, y, -0.66), Basis()])
		latten.append([Vector3(1.25, 0.11, 0.03), Vector3(0.64, y, -0.66), Basis()])
	latten.append([Vector3(2.8, 0.05, 1.55), Vector3(0, 1.42, 0), Basis(Vector3.RIGHT, -0.08)])
	_kaesten(_haeuschen, latten, _holz)


static func _kaesten(netz: ArrayMesh, teile: Array, stoff: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t: Array in teile:
		var b := BoxMesh.new()
		b.size = t[0]
		st.append_from(b, 0, Transform3D(t[2], t[1]))
	st.generate_normals()
	st.commit(netz)
	netz.surface_set_material(netz.get_surface_count() - 1, stoff)


## Geschnittene Hecken aus dem Heckenplan (konvertiere_sektoren.heckenplan): je Abschnitt
## [x0, y0, z0, x1, y1, z1, höhe, sorte]. Ein Strang mit leicht ausgebauchtem, oben
## gerundetem Profil; Höhe und Breite wellen sich, die Enden sind abgeschrägt.
var _heckenjobs := {}


func _exit_tree() -> void:
	for job: int in _heckenjobs:
		WorkerThreadPool.wait_for_task_completion(job)
	_heckenjobs.clear()


func _hecken(wurzel: Node3D, liste: Array) -> void:
	if _laub == null:
		_laub = ShaderMaterial.new()
		_laub.shader = preload("res://shader/schnitthecke.gdshader")
		_laub.set_shader_parameter("kleinlaub", preload("res://texturen/laub.jpg"))
		_laub.set_shader_parameter("breitlaub", preload("res://texturen/laub2.jpg"))
	# Bis zu 700 Hecken in einem Sektor. Nur die fertigen Puffer und
	# Zaungruppen in die Szene übernehmen, ohne den Renderer zu blockieren.
	var daten := {}
	offen += 1
	var job := WorkerThreadPool.add_task(_heckenpakete.bind(liste,daten))
	_heckenjobs[job] = true
	while not WorkerThreadPool.is_task_completed(job):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(job)
	_heckenjobs.erase(job)
	var start := Time.get_ticks_usec()
	for paket: Dictionary in daten.teile:
		if not is_instance_valid(wurzel) or wurzel.is_queued_for_deletion():
			break
		_hecken_einsetzen(wurzel,paket)
		if Time.get_ticks_usec()-start > 850:
			await get_tree().process_frame
			start = Time.get_ticks_usec()
	offen -= 1


# Statt eines 500-m-Netzes örtliche Sichtboxen bilden. Keine Hecke
# teilen, damit Abschlussflächen und die Normalen am Ende erhalten bleiben.
static func _heckenpakete(liste: Array, daten: Dictionary) -> void:
	var zellen := {}
	for h: Array in liste:
		var k := Vector2i(floori((h[0]+h[3])/144.0),floori((h[2]+h[5])/144.0))
		if not zellen.has(k):
			zellen[k] = []
		zellen[k].append(h)
	daten.teile = []
	for teil: Array in zellen.values():
		var paket := {}
		_heckendaten(teil,paket)
		daten.teile.append(paket)


func _hecken_einsetzen(wurzel: Node3D, daten: Dictionary) -> void:
	gestellt["hecken_m"] += daten.meter
	var abschnitte: Dictionary = daten.abschnitte
	if not abschnitte.is_empty():
		if _zaunholz == null:
			_zaunholz = BoxMesh.new()
			var lack := StandardMaterial3D.new()
			lack.albedo_color = Color("#94704c")
			lack.roughness = 0.86
			_zaunholz.material = lack
		for zelle in abschnitte:
			_multi(wurzel, _zaunholz, abschnitte[zelle], 95.0)
	if daten.felder.is_empty():
		return
	var netz := ArrayMesh.new()
	netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,daten.felder)
	netz.surface_set_material(0, _laub)
	var inst := MeshInstance3D.new()
	inst.mesh = netz
	inst.visibility_range_end = 220.0
	wurzel.add_child(inst)


# Eigenes SurfaceTool je Auftrag. Kein Zugriff auf Nodes oder Materialien.
static func _heckendaten(liste: Array, daten: Dictionary) -> void:
	var meter := 0
	var gefuellt := false
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	# Sichtweite wird vom Mittelpunkt eines MultiMesh gemessen. Kleine
	# Gruppen verhindern, dass der Zaun direkt vor der Kamera verschwindet.
	var abschnitte := {}
	var profil := [Vector2(-0.42, 0.0), Vector2(-0.5, 0.55), Vector2(-0.4, 0.92), Vector2(-0.15, 1.0),
			Vector2(0.15, 1.0), Vector2(0.4, 0.92), Vector2(0.5, 0.55), Vector2(0.42, 0.0)]
	for h: Array in liste:
		var a := Vector3(h[0], h[1], h[2])
		var b := Vector3(h[3], h[4], h[5])
		var hoehe: float = h[6]
		var sorte: int = clampi(int(h[7]), 0, 3)
		var quer := Vector3(b.x - a.x, 0.0, b.z - a.z)
		var laenge := quer.length()
		if laenge < 0.5:
			continue
		var e := quer / laenge
		var seite := Vector3(-e.z, 0.0, e.x)
		# Der Shader erwartet Thuja, Liguster, Hainbuche, Buchs.
		st.set_uv(Vector2([1.0, 2.0, 0.0, 3.0][sorte], 0.0))
		var pflege := _h(a.x, a.z)
		var ton: Color = HECKENLAUB[sorte].lerp(Color("#8e9349"), pflege * 0.20).srgb_to_linear()
		var wuchs := lerpf(0.32, 1.0, pflege) if sorte != 3 else 0.25
		var breite: float = HECKENBREITE[sorte]
		# Die niedrigen Buchsabschnitte folgen bereits den Lücken im Heckenplan.
		if sorte == 3 and laenge > 1.1 and absf(b.y-a.y) < laenge*0.16:
			var zelle := Vector2i(floori((a.x+b.x)/64.0), floori((a.z+b.z)/64.0))
			if not abschnitte.has(zelle):
				var neu: Array[Transform3D] = []
				abschnitte[zelle] = neu
			_staketenzaun(abschnitte[zelle], a, b, e, seite, laenge)
			hoehe *= 0.67
		var schritte := maxi(2, ceili(laenge / 0.35))
		var vorher: Array = []
		for i in schritte + 1:
			var t := float(i) / schritte
			var fuss := a.lerp(b, t) - Vector3.UP * 0.05
			var s := t * laenge
			var welle := 0.05 * sin(s * 2.3 + a.x) + 0.03 * sin(s * 5.9 + a.z)
			# Verschieden stark geschnittene Abschnitte, mit engerer Thuja-Spitze.
			welle = wuchs * (welle + 0.065 * sin(s * 1.1 + a.z))
			var ende := minf(1.0, minf(s, laenge - s) / 0.35) * 0.25 + 0.75
			var ring: Array = []
			for q: Vector2 in profil:
				var profilbreite := 1.0 - (0.29 if sorte == 2 else 0.06) * q.y * q.y
				ring.append(fuss + seite * q.x * breite * (1.0 + welle) * ende * profilbreite
						+ Vector3.UP * q.y * (hoehe + welle) * ende)
			if i == 0 or i == schritte:
				for k in range(1, ring.size() - 1):
					if i == 0:
						_laub_dreieck(st, ring[0], ring[k], ring[k + 1], ton)
					else:
						_laub_dreieck(st, ring[0], ring[k + 1], ring[k], ton)
			if not vorher.is_empty():
				for k in profil.size() - 1:
					_laub_dreieck(st, vorher[k], ring[k], ring[k + 1], ton)
					_laub_dreieck(st, vorher[k], ring[k + 1], vorher[k + 1], ton)
			vorher = ring
		gefuellt = true
		meter += int(laenge)
	daten.meter = meter
	daten.abschnitte = abschnitte
	daten.felder = []
	if gefuellt:
		st.generate_normals()
		st.index()
		daten.felder = st.commit_to_arrays()


# Die Riegel folgen dem Gefälle, die Latten bleiben lotrecht. Alle Teile
# bleiben innerhalb des Buchsstreifens und teilen sich einen Zeichenaufruf.
static func _staketenzaun(teile: Array[Transform3D], a: Vector3, b: Vector3,
		e: Vector3, seite: Vector3, laenge: float) -> void:
	var n := ceili(laenge / 0.16)
	var felder := maxi(1, roundi(laenge / 1.9))
	var lauf := (b-a)/laenge
	for h: float in [0.32, 0.72]:
		var riegel := Basis(lauf*(laenge-0.12), Vector3.UP*0.068, seite*0.045)
		teile.append(Transform3D(riegel, (a+b)*0.5 + Vector3.UP*h))
	for i in n:
		var t := (i+0.5)/n
		var h := 0.82 + 0.09*absf(cos(PI*t*felder))
		var latte := Basis(e*0.088, Vector3.UP*(h-0.07), seite*0.029)
		teile.append(Transform3D(latte, a.lerp(b,t)+Vector3.UP*((h+0.07)*0.5)+seite*0.037))
	for i in felder+1:
		var t := lerpf(0.06/laenge,1.0-0.06/laenge,float(i)/felder)
		var pfosten := Basis(e*0.095, Vector3.UP*1.02, seite*0.095)
		teile.append(Transform3D(pfosten, a.lerp(b,t)+Vector3.UP*0.46-seite*0.07))


static func _laub_dreieck(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ton: Color) -> void:
	st.set_color(ton)
	for v: Vector3 in [a, b, c]:
		st.add_vertex(v)
