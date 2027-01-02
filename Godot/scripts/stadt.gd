class_name Stadt
extends Node3D
## Laedt die Stadtsektoren rund um einen Fokus nach und gibt entfernte wieder frei.
## Ladethreads bereiten Dreiecke, Kollision und Bodenraster vor. Der Aufbau der
## sichtbaren Stadt verteilt sich auf mehrere Bilder.

signal sektor_bereit(id: String)

const RADIUS := 2       ## Sektoren (Chebyshev) um den Fokus, die geladen werden
# Die dicht bebauten Sektoren der West-Ost-Achse enthalten die teuersten
# Kollisionsnetze und Fassaden. Beim ersten Stadtaufbau mit vorbereiten.
# Auch vorbereitete Bodenpakete und große Kollisionsnetze bleiben geladen.
const STADTKERN := Rect2i(-3,-2,4,4)
const ENTLADEN := 3.5   ## Abstand zur nächsten Blockkante in Sektorbreiten
const SICHTWEITE := 1100.0   ## dahinter Dunst (welt.gd); wie GTA nur zeichnen, was man sieht
const Gebaeudegruppe := preload("res://scripts/haeuserblock.gd")
const SHADER := preload("res://shader/stadt.gdshader")
const SHADER_RAND := preload("res://shader/stadtrand.gdshader")
const SHADER_HOF := preload("res://shader/hof_stadtrand.gdshader")
const RAND_BIS := -2    ## Sektorspalten bis hierher (x < -500 m) im Stadtrand-Shader

# Nur beim ersten Aufbau, solange der Spieler noch nicht steuert.
var startaufbau := false
var startumfang := 0
var fokus: Node3D
## Gesetzt von moebel.gd, wenn die Baummodelle geladen sind: dann zeichnet die
## Stadt ihre eigenen Kegelbaeume nicht mehr.
var baeume_als_modell := false
var brunnen_als_modell := false
var sektorgroesse := 500.0
var spawn := {}
var baeume := 0   ## wie viele Baum-Instanzen bisher gestellt wurden
var gauben := 0   ## ... und Dachgauben
var giebel_zahl := 0   ## ... und Barockgiebel

var _kern := {}
var _abbau: Array[String] = []
var _abbau_ab := 0
var _eintraege := {}    # Vector2i -> Verzeichniseintrag
var _geladen := {}      # id -> Node3D
var _in_arbeit := {}    # id -> true
var _fertig: Array = []
class Kollisionsfeld extends RefCounted:
	var ecken := PackedVector3Array()

const Vorlagen := preload("res://scripts/stadtvorlagen.gd")
const Profil := preload("res://scripts/strassenprofil.gd")
const Bordkanten := preload("res://scripts/bordkanten.gd")
const Gehwegwangen := preload("res://scripts/gehwegwangen.gd")
const BODENORDNER := "res://strecke/bodenpakete"
const Brueckenplan := preload("res://scripts/brueckenplan.gd")
const Bodenschnitt := preload("res://scripts/bodenschnitt.gd")
const FRONTORDNER := "res://strecke/strassenmodelle"
var _wandpakete := {}
var _bodenbestand: Dictionary
var _frontbestand: Dictionary
const Strassenfronten := preload("res://scripts/stadtstrecke.gd")
var _strassenfronten: Strassenfronten
const AUFBAU_US := 1450
var _baubild := -1
var baufortschritt := 0
var _weitere_ausstattung := false
var _baubeginn := 0
var _aufbau := {}  # Bereits erzeugte, noch nicht in der Spielwelt registrierte Sektoren.
var _ladejobs := {}  # Sektor-ID -> WorkerThreadPool-Auftrag.
var _sperre := Mutex.new()
var _materialien := {}
var _blockmaterial: ShaderMaterial
var _block_ohne_tor: ShaderMaterial
var _fernmaterial := ShaderMaterial.new()
var _texturen := {}
var _ufermaske:ImageTexture
var _hartmann_belag: Texture2D
var _katharinen_belag: Texture2D
var _breslauer_belag: Texture2D
var _katharinenachse_belag: Texture2D
var _bepflanzung := Bepflanzung.new()
var _hartmannviertel := Hartmannviertel.new()
var _kopf_typ := -1     # Variant-Typkennung von PackedVector3Array, -1 = langsamer Weg
var _fernladen_ab := 0
var _takt := 0.0
var _ausstattung: Array[Dictionary] = []


var _altstadt_m := Vector4.ZERO   ## x0, z0, x1, z1 der Altstadt in Metern


func _ready() -> void:
	_bodenbestand = Vorlagen.verzeichnis(BODENORDNER,Vorlagen.BODEN)
	var wandpfad := BODENORDNER.path_join("waende.res")
	if not _bodenbestand.is_empty() and ResourceLoader.exists(wandpfad):
		_wandpakete = load(wandpfad).get_meta("sektoren",{})
	print("LALABERG_PAKETE boden=",_bodenbestand.size()," waende=",_wandpakete.size())
	_frontbestand = Vorlagen.verzeichnis(FRONTORDNER,Vorlagen.FRONTEN)
	# Fototexturen als gemeinsame Vorgabe, auch für die vorgebackenen Materialien.
	for belag: Shader in [SHADER, SHADER_RAND, SHADER_HOF, preload("res://shader/stadtboden.gdshader"),
			preload("res://shader/hausblock.gdshader"), preload("res://shader/badmarkierung.gdshader")]:
		belag.set_default_texture_parameter("bodenfarbe", preload("res://texturen/foto_boden_farbe.jpg"))
		belag.set_default_texture_parameter("bodenrelief", preload("res://texturen/foto_boden_relief.jpg"))
		belag.set_default_texture_parameter("dachfoto", preload("res://texturen/foto_dach_farbe.jpg"))
		belag.set_default_texture_parameter("dachfotorelief", preload("res://texturen/foto_dach_relief.jpg"))
	preload("res://scripts/schmalzturm.gd").new().baue(self)
	_fernmaterial.shader = preload("res://shader/fernsicht.gdshader")
	_fernmaterial.set_shader_parameter("dachhoehen", preload("res://texturen/lechhoehen.png"))
	var text := FileAccess.get_file_as_string("res://daten/sektoren.json")
	var verz = JSON.parse_string(text)
	if verz == null:
		push_error("daten/sektoren.json fehlt: python3 Tools/konvertiere_sektoren.py ausfuehren")
		return
	sektorgroesse = verz["sektorgroesse"]
	var hartmann_pfad := "res://daten/texturen/hartmann_freiflaechen.tga"
	if ResourceLoader.exists(hartmann_pfad, "Texture2D"):
		_hartmann_belag = load(hartmann_pfad)
	var katharinen_pfad := "res://daten/texturen/katharinen_freiflaechen.tga"
	if ResourceLoader.exists(katharinen_pfad, "Texture2D"):
		_katharinen_belag = load(katharinen_pfad)
	var breslauer_pfad := "res://daten/texturen/breslauer_freiflaechen.tga"
	if ResourceLoader.exists(breslauer_pfad, "Texture2D"):
		_breslauer_belag = load(breslauer_pfad)
	var katharinenachse_pfad := "res://daten/texturen/katharinenachse_freiflaechen.tga"
	if ResourceLoader.exists(katharinenachse_pfad, "Texture2D"):
		_katharinenachse_belag = load(katharinenachse_pfad)
	spawn = verz["spawn"]
	for e in verz["sektoren"]:
		Profil.vorbereiten(e)
		_eintraege[Vector2i(int(e["index"][0]), int(e["index"][1]))] = e
	for k: Vector2i in _eintraege:
		# Besonders grosse Kollisionsnetze kosten beim Registrieren auch
		# ausserhalb der Altstadt einen ganzen Frame oder mehr.
		# Vorbereitete Randblöcke wie den Stadtkern beim Start einsetzen.
		# So registrieren sich ihre Kollisionsformen nicht während der Fahrt.
		if STADTKERN.has_point(k) or _bodenbestand.has(_eintraege[k].id) or int(_eintraege[k].kollision_ecken)>=190000:
			_kern[k] = true
	_kopf_typ = _pruefe_schnellen_weg()
	add_child(preload("res://scripts/regionalbahn.gd").new())
	var orte = JSON.parse_string(FileAccess.get_file_as_string("res://daten/orte.json"))
	if orte is Dictionary and orte.has("altstadt"):
		var a: Array = orte["altstadt"]   # Zentimeter: x0, y0, x1, y1 -> Meter: x0, z0, x1, z1
		_altstadt_m = Vector4(minf(a[0], a[2]), minf(a[1], a[3]), maxf(a[0], a[2]),
				maxf(a[1], a[3])) / 100.0
	print("LALABERG_STADT sektoren=%d schneller_weg=%s" % [_eintraege.size(), _kopf_typ >= 0])


func _process(delta: float) -> void:
	# Angefangene Gruppen vor dem nächsten 250-ms-Suchlauf abarbeiten.
	if _weitere_ausstattung and fokus != null and _takt > delta:
		_ausstattung_nachziehen(Vector2(fokus.global_position.x,fokus.global_position.z))
	_takt -= delta
	if _takt <= 0.0 and fokus != null:
		_takt = 0.06 if startaufbau else 0.25
		_aktualisiere()
	_sperre.lock()
	var daten = _fertig.pop_front() if not _fertig.is_empty() else null
	_sperre.unlock()
	if daten != null:
		var id: String = daten.eintrag.id
		WorkerThreadPool.wait_for_task_completion(_ladejobs[id])
		_ladejobs.erase(id)
		if daten.has("boden"):
			_veroeffentliche_sektor(daten)
		else:
			_baue_sektor(daten)
	elif not _abbau.is_empty() and fokus != null and Time.get_ticks_msec() >= _abbau_ab:
		# Ein Grenzübertritt kann eine ganze Reihe Sektoren ausmustern.
		# Den Szenenbaum höchstens eines Sektors pro freiem Bild abbauen.
		var id: String = _abbau.pop_back()
		if _geladen.has(id):
			var alt: Node3D = _geladen[id]
			var position_jetzt := fokus.global_position
			if _zu_weit(alt.get_meta("index"),Vector2(position_jetzt.x,position_jetzt.z)):
				_geladen.erase(id)
				alt.queue_free()
				# Auch die verzögerte Freigabe im Renderer auslaufen lassen.
				_abbau_ab = Time.get_ticks_msec() + 500


func sektor_an(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / sektorgroesse), floori(pos.z / sektorgroesse))


func ist_geladen(id: String) -> bool:
	return _geladen.has(id)


## Der Knoten eines geladenen Sektors - dort haengt die Moeblierung (moebel.gd)
## ihre Laternen an, damit sie mit dem Sektor wieder verschwinden.
func wurzel_von(id: String) -> Node3D:
	return _geladen.get(id, null)


## Baumstandorte eines Sektors aus sektoren.json: [x, y, z, Groesse, Streuwert].
func baeume_von(index: Vector2i) -> Array:
	return _eintraege.get(index, {}).get("baeume", [])


func eintrag_fuer(pos: Vector3) -> Dictionary:
	return _eintraege.get(sektor_an(pos), {})


