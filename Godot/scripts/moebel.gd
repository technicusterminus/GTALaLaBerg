class_name Moebel
extends Node
## Stadtmoeblierung: Strassenlaternen entlang des Strassennetzes. In der Altstadt
## die historische Laterne auf dem gusseisernen Mast, draussen der schlichte
## Mast mit Leuchtenkopf - wie in Landsberg auch.
##
## Gesetzt wird erst, wenn ein Sektor samt Kollision steht: nur ein Strahl auf den
## echten Boden sagt, wie hoch die Laterne steht, und ob dort ueberhaupt Boden ist
## und nicht ein Dach oder eine Hauswand. Die Laternen haengen am Knoten des
## Sektors und verschwinden mit ihm, wenn er entladen wird.

const Brueckenplan := preload("res://scripts/brueckenplan.gd")
const ABSTAND_M := 30.0        ## Laternenabstand entlang einer Strasse
## Die Altstadt als Kreis um den Hauptplatz: vom Lechufer bis zum Bayertor.
const ALTSTADT_MITTE := Vector2(110.0, -40.0)
const ALTSTADT_R := 330.0

var rasen: Gras
var stadt: Stadt

## Kandidaten je Sektor: Sektorindex -> Array von [Strassenpunkt, Seitenrichtung, Klasse]
var _kandidaten := {}
var _netz_historisch: Mesh
var _netz_modern: Mesh
var gesetzt := 0               ## fuer den Rauchtest


var _netz_linde: Mesh
var _netz_fichte: Mesh
var baeume := 0                ## gesetzte Baeume, fuer den Rauchtest

## Nachtlicht: das Glas aller Leuchten teilt ein Material (Wetter dreht es auf), und die
## naechsten Laternen um die Kamera bekommen echte Lichtkegel auf Pflaster und Fassaden.
const LICHTER := 28
const LICHT_WEIT := 130.0
static var _glas_material: StandardMaterial3D
var _lichtorte := {}           ## Sektorwurzel -> Array[Vector3] (Leuchtenkoepfe)
var _lichter: Array[OmniLight3D] = []
var _licht_uhr := 0.0
var _nahlicht: Array[OmniLight3D] = []
var _kegel: SpotLight3D
const LADENLICHT := 12


var auftraege_aktiv := 0


func _ready() -> void:
	_netz_historisch = _baue_historisch()
	_netz_modern = _baue_modern()
	_netz_linde = modell("Baum_Linde")
	_netz_fichte = modell("Baum_Fichte")
	stadt.baeume_als_modell = _netz_linde != null and _netz_fichte != null
	_setze_brunnen()
	_lese_netz()
	stadt.sektor_bereit.connect(_sektor_bereit)


## Aus dem Strassengraphen alle 30 m einen Punkt, je Kante nur einmal (die Kanten
## sind gerichtet, Gegenrichtung ueberspringen). Die Seite wechselt nicht entlang
## einer Strasse - Laternen stehen auf einer Strassenseite.
func _lese_netz() -> void:
	var d: Dictionary = preload("res://scripts/strassennetz.gd").lade()
	if d.is_empty():
		return
	var p: Array = d["p"]
	var e: Array = d["e"]
	var knoten: Array[Vector2] = []
	for i in range(0, p.size() - 2, 3):
		knoten.append(Vector2(p[i], p[i + 1]) / 100.0)
	var gesehen := {}
	var rest := {}  # Laufweite seit der letzten Laterne, je Kante
	for i in range(0, e.size() - 2, 3):
		var a := int(e[i])
		var b := int(e[i + 1])
		var klasse := int(e[i + 2])
		var schluessel := Vector2i(mini(a, b), maxi(a, b))
		if gesehen.has(schluessel):
			continue
		gesehen[schluessel] = true
		var va := knoten[a]
		var vb := knoten[b]
		var laenge := va.distance_to(vb)
		if laenge < 1.0:
			continue
		var richtung := (vb - va) / laenge
		var seite := Vector2(-richtung.y, richtung.x)
		var s := fmod(float(hash(schluessel)) * 0.37, ABSTAND_M)  # nicht alle im Gleichschritt
		while s < laenge:
			var punkt := va + richtung * s
			var k := Vector2i(floori(punkt.x / stadt.sektorgroesse), floori(punkt.y / stadt.sektorgroesse))
			if not _kandidaten.has(k):
				_kandidaten[k] = []
			_kandidaten[k].append([punkt, seite, klasse])
			s += ABSTAND_M
	var summe := 0
	for k in _kandidaten:
		summe += _kandidaten[k].size()
	print("LALABERG_MOEBEL kandidaten=%d sektoren=%d" % [summe, _kandidaten.size()])


func _sektor_bereit(id: String) -> void:
	var wurzel := stadt.wurzel_von(id)
	if wurzel == null:
		return
	var k: Vector2i = wurzel.get_meta("index")
	# Die Modelle reichen 600 m weit. Die Stadt beginnt 130 m davor mit
	# Aufbau und Stammkollision, getrennt vom Laden der fernen Bodenpakete.
	stadt.vormerken(wurzel,600.0,_setze_baeume.bind(wurzel,k))
	if not _kandidaten.has(k):
		return
	# Das Wiesenraster wird nur während des Sektorsignals übergeben.
	var saum := preload("res://scripts/saumgruppen.gd").new(rasen,wurzel)
	# Der Sektor räumt die temporären Raster auch bei abgebrochenem Aufbau auf.
	wurzel.add_child(saum)
	stadt.vormerken(wurzel,350.0,_stelle_licht.bind(wurzel,k,saum))


