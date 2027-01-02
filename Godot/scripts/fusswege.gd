extends Node
## Wegenetz für Leute zu Fuß, gebacken mit Recast (Godots NavigationServer3D) aus der echten Kollision rund um
## den Verfolgten. Die Streife findet damit um einen Häuserblock herum, statt nur an der nächsten Wand zu tasten.
##
## Gebacken wird im Nebenfaden und nur, solange jemand das Netz bestellt. Ein Ausschnitt ist 2 x RADIUS breit
## und wird erneuert, sobald sich der Verfolgte VERSATZ weit von der Mitte entfernt hat.
const RADIUS := 72.0
const VERSATZ := 24.0
const ALTER := 10.0        ## so lange gilt ein Netz, falls die Stadt ringsum noch lädt (s)
const NACHLAUF := 5.0      ## Sekunden ohne Bestellung, danach ruht das Backen
const RASTER := 0.25
const ZELLE := Vector3(RASTER,0.1,RASTER)
const INSEL := 400.0       ## ab dieser Größe zählt eine Fläche als Gelände, nicht als Dach (m²)
const FORMEN := 1024       ## so viele Kollisionsformen fasst eine Abfrage

var fokus: Node3D
var aus := false           ## nur für den Vergleich in der Prüfung
var mitte := Vector3.INF   ## Mitte des gültigen Netzes, INF ohne Netz
var gebacken := 0
var dauer_ms := 0
var haupt_ms := 0.0        ## längster eigener Anteil am Hauptfaden
var polygone := 0
var _karte: RID
var _bezirk: RID
var _auftrag := -1
var _ergebnis := []
var _neu := Vector3.INF
var _flucht_bild := -1
var _stand := -1           ## Kartenstand, nach dem das neue Netz gilt
var _gebraucht := -100.0
var _takt := 0.0
var _seit := 0.0           ## wann zuletzt gebacken wurde


func _ready() -> void:
	_karte = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(_karte,RASTER)
	NavigationServer3D.map_set_cell_height(_karte,0.1)
	NavigationServer3D.map_set_active(_karte,true)
	_bezirk = NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(_bezirk,_karte)


func _exit_tree() -> void:
	if _auftrag >= 0: WorkerThreadPool.wait_for_task_completion(_auftrag)
	_auftrag = -1
	NavigationServer3D.free_rid(_bezirk)
	NavigationServer3D.free_rid(_karte)


## Wer gleich Wege sucht, ruft das auf. Ohne Aufruf kostet das Netz nichts.
func bestelle() -> void:
	_gebraucht = Time.get_ticks_msec()*0.001


func deckt(ort: Vector3, rand := 3.0) -> bool:
	return mitte.is_finite() and maxf(absf(ort.x-mitte.x),absf(ort.z-mitte.z)) < RADIUS-rand


## Wegpunkte von a nach b, leer ohne Netz oder Verbindung. Liegt das Ziel außerhalb, führt der Weg zum Rand.
func weg(a: Vector3, b: Vector3) -> PackedVector3Array:
	bestelle()
	if aus or not deckt(a): return PackedVector3Array()
	var ziel := b
	if not deckt(b):
		var r := (b-mitte).slide(Vector3.UP)
		ziel = mitte+r*((RADIUS-4.0)/maxf(absf(r.x),absf(r.z)))
		ziel.y = b.y
	var p := NavigationServer3D.map_get_path(_karte,a,ziel,true)
	if p.size() < 2 or p[0].distance_to(a) > 2.5: return PackedVector3Array()
	# Ohne Verbindung endet der Weg irgendwo. Nur wenn er spürbar näher heranführt, lohnt er sich.
	if p[-1].distance_to(ziel) > 3.0 and p[-1].distance_to(ziel) > a.distance_to(ziel)*0.5: return PackedVector3Array()
	return p