# Detailarbeit erst vor der jeweiligen Sichtweite starten. Der Vorlauf
# deckt die Kamera hinter dem Auto und mehrere Sekunden Anfahrt ab.
func vormerken(wurzel: Node3D, sicht: float, auftrag: Callable) -> void:
	var k: Vector2i = wurzel.get_meta(&"index")
	var radius := sicht+130.0
	# Die Lebensdauer des Sektors bestimmt nicht die Sichtweite der Ausstattung.
	if fokus==null or _entfernung_zum_sektor(k,Vector2(fokus.global_position.x,fokus.global_position.z))<=radius:
		auftrag.call()
		return
	_ausstattung.append({"sektor":wurzel,"index":k,"radius":radius,"auftrag":auftrag})


func _ausstattung_nachziehen(ort: Vector2) -> void:
	# Bei gemeinsamen Sektorgrenzen nicht sämtliche Höfe, Straßenmöbel
	# und Ladenfronten im selben Bild beginnen. 130 m Vorlauf bleiben.
	_weitere_ausstattung = false
	var frist := Time.get_ticks_usec()+650
	for i in range(_ausstattung.size()-1,-1,-1):
		var eintrag := _ausstattung[i]
		if not is_instance_valid(eintrag.sektor) or eintrag.sektor.is_queued_for_deletion():
			_ausstattung.remove_at(i)
		elif _entfernung_zum_sektor(eintrag.index,ort)<=eintrag.radius:
			_ausstattung.remove_at(i)
			eintrag.auftrag.call()
			if not startaufbau and Time.get_ticks_usec() >= frist:
				_weitere_ausstattung = i > 0
				return


func _aktualisiere() -> void:
	var mitte := sektor_an(fokus.global_position)
	var gewuenscht: Array = []
	for dx in range(-RADIUS, RADIUS + 1):
		for dy in range(-RADIUS, RADIUS + 1):
			var k := mitte + Vector2i(dx, dy)
			if _eintraege.has(k):
				gewuenscht.append(k)
	var ort := Vector2(fokus.global_position.x, fokus.global_position.z)
	# Ferne, ohnehin ausgeblendete Kernsektoren erst beim Annaehern
	# laden. Bereits aufgebaute bleiben wie bisher fuer die Rueckfahrt.
	for k: Vector2i in _kern:
		if not gewuenscht.has(k) and _kern_noetig(k):
			gewuenscht.append(k)
	if startaufbau:
		startumfang = gewuenscht.size()
	_ausstattung_nachziehen(ort)
	var blick := ort
	var fahrend := fokus is VehicleBody3D
	var kamera := get_viewport().get_camera_3d()
	var fahrtblick := Vector2.ZERO
	if fahrend:
		var tempo := (fokus as VehicleBody3D).linear_velocity
		blick += Vector2(tempo.x,tempo.z).limit_length(38.0)*3.0
		if tempo.length_squared() > 4.0 and kamera != null:
			var vorne := -kamera.global_basis.z
			fahrtblick = Vector2(vorne.x,vorne.z).normalized()
	gewuenscht.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return _entfernung_zum_sektor(a,blick) < _entfernung_zum_sektor(b,blick))
	var jetzt := Time.get_ticks_msec()
	for k: Vector2i in gewuenscht:
		var e: Dictionary = _eintraege[k]
		var id: String = e["id"]
		if _geladen.has(id) or _in_arbeit.has(id):
			continue
		# Nahe Fahrbahn weiter parallel vorbereiten. Bei Fernsektoren
		# nur einen Aufbau gleichzeitig am Hauptthread zulassen.
		if fahrend and not _in_arbeit.is_empty() and _entfernung_zum_sektor(k,blick)>180.0:
			break
		if _in_arbeit.size() >= (4 if startaufbau else 2):
			break
		# Fahrbahn und Nachbarsektoren in Fahrtrichtung sofort laden. Fernere
		# Stadtblöcke zeitversetzt einspielen, damit ihre großen Netze und
		# Kollisionskörper nicht im selben Physikschritt registriert werden.
		if fahrend and not _kern.has(k) and _entfernung_zum_sektor(k,blick) > 180.0:
			# Ein vollständig hinter der Kamera liegender 500-m-Block ist
			# weder im Bild noch unter den Rädern. Beim Umschauen, Zurückfahren
			# und Anhalten wird die Auswahl erneut geprüft.
			var unten := Vector2(k) * sektorgroesse
			var vorderste := unten + Vector2(sektorgroesse if fahrtblick.x > 0.0 else 0.0, sektorgroesse if fahrtblick.y > 0.0 else 0.0)
			if (vorderste-ort).dot(fahrtblick) < -180.0:
				continue
			if jetzt < _fernladen_ab:
				continue
			_fernladen_ab = jetzt + 1650
		_in_arbeit[id] = true
		_ladejobs[id] = WorkerThreadPool.add_task(_lese.bind(e))
	for id: String in _geladen.keys():
		var knoten: Node3D = _geladen[id]
		var k: Vector2i = knoten.get_meta("index")
		# Vorgehaltene Sektoren ausserhalb des normalen Ladebereichs
		# muessen nicht in die Sichtpruefung jedes einzelnen Bildes.
		if _kern.has(k):
			var nah := _entfernung_zum_sektor(k,ort) < SICHTWEITE+200.0
			if knoten.visible != nah:
				knoten.visible = nah
		if _zu_weit(k,ort) and not _abbau.has(id):
			_abbau.append(id)


func _zu_weit(k: Vector2i, ort: Vector2) -> bool:
	# An Gitterecken sonst gleich zwei ganze Reihen auf einmal abbauen.
	return not _kern.has(k) and _entfernung_zum_sektor(k,ort) > ENTLADEN*sektorgroesse


func _entfernung_zum_sektor(k: Vector2i, ort: Vector2) -> float:
	var unten := Vector2(k)*sektorgroesse
	return ort.distance_to(ort.clamp(unten, unten + Vector2.ONE*sektorgroesse))


func _kern_noetig(k: Vector2i) -> bool:
	# Vorbereitete Pakete entlang der Ost-West-Achse beim Spielstart
	# registrieren. Die Sichtprüfung bleibt auch für diese Sektoren aktiv.
	var ort := Vector2(fokus.global_position.x,fokus.global_position.z)
	var abstand := _entfernung_zum_sektor(k,ort)
	if startaufbau and _bodenbestand.has(_eintraege[k].id):
		if k.x in [0,1] and k.y >= -2 and k.y <= 1:
			return true
		# Ein zusätzliches Sektorfeld Vorlauf für große fertige Pakete.
		# Sonst registriert sich z. B. S_N1_N3 mitten in der REWE-Kurve.
		if int(_eintraege[k].kollision_ecken) >= 190000 and abstand <= SICHTWEITE + 400.0 + sektorgroesse:
			return true
	return abstand <= SICHTWEITE + 400.0


## Auch in den Pausen zwischen zwei Fernladungen ist die Umgebung erst
## vollständig, wenn jeder angeforderte Sektor tatsächlich spielbereit ist.
func umgebung_geladen() -> bool:
	if fokus == null:
		return false
	var mitte := sektor_an(fokus.global_position)
	for k: Vector2i in _kern:
		if _kern_noetig(k) and not _geladen.has(_eintraege[k].id):
			return false
	for dx in range(-RADIUS,RADIUS+1):
		for dz in range(-RADIUS,RADIUS+1):
			var eintrag: Dictionary = _eintraege.get(mitte+Vector2i(dx,dz), {})
			if not eintrag.is_empty() and not _geladen.has(eintrag.id):
				return false
	return true


# --- Arbeitsthread ---------------------------------------------------------

