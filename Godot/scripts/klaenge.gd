extends RefCounted
## Eigene Geräusche aus strecke/klaenge.bin (Tools/baue_klaenge.py). Von häufigen Klängen gibt es mehrere
## Fassungen "Name.0", "Name.1" …; gespielt wird nie zweimal hintereinander dieselbe.
## Der Schall läuft mit 343 m/s: einen fernen Knall sieht man zuerst und hört ihn danach.
const SCHALL := 343.0
const Untergrund := preload("res://scripts/untergrund.gd")

static var _spuren := {}
static var _fassungen := {}
static var _zuletzt := {}
static var _gleichzeitig := {}


static func _laden() -> void:
	_spuren[&""] = null
	var datei := FileAccess.open("res://strecke/klaenge.bin",FileAccess.READ)
	if datei == null or datei.get_buffer(4).get_string_from_ascii() != "KLG1":
		push_error("Das Geräuschpaket fehlt. Bitte Tools/baue_klaenge.py ausführen.")
		return
	var rate := datei.get_32()
	for i in datei.get_32():
		var kopf := datei.get_buffer(24)
		var name := kopf.slice(0,kopf.find(0)).get_string_from_ascii()
		var laenge := datei.get_32()
		var schleife := datei.get_32() == 1
		var s := AudioStreamWAV.new()
		s.mix_rate = rate
		s.format = AudioStreamWAV.FORMAT_16_BITS
		s.data = datei.get_buffer(laenge*2)
		if schleife:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = laenge
		_spuren[name] = s
		var art := name.get_slice(".",0)
		_fassungen[art] = int(_fassungen.get(art,0))+1


static func anzahl(art: String) -> int:
	if _spuren.is_empty(): _laden()
	return _fassungen.get(art,0)


## Eine Fassung des Klangs, null bei unbekanntem Namen.
static func hole(art: String, fassung := -1) -> AudioStreamWAV:
	var n := anzahl(art)
	if n == 0: return null
	if fassung < 0:
		fassung = randi()%n
		if n > 1 and fassung == _zuletzt.get(art,-1): fassung = (fassung+1)%n
		_zuletzt[art] = fassung
	return _spuren["%s.%d" % [art,fassung%n]]


## Einmal an einem Ort abspielen. nah = Abstand, bis zu dem der Klang voll da ist. Mehr als hoechstens
## gleiche Klänge zugleich sind nur Brei und kosten Zeit, der Rest entfällt.
static func spiele(baum: SceneTree, art: String, ort: Vector3, db := 0.0, nah := 10.0, weit := 160.0, streuung := 0.06, hoechstens := 6) -> AudioStreamPlayer3D:
	if baum == null or baum.current_scene == null: return null
	var kamera := baum.root.get_camera_3d()
	var abstand := kamera.global_position.distance_to(ort) if kamera != null else 0.0
	if abstand > weit or int(_gleichzeitig.get(art,0)) >= hoechstens: return null
	var s := hole(art)
	if s == null: return null
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = db
	p.unit_size = nah
	p.max_distance = weit
	p.pitch_scale = randf_range(1.0-streuung,1.0+streuung)
	# Luft schluckt auf dem Weg zuerst die Höhen.
	p.attenuation_filter_cutoff_hz = 7000.0
	p.attenuation_filter_db = -22.0
	baum.current_scene.add_child(p)
	p.global_position = ort
	_gleichzeitig[art] = int(_gleichzeitig.get(art,0))+1
	p.tree_exited.connect(func(): _gleichzeitig[art] = int(_gleichzeitig[art])-1)
	p.finished.connect(p.queue_free)
	if abstand > 12.0:
		var uhr := p.create_tween()
		uhr.tween_interval(abstand/SCHALL)
		uhr.tween_callback(p.play)
	else: p.play()
	return p


## Eine Schleife, die an eltern hängt (Feuer, Raketentriebwerk).
static func schleife(eltern: Node3D, art: String, db := 0.0, nah := 6.0, weit := 90.0) -> AudioStreamPlayer3D:
	var s := hole(art,0)
	if s == null: return null
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = db
	p.unit_size = nah
	p.max_distance = weit
	eltern.add_child(p)
	p.play(randf()*s.get_length())
	return p


## Knall einer Explosion: nah der harte Schlag, ab rund 90 m zunehmend das Grollen aus der Ferne.
static func explosion(baum: SceneTree, ort: Vector3, groesse := 1.0) -> void:
	var kamera := baum.root.get_camera_3d()
	var d := kamera.global_position.distance_to(ort) if kamera != null else 0.0
	var fern := smoothstep(70.0,260.0,d)
	if groesse < 0.55:
		# Bordkanone: kurz und trocken, damit eine Salve nicht zu Brei wird.
		spiele(baum,"Explosion_Klein",ort,2.0,22.0,420.0,0.08,6)
		return
	var laut := 6.0+linear_to_db(clampf(groesse,0.55,2.0))
	if fern < 0.98: spiele(baum,"Explosion",ort,laut+linear_to_db(1.0-fern),30.0,420.0,0.05,4)
	if fern > 0.02: spiele(baum,"Explosion_Fern",ort,laut+linear_to_db(fern),75.0,1500.0,0.05,3)


## Zusammenstoß von Blech. schaden wie bei verletze(): bis 0 ein Rempler, ab 12 kracht es richtig. Treffen
## sich zwei Wagen, melden beide denselben Stoß, zu hören ist er einmal.
static var _letzter_stoss := {"zeit": -1000, "ort": Vector3.INF}
static func anprall(baum: SceneTree, ort: Vector3, schaden: float) -> void:
	var jetzt := Time.get_ticks_msec()
	if jetzt-_letzter_stoss.zeit < 150 and ort.distance_to(_letzter_stoss.ort) < 7.0: return
	_letzter_stoss = {"zeit": jetzt, "ort": ort}
	if schaden >= 12.0: spiele(baum,"Aufprall_Schwer",ort,clampf(-1.0+schaden*0.07,-1.0,5.0),13.0,240.0,0.09,3)
	else: spiele(baum,"Aufprall",ort,clampf(-5.0+schaden*0.5,-13.0,1.0),8.0,130.0,0.12,3)


static func schritt(baum: SceneTree, ort: Vector3, db: float) -> void:
	var p := spiele(baum,"Schritt_"+Untergrund.an(baum,ort),ort,db,5.0,45.0,0.07,8)
	if p != null and AudioServer.get_bus_index(&"LaLaBerg_Strasse") >= 0: p.bus = &"LaLaBerg_Strasse"