## Weg fort von einer Gefahr, möglichst um eine Ecke: sieben Richtungen im Fächer, gewertet nach Abstand am
## Ende. Näher an die Gefahr heran läuft nur, wer sonst keinen Ausweg hat. Je Physikbild sucht nur einer, wer
## nicht dran ist, bekommt null und fragt im nächsten wieder.
func fluchtweg(ort: Vector3, gefahr: Vector3) -> Variant:
	bestelle()
	var bild := Engine.get_physics_frames()
	if aus or _flucht_bild == bild: return null
	if not deckt(ort): return PackedVector3Array() if mitte.is_finite() else null
	_flucht_bild = bild
	var fort := (ort-gefahr).slide(Vector3.UP)
	var abstand := fort.length()
	fort = fort.normalized() if abstand > 0.5 else Vector3.RIGHT.rotated(Vector3.UP,randf()*TAU)
	var raum := fokus.get_world_3d().direct_space_state if is_instance_valid(fokus) else null
	var bester := PackedVector3Array()
	var wert := -INF
	for grad: float in [0.0,28.0,-28.0,58.0,-58.0,95.0,-95.0]:
		var ziel := ort+fort.rotated(Vector3.UP,deg_to_rad(grad+randf_range(-9.0,9.0)))*randf_range(30.0,40.0)
		ziel.x = clampf(ziel.x,mitte.x-RADIUS+4.0,mitte.x+RADIUS-4.0)
		ziel.z = clampf(ziel.z,mitte.z-RADIUS+4.0,mitte.z+RADIUS-4.0)
		var p := NavigationServer3D.map_get_path(_karte,ort,ziel,true)
		if p.size() < 2 or p[0].distance_to(ort) > 2.5: continue
		var laenge := 0.0
		var nah := INF
		for i in range(1,p.size()):
			laenge += p[i-1].distance_to(p[i])
			nah = minf(nah,Geometry3D.get_closest_point_to_segment(gefahr,p[i-1],p[i]).distance_to(gefahr))
		if nah < abstand*0.35 or laenge < 4.0: continue
		var gut := p[-1].distance_to(gefahr)-0.35*laenge-(0.0 if nah >= minf(abstand*0.8,12.0) else 25.0)
		if raum != null:
			var q := PhysicsRayQueryParameters3D.create(gefahr+Vector3.UP*1.5,p[-1]+Vector3.UP*1.2,1)
			var t := raum.intersect_ray(q)
			if not t.is_empty() and t.position.distance_to(p[-1]) > 2.0: gut += 14.0
		if gut > wert:
			wert = gut
			bester = p
	return bester


func _process(delta: float) -> void:
	if _auftrag >= 0:
		if not WorkerThreadPool.is_task_completed(_auftrag): return
		WorkerThreadPool.wait_for_task_completion(_auftrag)
		_auftrag = -1
		dauer_ms = _ergebnis[1]
		polygone = _ergebnis[0].get_polygon_count()
		var beginn := Time.get_ticks_usec()
		NavigationServer3D.region_set_navigation_mesh(_bezirk,_ergebnis[0])
		haupt_ms = maxf(haupt_ms,(Time.get_ticks_usec()-beginn)*0.001)
		_stand = NavigationServer3D.map_get_iteration_id(_karte)
		return
	if _stand >= 0:
		# Das Netz gilt erst, wenn der Server es übernommen hat.
		if NavigationServer3D.map_get_iteration_id(_karte) == _stand: return
		_stand = -1
		mitte = _neu
		gebacken += 1
	_takt -= delta
	if _takt > 0.0 or not is_instance_valid(fokus) or Time.get_ticks_msec()*0.001-_gebraucht > NACHLAUF: return
	_takt = 0.25
	var ort := fokus.global_position
	var alter := Time.get_ticks_msec()*0.001-_seit
	if mitte.is_finite() and (ort-mitte).slide(Vector3.UP).length() < VERSATZ and alter < (ALTER if polygone > 0 else 1.0): return
	_backe(ort)


func _backe(ort: Vector3) -> void:
	var beginn := Time.get_ticks_usec()
	_neu = ort
	_seit = Time.get_ticks_msec()*0.001
	var bereich := AABB(ort-Vector3(RADIUS,14,RADIUS),Vector3(RADIUS*2,28,RADIUS*2))
	var kasten := BoxShape3D.new()
	kasten.size = bereich.size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = kasten
	q.transform.origin = bereich.get_center()
	q.collision_mask = 1 | Verkehr.PARK_EBENE
	# Der Hauptfaden sammelt nur die Formen ein. Dreiecke liest und backt der Nebenfaden.
	var formen := []
	for t: Dictionary in fokus.get_world_3d().direct_space_state.intersect_shape(q,FORMEN):
		var k := t.collider as StaticBody3D
		if k == null or k is AnimatableBody3D: continue
		var eigner := k.shape_find_owner(t.shape)
		for i in k.shape_owner_get_shape_count(eigner):
			if k.shape_owner_get_shape_index(eigner,i) == t.shape:
				formen.append([k.shape_owner_get_shape(eigner,i),k.global_transform*k.shape_owner_get_transform(eigner)])
	_ergebnis = [null,0]
	_auftrag = WorkerThreadPool.add_task(_rechne.bind(bereich,formen,_ergebnis),false,"Fusswege")
	haupt_ms = maxf(haupt_ms,(Time.get_ticks_usec()-beginn)*0.001)