func _lese(e: Dictionary, mit_bodenpaket := true) -> void:
	var abschnitte: Array = []
	var bloecke := {}
	var sektorindex := Vector2i(int(e.index[0]),int(e.index[1]))
	var pruefmaterial := "--lod2rot" in OS.get_cmdline_user_args()
	var bodenpaket: Resource
	if mit_bodenpaket and not pruefmaterial and _bodenbestand.has(e.id):
		var pfad := BODENORDNER.path_join(String(e.id)+".res")
		if ResourceLoader.exists(pfad):
			var paket := ResourceLoader.load(pfad)
			if paket != null and paket.get_meta("quelle","") == bodenquelle(e):
				bodenpaket = paket
	# Geometrie für Schaufenster, Gärten und Bahnsteige ist bereits als
	# native Szene gebaut. Der Leseauftrag lädt Netze und Formen gemeinsam.
	var modellpfad := FRONTORDNER.path_join(String(e.id)+".scn")
	var strassenmodell: PackedScene
	if _frontbestand.get(e.id,false) and ResourceLoader.exists(modellpfad):
		strassenmodell = ResourceLoader.load(modellpfad, "PackedScene")
	var basis: PackedScene
	if bodenpaket != null and baeume_als_modell and brunnen_als_modell:
		var pfad := BODENORDNER.path_join(String(e.id)+".scn")
		if ResourceLoader.exists(pfad):
			basis = ResourceLoader.load(pfad, "PackedScene")
	var giebel := PackedFloat32Array()
	var flaechen := PackedVector3Array()
	var zuschnitt := {"badwege":{},"sichtwaende":PackedVector3Array(),"wandindizes":PackedInt32Array()}
	if basis == null:
		var f := FileAccess.open("res://daten/sektoren/%s.msh" % e["id"], FileAccess.READ)
		if f == null:
			push_error("Sektor fehlt: %s" % e["id"])
		else:
			for a: Dictionary in e["abschnitte"]:
				var ecken := f.get_buffer(int(a["v"]) * 12).to_float32_array()
				var indizes := f.get_buffer(int(a["i"]) * 4).to_int32_array()
				# Die alten Kartendaten enthalten 372 starre Menschen aus Quadern. Passanten
				# gehen heute selbst (passant.gd). Der leere Abschnitt hält die Nummern gleich.
				if a["a"] in ["Haut","Stoff"]:
					indizes = PackedInt32Array()
				var abschnitt := {"pos": _zu_vec3(ecken), "idx": indizes}
				if a.get("uv", false):
					var uv_bytes := f.get_buffer(int(a["v"]) * 8)
					abschnitt["uv"] = _zu_vec2(uv_bytes)
				elif a["a"] == "Laden":
					# Die LoD2-Zone besteht aus senkrechten 2,30-m-Bändern mit Deckflächen.
					# Aus den vollen Wanddreiecken die Höhe über der eigenen Brüstung
					# übernehmen. So bleiben die Regale auch am Hang waagerecht.
					var pos: PackedVector3Array = abschnitt["pos"]
					var uv := PackedVector2Array()
					uv.resize(pos.size())
					for j in range(0,indizes.size(),3):
						var unten := minf(pos[indizes[j]].y,minf(pos[indizes[j+1]].y,pos[indizes[j+2]].y))
						var oben := maxf(pos[indizes[j]].y,maxf(pos[indizes[j+1]].y,pos[indizes[j+2]].y))
						if oben-unten>0.30:
							for k in 3:
								var v := indizes[j+k]
								uv[v] = Vector2(0,(pos[v].y-unten)/(oben-unten))
					abschnitt["uv"] = uv
				abschnitte.append(abschnitt)
		var c := FileAccess.open("res://daten/sektoren/%s.col" % e["id"], FileAccess.READ)
		if bodenpaket == null and c != null and int(e["kollision_ecken"]) > 0:
			flaechen = _zu_vec3(c.get_buffer(int(e["kollision_ecken"]) * 12).to_float32_array())
		if ABSENKUNGEN.has(sektorindex):
			var stellen: Dictionary = ABSENKUNGEN[sektorindex]
			for i in abschnitte.size():
				if e.abschnitte[i].n in ["Gehweg_332","Road_111"]:
					_hoehenangleich(abschnitte[i].pos,stellen)
			_hoehenangleich(flaechen,stellen)
		if sektorindex == Vector2i(-4,-1):
			flaechen = preload("res://scripts/frieda_weber.gd").ebne_garagenzufahrten(e,abschnitte,flaechen)
			flaechen = preload("res://scripts/hausschnitt.gd").schneide(e,abschnitte,flaechen)
		if sektorindex in [Vector2i(-4,1),Vector2i.ZERO]:
			_altdachreste(e,abschnitte)
		flaechen=preload("res://scripts/rueckweg.gd").schnitt(e,abschnitte,flaechen)
		# Beim getrennten Laden von Modell und fertiger Kollision ergänzt der
		# Bahneinschnitt nur das Netz. Seine einzelnen Ersatzdreiecke sind
		# kein vollständiger Rohboden für die Indizes des Uferwegs.
		if bodenpaket != null:
			flaechen.clear()
		flaechen=preload("res://scripts/weganschluss.gd").anpassen(e,abschnitte,flaechen)
		flaechen=Brueckenplan.anpassen(e,abschnitte,flaechen)
		if e.id == "S_N4_P3":
			flaechen = preload("res://scripts/erpftinger_strasse.gd").durchfahrt(e,abschnitte,flaechen)
		if sektorindex == Katharinenschule.SEKTOR:
			flaechen = preload("res://scripts/katharinenschnitt.gd").oeffne(e,abschnitte,flaechen)
		if sektorindex == Klinikum.SEKTOR:
			flaechen = preload("res://scripts/klinikschnitt.gd").oeffne(e,abschnitte,flaechen)
		if sektorindex == Vector2i(-3,-2):
			flaechen=preload("res://scripts/schulwand.gd").oeffne(e,abschnitte,flaechen)
		if sektorindex == Vector2i(-3,-1):
			flaechen = _werkstatthof(e,abschnitte,_annahme(e,abschnitte,flaechen))
		if sektorindex == Vector2i(-1,0):
			flaechen = preload("res://scripts/katharinenweg.gd").schnitt(e,abschnitte,flaechen)
		if sektorindex in [Vector2i(-2,1),Vector2i(-3,1)]:
			flaechen = _danziger_platz(e,abschnitte,flaechen)
		Bodenschnitt.stutze(e,abschnitte)
		Bodenschnitt.autobahnbruecke(e,abschnitte)
		if not mit_bodenpaket or (bodenpaket == null and e.id in Bodenschnitt.ROH):
			flaechen = Bodenschnitt.anpassen(e,abschnitte,flaechen)
		# Der Rückweg schneidet unter anderem Schuppenwände am Bahnsteig aus.
		# Erst anschließend die verbleibenden Fassaden in räumliche Gruppen eintragen.
		# Beim Backen die Rohhöhe lassen, sonst würde die Laufzeitkorrektur
		# beim nächsten Laden desselben Pakets doppelt angewandt.
		if mit_bodenpaket and bodenpaket == null:
			Profil.runde(e.id, flaechen)
			Gehwegwangen.flaechen(e.id, flaechen)
		if e.id in ["S_N1_P1","S_N2_N1","S_N2_N2"]:
			_hanglicht(e,abschnitte)
		if not pruefmaterial:
			Gebaeudegruppe.pruefe_giebel(e.abschnitte,abschnitte)
			for i in abschnitte.size():
				var a: Dictionary = e.abschnitte[i]
				var abschnitt: Dictionary = abschnitte[i]
				if abschnitt.idx.is_empty():
					continue
				# Geänderte Tor-, Brücken- und Marktflächen bleiben auf ihrem bestehenden
				# Zuschnitt. Die anderen Stadtfassaden lassen sich direkt hier bündeln.
				if Gebaeudegruppe.ARTEN.has(a.a) and (sektorindex.x > RAND_BIS or String(a.n).begins_with("LoD2_")) and \
						not (sektorindex == Vector2i(-1,-1) and a.a in ["Wall","WandModern","Laden","Sockel","Gesims","Giebel","Lichtband"]) and \
						not (e.has("karolinenbruecke") and a.a in ["Flachdach","WandBeton","Sockel"]) and \
						not (sektorindex == Vector2i.ZERO and a.n in ["Roof_211","Sockel_432"]):
					Gebaeudegruppe.sammle(bloecke, abschnitt, a)
					abschnitt["im_block"] = true
		zuschnitt = _schneide_flaechen(e,sektorindex,abschnitte)
	var gb := FileAccess.open("res://daten/sektoren/%s.giebel" % e["id"], FileAccess.READ)
	if gb != null and int(e.get("giebel", 0)) > 0:
		giebel = gb.get_buffer(int(e["giebel"]) * Giebel.SPALTEN * 4).to_float32_array()
	var gauben := PackedFloat32Array()
	var gf := FileAccess.open("res://daten/sektoren/%s.gauben" % e["id"], FileAccess.READ)
	if gf != null and int(e.get("gauben", 0)) > 0:
		gauben = gf.get_buffer(int(e["gauben"]) * Gauben.SPALTEN * 4).to_float32_array()
	var baeume := PackedFloat32Array()
	var bf := FileAccess.open("res://daten/sektoren/%s.baeume" % e["id"], FileAccess.READ)
	if bf != null and int(e.get("baumreihen", 0)) > 0:
		baeume = bf.get_buffer(int(e["baumreihen"]) * Baeume.SPALTEN * 4).to_float32_array()
	# Dieselben Dreiecke wie in den sichtbaren Netzen. Bei Rohdaten bereits
	# auf dem Ladethread sammeln, bei Paketen nur passende Geometrie zulassen.
	var waende := {}
	if basis == null and not pruefmaterial:
		waende = _wanddaten(e,sektorindex,abschnitte,bloecke)
	elif bodenpaket != null and _wandpakete.has(e.id):
		var paket: Dictionary = _wandpakete[e.id]
		if paket.quelle == bodenpaket.get_meta("quelle"):
			waende = paket
	var profile:Array=Gehwegwangen.formen(e.id,Profil.formen(e.id,bodenpaket)) if bodenpaket!=null else []
	_sperre.lock()
	_fertig.append({"profile":profile,"waende":waende,"basis":basis, "bodenpaket":bodenpaket, "strassenmodell":strassenmodell, "badwege":zuschnitt.badwege, "sichtwaende":zuschnitt.sichtwaende, "wandindizes":zuschnitt.wandindizes,
			"bloecke": bloecke,"eintrag": e, "abschnitte": abschnitte, "flaechen": flaechen, "baeume": baeume,
			"gauben": gauben, "giebel": giebel})
	_sperre.unlock()


# Die Reihenfolge entspricht _baue_stadtnetz. Der Shader unterscheidet
# blinde Wandfelder im Block ueber UV2.y. Sie tragen nur zum Umriss bei.
static func _wanddaten(e: Dictionary, k: Vector2i, teile: Array, bloecke: Dictionary) -> Dictionary:
	var punkte := PackedVector3Array()
	var blind := PackedByteArray()
	for i in teile.size():
		var meta: Dictionary = e.abschnitte[i]
		if teile[i].has("im_block") or meta.a not in ["Wall","Gesims","Giebel"]:
			continue
		if k.x <= RAND_BIS and not String(meta.n).begins_with("LoD2_"):
			continue
		var pos: PackedVector3Array = teile[i].pos
		var idx: PackedInt32Array = teile[i].idx
		for j in idx:
			punkte.append(pos[j])
	blind.resize(punkte.size()/3)
	for block: Gebaeudegruppe in bloecke.values():
		var idx := block.indizes
		var arten := block.arten
		var pos := block.punkte
		for j in range(0,idx.size()-2,3):
			var art := arten[idx[j]]
			if art.x==3.0 and (art.y==0.0 or art.y==0.25):
				punkte.append(pos[idx[j]])
				punkte.append(pos[idx[j+1]])
				punkte.append(pos[idx[j+2]])
				blind.append(1 if art.y>0.1 else 0)
	return {"punkte":punkte,"blind":blind}


# Endpunkte von Gehwegkeilen an den Einmündungen. Importkoordinaten
# in Zentimetern (x,y,z) -> Sollhöhe auf dem benachbarten Asphalt.
# Nur exakte Treffer ändern, damit ein neuer Import keine andere Ecke absenkt.
const ABSENKUNGEN := {
	Vector2i(-1,0): {Vector3i(-40757,945,37969):9.34, Vector3i(-42801,1024,42910):10.13},
	Vector2i(-2,1): {Vector3i(-52799,1108,58193):10.97},
	Vector2i(-3,0): {Vector3i(-134127,2325,20982):23.15},
	Vector2i(-2,-1): {Vector3i(-62876,1465,-39645):14.55},
	Vector2i(-4,-1): {
		Vector3i(-151502,2204,-7316):21.93, Vector3i(-151420,2192,-7477):21.81,
		Vector3i(-152108,2187,-7623):21.77, Vector3i(-152027,2177,-7783):21.67,
		# Den abrupten Wechsel der Querneigung über der Unterführung verteilen.
		Vector3i(-164585,2719,-8000):27.26, Vector3i(-164500,2663,-7605):26.59,
	},
}

static func _hoehenangleich(punkte: PackedVector3Array, stellen: Dictionary) -> void:
	for i in punkte.size():
		var ort := punkte[i]
		var schluessel := Vector3i((ort*100.0).round())
		if stellen.has(schluessel):
			ort.y = stellen[schluessel]
			punkte[i] = ort


# Aus dem DOP-Umriss in Tools/katharinenachse.py, beidseits der
# Sektorgrenze x = -1000. Die vier Arme enden an den Anschlussquerschnitten.
static var _platz := PackedVector2Array([
	Vector2(-1031.6,765.5), Vector2(-1019.0,759.4), Vector2(-1018.9,754.5),
	Vector2(-1006.6,754.5), Vector2(-1004.9,779.86), Vector2(-999.17,792.51),
	Vector2(-983.71,803.93), Vector2(-976.8,805.72), Vector2(-979.6,817.7),
	Vector2(-995.36,813.72), Vector2(-998.12,820.66), Vector2(-997.5,828.0),
	Vector2(-1012.9,828.0), Vector2(-1014.2,813.5), Vector2(-1016.62,799.0),
	Vector2(-1019.5,795.2), Vector2(-1025.6,795.4), Vector2(-1031.1,786.8),
	Vector2(-1023.25,780.6),
])

static func auf_danziger_platz(p: Vector2) -> bool:
	return p.x > -1032.0 and p.x < -976.0 and p.y > 754.0 and p.y < 828.1 and Geometry2D.is_point_in_polygon(p,_platz)