func _stelle_licht(wurzel: Node3D, k: Vector2i, saum: Node) -> void:
	auftraege_aktiv += 1
	await _stelle_licht_ausfuehren(wurzel, k, saum)
	auftraege_aktiv -= 1


func _stelle_licht_ausfuehren(wurzel: Node3D, k: Vector2i, saum: Node) -> void:
	# Die Kollisionsform steht erst nach Physikschritten im Raum.
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_instance_valid(wurzel):
		return
	var raum := wurzel.get_world_3d().direct_space_state
	var alt: Array[Transform3D] = []
	var neu: Array[Transform3D] = []
	var beginn := Time.get_ticks_usec()
	for c: Array in _kandidaten[k]:
		if Time.get_ticks_usec() - beginn >= 850:
			await get_tree().process_frame
			await get_tree().physics_frame
			if not is_instance_valid(wurzel) or not wurzel.is_inside_tree() or wurzel.is_queued_for_deletion():
				return
			raum = wurzel.get_world_3d().direct_space_state
			beginn = Time.get_ticks_usec()
		var punkt: Vector2 = c[0]
		var seite: Vector2 = c[1]
		var klasse: int = c[2]
		if Brueckenplan.im_einschnitt(wurzel.name,punkt):
			continue
		# Am Marienbrunnen steht keine Laterne (sonst mitten im Becken).
		if punkt.distance_to(Vector2(BRUNNEN.x, BRUNNEN.z)) < 6.0:
			continue
		var altstadt := punkt.distance_to(ALTSTADT_MITTE) < ALTSTADT_R
		# Abstand zur Fahrbahnmitte: Altstadtgassen sind schmal, Hauptstrassen breit.
		var versatz := 3.2 if altstadt else (5.5 if klasse <= 1 else 4.2)
		var mitte := _boden(raum, punkt)
		if is_finite(mitte) and not altstadt and not Klinikum.auf_vorplatz(Vector3(punkt.x,mitte,punkt.y)):
			saum.pflanze(punkt,seite,mitte,klasse)
		var ort := _boden(raum, punkt + seite * versatz)
		if is_nan(mitte) or is_nan(ort):
			continue
		# Mehr als ein Meter hoeher als die Fahrbahn: das ist eine Mauer oder ein
		# Dach, kein Gehweg. Dann lieber die andere Strassenseite.
		if absf(ort - mitte) > 1.0:
			ort = _boden(raum, punkt - seite * versatz)
			seite = -seite
			if is_nan(ort) or absf(ort - mitte) > 1.0:
				continue
		var pos := punkt + seite * versatz
		if k == Vector2i(-1,0):
			var rand := preload("res://scripts/katharinenweg.gd").laternenort(pos)
			if rand != pos:
				pos = rand
				ort = _boden(raum,pos)
				if is_nan(ort) or absf(ort-mitte) > 1.0:
					continue
		# Im Westen laufen getrennte Fahrbahnen und Nebenstraßen parallel.
		# Der feste Abstand zur eigenen Achse kann mitten auf der nächsten liegen.
		if punkt.x < -410.0 and punkt.x > -1800.0 and punkt.y > -480.0 and punkt.y < 860.0:
			if not _freier_rand(wurzel,k,pos,ort,seite):
				var gefunden := false
				for abstand: float in [versatz+0.9,versatz+1.8,versatz+2.7,-versatz,-versatz-1.3,-versatz-2.6]:
					var neuort := punkt + seite*abstand
					var y := _boden(raum,neuort)
					if not is_finite(y) or absf(y-mitte)>0.65 or not _freier_rand(wurzel,k,neuort,y,seite):
						continue
					pos = neuort
					ort = y
					if abstand < 0.0:
						seite = -seite
					gefunden = true
					break
				if not gefunden:
					continue
		if k == Klinikum.SEKTOR and Klinikum.in_ausfahrt(Vector3(pos.x, ort, pos.y)):
			continue
		var basis := Basis(Vector3.UP, atan2(seite.x, seite.y))  # Leuchte zur Strasse (lokal -Z)
		var t := Transform3D(basis, Vector3(pos.x, ort, pos.y))
		if altstadt:
			alt.append(t)
		else:
			neu.append(t)
	saum.stelle(wurzel)
	saum.queue_free()
	_mehrfach(wurzel, _netz_historisch, alt)
	_mehrfach(wurzel, _netz_modern, neu)
	gesetzt += alt.size() + neu.size()
	var koepfe: Array[Vector3] = []
	for t in alt:
		koepfe.append(t * Vector3(0, 3.45, 0))
	for t in neu:
		koepfe.append(t * Vector3(0, 7.2, -1.45))
	_lichtorte[wurzel] = koepfe


func _freier_rand(wurzel: Node3D, k: Vector2i, pos: Vector2, y: float, seite: Vector2) -> bool:
	for versatz: float in [0.0,0.32,-0.32]:
		var p := pos + seite*versatz
		var boden := Vector3(p.x,y,p.y)
		if stadt.sektor_an(boden) != k or Gras.auf_fahrbahn(wurzel,boden):
			return false
	return true