static func _rechne(bereich: AABB, formen: Array, ergebnis: Array) -> void:
	var beginn := Time.get_ticks_msec()
	var daten := NavigationMeshSourceGeometryData3D.new()
	for f: Array in formen:
		var form: Shape3D = f[0]
		if form is ConcavePolygonShape3D:
			daten.add_faces(form.get_faces(),f[1])
			continue
		var g := Vector3.ZERO
		if form is BoxShape3D: g = form.size
		elif form is CylinderShape3D or form is CapsuleShape3D: g = Vector3(form.radius*2,form.height,form.radius*2)
		elif form is SphereShape3D: g = Vector3.ONE*form.radius*2
		if g != Vector3.ZERO: daten.add_faces(_kasten(g),f[1])
	var netz := NavigationMesh.new()
	netz.cell_size = RASTER
	netz.cell_height = 0.1
	netz.agent_radius = 0.5
	netz.agent_height = 1.8
	netz.agent_max_climb = 0.3      # so hoch steigt umgehung.gd
	netz.agent_max_slope = 42.0
	netz.region_min_size = 6.0
	netz.filter_baking_aabb = bereich
	NavigationServer3D.bake_from_source_geometry_data(netz,daten)
	_ohne_inseln(netz,bereich.get_center())
	ergebnis[0] = netz
	ergebnis[1] = Time.get_ticks_msec()-beginn


## Dächer, Mauerkronen und abgeschlossene Höfe ergeben Flächen ohne Verbindung. Übrig bleibt nur die, auf der
## der Verfolgte steht. Steht er auf einem Dach, ist es die größte: Dann sammelt sich die Streife am Haus.
## So ist im Netz jeder Punkt von jedem aus erreichbar, und der Server sucht nie vergeblich.
static func _ohne_inseln(netz: NavigationMesh, steht: Vector3) -> void:
	var ecken := netz.get_vertices()
	var zahl := netz.get_polygon_count()
	var chef := PackedInt32Array()
	chef.resize(zahl)
	var kanten := {}
	var alle := []
	var flaeche := PackedFloat32Array()
	flaeche.resize(zahl)
	for i in zahl: chef[i] = i
	for i in zahl:
		var p := netz.get_polygon(i)
		alle.append(p)
		for k in p.size():
			# Derselbe Schlüssel, nach dem auch der Server Kanten verbindet.
			var a := Vector3i((ecken[p[k]]/ZELLE).floor())
			var b := Vector3i((ecken[p[(k+1)%p.size()]]/ZELLE).floor())
			var kante := [a,b] if a < b else [b,a]
			if kanten.has(kante): chef[_chef(chef,i)] = _chef(chef,kanten[kante])
			else: kanten[kante] = i
	for i in zahl:
		var p: PackedInt32Array = alle[i]
		var c := _chef(chef,i)
		for k in range(2,p.size()): flaeche[c] += (ecken[p[k-1]]-ecken[p[0]]).cross(ecken[p[k]]-ecken[p[0]]).length()*0.5
	var bleibt := -1
	var nah := 2.0
	for i in zahl:
		var c := _chef(chef,i)
		if bleibt < 0 or flaeche[c] > flaeche[bleibt]: bleibt = c
	for i in zahl:
		var c := _chef(chef,i)
		if flaeche[c] < INSEL: continue
		var p: PackedInt32Array = alle[i]
		for k in range(2,p.size()):
			var d := Geometry3D.get_closest_point_to_segment(steht,ecken[p[0]],(ecken[p[k-1]]+ecken[p[k]])*0.5).distance_to(steht)
			if d < nah:
				nah = d
				bleibt = c
	netz.clear_polygons()
	for i in zahl:
		if _chef(chef,i) == bleibt: netz.add_polygon(alle[i])


static func _chef(chef: PackedInt32Array, i: int) -> int:
	while chef[i] != i:
		chef[i] = chef[chef[i]]
		i = chef[i]
	return i


static func _kasten(g: Vector3) -> PackedVector3Array:
	var h := g*0.5
	var aus_ := PackedVector3Array()
	for s: Array in [[Vector3.RIGHT,Vector3.UP,Vector3.BACK],[Vector3.UP,Vector3.BACK,Vector3.RIGHT],[Vector3.BACK,Vector3.RIGHT,Vector3.UP]]:
		for v: float in [-1.0,1.0]:
			var a: Vector3 = (s[0]*v-s[1]-s[2])*h
			var b: Vector3 = (s[0]*v+s[1]-s[2])*h
			var c: Vector3 = (s[0]*v+s[1]+s[2])*h
			var d: Vector3 = (s[0]*v-s[1]+s[2])*h
			# Außen muss vorn sein, sonst gelten Deckflächen nicht als begehbar.
			aus_.append_array([a,c,b,a,d,c] if v > 0.0 else [a,b,c,a,c,d])
	return aus_