# Zusammenhängende Fahrbahndecke. Die alten Gehwegkeile dürfen weder
# sichtbar bleiben noch die Räder anheben. Den Rest des Gehwegs außerhalb
# des Umrisses erhalten und exakt dieselben Dreiecke in die Physik übernehmen.
static func _danziger_platz(e: Dictionary, teile: Array, flaechen: PackedVector3Array) -> PackedVector3Array:
	var entfernt := {}
	var ergaenzt := PackedVector3Array()
	var asphalt := PackedVector3Array()
	for i in teile.size():
		var name: String = e.abschnitte[i].n
		if name == "Road_111":
			_suedast(teile[i],int(e.index[0]),asphalt)
			continue
		if name not in ["Gehweg_332","Bordstein_0","FurtenUndSpuren"]:
			continue
		var pos: PackedVector3Array = teile[i].pos
		var idx: PackedInt32Array = teile[i].idx
		var frei := PackedInt32Array()
		var start := 0
		for j in range(0,idx.size(),3):
			var a := pos[idx[j]]
			if a.x < -1044 or a.x > -965 or a.z < 742 or a.z > 840:
				continue
			var b := pos[idx[j+1]]
			var c := pos[idx[j+2]]
			var mitte := (a+b+c)/3.0
			var innen := auf_danziger_platz(Vector2(mitte.x,mitte.z))
			if name == "FurtenUndSpuren":
				# Drei alte, vormals durch Gehwege verdeckte Markierungen
				# werden vom Belagshader direkt auf das Höhenprofil gelegt.
				var ost := absf(mitte.x+988.15)<3.9 and absf(mitte.z-808.06)<2.1
				var sued := absf(mitte.x+1004.0)<5.6 and absf(mitte.z-818.7)<2.2
				if not ost and not sued:
					continue
			elif name == "Gehweg_332":
				var dreieck := PackedVector2Array([Vector2(a.x,a.z), Vector2(b.x,b.z), Vector2(c.x,c.z)])
				var normal := (b-a).cross(c-a)
				if absf(normal.y) > 0.0001:
					if not innen and not auf_danziger_platz(dreieck[0]) and not auf_danziger_platz(dreieck[1]) and not auf_danziger_platz(dreieck[2]):
						continue
					for rest: PackedVector2Array in Geometry2D.clip_polygons(dreieck,_platz):
						var indizes := Geometry2D.triangulate_polygon(rest)
						for m in range(0,indizes.size(),3):
							for n in 3:
								var punkt := rest[indizes[m+(2-n if normal.y>0.0 else n)]]
								var y := a.y-((punkt.x-a.x)*normal.x+(punkt.y-a.z)*normal.z)/normal.y
								ergaenzt.append(Vector3(punkt.x,y,punkt.y))
				elif not innen:
					continue
				entfernt[[a,b,c]] = true
			elif not innen:
				continue
			frei.append_array(idx.slice(start,j))
			start = j+3
		frei.append_array(idx.slice(start))
		if name == "Gehweg_332":
			if int(e.index[0]) == -3:
				# Gegenüber den Wintergärten endeten beide Gehwegstücke im Gras.
				# Die vier offenen Kantenpunkte liegen auf verschiedenen Höhen.
				var links := Vector3(-1020.78,25.04,895.69)
				var rechts := Vector3(-1019.24,25.02,896.62)
				var innen := Vector3(-1020.53,25.03,895.01)
				var aussen := Vector3(-1018.75,25.01,895.31)
				ergaenzt.append_array([links,innen,aussen,links,aussen,rechts])
				var ab := Vector3.DOWN*0.14
				ergaenzt.append_array([innen,links,links+ab,innen,links+ab,innen+ab,
						rechts,aussen,aussen+ab,rechts,aussen+ab,rechts+ab])
			for p in ergaenzt:
				frei.append(pos.size())
				pos.append(p)
			teile[i].pos = pos
		teile[i].idx = frei
	var boden := PackedVector3Array()
	var beginn := 0
	for i in range(0,flaechen.size(),3):
		var a := flaechen[i]
		if a.x < -1044 or a.x > -965 or a.z < 742 or a.z > 840:
			continue
		if entfernt.has([a,flaechen[i+1],flaechen[i+2]]):
			boden.append_array(flaechen.slice(beginn,i))
			beginn = i+3
	boden.append_array(flaechen.slice(beginn))
	boden.append_array(ergaenzt)
	boden.append_array(asphalt)
	return boden


# Holzhauser Str. 12. Das Luftbild zeigt hier einen durchgehenden Rangierhof.
# Der Straßenimport hat die internen Fahrwege beidseitig mit Gehwegen versehen.
const HOF_ECKE := Vector2(-1476.55,-136.97)
const HOF_WINKEL := 0.104

static func _windfang(p:Vector3) -> bool:
	var ort:=(Vector2(p.x,p.z)-HOF_ECKE).rotated(HOF_WINKEL)
	return ort.x>5.56 and ort.x<8.34 and absf(ort.y-1.355)<0.035

## Die vier Frontdreiecke des Windfangs durch die seitlichen Glasfelder mit
## Durchgang ersetzen. Das Dach und beide seitlichen Rücksprünge bleiben.
static func _annahme(e:Dictionary,teile:Array,boden:PackedVector3Array) -> PackedVector3Array:
	for i in teile.size():
		if e.abschnitte[i].a!="WandHalle":continue
		var p:PackedVector3Array=teile[i].pos
		var idx:PackedInt32Array=teile[i].idx
		var neu:=PackedInt32Array()
		var start:=0
		for j in range(0,idx.size(),3):
			if _windfang(p[idx[j]]) and _windfang(p[idx[j+1]]) and _windfang(p[idx[j+2]]):
				neu.append_array(idx.slice(start,j))
				start=j+3
		neu.append_array(idx.slice(start))
		teile[i].idx=neu
	var frei:=PackedVector3Array()
	var von:=0
	for i in range(0,boden.size(),3):
		if absf(boden[i].x+1469.5)>2:continue
		if _windfang(boden[i]) and _windfang(boden[i+1]) and _windfang(boden[i+2]):
			frei.append_array(boden.slice(von,i))
			von=i+3
	frei.append_array(boden.slice(von))
	return frei

static func _werkstatthof(e: Dictionary,teile: Array,boden: PackedVector3Array) -> PackedVector3Array:
	var entfernt := {}
	var asphalt := PackedVector3Array()
	for i in teile.size():
		var art: String = e.abschnitte[i].n
		if art not in ["Gehweg_332","Bordstein_0","Road_111"]:
			continue
		var p: PackedVector3Array = teile[i].pos
		var idx: PackedInt32Array = teile[i].idx
		if art == "Road_111":
			# Das leichte Gefälle bleibt erhalten. Die beiden Randstreifen
			# laufen in die bestehenden Zufahrten aus.
			var start := p.size()
			var spalten := [-5.05,-0.82,6.4,13.0,18.9,22.7,26.5,31.45]
			var tiefen := [-0.2,2.9,6.9,9.42,14.2,19.6]
			var n := spalten.size()
			for z: float in tiefen:
				for x: float in spalten:
					var ort := HOF_ECKE+Vector2(x,z).rotated(-HOF_WINKEL)
					var y := 20.642+0.0064*x+0.0218*z
					p.append(Vector3(ort.x,y,ort.y))
			for j in tiefen.size()-1:
				for s in n-1:
					if s==0 and j>=3:
						continue
					var a := start+j*n+s
					for v: int in [a,a+1,a+n,a+1,a+n+1,a+n]:
						idx.append(v)
						asphalt.append(p[v])
			teile[i].pos = p
			teile[i].idx = idx
			continue
		var neu := PackedInt32Array()
		var beginn := 0
		for j in range(0,idx.size(),3):
			var a := p[idx[j]]
			if absf(a.x+1464)>23 or absf(a.z+131)>17:
				continue
			var b := p[idx[j+1]]
			var c := p[idx[j+2]]
			var mitte := (a+b+c)/3.0
			var q := (Vector2(mitte.x,mitte.z)-HOF_ECKE).rotated(HOF_WINKEL)
			if q.x < -6.8 or q.x > 30.9 or q.y < -1.0 or q.y > 19.4:
				continue
			if art=="Gehweg_332":
				entfernt[[a,b,c]] = true
			neu.append_array(idx.slice(beginn,j))
			beginn = j+3
		neu.append_array(idx.slice(beginn))
		teile[i].idx = neu
	var frei := PackedVector3Array()
	var von := 0
	for j in range(0,boden.size(),3):
		var a := boden[j]
		if absf(a.x+1464)<23 and absf(a.z+131)<17 and entfernt.has([a,boden[j+1],boden[j+2]]):
			frei.append_array(boden.slice(von,j))
			von = j+3
	frei.append_array(boden.slice(von))
	frei.append_array(asphalt)
	return frei


# Unter den ehemaligen Inseln fehlt die Asphaltdecke. Gemeinsame Stützpunkte
# am Kartenrand x=-1000, leichte Querneigung und auslaufende Anschlüsse
# an die vorhandenen Fahrspuren. Koordinaten und Höhen in Metern.
static func _suedast(teil: Dictionary, sektor_x: int, kollision: PackedVector3Array) -> void:
	var pos: PackedVector3Array = teil.pos
	var idx: PackedInt32Array = teil.idx
	var spalten := [-1012.0,-1010.0,-1007.0,-1004.0,-1000.0] if sektor_x==-3 else [-1000.0,-998.25]
	var start := pos.size()
	for z: float in [802.0,806.5,811.0,815.0,819.0,823.0,827.9]:
		var anschluss := 0.026*(1.0-smoothstep(0.0,4.4,minf(z-802.0,827.9-z)))
		for x: float in spalten:
			var quer := minf(0.021,-0.006*(x+1004.0))
			var y := 24.932+quer-0.00365*(z-818.0)-anschluss
			pos.append(Vector3(x,y,z))
	var breite := spalten.size()
	for reihe in 6:
		for i in breite-1:
			var a := start+reihe*breite+i
			for j: int in [a,a+1,a+breite,a+1,a+breite+1,a+breite]:
				idx.append(j)
				kollision.append(pos[j])
	teil.pos = pos
	teil.idx = idx