## Straßenlicht und Licht aus den Häusern werden nach Ort zugeteilt.
## Bleibt ein Mast in Reichweite, behält er seine Leuchte auch bei einem
## Wechsel der Reihenfolge. So geht beim Vorbeifahren kein ganzer Zug aus.
func _process(delta: float) -> void:
	var nacht := Wetter.nachtwert
	if _glas_material != null:
		_glas_material.emission_energy_multiplier = lerpf(0.25, 5.0, nacht)
	if nacht <= 0.001 and _lichter.is_empty():
		return
	for gruppe: Array in [_lichter, _nahlicht]:
		for l: OmniLight3D in gruppe:
			var ziel: float = l.get_meta("ziel", 0.0)
			if l.light_energy != ziel:
				l.light_energy = move_toward(l.light_energy, ziel, delta * 5.0)
				l.visible = l.light_energy > 0.005
	_licht_uhr -= delta
	if _licht_uhr>0.0:
		return
	_licht_uhr = 0.31
	var kam := get_viewport().get_camera_3d()
	if kam == null:
		return
	if _lichter.is_empty():
		for i in LICHTER + LADENLICHT:
			var l := OmniLight3D.new()
			l.light_energy = 0
			l.visible = false
			l.set_meta("ziel",0.0)
			add_child(l)
			if i<LICHTER:
				_lichter.append(l)
			else:
				_nahlicht.append(l)
		# Nur ein Schattenpass nach unten, keine sechs Würfelseiten je Mast.
		_kegel = SpotLight3D.new()
		_kegel.shadow_enabled = not "--ohneschatten" in OS.get_cmdline_user_args()
		_kegel.spot_angle = 58.0
		_kegel.spot_angle_attenuation = 1.25
		_kegel.rotation.x = -PI/2.0
		_kegel.visible = false
		add_child(_kegel)
	var hier := kam.global_position
	var mast := []
	var haus := []
	if nacht>0.01:
		for w in _lichtorte.keys():
			if not is_instance_valid(w):
				_lichtorte.erase(w)
				continue
			for p: Vector3 in _lichtorte[w]:
				if dunkel.has(p): continue
				var d := p.distance_squared_to(hier)
				if d < LICHT_WEIT*LICHT_WEIT:
					mast.append([d,p,0])
		for sektor in get_tree().get_nodes_in_group("lichtpunkte"):
			for art in ["auslagen","haustueren"]:
				if not sektor.has_meta(art):
					continue
				var punkte: PackedVector3Array = sektor.get_meta(art)
				for p in punkte:
					var d := p.distance_squared_to(hier)
					if d < 46.0*46.0:
						haus.append([d,p,1 if art=="auslagen" else 2])
	mast.sort_custom(func(a,b): return a[0]<b[0])
	haus.sort_custom(func(a,b): return a[0]<b[0])
	_verteile(_lichter,mast,nacht)
	_verteile(_nahlicht,haus,nacht)
	var nah: bool = not mast.is_empty() and mast[0][0]<20.0*20.0
	_kegel.visible = nah
	if nah:
		var ort: Vector3 = mast[0][1]
		var alt := Vector2(ort.x,ort.z).distance_to(Vector2(110,-40))<330
		_kegel.global_position = ort-Vector3.UP*0.26
		_kegel.spot_range = 9.0 if alt else 14.0
		_kegel.spot_attenuation = 1.08
		_kegel.light_color = Color("ffc685") if alt else Color("ffe1b5")
		_kegel.light_energy = (1.15 if alt else 2.7)*nacht*(1.0-smoothstep(144,400,mast[0][0]))


func _verteile(pool: Array[OmniLight3D], kandidaten: Array, nacht: float) -> void:
	var frei: Array[OmniLight3D] = []
	var ziele := {}
	for k: Array in kandidaten:
		if ziele.size() == pool.size():
			break
		ziele[k[1]]=k
	for l in pool:
		if ziele.has(l.global_position):
			_belichte(l,ziele[l.global_position],nacht)
			ziele.erase(l.global_position)
		else:
			l.set_meta("ziel",0.0)
			frei.append(l)
	for p: Vector3 in ziele:
		var l: OmniLight3D = frei.pop_back()
		l.light_energy=0.0
		l.visible=false
		l.global_position=p
		_belichte(l,ziele[p],nacht)


func _belichte(l: OmniLight3D, k: Array, nacht: float) -> void:
	var p := l.global_position
	var sorte := fposmod(p.x*0.174+p.z*0.263,1.0)
	var kraft: float
	if k[2]==0:
		var alt := Vector2(p.x,p.z).distance_to(Vector2(110,-40))<330
		l.light_color = Color("ffc383") if alt else Color("ffcf94").lerp(Color("ffe8ce"),sorte)
		l.omni_range = 12.0 if alt else 16.5
		l.omni_attenuation = 1.36
		kraft = (1.83 if alt else 2.75)*(1.0-smoothstep(9400,16900,k[0]))
	else:
		var laden: bool = k[2]==1
		l.light_color = Color("ffb26a").lerp(Color("ffe6bc"),sorte) if laden else Color("ffd099")
		l.omni_range = 5.8 if laden else 4.1
		l.omni_attenuation = 1.14
		l.light_specular = 0.34
		kraft = ((0.72+0.56*sorte) if laden else 0.56)*(1.0-smoothstep(900,2116,k[0]))
	l.set_meta("ziel",kraft*nacht)


