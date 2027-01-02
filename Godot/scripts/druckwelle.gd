extends Node3D
## Druckwelle einer Explosion. Die Front läuft nach außen und wird dabei langsamer. Jedes Ziel trifft sie erst,
## wenn sie dort ankommt: Wagen werden gestoßen und schaukeln, Menschen fliegen oder taumeln, Scheiben gehen zu
## Bruch, die Kamera bebt. Der Schaden fällt nach außen weich auf null, hinter Mauern kommt wenig an.
##   zuende(baum, ort, wucht, radius, ausgenommen)   radius: hier ist noch gut ein Fünftel der Wucht übrig
const Autoglas := preload("res://scripts/autoglas.gd")
const Klaenge := preload("res://scripts/klaenge.gd")
const SCHADEN_BIS := 1.5         ## Reichweite des Schadens, Vielfaches des Radius
const GLAS_BIS := 2.2
const TAUMEL_BIS := 2.8          ## so weit läuft die Front
const DAUER := 0.34              ## bis zum Rand
const SCHALL := 343.0
const DECKUNG := 0.28            ## was hinter einer Mauer noch ankommt
const PARKER_HOECHSTENS := 6
static var _netz: SphereMesh
var wucht := 100.0
var radius := 8.0
var getroffen := 0
var _vom_spieler := false
var _fahrer_gemeldet := false
var _ausgenommen: Array[int] = []
var _ziele: Array = []           ## [Abstand, Instanznummer], nach Abstand
var _pfosten: Array = []         ## [Abstand, Eintrag]: Schilder, die die Welle umknickt
var _alter := 0.0
var _front := 0.0
var _haut: MeshInstance3D
var _stoff: ShaderMaterial
var _kamera: Camera3D
var _beben := 0.0


## Anteil der Wucht im Abstand d: nah am Zentrum fast alles, dann erst steil und zum Rand hin flach fallend.
static func anteil(d: float, r: float) -> float:
	var x := maxf(0.0,d)/(r*SCHADEN_BIS)
	if x >= 1.0: return 0.0
	return (1.0/(1.0+9.0*x*x)-0.1)/0.9


static func zuende(baum: SceneTree, ort: Vector3, kraft: float, weit: float, ohne: Array = []) -> Node3D:
	if baum.current_scene == null: return null
	var d := new()
	d.wucht = kraft
	d.radius = weit
	for n in ohne:
		if not is_instance_valid(n): continue
		d._ausgenommen.append(n.get_instance_id())
		if n is Spieler or n is Sonderfahrzeug: d._vom_spieler = true
	d.position = ort
	baum.current_scene.add_child(d)
	Klaenge.explosion(baum,ort,weit/7.5)
	return d


func _ready() -> void:
	_geparkte()
	for gruppe in ["verletzbar","passanten"]:
		for n: Node in get_tree().get_nodes_in_group(gruppe):
			if not n is Node3D or n.get_instance_id() in _ausgenommen: continue
			var d := _abstand(n)
			if d < radius*TAUMEL_BIS and not _ziele.any(func(z): return z[1] == n.get_instance_id()):
				_ziele.append([d,n.get_instance_id()])
	var tafeln = get_tree().current_scene.get("strassenschilder")
	if tafeln != null:
		for feld: Dictionary in tafeln.pfosten.values():
			for e: Dictionary in feld.values():
				var d: float = e.fuss.distance_to(global_position)
				if d < radius*0.85: _pfosten.append([d,e])
	_ziele.sort_custom(func(a,b): return a[0] < b[0])
	get_tree().call_group("passanten","hoere_schuss",global_position)
	get_tree().call_group("verkehrsauto","hoere_schuss",global_position)
	_zeige()
	_kamera = get_viewport().get_camera_3d()
	if _kamera != null:
		var weg := _kamera.global_position.distance_to(global_position)
		_beben = 0.30*clampf(wucht/110.0,0.3,1.5)/(1.0+pow(weg/(radius*1.4),2.0))
		if weg < radius*3.0:
			var pad := get_node_or_null("/root/Gamepad")
			if pad != null: pad.ruettle(0.5*_beben/0.3,_beben/0.3,0.35)