## Nur Rohdaten. Große Fassaden- und Straßenflächen können mehrere Tausend
## Dreiecke enthalten. Ihre Schnitte und Sichtwände gehören in den Leseauftrag.
func _schneide_flaechen(e: Dictionary, k: Vector2i, abschnitte: Array) -> Dictionary:
	const Inselbad := preload("res://scripts/inselbad.gd")
	var badwege := {}
	var sichtwaende := PackedVector3Array()
	var wandindizes := PackedInt32Array()
	for i in abschnitte.size():
		var a: Dictionary = abschnitte[i]
		var meta: Dictionary = e.abschnitte[i]
		var meta_art: String = meta.a
		var indizes: PackedInt32Array = a.idx
		if k==Vector2i(-1,-1) and meta_art in Inselbad.ALTWEGE:
			Inselbad.merke_wege(a.pos,indizes,badwege)
		if e.has("karolinenbruecke") and String(meta.n).begins_with("LoD2_") and meta_art in ["Flachdach","WandBeton","Sockel"]:
			indizes = Karolinenbruecke.freie_flaechen(a.pos,indizes)
		if k==Vector2i.ZERO and meta.n in ["Roof_211","Sockel_432"]:
			indizes = preload("res://scripts/bayertor.gd").ohne_ersatzdach(a.pos,indizes)
		if k == Vector2i(-4,-1) and meta.n == "Leitlinien":
			# Der Garagenhof und sein Stichweg tragen auf der Straßenaufnahme keine Mittellinie.
			var frei := PackedInt32Array()
			var punkte: PackedVector3Array = a.pos
			for j in range(0,indizes.size(),3):
				var p := (punkte[indizes[j]]+punkte[indizes[j+1]]+punkte[indizes[j+2]])/3
				var xz := Vector2(p.x,p.z)
				var hof := Geometry2D.get_closest_point_to_segment(xz,Vector2(-1646.3,-32.4),Vector2(-1616.8,-38.0))
				var stich := Geometry2D.get_closest_point_to_segment(xz,Vector2(-1617.5,-40.2),Vector2(-1605.7,-5.0))
				if minf(xz.distance_to(hof),xz.distance_to(stich))>5.0:
					frei.append_array(indizes.slice(j,j+3))
			indizes = frei
		if k == Vector2i(-1, -1):
			indizes = HauptplatzFronten.freigestellte_front(a.pos, indizes, meta_art)
		a.idx = indizes
		# Nur tatsächlich gezeichnete massive LoD2-Wände verwenden. An den
		# Toren entstehen die Durchgänge erst im Shader.
		if String(meta.n).begins_with("LoD2_") and meta_art in ["Wall","WandBlind","WandModern","WandBeton","WandKirchenglas","WandKirchenputz","WandKirchenfenster"]:
			var positionen: PackedVector3Array = a.pos
			var versatz := sichtwaende.size()
			for j in range(0, indizes.size(), 3):
				var p := positionen[indizes[j]]
				var q := positionen[indizes[j+1]]
				var r := positionen[indizes[j+2]]
				if (q-p).cross(r-p).length_squared() < 100.0:
					continue
				var rechteck := Rect2(Vector2(p.x,p.z), Vector2.ZERO).expand(Vector2(q.x,q.z)).expand(Vector2(r.x,r.z))
				if rechteck.intersects(Rect2(39,-30,22,23),true) or rechteck.intersects(Rect2(365,95,45,37),true):
					continue
				if sichtwaende.size() == versatz:
					sichtwaende.append_array(positionen)
				wandindizes.append(versatz+indizes[j])
				wandindizes.append(versatz+indizes[j+1])
				wandindizes.append(versatz+indizes[j+2])
	return {"badwege":badwege,"sichtwaende":sichtwaende,"wandindizes":wandindizes}


## Pakete gelten nur für genau diese Geometrie und Materialbeschreibung.
## Bei neu konvertierten Daten greift der normale Aufbau im Ladethread.
static func bodenquelle(e: Dictionary) -> String:
	var basis := "res://daten/sektoren/%s" % e.id
	var zusatz := "-hang2" if preload("res://scripts/rueckweg.gd").EINSCHNITT.data.has(e.id) else ""
	if preload("res://scripts/weganschluss.gd").daten.has(e.id):
		zusatz += FileAccess.get_md5(preload("res://scripts/weganschluss.gd").PFAD)
	zusatz += Brueckenplan.kennung(e.id)
	if e.id == "S_N3_N1":
		zusatz += "-annahme1"
	if e.id == "S_N2_P2":
		zusatz += Vorlagen._abdruck("res://scripts/katharinenschnitt.gd")
	if e.id == "S_N4_P0":
		zusatz += Vorlagen._abdruck("res://scripts/klinikschnitt.gd")
	if e.id == "S_N3_N2":
		zusatz += Vorlagen._abdruck("res://scripts/schulwand.gd")
	if e.id == "S_N4_N1":
		zusatz += Vorlagen._abdruck("res://scripts/hausschnitt.gd")
	if e.id == "S_N4_P3":
		zusatz += Vorlagen._abdruck("res://scripts/erpftinger_strasse.gd")
	return zusatz + FileAccess.get_md5(basis+".msh") + FileAccess.get_md5(basis+".col") + var_to_bytes(e.abschnitte).hex_encode().md5_text()


# An steilen Einschnitten die Neigung über Materialgrenzen hinweg glätten.
# Ein dreifach gespeicherter Eckpunkt bekommt dieselbe Richtung wie sein Nachbar.
static func _hanglicht(e: Dictionary, teile: Array) -> void:
	var summen := {}
	var boden := []
	for i in teile.size():
		if e.abschnitte[i].a != "Ground":
			continue
		var teil: Dictionary = teile[i]
		boden.append(teil)
		var pos: PackedVector3Array = teil.pos
		var idx: PackedInt32Array = teil.idx
		for j in range(0,idx.size(),3):
			var a := pos[idx[j]]
			var b := pos[idx[j+1]]
			var c := pos[idx[j+2]]
			var n := (b-a).cross(c-a)
			if absf(n.y) < 0.00001:
				continue
			n = n.normalized()*signf(n.y)
			for punkt: Vector3 in [a,b,c]:
				var key := Vector3i((punkt*1000.0).round())
				summen[key] = summen.get(key,Vector3.ZERO)+n
	for teil: Dictionary in boden:
		var licht := PackedVector2Array()
		licht.resize(teil.pos.size())
		for j in licht.size():
			var punkt: Vector3 = teil.pos[j]
			var key := Vector3i((punkt*1000.0).round())
			var n: Vector3 = summen.get(key,Vector3.UP)
			licht[j] = Vector2(n.x,n.z)/maxf(n.y,0.001)
		teil.hanglicht = licht


func _zu_vec2(bytes: PackedByteArray) -> PackedVector2Array:
	# Das Format speichert zwei Float32-Werte je UV ganz ohne Variant-Kopf.
	var werte := bytes.to_float32_array()
	var uv := PackedVector2Array()
	uv.resize(werte.size() >> 1)
	for i in uv.size():
		uv[i] = Vector2(werte[2 * i], werte[2 * i + 1])
	return uv


