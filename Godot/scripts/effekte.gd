extends RefCounted
## Partikeleffekte mit Effekseer (Tools/Effekte). Die Erweiterung wird erst hier geladen und nur, wo sie
## laufen kann: Windows, 64 Bit, mit Bildausgabe. Sonst melden die Aufrufe false oder null, und die
## aufrufende Stelle nimmt ihre bisherigen Partikel.
const ERWEITERUNG := "res://addons/effekseer/effekseer.gdextension"
const KLASSE := "EffekseerEmitter3D"
const Halter := preload("res://scripts/effekthalter.gd")
const NAMEN := ["explosion","explosion_staub","motorbrand","brandrauch","qualm","raketenspur","treffer_blech","treffer_stein","muendung","gischt"]
## Einschläge und Mündungsfeuer weiter weg als das sieht niemand.
const NAH := 140.0
static var _stand := 0
static var _geladen := {}


static func da() -> bool:
	if _stand == 0:
		_stand = -1
		if DisplayServer.get_name() != "headless" and OS.has_feature("windows") and OS.has_feature("x86_64"):
			if not ClassDB.class_exists(KLASSE) and FileAccess.file_exists(ERWEITERUNG):
				GDExtensionManager.load_extension(ERWEITERUNG)
			if ClassDB.class_exists(KLASSE): _stand = 1
		print("LALABERG_EFFEKTE effekseer=%s" % (_stand == 1))
	return _stand == 1


static func _hole(name: String) -> Resource:
	if not da(): return null
	if not _geladen.has(name):
		var pfad := "res://effekte/%s.res" % name
		var e: Resource = load(pfad) if ResourceLoader.exists(pfad) else null
		if e != null and (e.get("subresources") as Dictionary).is_empty(): e = null
		if e == null: push_warning("Effekt %s fehlt" % name)
		_geladen[name] = e
	return _geladen[name]


## Rauch und Staub leuchten nicht selbst. Nachts sind sie so dunkel wie die Straße, über einem Feuer
## bleibt ein warmer Schein.
const AM_FEUER := ["explosion_staub","brandrauch"]
static func tageslicht(baum: SceneTree, name := "") -> Color:
	var welt := baum.current_scene
	if welt == null or not "wetter" in welt or welt.wetter == null: return Color.WHITE
	var nacht: float = welt.wetter.nachtwert
	return Color(0.86,0.86,0.86).lerp(Color(0.44,0.33,0.26) if name in AM_FEUER else Color(0.31,0.33,0.39),nacht)


static func _sichtbar(baum: SceneTree, ort: Vector3, weit: float) -> bool:
	var k := baum.root.get_camera_3d()
	return k != null and k.global_position.distance_squared_to(ort) < weit*weit


## Einmaliger Effekt an einem festen Ort. +Y des Effekts zeigt nach hoch.
static func spiele(baum: SceneTree, name: String, ort: Vector3, hoch := Vector3.UP, groesse := 1.0, gedimmt := false) -> bool:
	var e := _hole(name)
	if e == null or baum.current_scene == null: return false
	var s: Node3D = ClassDB.instantiate(KLASSE)
	s.set("effect",e)
	s.set("autoplay",true)
	s.set("autofree",true)
	if gedimmt: s.set("color",tageslicht(baum,name))
	var y := hoch.normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD).normalized()
	s.transform = Transform3D(Basis(x,y,x.cross(y)).rotated(y,randf()*TAU).scaled(Vector3.ONE*groesse),ort)
	baum.current_scene.add_child(s)
	return true


## Kugeleinschlag: Funken auf Blech, Staub und Brocken auf allem anderen.
static func treffer(ziel: Node3D, ort: Vector3, normale: Vector3) -> bool:
	if not da(): return false
	var baum := ziel.get_tree()
	if not _sichtbar(baum,ort,NAH): return true
	var blech := ziel is Auto or ziel is Verkehrsauto or ziel is Sonderfahrzeug
	return spiele(baum,"treffer_blech" if blech else "treffer_stein",ort,normale,1.0,not blech)


static func explosion(baum: SceneTree, ort: Vector3, groesse := 1.0) -> bool:
	if not spiele(baum,"explosion",ort,Vector3.UP,groesse): return false
	spiele(baum,"explosion_staub",ort,Vector3.UP,groesse,true)
	return true


## Kurzer Lichtschein ohne Schatten.
static func blitz(baum: SceneTree, ort: Vector3, farbe: Color, weite: float, kraft: float, dauer: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = farbe
	l.omni_range = weite
	l.light_energy = kraft
	l.shadow_enabled = false
	l.position = ort
	baum.current_scene.add_child(l)
	var t := l.create_tween()
	t.tween_property(l,"light_energy",0.0,dauer)
	t.tween_callback(l.queue_free)


## Dauereffekt an einem Wagen oder Geschoss. Er folgt dem Träger, steigt aber immer senkrecht auf.
static func haenge(traeger: Node3D, knoten: String, name: String, lage: Vector3, gedimmt := false, groesse := 1.0) -> Node3D:
	var e := _hole(name)
	if e == null: return null
	var h := Halter.new()
	h.name = knoten
	h.position = lage
	h.effekt = name
	h.richte_ein(ClassDB.instantiate(KLASSE),e,gedimmt,groesse)
	traeger.add_child(h)
	return h


## Rauchspur hinter einer Rakete.
static func spur(geschoss: Node3D) -> void:
	var e := _hole("raketenspur")
	if e == null: return
	var h := Halter.new()
	h.folgt = geschoss
	h.position = geschoss.global_position
	h.richte_ein(ClassDB.instantiate(KLASSE),e,true,1.0)
	geschoss.get_tree().current_scene.add_child(h)


## Alle Effekte einmal winzig vor der Kamera zeigen, damit die erste Explosion nicht ruckelt.
static func waerme(baum: SceneTree) -> void:
	var k := baum.root.get_camera_3d()
	if k == null or not da(): return
	for name: String in NAMEN:
		var e := _hole(name)
		if e == null: continue
		var s: Node3D = ClassDB.instantiate(KLASSE)
		s.set("effect",e)
		s.set("autoplay",true)
		s.transform = Transform3D(Basis.from_scale(Vector3.ONE*0.0005),k.global_position-k.global_basis.z*2.0)
		baum.current_scene.add_child(s)
		# Brand, Qualm und Rauchspur hören nicht von selbst auf.
		baum.create_timer(2.0).timeout.connect(s.queue_free)