## Oberfläche statt Mitte: ein Wagen ist vier Meter lang, ein Mensch nur einen halben breit.
func _abstand(n: Node3D) -> float:
	var mitte: Vector3 = n.position_jetzt() if n is Verkehrsauto else n.global_position
	return maxf(0.0,(mitte+Vector3.UP*0.8).distance_to(global_position)-(1.5 if _ist_wagen(n) else 0.25))


func _ist_wagen(n: Node) -> bool:
	return n is Auto or n is Verkehrsauto or n is Sonderfahrzeug


## Geparkte Wagen stehen nur als Bild da. In der Nähe der Explosion werden sie zu echten.
func _geparkte() -> void:
	var kugel := SphereShape3D.new()
	kugel.radius = radius*SCHADEN_BIS*0.75
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = kugel
	q.transform.origin = global_position
	q.collision_mask = 17
	var zahl := 0
	for t: Dictionary in get_world_3d().direct_space_state.intersect_shape(q,48):
		var k: Node3D = t.collider
		if not is_instance_valid(k) or not k.has_meta("parkplatz"): continue
		var platz: Dictionary = k.get_meta("parkplatz")
		if platz.frei or not k.get_parent().has_method("uebernehme_parker"): continue
		k.get_parent().uebernehme_parker(platz,false)
		zahl += 1
		if zahl >= PARKER_HOECHSTENS: return


## Steht eine Mauer dazwischen? Andere Wagen und Menschen decken nicht.
func _gedeckt(n: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position+Vector3.UP*0.7,n.global_position+Vector3.UP*0.9,1)
	var t := get_world_3d().direct_space_state.intersect_ray(q)
	# Auch Verkehrswagen sind StaticBody3D (AnimatableBody3D erbt davon).
	return not t.is_empty() and t.collider is StaticBody3D and not t.collider is AnimatableBody3D and t.position.distance_to(q.to) > 0.5


func _physics_process(delta: float) -> void:
	_alter += delta
	_front = radius*TAUMEL_BIS*pow(minf(1.0,_alter/DAUER),0.62)
	while not _ziele.is_empty() and (_ziele[0][0] <= _front or _alter >= DAUER):
		var z: Array = _ziele.pop_front()
		var n := instance_from_id(z[1]) as Node3D
		if n != null and n.is_inside_tree(): _triff(n,z[0])
	for p: Array in _pfosten.duplicate():
		if p[0] > _front: continue
		_pfosten.erase(p)
		if is_instance_valid(p[1].inst): get_tree().current_scene.strassenschilder._faelle(p[1],(p[1].fuss-global_position).slide(Vector3.UP).normalized()*9.0)
	if _alter > 1.1:
		print("LALABERG_WUCHT radius=%.0fm getroffen=%d" % [radius,getroffen])
		queue_free()


func _triff(n: Node3D, d: float) -> void:
	# Beim Fahren steht der ausgeblendete Körper noch am Einsteigeort.
	if n is Spieler and not n._aktiv: return
	var weg := n.global_position+Vector3.UP*0.6-global_position
	var richtung := weg.normalized() if weg.length_squared() > 0.01 else Vector3.UP
	var schutz := DECKUNG if _gedeckt(n) else 1.0
	var a := anteil(d,radius)*schutz
	if _ist_wagen(n):
		if d < radius*GLAS_BIS and schutz == 1.0: _scheiben(n)
		_stosse(n,richtung,maxf(a,0.10*schutz*(1.0-d/(radius*TAUMEL_BIS))))
	var schaden := wucht*a
	if n is Verkehrsauto and n._einspurig and n._fahrer!=null and not n.gestuerzt:
		var delta_fahrer: Vector3 = n._fahrer.global_position+Vector3.UP*1.14-global_position
		var druck := wucht*anteil(delta_fahrer.length(),radius)*schutz
		if druck >= 1.0 and n.fahrertreffer(druck,delta_fahrer.normalized()):
			if _vom_spieler and not _fahrer_gemeldet:
				_fahrer_gemeldet = true
				Schaden.melde(get_tree(),Schaden.Tat.PASSANT_BESCHOSSEN)
			if n.gestuerzt:
				# Nach dem Fahreraufprall löst der Rahmen keinen zweiten Sturz aus.
				n.leben = maxf(0.0,n.leben-schaden)
				getroffen += 1
				return
	if schaden >= 1.0 and n.has_method("verletze"):
		getroffen += 1
		n.verletze(schaden,richtung,Schaden.Art.SPRENGUNG)
	elif schutz == 1.0 and n.has_method("angerempelt"):
		n._rempel_ruhe = 0.0
		n._panik_bis = 0.0
		n.angerempelt(richtung,true)
		n.hoere_schuss(global_position)