## Fester Weg ueber bytes_to_var; Schleife als Rueckfall, falls das Format abweicht.
func _zu_vec3(f: PackedFloat32Array) -> PackedVector3Array:
	var n := f.size() / 3
	if _kopf_typ >= 0 and n > 0:
		var b := PackedByteArray()
		b.resize(8)
		b.encode_u32(0, _kopf_typ)
		b.encode_u32(4, n)
		b.append_array(f.to_byte_array())
		var r = bytes_to_var(b)
		if r is PackedVector3Array and r.size() == n \
				and r[0].is_equal_approx(Vector3(f[0], f[1], f[2])) \
				and r[n - 1].is_equal_approx(Vector3(f[n * 3 - 3], f[n * 3 - 2], f[n * 3 - 1])):
			return r
	var v := PackedVector3Array()
	v.resize(n)
	for i in n:
		v[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
	return v


func _pruefe_schnellen_weg() -> int:
	var probe := var_to_bytes(PackedVector3Array([Vector3(1, 2, 3), Vector3(4, 5, 6)]))
	if probe.size() != 8 + 24:
		return -1
	var typ := probe.decode_u32(0)
	var test := PackedFloat32Array([1, 2, 3, 4, 5, 6])
	var vorher := _kopf_typ
	_kopf_typ = typ
	var r := _zu_vec3(test)
	_kopf_typ = vorher
	return typ if r.size() == 2 and r[1].is_equal_approx(Vector3(4, 5, 6)) else -1


# --- Hauptthread -----------------------------------------------------------

## Alle gleichzeitig ladenden Sektoren teilen sich das Zeitfenster eines Bildes.
func _ladepause() -> void:
	if startaufbau:
		baufortschritt += 1
	var bild := Engine.get_process_frames()
	if bild != _baubild:
		_baubild = bild
		_baubeginn = Time.get_ticks_usec()
	var budget := 7500 if startaufbau else (850 if fokus is VehicleBody3D else AUFBAU_US)
	while Time.get_ticks_usec() - _baubeginn >= budget:
		await get_tree().process_frame
		if _baubild != Engine.get_process_frames():
			_baubild = Engine.get_process_frames()
			_baubeginn = Time.get_ticks_usec()


func _baue_sektor(d: Dictionary) -> void:
	var e: Dictionary = d["eintrag"]
	var id: String = e["id"]
	var standort := fokus.global_position if fokus != null else Vector3.ZERO
	var k := Vector2i(int(e["index"][0]), int(e["index"][1]))
	if fokus == null or _zu_weit(k,Vector2(standort.x,standort.z)):
		_in_arbeit.erase(id)
		return  # Fokus ist inzwischen weitergezogen
	var modell: PackedScene = d.strassenmodell
	var wurzel := modell.instantiate() as Node3D if modell != null else Node3D.new()
	_aufbau[id] = wurzel
	wurzel.name = id
	wurzel.set_meta("index", k)
	if not d.waende.is_empty():
		wurzel.set_meta("wanddaten",d.waende)

	var bodenabschnitte: Array = []
	var basis: PackedScene = d.basis
	if basis != null:
		await _ladepause()
		if not _aufbau.has(id):
			return
		var vorbereitet := basis.instantiate()
		wurzel.add_child(vorbereitet)
		for teil in vorbereitet.get_children():
			await _ladepause()
			if not _aufbau.has(id):
				return
			if teil is MeshInstance3D:
				var netz := teil as MeshInstance3D
				if netz.has_meta("abschnitt"):
					var meta: Dictionary = e.abschnitte[netz.get_meta("abschnitt")]
					if meta.a in ["Road","Gehweg","Sidewalk"] or meta.n=="Bordstein_0":
						netz.mesh=Profil.netz(id,netz.mesh)
					if meta.a in ["Gehweg","Sidewalk"]:
						netz.mesh = Gehwegwangen.netz(id,netz.get_meta("abschnitt"),netz.mesh)
					if meta.n=="Bordstein_0":
						netz.mesh = Bordkanten.aus_paket(id,netz.mesh)
					var hat_uv: bool = meta.get("uv",false) or meta.a == "Laden"
					netz.material_override = _material(meta.a,meta.c,hat_uv,k,String(meta.n).begins_with("LoD2_"))
					# Instanzparameter des Randshaders auch nach dem Materialwechsel
					# am gebackenen Netz setzen, wie beim Aufbau aus Rohdaten.
					if k == Vector2i(-4,-1) and meta.a in ["Ground","Road","Gehweg","Sidewalk"]:
						netz.set_instance_shader_parameter("garagenhof",true)
				else:
					netz.material_override = _fernmaterial if netz.get_meta("ferne") else _gebaeudestoff(k,netz.mesh)
			teil.owner = null
			vorbereitet.remove_child(teil)
			wurzel.add_child(teil)
		vorbereitet.free()
	else:
		bodenabschnitte = await _baue_stadtnetz(wurzel,d,k,true)
		if not _aufbau.has(id):
			return

	if not d["baeume"].is_empty():
		wurzel.set_meta(&"baumreihen", d["baeume"])
	await _ladepause()
	if not _aufbau.has(id):
		return
	gauben += Gauben.stelle(wurzel, d["gauben"])
	await _ladepause()
	if not _aufbau.has(id):
		return
	giebel_zahl += Giebel.stelle(wurzel, d["giebel"])

	if k in [Vector2i.ZERO, Vector2i(0,-1)]:
		preload("res://scripts/bayertor.gd").new().baue(wurzel,k != Vector2i.ZERO)
	elif k == Vector2i(-1,-1):
		preload("res://scripts/mutterturm.gd").baue(wurzel)

	if k == Klinikum.SEKTOR and DisplayServer.get_name() != "headless":
		await _ladepause()
		if not _aufbau.has(id):
			return
		Klinikum.new().baue(wurzel)
	if k == JvaTorbau.SEKTOR and DisplayServer.get_name() != "headless":
		await _ladepause()
		if not _aufbau.has(id):
			return
		JvaTorbau.new().baue(wurzel)
	if k == JvaTorbau.DACHSEKTOR and DisplayServer.get_name() != "headless":
		JvaTorbau.new().baue_dachlaterne(wurzel)
	if k == Platanenschule.SEKTOR and DisplayServer.get_name() != "headless":
		await _ladepause()
		if not _aufbau.has(id):
			return
		Platanenschule.new().baue(wurzel)
	await _ladepause()
	if not _aufbau.has(id):
		return
	_hartmannviertel.baue(wurzel, k, e.get("breslauer_objekte", []))
	if k == Vector2i(-4,-1):
		var farbe := [0.5,0.5,0.5]
		preload("res://scripts/wohnweg.gd").new().baue(wurzel,
				_material("Road",farbe,false,k),_material("Gehweg",farbe,false,k))
	await _ladepause()
	if not _aufbau.has(id):
		return
	if not _frontbestand.has(id) or (_frontbestand[id] and modell == null):
		if _strassenfronten == null:
			_strassenfronten = Strassenfronten.new()
		_strassenfronten.baue(wurzel,k)
		if k.x >= -4 and k.x <= -1 and k.y >= -3 and k.y <= 0:
			preload("res://scripts/rueckweg.gd").new().baue(wurzel,k)
	if k == Katharinenschule.SEKTOR:
		await _ladepause()
		if not _aufbau.has(id):
			return
		Katharinenschule.new().baue(wurzel)
	if e.has("karolinenbruecke"):
		await _ladepause()
		if not _aufbau.has(id):
			return
		Karolinenbruecke.new().baue(wurzel, e["karolinenbruecke"])
		preload("res://scripts/lechsaum.gd").new().baue(wurzel)
	preload("res://scripts/lechrand.gd").baue(wurzel, k)
	await _ladepause()
	if not _aufbau.has(id):
		return
	if k==Vector2i(-1,-1):
		preload("res://scripts/inselbad.gd").new().baue(wurzel,_material_stadt("Ground",[0.46,0.45,0.34]))
	await _ladepause()
	if not _aufbau.has(id):
		return
	var profile: Array = e.get("lechbruecken", []) + Brueckenplan.fehlende(e)
	if not profile.is_empty():
		var bruecken := Lechbruecken.new()
		for profil: Dictionary in profile:
			await _ladepause()
			if not _aufbau.has(id):
				return
			Brueckenplan.deck(wurzel, profil, _brueckenbelag.bind(k))
			bruecken.baue(wurzel, profil)
	if d.bodenpaket != null:
		await _ladepause()
		if not _aufbau.has(id):
			return
		var paket: Resource = d.bodenpaket
		_veroeffentliche_sektor({"eintrag":e,"boden":paket.get_meta("boden"),"formen":d.profile})
	else:
		_ladejobs[id] = WorkerThreadPool.add_task(_bereite_boden.bind(e, k, d.flaechen, d.badwege, bodenabschnitte))


## Derselbe Aufbau für den Rohdaten-Rückfall und das Offline-Backen der Netze.
func _baue_stadtnetz(wurzel: Node3D,d: Dictionary,k: Vector2i,im_spiel: bool) -> Array:
	var e: Dictionary = d.eintrag
	var id: String = e.id
	var bodenabschnitte: Array = []
	for i in d["abschnitte"].size():
		if im_spiel:
			await _ladepause()
			if not _aufbau.has(id):
				return []
		var a: Dictionary = d["abschnitte"][i]
		var meta_art: String = e["abschnitte"][i]["a"]
		# Die Kegelbaeume der Daten weichen den Modellen aus moebel.gd.
		if baeume_als_modell and meta_art in ["Tree", "Trunk"]:
			continue
		# Der grobe Brunnen der Daten (Stein und Figur) weicht dem Modell aus
		# moebel.gd; der Stein auf der Turmspitze des Schmalzturms bleibt.
		if brunnen_als_modell and meta_art in ["Stone", "Figure"]:
			var erste: Vector3 = (a["pos"] as PackedVector3Array)[0]
			if Vector2(erste.x, erste.z).distance_to(Vector2(0.3, -5.2)) < 6.0:
				continue
		var felder := []
		felder.resize(Mesh.ARRAY_MAX)
		if a.has("hanglicht"):
			felder[Mesh.ARRAY_TEX_UV2] = a.hanglicht
		felder[Mesh.ARRAY_VERTEX] = a["pos"]
		var indizes: PackedInt32Array = a["idx"]
		felder[Mesh.ARRAY_INDEX] = indizes
		if a.has("uv"):
			felder[Mesh.ARRAY_TEX_UV] = a["uv"]
		# Jeder bereits vorhandene Materialabschnitt bekommt seine eigene Sichtbox.
		# So erzwingt ein sichtbarer Straßenabschnitt keine Zeichnung aller
		# Dächer und Häuser des kompletten Sektors im selben Bild.
		var meta: Dictionary = e["abschnitte"][i]
		if indizes.is_empty() or a.has("im_block"):
			continue  # Gebäudeflächen tragen weder Gras noch Fahrbahnpflanzen.
		if im_spiel and (meta.a in ["Road","Gehweg","Sidewalk"] or meta.n=="Bordstein_0"):
			Profil.runde(id,felder[Mesh.ARRAY_VERTEX])
		if im_spiel and meta.n=="Bordstein_0":
			Bordkanten.schneide(id,felder)
		if im_spiel and meta.a in ["Gehweg","Sidewalk"]:
			Gehwegwangen.schneide(id,i,felder)
		var netz := ArrayMesh.new()
		netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, felder)
		var material := _material(meta["a"], meta["c"], a.has("uv"), k,
				String(meta.get("n", "")).begins_with("LoD2_"))
		if im_spiel:
			netz.surface_set_material(0, material)
		if d.bodenpaket == null:
			var bodenauftrag := Gras.bodenauftrag(material, a.pos, indizes)
			if not bodenauftrag.is_empty():
				bodenabschnitte.append(bodenauftrag)
		var instanz := MeshInstance3D.new()
		instanz.mesh = netz
		if not im_spiel:
			instanz.set_meta("abschnitt",i)
		# Deckschichten liegen Zentimeter übereinander. Ihr Untergrund und die
		# Brückentragwerke werfen den Geländeschatten, der Belag empfängt ihn.
		if meta_art in ["Road","Sidewalk","Gehweg","Markierung","Plaza","Rail","Water","Brueckenradweg"]:
			instanz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if k == Vector2i(-4,-1) and material.shader in [SHADER_RAND,SHADER_HOF]:
			instanz.set_instance_shader_parameter("garagenhof",true)
		if k == Klinikum.SEKTOR and material.shader == SHADER_RAND and meta_art in ["Ground", "Gehweg", "Sidewalk", "Road", "Plaza"]:
			instanz.set_instance_shader_parameter("klinikplatz", true)
		instanz.visibility_range_end = SICHTWEITE
		wurzel.add_child(instanz)
	for block: Gebaeudegruppe in d.bloecke.values():
		if im_spiel:
			await _ladepause()
			if not _aufbau.has(id):
				return []
		var start := wurzel.get_child_count()
		block.stelle(wurzel,_gebaeudestoff(k),_fernmaterial,SICHTWEITE)
		if im_spiel and k in [Vector2i.ZERO,Vector2i(0,-1)]:
			# Erst das fertige Netz kennt seine exakte Ausdehnung. Die Fernstufe
			# teilt es mit der Nahstufe und trägt ein eigenes Material-Override.
			var netz: Mesh = wurzel.get_child(start).mesh
			netz.surface_set_material(0,_gebaeudestoff(k,netz))
		if not im_spiel:
			for j in range(start,wurzel.get_child_count()):
				var gebaeude := wurzel.get_child(j) as MeshInstance3D
				gebaeude.set_meta("ferne",gebaeude.material_override != null)
				gebaeude.mesh.surface_set_material(0,null)
				gebaeude.material_override = null
	if not d.wandindizes.is_empty():
		var deckung := ArrayOccluder3D.new()
		deckung.set_arrays(d.sichtwaende, d.wandindizes)
		var verdecker := OccluderInstance3D.new()
		verdecker.occluder = deckung
		wurzel.add_child(verdecker)
	return bodenabschnitte


func _bereite_boden(e: Dictionary, k: Vector2i, flaechen: PackedVector3Array, badwege: Dictionary, auftraege: Array) -> void:
	if not badwege.is_empty():
		flaechen = preload("res://scripts/inselbad.gd").freier_platz(flaechen, badwege)
	if e.has("karolinenbruecke"):
		flaechen = Karolinenbruecke.freie_kollision(flaechen)
	if k in [Vector2i.ZERO, Vector2i(0,-1)]:
		const Torbau := preload("res://scripts/bayertor.gd")
		flaechen = Torbau.durchfahrt(flaechen)
		if k != Vector2i.ZERO:
			flaechen = Torbau.durchfahrt(flaechen,true)
	# Eine Form pro räumlich zusammenhängender Gruppe. So kann die Physik
	# die Suchbäume in kurzen Schritten bauen und entfernte Gruppen überspringen.
	var felder := {}
	for i in range(0,flaechen.size(),3):
		var a := flaechen[i]
		var b := flaechen[i+1]
		var c := flaechen[i+2]
		var mitte := (a+b+c)/3.0
		var zelle := Vector2i(floori(mitte.x/84.0),floori(mitte.z/84.0))
		var feld: Kollisionsfeld = felder.get(zelle)
		if feld == null:
			feld = Kollisionsfeld.new()
			felder[zelle] = feld
		feld.ecken.append(a)
		feld.ecken.append(b)
		feld.ecken.append(c)
	var boden := Gras.rastere(auftraege)
	_sperre.lock()
	_fertig.append({"eintrag":e, "boden":boden, "felder":felder})
	_sperre.unlock()