func _boden(raum: PhysicsDirectSpaceState3D, p: Vector2) -> float:
	var abfrage := PhysicsRayQueryParameters3D.create(Vector3(p.x, 400, p.y), Vector3(p.x, -200, p.y))
	abfrage.collision_mask = 1
	var treffer := raum.intersect_ray(abfrage)
	if treffer.is_empty() or treffer["normal"].y < 0.8:
		return NAN
	return treffer["position"].y


func _mehrfach(wurzel: Node3D, netz: Mesh, lagen: Array[Transform3D]) -> void:
	# Eine Laterne im Bild soll nicht die Schatten aller Masten im
	# gesamten Sektor anfordern.
	var gruppen := {}
	for lage in lagen:
		var k := Vector2i(floori(lage.origin.x/90.0),floori(lage.origin.z/90.0))
		if not gruppen.has(k):
			var gruppe: Array[Transform3D] = []
			gruppen[k] = gruppe
		gruppen[k].append(lage)
	for gruppe: Array in gruppen.values():
		_laternengruppe(wurzel,netz,gruppe)


func _laternengruppe(wurzel: Node3D, netz: Mesh, lagen: Array[Transform3D]) -> void:
	if lagen.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = netz
	mm.instance_count = lagen.size()
	for i in lagen.size():
		mm.set_instance_transform(i, lagen[i])
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.name = "Laternen"
	# Laternen sind schmal; jenseits von 350 m sind sie keinen Pixel breit.
	inst.visibility_range_end = 350.0
	wurzel.add_child(inst)
	for i in lagen.size(): _mast_merke(inst,i,lagen[i])


# --- Marienbrunnen ---------------------------------------------------------------

## Der Marienbrunnen in der Mitte des Hauptplatzes (Tools/baue_brunnen.py).
## Standort und Hoehe aus den Stadtdaten: Mitte (0,3 | -5,2), Pflaster 9,1 m.
const BRUNNEN := Vector3(0.3, 9.1, -5.2)


func _setze_brunnen() -> void:
	var pfad := "res://daten/modelle/Brunnen_Marienbrunnen.glb"
	if not ResourceLoader.exists(pfad):
		return
	var szene := (load(pfad) as PackedScene).instantiate() as Node3D
	szene.name = "Marienbrunnen"
	szene.position = BRUNNEN
	# Kalkstein mit Verwitterung statt glattem Weiss: eine Rauschtextur, ueber die
	# Weltlage aufgezogen (triplanar), dunkelt Flecken ab und raut die Flaeche auf.
	var rausch := FastNoiseLite.new()
	rausch.frequency = 0.05
	rausch.fractal_octaves = 5
	var flecken := NoiseTexture2D.new()
	flecken.noise = rausch
	flecken.seamless = true
	flecken.color_ramp = Gradient.new()
	flecken.color_ramp.set_color(0, Color(0.30, 0.29, 0.26))
	flecken.color_ramp.set_color(1, Color(0.62, 0.60, 0.55))
	var relief := NoiseTexture2D.new()
	relief.noise = rausch
	relief.seamless = true
	relief.as_normal_map = true
	relief.bump_strength = 6.0
	for mi: MeshInstance3D in szene.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if not m is BaseMaterial3D:
				continue
			var name := m.resource_name
			if name.begins_with("Wasser"):
				var w := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
				w.roughness = 0.03
				w.metallic_specular = 1.0
				mi.set_surface_override_material(i, w)
			elif name.begins_with("Kalkstein"):
				var k := StandardMaterial3D.new()
				k.albedo_texture = flecken
				k.normal_enabled = true
				k.normal_texture = relief
				k.uv1_triplanar = true
				k.uv1_scale = Vector3(0.6, 0.6, 0.6)
				k.roughness = 0.92
				mi.set_surface_override_material(i, k)
	stadt.add_child(szene)
	# Der Beckenrand des Detailmodells liegt vor der alten Sektorkollision.
	var rand := CylinderShape3D.new()
	rand.radius = 2.80
	rand.height = 0.90
	var form := CollisionShape3D.new()
	form.shape = rand
	form.position.y = 0.45
	var koerper := StaticBody3D.new()
	koerper.name = "Beckenkollision"
	koerper.add_child(form)
	szene.add_child(koerper)
	stadt.brunnen_als_modell = true


# --- Baeume --------------------------------------------------------------------

# Baumstandorte aus dem Import (Dezimeter) auf die Flanken der Hangtreppe
# versetzt. Die Höhe ist jeweils die neue Stammfußhöhe auf dem Geländemesh.
const TREPPENRAND := {
	Vector2i(-15957,-574): Vector3(-1592.37,25.46,-56.39),
	Vector2i(-15937,-723): Vector3(-1596.20,25.14,-73.06),
	Vector2i(-15911,-709): Vector3(-1588.24,23.20,-70.03),
}
## Linde und Fichte aus Tools/baue_baeume.py statt der Kegel der Daten. Groesse
## und Art wie im Exporter: Streuwert ueber 0,62 heisst Fichte, die Hoehe waechst
## mit Groesse und Streuwert.
func _setze_baeume(wurzel: Node3D, k: Vector2i) -> void:
	if not stadt.baeume_als_modell:
		return
	auftraege_aktiv += 1
	await _baumgruppen(wurzel,k)
	auftraege_aktiv -= 1


