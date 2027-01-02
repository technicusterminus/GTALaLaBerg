extends RefCounted
## Worauf man steht: "Gras", "Kies" oder "Asphalt". In der Stadt aus den Bodendreiecken des Bewuchses (gras.gd),
## im Fuchstal und Nordwesten aus der Flurkarte. Die Karten (rund 4 MB) lädt ein Nebenfaden beim ersten Schritt
## auf einer Kachel, bis dahin gilt dort Wiese.
const Bahnflur := preload("res://scripts/bahnflur.gd")
const LOSE := ["kies","schotter","flussbett","bahndamm","gleis","ufer"]
const FEST := ["fahrbahn","b17","bruecke","brücke","platte","treppe","pflaster","haus"]
const KARTEN := 4

static var _karten := {}   ## Pfad -> Image, null solange der Nebenfaden liest
static var _auftrag := {}  ## Pfad -> [Auftragsnummer, Ergebnisliste]


static func an(baum: SceneTree, ort: Vector3) -> String:
	var welt := baum.current_scene as Node3D
	if welt == null: return "Asphalt"
	var q := PhysicsRayQueryParameters3D.create(ort+Vector3.UP*0.6,ort+Vector3.DOWN*0.7,1)
	var t := welt.get_world_3d().direct_space_state.intersect_ray(q)
	if t.is_empty() or not t.collider is StaticBody3D: return "Asphalt"
	return art(welt,t.position,t.collider)


static func art(welt: Node, ort: Vector3, boden: Node) -> String:
	var eltern := boden.get_parent()
	var name := (str(boden.name)+" "+str(eltern.name)).to_lower()
	for wort: String in LOSE:
		if name.contains(wort): return "Kies"
	for wort: String in FEST:
		if name.contains(wort): return "Asphalt"
	if not "gras" in welt or boden is AnimatableBody3D: return "Asphalt"
	var p := Vector2(ort.x,ort.z)
	var gras: Gras = welt.gras
	if gras._hart.has(eltern):
		var feld := Vector2i((p/Gras.ZELLE).floor())
		var hart = Gras._hoehe(gras._hart[eltern].get(feld,[]),p)
		if hart != null and absf(hart[0]-ort.y) < 0.16: return "Asphalt"
		if gras._gemalt_hart(p): return "Asphalt"
		# Gelände ohne grüne Farbe sind Äcker und Böschungen: auch dort tritt man weich auf.
		var wiese = Gras._hoehe(gras._wiese[eltern].get(feld,[]),p)
		return "Gras" if wiese != null and absf(wiese[0]-ort.y) < 0.12 or _gelaende(boden) else "Asphalt"
	var karte := _flurkarte(p)
	return karte if karte != "" else "Asphalt"


## Böden eines Sektors liegen auf einem gemeinsamen Körper, Einbauten tragen eigene Namen.
static func _gelaende(boden: Node) -> bool:
	return str(boden.name).begins_with("@StaticBody3D")


static func _flurkarte(p: Vector2) -> String:
	var pfad := ""
	var bild := Vector2.ZERO
	if Rect2(Bahnflur.AB,Bahnflur.GROESSE).has_point(p):
		var nr := floori((p.y-Bahnflur.AB.y)/256.0)
		pfad = Bahnflur.ORDNER+"%02d.rgb" % nr
		bild = (p-Bahnflur.AB-Vector2(0,nr*256.0))*3.0
	else:
		var e := Vector2i(floori((p.x+5355)/400)*400-5355,floori((p.y-1780)/400)*400+1780)
		pfad = "res://strecke/%s/%d_%d.rgb" % ["nordwest" if e.y < 1780 else "fuchstal",e.x,e.y]
		bild = (p-Vector2(e))*3.0
	var karte := _hole(pfad)
	if karte == null: return "Gras" if _karten.has(pfad) else ""
	var x := clampi(roundi(bild.x),0,karte.get_width()-1)
	var y := clampi(roundi(bild.y),0,karte.get_height()-1)
	# Dieselbe Schwelle wie im Geländeshader: Neutrale Farbe ist Asphalt oder Hof.
	var c := karte.get_pixel(x,y).srgb_to_linear()
	return "Asphalt" if absf(c.r-c.g)+absf(c.g-c.b) < 0.043 else "Gras"


static func _hole(pfad: String) -> Image:
	if _auftrag.has(pfad) and WorkerThreadPool.is_task_completed(_auftrag[pfad][0]):
		WorkerThreadPool.wait_for_task_completion(_auftrag[pfad][0])
		_karten[pfad] = _auftrag[pfad][1][0]
		_auftrag.erase(pfad)
	if _karten.has(pfad): return _karten[pfad]
	if not FileAccess.file_exists(pfad): return null
	if _karten.size() >= KARTEN:
		for alt: String in _karten.keys():
			if not _auftrag.has(alt):
				_karten.erase(alt)
				break
	_karten[pfad] = null
	var ergebnis := [null]
	_auftrag[pfad] = [WorkerThreadPool.add_task(func():
		var b := Image.new()
		if b.load_png_from_buffer(FileAccess.get_file_as_bytes(pfad)) == OK: ergebnis[0] = b),ergebnis]
	return null


## Vor dem Beenden fertige und laufende Aufträge einsammeln.
static func beenden() -> void:
	for a: Array in _auftrag.values(): WorkerThreadPool.wait_for_task_completion(a[0])
	_auftrag.clear()
	_karten.clear()