func _veroeffentliche_sektor(d: Dictionary) -> void:
	var id: String = d.eintrag.id
	var wurzel: Node3D = _aufbau[id]
	var vorberechnet := d.has("formen")
	var felder: Array = d.formen if vorberechnet else d.felder.values()
	if not felder.is_empty():
		var koerper := StaticBody3D.new()
		wurzel.add_child(koerper)
		for feld in felder:
			await _ladepause()
			if not _aufbau.has(id):
				return
			var form: ConcavePolygonShape3D
			if vorberechnet:
				form = feld
			else:
				form = ConcavePolygonShape3D.new()
				form.set_faces(feld.ecken)
			var cs := CollisionShape3D.new()
			cs.shape = form
			koerper.add_child(cs)
	# Erst jetzt steht das Straßenraster auch beim Laden ohne Bodenpaket
	# bereit. Reihen und Einzelkronen nutzen denselben Stand wie die Modelle.
	wurzel.set_meta(&"harte_bodenflaechen", d.boden.hart)
	if wurzel.has_meta(&"baumreihen"):
		await _ladepause()
		if not _aufbau.has(id): return
		baeume += Baeume.stelle(wurzel, wurzel.get_meta(&"baumreihen"))
		wurzel.remove_meta(&"baumreihen")
	await _ladepause()
	if not _aufbau.has(id): return
	_bepflanzung.baue(wurzel, wurzel.get_meta("index"), sektorgroesse, d.eintrag.get("wiese", []), d.eintrag.get("kronen", []))
	_aufbau.erase(id)
	_in_arbeit.erase(id)
	var k: Vector2i = wurzel.get_meta("index")
	var standort := fokus.global_position if fokus != null else Vector3.ZERO
	if fokus == null or _zu_weit(k,Vector2(standort.x,standort.z)):
		wurzel.free()
		return
	wurzel.set_meta(&"wiesenraster", d.boden.wiese)
	# Fernpakete gleich verdeckt einsetzen. Andernfalls sieht der
	# Renderer beim Einhängen kurz alle Teile bis zur nächsten Prüfung.
	if _kern.has(k) and _entfernung_zum_sektor(k,Vector2(standort.x,standort.z)) >= SICHTWEITE+200.0:
		wurzel.visible = false
	add_child(wurzel)
	preload("res://scripts/westachse.gd").new().stelle(wurzel,k)
	if k == Vector2i(-1, 0):
		preload("res://scripts/lechfronten.gd").new().stelle(wurzel)
	_begrenze_kleinteile(wurzel)
	_geladen[id] = wurzel
	sektor_bereit.emit(id)
	wurzel.remove_meta(&"wiesenraster")


func _exit_tree() -> void:
	# Arbeitsthreads greifen bis zum Ende ihres Auftrags auf Mutex und Warteschlange zu.
	for job: int in _ladejobs.values():
		WorkerThreadPool.wait_for_task_completion(job)
	for wurzel: Node3D in _aufbau.values():
		wurzel.free()
	_aufbau.clear()
	_ladejobs.clear()
	_fertig.clear()
	_in_arbeit.clear()


## Reichweite nach der tatsächlichen Größe in Weltmetern, auch bei skalierten
## Einheitswürfeln. Ganze Gebäude und sektorweite Sammelnetze behalten ihre Sichtweite.
func _begrenze_kleinteile(wurzel: Node3D) -> void:
	for teil: MeshInstance3D in wurzel.find_children("*", "MeshInstance3D", true, false):
		if teil.mesh == null or teil.visibility_range_end > 0.0 or teil.visibility_parent != NodePath(""):
			continue
		var box := teil.global_transform * teil.get_aabb()
		var groesse := box.size[box.size.max_axis_index()]
		teil.visibility_range_end = clampf(groesse * 85.0, 100.0, SICHTWEITE)
		teil.visibility_range_end_margin = teil.visibility_range_end * 0.08


func _gebaeudestoff(k: Vector2i, netz: Mesh = null) -> ShaderMaterial:
	if _blockmaterial == null:
		_blockmaterial = _material_stadt("Wall",[0.7,0.7,0.7]).duplicate()
		_blockmaterial.set_shader_parameter("gebaeudeblock",true)
		_blockmaterial.set_shader_parameter("hat_wohndach",true)
		_blockmaterial.set_shader_parameter("wohndachkarte",preload("res://scripts/frieda_weber.gd").dachkarte())
		_belagrelief(_blockmaterial,"Roof",true)
	# Schmalzturm und Bayertor brauchen die exakten Ausschnitte auch
	# im Schattenpass. Alle übrigen Hausblöcke sind vollständig opak.
	if k==Vector2i(0,-1) or k==Vector2i.ZERO:
		if netz == null:
			return _blockmaterial
		# Dieselben Sicherheitsränder wie bei der Auswahl der Fernstufe.
		var box := netz.get_aabb()
		var lage := Rect2(box.position.x,box.position.z,box.size.x,box.size.z)
		if lage.intersects(Rect2(38,-31,23,24),true) or lage.intersects(Rect2(365,95,45,37),true):
			return _blockmaterial
	if _block_ohne_tor == null:
		_block_ohne_tor = _blockmaterial.duplicate()
		_block_ohne_tor.shader = preload("res://shader/hausblock.gdshader")
	return _block_ohne_tor


## Zwei Handschriften: die Innenstadt (shader/stadt.gdshader, alles aus der
## Weltposition: Fenster, Biberschwanz, Segmentbogenpflaster, echte LoD2-Daecher)
## und der westliche Stadtrand ab x < -500 m (shader/stadtrand.gdshader mit
## Fototexturen und Belagkarten fuer Klinikum, Hartmannstrasse, Katharinen- und
## Platanenschule, Breslauer Strasse). Bruecken- und Markierungsflaechen gibt es
## nur im Stadtrand-Shader.
# Ein Achsprofil für alle Sektoren der südlichen Bahnstrecke. Die Strecke
# in Metern hält die Schwellen auch an Kurven und Sektorgrenzen im Takt.
func _schotter() -> ShaderMaterial:
	if not _materialien.has("Gleisschotter"):
		var achse: Array = preload("res://strecke/gleisachse.json").data
		var bild := Image.create_empty(achse.size(),1,false,Image.FORMAT_RGBAF)
		for i in achse.size():
			var punkt: Array = achse[i]
			bild.set_pixel(i,0,Color(punkt[0],punkt[1],punkt[2],1.0))
		var m := ShaderMaterial.new()
		m.shader = preload("res://shader/gleisschotter.gdshader")
		m.set_shader_parameter("achse",ImageTexture.create_from_image(bild))
		_materialien["Gleisschotter"] = m
	return _materialien["Gleisschotter"]


func _material(art: String, farbe: Array, hat_uv: bool, k: Vector2i, echt := false) -> ShaderMaterial:
	if art == "Bordstein":
		if not _materialien.has("Bordstein"):
			var stein := ShaderMaterial.new()
			stein.shader = preload("res://shader/bordstein.gdshader")
			stein.set_shader_parameter("kalk",preload("res://texturen/putz.jpg"))
			_materialien["Bordstein"] = stein
		return _materialien["Bordstein"]
	if art == "Rail":
		return _schotter()
	# Echte Haeuser (LoD2) tragen ueberall den Innenstadt-Shader: Fenster, Ziegel, Sockel.
	if echt:
		if "--lod2rot" in OS.get_cmdline_user_args():   # Pruefbild: echte Haeuser rot
			return _material_stadt("Pruef", [0.9, 0.05, 0.05])
		return _material_stadt(art, farbe)
	if k.x <= RAND_BIS or art in ["Brueckenradweg", "Stegdeck", "Holzsteg", "Markierung"]:
		return _material_rand(art, farbe, hat_uv, k==Vector2i(-4,-1) and art in ["Gehweg","Sidewalk"])
	var boden := art in ["Ground","Water","Road","Rail","Sidewalk","Gehweg","Plaza"]
	# Nur der Sektor des Inselbads braucht Ausschnitte in den alten Gehwegen.
	return _material_stadt(art, farbe, boden and (art == "Water" or k != Vector2i(-1,-1)))


func _brueckenbelag(art: String, farbe: Array, k: Vector2i) -> Material:
	return _material(art, farbe, false, k, art == "Sockel")


func _belagrelief(m: ShaderMaterial, art: String, ziegel: bool) -> void:
	var nummer := 0
	var name := ""
	match art:
		"Road", "Brueckenradweg":
			nummer = 1
			name = "Asphalt_Real"
		"Sidewalk", "Gehweg":
			nummer = 2
			name = "Gehweg"
		"Roof", "Echtdach":
			if ziegel:
				nummer = 3
				name = "Ziegel"
	if nummer > 0:
		var karte := _textur(name, "N")
		if karte != null:
			m.set_shader_parameter("reliefart", nummer)
			m.set_shader_parameter("reliefkarte", karte)