func _baumgruppen(wurzel: Node3D, k: Vector2i) -> void:
	# Nur beim Anfahren aus der Ferne verteilen. Beim Start oder einem
	# Ortswechsel im Sichtbereich müssen die Stämme sofort im Raum stehen.
	var teilen := not stadt.startaufbau and is_instance_valid(stadt.fokus)
	if teilen:
		var ort := stadt.fokus.global_position
		teilen = stadt._entfernung_zum_sektor(k,Vector2(ort.x,ort.z)) > 600.0
	var beginn := Time.get_ticks_usec()
	var laub: Array[Transform3D] = []
	var nadel: Array[Transform3D] = []
	var ahorne: Array[Transform3D] = []
	var birken: Array[Transform3D] = []
	for b: Array in stadt.baeume_von(k)+Brueckenplan.bewuchs("hangbaeume",k):
		if teilen and Time.get_ticks_usec()-beginn >= 800:
			await get_tree().process_frame
			if not is_instance_valid(wurzel) or not wurzel.is_inside_tree() or wurzel.is_queued_for_deletion():
				return
			beginn = Time.get_ticks_usec()
		var t: float = b[4]
		var stammfuss := Brueckenplan.fuss(Vector3(b[0], b[1], b[2])) - Vector3.UP*0.15
		if is_nan(stammfuss.y):
			continue
		if k == Klinikum.SEKTOR:
			# Baum auf der Insel zentrieren und die Fichte aus dem Glasfoyer ins Seitenbeet rücken.
			if stammfuss.distance_to(Klinikum.VORPLATZ) < 1.0:
				stammfuss = Klinikum.VORPLATZ
				t = 0.22
			elif stammfuss.distance_to(Vector3(-1608.6, 28.05, 113.3)) < 0.35:
				stammfuss = Klinikum.EINGANG + Vector3(10.25, -0.28, -12.8).rotated(Vector3.UP, Klinikum.ACHSE)
		# Stamm aus der Wasserfläche hinter den Uferweg auf die Wiese rücken.
		if k == Vector2i(-1,0) and Vector2(stammfuss.x,stammfuss.z).distance_squared_to(Vector2(-285.4,108.9)) < 0.01:
			stammfuss = Vector3(-292.0,1.274,108.9)
		# Der Import setzte eine Fichte auf den Fußgängersteg über dem Schulhalt.
		if k==Vector2i(-2,-1) and Vector2(stammfuss.x,stammfuss.z).distance_to(Vector2(-564.6,-471.6))<0.12:
			stammfuss=Vector3(-577.0,15.36,-486.0)
		if k == Vector2i(-4,-1):
			var schluessel := Vector2i(roundi(stammfuss.x*10),roundi(stammfuss.z*10))
			if TREPPENRAND.has(schluessel):
				stammfuss = Vector3(TREPPENRAND[schluessel])-Vector3.UP*0.08
				t = 0.55 if t>0.62 else t
		if preload("res://scripts/fahrbahnbaeume.gd").ORTE.has(Vector2i(floori(stammfuss.x*10),floori(stammfuss.z*10))):
			continue
		# Lichtraum der Fuchstalbahn: Stämme näher als gut 4 m an der Gleisachse fallen weg.
		if preload("res://scripts/gleisbau.gd").im_lichtraum(stammfuss,2.5):
			continue
		var groesse: float = b[3] * (0.85 + t * 0.3)
		var basis := Basis(Vector3.UP, t * 37.0).scaled(Vector3.ONE * groesse)
		var lage := Transform3D(basis, stammfuss)
		if t > 0.62:
			nadel.append(lage)
		elif t > 0.5:
			birken.append(lage)
		elif t > 0.28:
			ahorne.append(lage)
		else:
			laub.append(lage)
	# Jede Art als vollständige Gruppe übergeben. So bleiben die Mittelpunkte
	# für den Wechsel der Kronen und die Zahl der Zeichenaufrufe identisch.
	var arten := {"Baum_Linde":laub,"Baum_Fichte":nadel,"Baum_Ahorn":ahorne,"Baum_Birke":birken}
	for art: String in arten:
		if arten[art].is_empty():
			continue
		if teilen and Time.get_ticks_usec()-beginn >= 800:
			await get_tree().process_frame
			if not is_instance_valid(wurzel) or not wurzel.is_inside_tree() or wurzel.is_queued_for_deletion():
				return
			beginn = Time.get_ticks_usec()
		baeume += stelle_modelle(wurzel,{art:arten[art]})


# Blattmasken in linearen Kanälen für die vier Zweige pro Art.
const TRIEBE := {
	"Baum_Linde": preload("res://texturen/trieb_linde.png"),
	"Baum_Ahorn": preload("res://texturen/trieb_ahorn.png"),
	"Baum_Birke": preload("res://texturen/trieb_birke.png"),
	"Baum_Fichte": preload("res://texturen/trieb_fichte.png"),
	"Strauch": preload("res://texturen/trieb_strauch.png"),
}