func _stosse(n: Node3D, richtung: Vector3, a: float) -> void:
	if n is Auto:
		# Der Druck greift an der Flanke über dem Boden an, der Wagen hebt ab und kippt von der Explosion weg.
		n.sleeping = false
		var schub: Vector3 = (richtung.slide(Vector3.UP)*6.5+Vector3.UP*4.2)*a*clampf(wucht/110.0,0.4,1.6)
		n.apply_impulse(schub*n.mass,Vector3.DOWN*0.25-richtung.slide(Vector3.UP)*0.5)
	elif n is Verkehrsauto:
		var lokal: Vector3 = n.global_basis.inverse()*richtung
		n._feder_v += Vector3(0.5,lokal.x*1.1,-lokal.z*1.6)*a


## Die Scheiben, die zur Explosion zeigen.
func _scheiben(n: Node3D) -> void:
	if not (n is Auto or n is Verkehrsauto): return
	var raum := get_world_3d().direct_space_state
	var laengs: Vector3 = -n.global_basis.z if n is Auto else n.global_basis.x
	var von := Vector3(global_position.x,n.global_position.y+1.15,global_position.z)
	for weite in [-1.1,-0.2,0.6,1.3]:
		var hit := Autoglas.strahl(raum,PhysicsRayQueryParameters3D.create(von,n.global_position+Vector3.UP*1.12+laengs*weite,17))
		if hit.get("collider") == n and hit.get("scheibe",0) > 0: Autoglas.zerbrich(n,hit,(n.global_position-von).normalized())


## Eine flimmernde Haut: an der Front ist die Luft dichter und bricht das Licht.
func _zeige() -> void:
	if DisplayServer.get_name() == "headless": return
	if _netz == null:
		_netz = SphereMesh.new()
		_netz.radius = 1.0
		_netz.height = 2.0
		_netz.radial_segments = 48
		_netz.rings = 24
	_stoff = ShaderMaterial.new()
	_stoff.shader = preload("res://shader/druckwelle.gdshader")
	_stoff.render_priority = -1
	_haut = MeshInstance3D.new()
	_haut.mesh = _netz
	_haut.material_override = _stoff
	_haut.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_haut.scale = Vector3.ONE*0.1
	add_child(_haut)


func _process(_delta: float) -> void:
	if _haut != null:
		var t := _alter/DAUER
		_haut.visible = t < 1.0
		_haut.scale = Vector3.ONE*maxf(0.1,_front)
		_stoff.set_shader_parameter("kraft",pow(maxf(0.0,1.0-t),1.3))
	if _beben > 0.003 and is_instance_valid(_kamera):
		var b := _beben*exp(-_alter*5.0)
		_kamera.h_offset = b*sin(_alter*71.0+0.6)
		_kamera.v_offset = b*0.8*sin(_alter*57.0+2.1)


func _exit_tree() -> void:
	if _beben > 0.003 and is_instance_valid(_kamera):
		_kamera.h_offset = 0.0
		_kamera.v_offset = 0.0