func _material_stadt(art: String, farbe: Array, boden := false) -> ShaderMaterial:
	var schluessel := "%s|%s|%s|%s" % [art, farbe[0], farbe[1], farbe[2]]
	if boden:
		schluessel += "|Boden"
	if _materialien.has(schluessel):
		return _materialien[schluessel]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shader/stadtboden.gdshader") if boden else SHADER
	m.set_shader_parameter("dachhoehen", preload("res://texturen/lechhoehen.png"))
	if boden and art == "Water":
		m.shader = preload("res://shader/stadtwasser.gdshader")
		if _ufermaske == null:
			var maske := Image.new()
			if maske.load_png_from_buffer(FileAccess.get_file_as_bytes("res://strecke/ufermaske.bin")) == OK:
				_ufermaske = ImageTexture.create_from_image(maske)
		m.set_shader_parameter("ufermaske",_ufermaske)
	_belagrelief(m,art, float(farbe[0])-float(farbe[2])>0.075)
	if art in ["Roof","Echtdach"]:
		m.set_shader_parameter("hat_wohndach",true)
		m.set_shader_parameter("wohndachkarte",preload("res://scripts/frieda_weber.gd").dachkarte())
	if art in ["Ground","Plaza","Road","Sidewalk","Gehweg"]:
		m.set_shader_parameter("stadtgruen", preload("res://strecke/stadtgruen.png"))
		m.set_shader_parameter("platzraster", art == "Plaza")
	if art in ["Ground","Road","Sidewalk","Gehweg","Plaza"]:
		m.set_shader_parameter("fusswegflaeche",true)
		m.set_shader_parameter("fusswegkarte",preload("res://strecke/rueckweg.png"))
	if art in preload("res://scripts/inselbad.gd").ALTWEGE:
		m.set_shader_parameter("bad_altweg",true)
	if art=="Ground":
		m.set_shader_parameter("inselkarte",preload("res://strecke/inselbad.png"))
		m.set_shader_parameter("wiesendetail",preload("res://texturen/wiese.jpg"))
	if art in ["Wall","Giebel","WandModern"]:
		m.set_shader_parameter("streckenmaske",preload("res://strecke/stadtstrecke.png"))
	if art == "Road":
		m.set_shader_parameter("streckenfahrbahn",true)
		m.set_shader_parameter("asphaltkorn",_textur("Asphalt_Real"))
		m.set_shader_parameter("streckenmaske",preload("res://strecke/stadtstrecke.png"))
	m.set_shader_parameter("farbe", Vector3(farbe[0], farbe[1], farbe[2]))
	if art in ["Echtdach","Roof","Wall","Giebel"]:
		m.set_shader_parameter("dachstruktur", _textur("Ziegel"))
	if art in ["Wall","Giebel","Laden","Sockel","Gesims","WandModern","WandBeton","WandKirchenglas","WandKirchenputz","WandKirchenfenster"]:
		m.set_shader_parameter("torbild", preload("res://texturen/bayertor_ost.jpg"))
	if art in ["Wall","Giebel","Gesims","WandModern"]:
		m.set_shader_parameter("detail_putz",preload("res://texturen/putz.jpg"))
	if art in ["Wall","Giebel","Gesims","WandModern","Sockel"]:
		m.set_shader_parameter("putzkarte",preload("res://texturen/innenstadt_putz.png"))
	if art in ["Road","Sidewalk","Gehweg","Plaza"]:
		m.set_shader_parameter("bogenkarte",preload("res://texturen/innenstadt_segmentbogen.png"))
		m.set_shader_parameter("reihenkarte",preload("res://texturen/innenstadt_granitreihen.png"))
	if art in ["Ground", "Road", "Sidewalk", "Gehweg", "Plaza", "Rail", "Water", "Roof"]:
		m.set_shader_parameter("oben", true)
	# Welche Oberflaeche der Shader daraus macht (siehe shader/stadt.gdshader):
	# Fenster und Putz an den Waenden, Ziegel auf den Daechern, Pflaster auf Plaetzen
	# und Gehwegen, Asphalt auf den Strassen, Naturstein am Sockel.
	match art:
		"Water":
			m.set_shader_parameter("stil", 2)
			m.set_shader_parameter("rauheit", 0.1)
			m.set_shader_parameter("glanz", 1.0)
		"Road":
			m.set_shader_parameter("stil", 6)
			m.set_shader_parameter("rauheit", 0.85)
		"Plaza", "Sidewalk", "Gehweg":
			m.set_shader_parameter("stil", 5)
			m.set_shader_parameter("rauheit", 0.9)
		"Wall", "Gesims", "Giebel":
			m.set_shader_parameter("stil", 3)
			m.set_shader_parameter("rauheit", 0.85)
		"Roof":
			m.set_shader_parameter("stil", 4)
			m.set_shader_parameter("rauheit", 0.75)
		"Echtdach":
			m.set_shader_parameter("stil", 10)
			m.set_shader_parameter("rauheit", 0.75)
		"WandModern", "WandHalle", "WandSchuppen", "WandBeton", "WandKirchenglas","WandKirchenputz","WandKirchenfenster":
			# Fassaden nach Gebaeudeart (lod2_gebaeude.hausart): Buero/Klinik, Halle, Garage, Beton.
			m.set_shader_parameter("stil", 3)
			m.set_shader_parameter("fassade", ["WandModern", "WandHalle", "WandSchuppen", "WandBeton", "WandKirchenglas","WandKirchenputz","WandKirchenfenster"].find(art) + 1)
			m.set_shader_parameter("rauheit", 0.8)
		"Haube":
			m.set_shader_parameter("stil", 14)
		"Flachdach":
			m.set_shader_parameter("stil", 11)
			m.set_shader_parameter("rauheit", 0.95)
		"Lichtband":
			m.set_shader_parameter("stil", 12)
		"Tor", "Garagentor":
			m.set_shader_parameter("stil", 13)
			m.set_shader_parameter("rauheit", 0.5)
		"Kamin":
			m.set_shader_parameter("stil", 7)
			m.set_shader_parameter("fassade", 1)   # gemauert statt Naturstein
		"Sockel":
			m.set_shader_parameter("stil", 7)
			m.set_shader_parameter("rauheit", 0.9)
		"Laden":
			m.set_shader_parameter("stil", 8)
		"Tuer":
			m.set_shader_parameter("stil", 9)
		"Tree", "Trunk", "Ground":
			if art == "Ground":
				m.set_shader_parameter("stil", 1)
			elif art == "Tree":
				m.set_shader_parameter("stil", 6)
			m.set_shader_parameter("rauheit", 1.0)
	_materialien[schluessel] = m
	return m


func _material_rand(art: String, farbe: Array, hat_uv: bool, hofkante := false) -> ShaderMaterial:
	var schluessel := "rand|%s|%s|%s|%s|%s" % [art, farbe[0], farbe[1], farbe[2], hat_uv]
	if hofkante:
		schluessel += "|Hofkante"
	if _materialien.has(schluessel):
		return _materialien[schluessel]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shader/badmarkierung.gdshader") if art=="Markierung" else SHADER_RAND
	if hofkante:
		m.shader = SHADER_HOF
	_belagrelief(m,art, float(farbe[0])-float(farbe[2])>0.075)
	if art in ["Roof","Echtdach"]:
		m.set_shader_parameter("hat_wohndach",true)
		m.set_shader_parameter("wohndachkarte",preload("res://scripts/frieda_weber.gd").dachkarte())
	if art == "Ground":
		m.set_shader_parameter("stadtgruen", preload("res://strecke/stadtgruen.png"))
	if art in ["Ground","Road","Sidewalk","Gehweg","Plaza"]:
		m.set_shader_parameter("fusswegflaeche",true)
		m.set_shader_parameter("fusswegkarte",preload("res://strecke/rueckweg.png"))
	if art in preload("res://scripts/inselbad.gd").ALTWEGE:
		m.set_shader_parameter("bad_altweg",true)
	if art == "Road":
		m.set_shader_parameter("streckenfahrbahn",true)
		m.set_shader_parameter("asphaltkorn",_textur("Asphalt_Real"))
		m.set_shader_parameter("streckenmaske",preload("res://strecke/stadtstrecke.png"))
	var grundfarbe := Vector3(farbe[0], farbe[1], farbe[2])
	var rauheit := 0.86
	var stil := 0
	var oben := false
	var textur := ""
	var kachel_m := 2.0
	match art:
		"Wall":
			grundfarbe = grundfarbe * 0.56 + Vector3(0.27, 0.21, 0.16)
			grundfarbe *= grundfarbe
			if hat_uv:
				textur = "Fassade"
				stil = 3
		"Ground":
			oben = true
			stil = 1
			m.set_shader_parameter("rasterwiese",farbe[0] == 0.5 and farbe[1] == 0.5 and farbe[2] in [0.25,0.5])
			grundfarbe = Vector3(0.12, 0.17, 0.065) if farbe[1] > farbe[0] else (
				Vector3(0.18, 0.17, 0.14) if farbe[0] == farbe[2] else Vector3(0.17, 0.19, 0.087))
			textur = "Wiese"
			kachel_m = 3.0
			rauheit = 1.0
		"Water":
			stil = 2
			oben = true
			grundfarbe = Vector3(0.028, 0.085, 0.075)
			rauheit = 0.23
		"Roof":
			oben = true
			if farbe[0] > farbe[1]:
				textur = "Ziegel"
				grundfarbe = Vector3(0.22, 0.075, 0.043)
			else:
				grundfarbe *= 0.37
		"Road":
			oben = true
			textur = "Asphalt_Real"
			grundfarbe = Vector3(0.098, 0.105, 0.113)
		"Brueckenradweg":
			oben = true
			textur = "Asphalt_Real"
			grundfarbe = Vector3(0.37, 0.125, 0.106)
		"Stegdeck":
			oben = true
			textur = "Gehweg"
			grundfarbe = Vector3(0.30, 0.29, 0.25)
		"Holzsteg":
			oben = true
			grundfarbe = Vector3(0.28, 0.19, 0.105)
		"Markierung":
			oben = true
			textur = "Asphalt_Real"
			grundfarbe = Vector3(0.52, 0.49, 0.42)
		"Sidewalk", "Gehweg", "Plaza":
			oben = true
			textur = "Pflaster" if art == "Plaza" else "Gehweg"
			grundfarbe = Vector3(0.29, 0.26, 0.22) if art == "Plaza" else Vector3(0.32, 0.29, 0.24)
		"Tree":
			grundfarbe = Vector3(0.068, 0.15, 0.047) if farbe[1] > farbe[0] else Vector3(0.046, 0.10, 0.034)
		"Trunk":
			grundfarbe = Vector3(0.15, 0.092, 0.049)
		"Sockel":
			stil = 4
			grundfarbe = grundfarbe * Vector3(0.31, 0.28, 0.23)
		"Laden":
			stil = 5 if hat_uv else 0
			grundfarbe = Vector3(0.054, 0.070, 0.072)
			rauheit = 0.38
		"Tuer":
			grundfarbe = grundfarbe * Vector3(0.27, 0.17, 0.12)
		_:
			grundfarbe = grundfarbe * 0.66
	m.set_shader_parameter("farbe", grundfarbe)
	m.set_shader_parameter("rauheit", rauheit)
	m.set_shader_parameter("oben", oben)
	m.set_shader_parameter("stil", stil)
	m.set_shader_parameter("ist_dach", art == "Roof")
	m.set_shader_parameter("wohnweg_belag", 1 if art in ["Sidewalk","Gehweg"] else 2 if art=="Road" else 0)
	if art in ["Ground", "Road", "Sidewalk", "Gehweg", "Plaza"]:
		if _hartmann_belag != null:
			m.set_shader_parameter("hat_hartmann_belag", true)
			m.set_shader_parameter("hartmann_belag", _hartmann_belag)
		if _katharinen_belag != null:
			m.set_shader_parameter("hat_katharinen_belag", true)
			m.set_shader_parameter("katharinen_belag", _katharinen_belag)
		if _breslauer_belag != null:
			m.set_shader_parameter("hat_breslauer_belag", true)
			m.set_shader_parameter("breslauer_belag", _breslauer_belag)
		if _katharinenachse_belag != null:
			m.set_shader_parameter("hat_katharinenachse_belag", true)
			m.set_shader_parameter("katharinenachse_belag", _katharinenachse_belag)
	if not textur.is_empty():
		var detail := _textur(textur)
		if detail != null:
			m.set_shader_parameter("detail", detail)
			m.set_shader_parameter("kachel_m", kachel_m)
			m.set_shader_parameter("hat_detail", true)
	_materialien[schluessel] = m
	return m


func _textur(name: String, kanal := "D") -> Texture2D:
	var kennung := name + "_" + kanal
	if not _texturen.has(kennung):
		var pfad := "res://daten/texturen/T_%s.png" % kennung
		_texturen[kennung] = load(pfad) if ResourceLoader.exists(pfad, "Texture2D") else null
	return _texturen[kennung]


## Hartmannstraße Süd. Der frühere Hausimport hat neben den vermessenen
## Dächern einzelne Giebeldreiecke, Gesimse und Schornsteine zurückgelassen.
static func _altdachreste(e: Dictionary, abschnitte: Array) -> void:
	for i in abschnitte.size():
		var m: Dictionary = e.abschnitte[i]
		if m.n.begins_with("LoD2_") or m.a not in ["Roof","Giebel","Gesims","Wall","Tuer","Kamin"]:
			continue
		if e.id=="S_P0_P0" and m.n!="Gesims_433":
			continue
		var a: Dictionary = abschnitte[i]
		var p: PackedVector3Array = a.pos
		var idx: PackedInt32Array = a.idx
		var rest := PackedInt32Array()
		for j in range(0,idx.size(),3):
			var mitte := (p[idx[j]]+p[idx[j+1]]+p[idx[j+2]])/3.0
			# Einzelnes freies Gesimsdreieck über der Alten Bergstraße.
			if e.id=="S_P0_P0" and mitte.y>40.0 and Vector2(mitte.x,mitte.z).distance_to(Vector2(201.77,135.33))<0.1:
				continue
			if mitte.z>598 and mitte.z<695 and mitte.x< -1501 and mitte.x> -1553 and mitte.y>29:
				continue
			rest.append(idx[j])
			rest.append(idx[j+1])
			rest.append(idx[j+2])
		a.idx = rest