## Zwischen den zehn Hauptästen der Birke und dem hängenden Laub
## fehlen die dünnen Zweige. Einmal am gemeinsam genutzten Modell
## aufbauen, damit auch bei versetzten Blattkarten kein Büschel schwebt.
static func _birkenzweige(netz: ArrayMesh, holz: int, laub: int) -> void:
	var astenden := PackedVector3Array()
	var rinde: PackedVector3Array = netz.surface_get_arrays(holz)[Mesh.ARRAY_VERTEX]
	for p in rinde:
		if Vector2(p.x,p.z).length_squared() < 0.25:
			continue
		if _astabstand_quadrat(p, astenden) > 0.01:
			astenden.append(p)
	if astenden.is_empty():
		return

	# Die längste Dreieckskante einer quadratischen Karte ist ihre Diagonale.
	# Ihre Mitte bleibt auch nach der Neuordnung der Indizes beim Import gleich.
	var flaeche := netz.surface_get_arrays(laub)
	var ecken: PackedVector3Array = flaeche[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = flaeche[Mesh.ARRAY_INDEX]
	var triebe := {}
	for i in range(0, idx.size(), 3):
		var a := ecken[idx[i]]
		var b := ecken[idx[i+1]]
		var c := ecken[idx[i+2]]
		var ab := a.distance_squared_to(b)
		var ac := a.distance_squared_to(c)
		var bc := b.distance_squared_to(c)
		var ort := (a+b if ab >= maxf(ac,bc) else (a+c if ac > bc else b+c))*0.5
		var feld := Vector3i((ort/0.32).floor())
		if not triebe.has(feld):
			triebe[feld] = [ort, _astabstand_quadrat(ort, astenden)]
	var ziele := triebe.values()
	ziele.sort_custom(func(a, b): return a[1] < b[1])

	var hauptaeste := astenden.size()
	var zweige := SurfaceTool.new()
	zweige.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ziel in ziele:
		var ende: Vector3 = ziel[0]
		var anfang := astenden[0]
		var best := INF
		for p in astenden:
			var d := p.distance_squared_to(ende)
			if d < best:
				anfang = p
				best = d
		if best < 0.071:
			continue
		astenden.append(ende)
		var achse := (ende-anfang).normalized()
		var quer := achse.cross(Vector3.UP if absf(achse.y)<0.95 else Vector3.RIGHT).normalized()
		var radius := clampf(0.006+sqrt(best)*0.008,0.008,0.016)
		for i in 3:
			var u := quer.rotated(achse,TAU*i/3.0)
			var v := quer.rotated(achse,TAU*(i+1)/3.0)
			zweige.set_normal((u+v).normalized())
			for punkt in [anfang+u*radius, ende+u*radius*0.5, anfang+v*radius,
					anfang+v*radius, ende+u*radius*0.5, ende+v*radius*0.5]:
				zweige.add_vertex(punkt)
	if astenden.size() > hauptaeste:
		var bast := StandardMaterial3D.new()
		bast.albedo_color = Color(0.32,0.26,0.19)
		bast.roughness = 0.87
		zweige.set_material(bast)
		# Die importierte Schattenkopie hat nur zwei Oberflächen.
		# Für die dritte Fläche denselben Baum auch im Tiefenpass verwenden.
		netz.shadow_mesh = null
		zweige.commit(netz)


static func _astabstand_quadrat(p: Vector3, aeste: PackedVector3Array) -> float:
	var d := INF
	for a in aeste:
		d = minf(d,p.distance_squared_to(a))
	return d


## Das Netz aus dem GLB; das Laub bekommt Alpha-Schnitt und beidseitige Flaechen,
## sonst stehen die Blattkarten als Quadrate da oder verschwinden von hinten.
static func _lade_baum(pfad: String) -> Mesh:
	if not ResourceLoader.exists(pfad):
		push_warning("Baummodell fehlt: %s (Tools/baue_baeume.py, dann konvertiere_sektoren.py)" % pfad)
		return null
	var szene: Node = (load(pfad) as PackedScene).instantiate()
	var mi: MeshInstance3D = szene.find_children("*", "MeshInstance3D", true, false)[0] if szene.find_children("*", "MeshInstance3D", true, false).size() > 0 else null
	if mi == null:
		szene.free()
		return null
	var netz: Mesh = mi.mesh.duplicate()
	var art := pfad.get_file().get_basename()
	var holz_index := -1
	var laub_index := -1
	for i in netz.get_surface_count():
		var m := netz.surface_get_material(i)
		if m is BaseMaterial3D and (m as BaseMaterial3D).albedo_texture != null:
			var laub := ShaderMaterial.new()
			laub.shader = preload("res://shader/kronenlaub.gdshader")
			laub.set_shader_parameter("zweig", TRIEBE.get(art, TRIEBE.Strauch))
			laub.set_shader_parameter("birke", art == "Baum_Birke")
			var grenzen := netz.get_aabb()
			var mitte := grenzen.get_center()
			mitte.y = grenzen.position.y + grenzen.size.y * 0.58
			laub.set_shader_parameter("kronenmitte", mitte)
			laub.set_shader_parameter("kronenhoehe", maxf(0.1, grenzen.size.y))
			laub.set_shader_parameter("nadeln", pfad.ends_with("Fichte.glb"))
			netz.surface_set_material(i, laub)
			laub_index = i
		elif m is BaseMaterial3D:
			var rinde := ShaderMaterial.new()
			rinde.shader = preload("res://shader/rinde.gdshader")
			rinde.set_shader_parameter("struktur", preload("res://texturen/wolkenfeld.png"))
			rinde.set_shader_parameter("birke", art == "Baum_Birke")
			rinde.set_shader_parameter("nadelbaum", art == "Baum_Fichte")
			rinde.set_shader_parameter("rindenfarbe", preload("res://texturen/foto_rinde_farbe.jpg"))
			rinde.set_shader_parameter("rindenrelief", preload("res://texturen/foto_rinde_relief.jpg"))
			netz.surface_set_material(i, rinde)
			holz_index = i
	if art == "Baum_Birke" and netz is ArrayMesh and holz_index >= 0 and laub_index >= 0:
		_birkenzweige(netz, holz_index, laub_index)
	szene.free()
	return netz


# --- Modelle ------------------------------------------------------------------

## Historische Laterne: Sockel, kannelierter Gussmast, Kranz, sechseckige
## Glaslaterne mit Dach und Spitze. Rund 4 m hoch, wie am Hauptplatz.
func _baue_historisch() -> Mesh:
	var guss := _metall(Color(0.06, 0.08, 0.07))
	var netz := ArrayMesh.new()
	_zylinder(netz, guss, 0.0, 0.55, 0.16, 0.13, 8)       # Sockel
	_zylinder(netz, guss, 0.55, 3.25, 0.065, 0.05, 8)     # Mast
	_zylinder(netz, guss, 3.25, 3.35, 0.13, 0.13, 8)      # Kranz unter der Laterne
	_zylinder(netz, _glas(), 3.35, 3.85, 0.17, 0.22, 6)   # Glaslaterne, nach oben weiter
	_zylinder(netz, guss, 3.85, 3.95, 0.27, 0.27, 6)      # Dachkante
	_zylinder(netz, guss, 3.95, 4.20, 0.25, 0.02, 6)      # Dach mit Spitze
	return netz


## Moderner Mast: schlanker Stahlmast, oben ein Ausleger mit flachem Leuchtenkopf
## ueber der Fahrbahn.
func _baue_modern() -> Mesh:
	var stahl := _metall(Color(0.42, 0.44, 0.45))
	var netz := ArrayMesh.new()
	_zylinder(netz, stahl, 0.0, 7.6, 0.08, 0.05, 8)
	_kasten(netz, stahl, Vector3(0, 7.55, -0.7), Vector3(0.08, 0.06, 1.4))      # Ausleger
	_kasten(netz, stahl, Vector3(0, 7.5, -1.45), Vector3(0.28, 0.10, 0.55))     # Leuchtenkopf
	_kasten(netz, _glas(), Vector3(0, 7.44, -1.45), Vector3(0.24, 0.02, 0.48))  # Abdeckung
	return netz


func _metall(farbe: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = farbe
	m.metallic = 0.6
	m.roughness = 0.45
	m.cull_mode = BaseMaterial3D.CULL_DISABLED  # die Zylinder sind von Hand gewickelt
	return m


## Glas der Leuchte: leicht warm, am Tag nur ein Schimmer. Bei Nacht wuerde hier
## das Leuchten aufgedreht.
func _glas() -> StandardMaterial3D:
	if _glas_material != null:
		return _glas_material
	var m := StandardMaterial3D.new()
	_glas_material = m
	m.albedo_color = Color(0.9, 0.86, 0.72)
	m.roughness = 0.15
	m.emission_enabled = true
	m.emission = Color(1.0, 0.82, 0.55)
	m.emission_energy_multiplier = 0.25
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Ein Kegelstumpf als eigene Flaeche im Netz (mit Deckeln), Achse senkrecht.
func _zylinder(netz: ArrayMesh, mat: Material, y0: float, y1: float, r0: float, r1: float, seiten: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in seiten:
		var w0 := TAU * i / seiten
		var w1 := TAU * (i + 1) / seiten
		var a0 := Vector3(cos(w0) * r0, y0, sin(w0) * r0)
		var a1 := Vector3(cos(w1) * r0, y0, sin(w1) * r0)
		var b0 := Vector3(cos(w0) * r1, y1, sin(w0) * r1)
		var b1 := Vector3(cos(w1) * r1, y1, sin(w1) * r1)
		for v: Vector3 in [a0, b0, b1, a0, b1, a1]:
			st.add_vertex(v)
		for v: Vector3 in [Vector3(0, y1, 0), b1, b0, Vector3(0, y0, 0), a0, a1]:
			st.add_vertex(v)
	st.generate_normals()
	st.set_material(mat)
	st.commit(netz)


func _kasten(netz: ArrayMesh, mat: Material, mitte: Vector3, groesse: Vector3) -> void:
	var box := BoxMesh.new()
	box.size = groesse
	var st := SurfaceTool.new()
	st.create_from(box, 0)
	var arr := st.commit_to_arrays()
	var ecken: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in ecken.size():
		ecken[i] += mitte
	arr[Mesh.ARRAY_VERTEX] = ecken
	netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	netz.surface_set_material(netz.get_surface_count() - 1, mat)


## Baummodelle fuer alle (auch strassenmoebel.gd): einmal geladen, dann geteilt.
static var _modelle := {}


static func modell(name: String) -> Mesh:
	if not _modelle.has(name):
		_modelle[name] = _lade_baum("res://daten/modelle/%s.glb" % name)
	return _modelle[name]


## Stellt Modellbaeume als MultiMesh unter wurzel: lagen je Modellname.
static func stelle_modelle(wurzel: Node3D, lagen: Dictionary, sicht := 600.0) -> int:
	var n := 0
	for name: String in lagen:
		var liste: Array = lagen[name]
		if liste.is_empty():
			continue
		var netz := modell(name)
		if netz == null:
			continue
		const Staffel := preload("res://scripts/baumstaffel.gd")
		if name in Staffel.ARTEN:
			if name!="Strauch":
				var gruppe := StaticBody3D.new()
				gruppe.name="Staemme"
				gruppe.collision_layer=8
				gruppe.collision_mask=0
				var form := CylinderShape3D.new()
				form.height=3.6
				form.radius=0.16 if name=="Baum_Birke" else 0.235
				for lage:Transform3D in liste:
					var eig := gruppe.create_shape_owner(gruppe)
					gruppe.shape_owner_set_transform(eig,Transform3D(Basis.IDENTITY,Staffel.stammort(lage.origin)+Vector3.UP*1.65))
					gruppe.shape_owner_add_shape(eig,form)
				wurzel.add_child(gruppe)
			Staffel.stelle(wurzel,name,netz,liste,sicht)
			n += liste.size()
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = netz
		mm.instance_count = liste.size()
		for i in liste.size():
			mm.set_instance_transform(i, liste[i])
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.name = name
		inst.visibility_range_end = sicht
		preload("res://scripts/sichtfeld.gd").haenge(wurzel,inst)
		n += liste.size()
	return n


var mastfelder := {}
var umgefallen := {}
var dunkel := {}

func _mastfeld(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/24),floori(p.z/24))


func _mast_merke(inst: MultiMeshInstance3D, i: int, t: Transform3D) -> void:
	var id := Vector2i(roundi(t.origin.x*10),roundi(t.origin.z*10))
	var kopf := t*Vector3(0,3.45,0) if inst.multimesh.mesh==_netz_historisch else t*Vector3(0,7.2,-1.45)
	var daten := {"inst":inst,"i":i,"t":t,"id":id,"kopf":kopf}
	if umgefallen.has(id):
		_kippe(daten,umgefallen[id],false)
		return
	var feld := _mastfeld(t.origin)
	if not mastfelder.has(feld): mastfelder[feld]={}
	mastfelder[feld][id]=daten


func _physics_process(_dt: float) -> void:
	for a: Auto in get_tree().get_nodes_in_group("spielerauto"):
		if a.linear_velocity.length_squared()<15.0: continue
		var feld := _mastfeld(a.global_position)
		for x in range(feld.x-1,feld.x+2):
			for z in range(feld.y-1,feld.y+2):
				var gruppe: Dictionary = mastfelder.get(Vector2i(x,z),{})
				for id in gruppe:
					var d: Dictionary = gruppe[id]
					if not is_instance_valid(d.inst) or umgefallen.has(id): continue
					var p := a.to_local(d.t.origin)
					var v := a.linear_velocity.slide(Vector3.UP)
					if absf(p.y)>1.4 or absf(p.x)>a.halbe_huelle.x+0.12 or absf(p.z)>a.halbe_huelle.z+0.15+v.length()*_dt: continue
					if v.dot(d.t.origin-a.global_position)>0.0:
						a.maststoss(d.t.origin)
						_kippe(d,v.normalized(),true)


func _kippe(d: Dictionary, richtung: Vector3, animiert: bool) -> void:
	umgefallen[d.id]=richtung
	dunkel[d.kopf]=true
	_licht_uhr=0
	var mm: MultiMesh = d.inst.multimesh
	mm.set_instance_transform(d.i,Transform3D(Basis.from_scale(Vector3.ONE*0.00001),d.t.origin-Vector3.UP*2))
	var mast := MeshInstance3D.new()
	mast.mesh=mm.mesh
	var matt := StandardMaterial3D.new()
	matt.albedo_color=Color("#60656a")
	matt.metallic=0.56
	mast.material_override=matt
	mast.transform=d.t
	mast.visibility_range_end=110
	d.inst.add_child(mast)
	var achse := Vector3.UP.cross(richtung).normalized()
	var ziel := Quaternion(achse,PI*0.5)*mast.quaternion
	if not animiert:
		mast.quaternion=ziel
		mast.position.y+=0.09
		return
	var fall := mast.create_tween()
	fall.tween_property(mast,"quaternion",ziel,0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.parallel().tween_property(mast,"position:y",mast.position.y+0.09,0.65)
	fall.tween_property(mast,"quaternion",Quaternion(achse,-0.085)*ziel,0.10)
	fall.tween_property(mast,"quaternion",ziel,0.14)
	var funken := CPUParticles3D.new()
	funken.one_shot=true
	funken.amount=23
	funken.lifetime=0.43
	funken.explosiveness=1.0
	funken.direction=Vector3.UP
	funken.spread=72
	funken.initial_velocity_min=1.8
	funken.initial_velocity_max=4.5
	funken.gravity=Vector3.DOWN*10
	var punkt := BoxMesh.new()
	punkt.size=Vector3(0.026,0.05,0.026)
	var glow := StandardMaterial3D.new()
	glow.emission_enabled=true
	glow.emission=Color("#ffac3a")
	glow.emission_energy_multiplier=4.0
	punkt.material=glow
	funken.mesh=punkt
	d.inst.add_child(funken)
	funken.global_position=d.t.origin+Vector3.UP*0.38
	funken.finished.connect(funken.queue_free)
	funken.restart()
