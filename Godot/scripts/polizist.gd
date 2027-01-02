class_name Polizist
extends CharacterBody3D
## Die Fußstreife sichert auf Distanz. Für die Festnahme muss sie kurz ungestört
## zugreifen können. Treffer unterbrechen Griff und Schlag. Sichtkontakt verlängert den Einsatz.

const ABSTAND := 2.4
const DISTANZ := 27.0
const VORWARNUNG := 0.84
const TEMPO := 5.5
const SCHLAG_DAUER := 0.56
const SCHLAG_TREFFER := 0.26
const KONTAKT_M := 1.7
const GRIFF_DAUER := 0.65
const LEBENSDAUER := 30.0
const UNIFORM := Color(0.10, 0.18, 0.42)
const FELDGRUEN := Color("454e36")

## Alle Beamten zu Fuß, damit der Verkehr vor ihnen hält (Verkehrsbremse.vor_beamten).
static var im_einsatz: Array[Polizist] = []
var polizei: Polizei
var militaer := false
var kontakte := 0
var zugriff := false
var pistole := Waffe.new()
var _anschlag := 0.0
var _warnzeit := VORWARNUNG
var _schlag := 0.0
var _faust := Vector3.ZERO
var _pause := 0.0
var _rueckstoss := 0.0
var _ziel := Vector3.ZERO
var _zielkoerper: PhysicsBody3D

var _figur: Figur
var _schwerkraft: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _stolpert_bis := 0.0
var _ausfallschritt := Vector3.ZERO
var _griff := 0.0
var _bis := 0.0
var _umgehung := preload("res://scripts/umgehung.gd").new()
var _greifarm: Greifarm
var _pfad := PackedVector3Array()
var _punkt := 0
var _pfad_neu := 0.0
var _pfad_ort := Vector3.ZERO
var _pfad_ziel := Vector3.INF
var _pfad_seit := 0.0
var _tasten := 0.0
var _direkt := false


## Das Worker-Skelett hat keine Sitz- oder Greifclips. Schulter und Ellenbogen
## folgen dem bewegten Griff, anschließend der Schulter des Fahrers.
class Greifarm extends SkeletonModifier3D:
	var ziel := Vector3.ZERO
	var oben: int
	var unten: int
	var hand: int

	func _drehe(sk: Skeleton3D, index: int, von: Vector3, nach: Vector3) -> void:
		if von.is_zero_approx() or nach.is_zero_approx():
			return
		var eltern := sk.get_bone_global_pose(sk.get_bone_parent(index)).basis.orthonormalized()
		var drehung := Quaternion(von.normalized(), nach.normalized())
		var lokal := eltern.transposed()*Basis(drehung)*eltern
		sk.set_bone_pose_rotation(index, lokal.get_rotation_quaternion()*sk.get_bone_pose_rotation(index))

	func _process_modification_with_delta(_dt: float) -> void:
		var sk := get_skeleton()
		var a := sk.get_bone_global_pose(oben).origin
		var b := sk.get_bone_global_pose(unten).origin
		var c := sk.get_bone_global_pose(hand).origin
		var l := a.distance_to(b)
		var r := b.distance_to(c)
		var weg := sk.to_local(ziel)-a
		if weg.is_zero_approx() or minf(l,r) < 0.0001:
			return
		var achse := weg.normalized()
		var d := clampf(weg.length(), absf(l-r)+0.0001, (l+r)*0.989)
		var x := (l*l-r*r+d*d)/(2.0*d)
		var beugung := (sk.global_basis.inverse()*Vector3.DOWN).slide(achse).normalized()
		var e := a+achse*x+beugung*sqrt(maxf(0.0, l*l-x*x))
		_drehe(sk, oben, b-a, e-a)
		var ellenbogen := sk.get_bone_global_pose(unten).origin
		_drehe(sk, unten, sk.get_bone_global_pose(hand).origin-ellenbogen, a+achse*d-ellenbogen)


func _exit_tree() -> void:
	im_einsatz.erase(self)


func _ready() -> void:
	collision_mask |= Verkehr.PARK_EBENE
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING  # siehe Spieler.mitnahme()
	add_to_group("verletzbar")
	add_to_group("fusspolizei")
	im_einsatz.append(self)
	_bis = _jetzt() + LEBENSDAUER
	var kapsel := CollisionShape3D.new()
	var form := CapsuleShape3D.new()
	form.height = 1.8
	form.radius = 0.35
	kapsel.shape = form
	kapsel.position.y = 0.9
	add_child(kapsel)
	if militaer:
		pistole.art = Waffe.Art.MASCHINE
	add_child(pistole)
	pistole.name = "Wachwaffe" if militaer else "Dienstpistole"
	_bruenierung()
	_fuehre_waffe()
	if Figur.verfuegbar():
		_figur = Figur.neu(1)
		add_child(_figur)
		_figur.passe_an()
		_figur.uniformiere()
		_uniform()
	else:
		var m := MeshInstance3D.new()
		var k := CapsuleMesh.new()
		k.height = 1.75
		k.radius = 0.32
		m.mesh = k
		m.position.y = 0.875
		var mat := StandardMaterial3D.new()
		mat.albedo_color = FELDGRUEN if militaer else UNIFORM
		m.material_override = mat
		add_child(m)


func _jetzt() -> float:
	return Time.get_ticks_msec() / 1000.0


var leben := 100.0

func ist_ausgeschaltet() -> bool:
	return leben<=0

func verletze(schaden: float, richtung: Vector3, art: Schaden.Art) -> void:
	if ist_ausgeschaltet() or schaden <= 0.0:
		return
	if art == Schaden.Art.BESCHUSS:
		Schaden.melde(get_tree(), Schaden.Tat.POLIZEI_BESCHOSSEN)
	leben = maxf(0.0, leben - schaden)
	_anschlag = 0.0
	_rueckstoss = 0.0
	_fuehre_waffe()
	pistole.visible = leben > 0.0
	_griff = 0.0
	_schlag = 0.0
	if polizei != null and polizei.fahrerzugriff.beamter == self:
		polizei.fahrerzugriff.abbrechen()
	if leben > 0.0:
		# Ein kurzer Ausfallschritt in Trefferrichtung. Die normale Physik
		# hält den Beamten dabei vor Wänden und abgestellten Wagen.
		_stolpert_bis = _jetzt() + 0.68
		_ausfallschritt = Vector3(richtung.x, 0, richtung.z).limit_length() * clampf(schaden * 0.035, 0.8, 2.0)
		var reaktion := "HitRecieve_2" if richtung.dot(global_basis.x) > 0.25 else "HitRecieve"
		if _figur != null:
			_figur.spiele(reaktion, 1.25)
		return
	velocity = Vector3.ZERO
	if is_in_group("fusspolizei"):
		remove_from_group("fusspolizei")
	if militaer:
		for gruppe: String in ["torwache","militaer"]:
			if is_in_group(gruppe):
				remove_from_group(gruppe)
	remove_from_group("verletzbar")
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	set_physics_process(false)
	if _figur != null:
		_figur.spiele("Death")
		if _figur.echt:
			_figur.ragdoll(richtung * 3.0)
	get_tree().create_timer(19).timeout.connect(queue_free)


## Die importierten Materialien bleiben für die Spielerwaffe unverändert.
## Für die Streife wird der Schlitten matt, der Griff dunkel und griffig.
func _bruenierung() -> void:
	for m: MeshInstance3D in pistole.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var quelle := m.mesh.surface_get_material(i) as BaseMaterial3D
			if quelle == null:
				continue
			var stoff := quelle.duplicate() as BaseMaterial3D
			var griff := quelle.resource_name == "Wood"
			stoff.albedo_color = Color("191e25") if griff else Color("37404b")
			stoff.vertex_color_use_as_albedo = false
			stoff.metallic = 0.02 if griff else 0.36
			stoff.roughness = 0.83 if griff else 0.61
			m.set_surface_override_material(i, stoff)


## Weste, Gurt und Taschen ergeben zusammen ein Netz je Uniformvariante.
## Die Außenkanten folgen dem Rippenbogen und weichen unter dem Arm zurück.
static var _westen := {}


static func _saum(bau: SurfaceTool, mitte: Vector3, profil: Array, farbe: Color) -> void:
	const UMRISS := [
		Vector2(-0.57,1.0), Vector2(0.57,1.0), Vector2(0.88,0.82), Vector2(1.0,0.40),
		Vector2(1.0,-0.40), Vector2(0.88,-0.82), Vector2(0.57,-1.0), Vector2(-0.57,-1.0),
		Vector2(-0.88,-0.82), Vector2(-1.0,-0.40), Vector2(-1.0,0.40), Vector2(-0.88,0.82)
	]
	bau.set_color(farbe)
	var unten := PackedVector3Array()
	for lage: Vector3 in profil:
		var oben := PackedVector3Array()
		for ecke: Vector2 in UMRISS:
			oben.append(mitte + Vector3(lage.x * ecke.x, lage.y, lage.z * ecke.y))
		if not unten.is_empty():
			for i in oben.size():
				bau.add_vertex(unten[i-1])
				bau.add_vertex(oben[i-1])
				bau.add_vertex(unten[i])
				bau.add_vertex(unten[i])
				bau.add_vertex(oben[i-1])
				bau.add_vertex(oben[i])
		unten = oben


static func _schnitt(schwer: bool, farbe: Color) -> ArrayMesh:
	# Schwere Polizeiweste und Wachdienst tragen verschiedene Stoffe.
	if _westen.has(farbe):
		return _westen[farbe]
	var bau := SurfaceTool.new()
	bau.begin(Mesh.PRIMITIVE_TRIANGLES)
	bau.set_smooth_group(-1)
	_saum(bau, Vector3.ZERO, [
		Vector3(0.148,-0.226,0.113), Vector3(0.181,-0.209,0.137),
		Vector3(0.180,-0.13,0.14), Vector3(0.204,-0.03,0.153),
		Vector3(0.198,0.057,0.15), Vector3(0.154,0.146,0.124),
		Vector3(0.105,0.179,0.089), Vector3(0.08,0.173,0.073)
	], farbe)
	_saum(bau, Vector3.ZERO, [
		Vector3(0.146,-0.263,0.12), Vector3(0.191,-0.256,0.144),
		Vector3(0.19,-0.195,0.145), Vector3(0.165,-0.19,0.123)
	], Color("131821"))
	_saum(bau, Vector3.ZERO, [
		Vector3(0.198,0.073,0.149),Vector3(0.19,0.092,0.144)
	], Color("938960") if farbe == FELDGRUEN else (Color("acbfc8") if schwer else Color("dfef97")))
	for seite: float in [-1.0,1.0]:
		var seitentasche := Vector3(0.186 * seite,-0.239,0)
		_saum(bau, seitentasche, [
			Vector3(0.0,-0.059,0), Vector3(0.045,-0.053,0.054),
			Vector3(0.045,0.047,0.054), Vector3(0.031,0.059,0.042), Vector3(0,0.059,0)
		], Color("141f2e"))
		_saum(bau, seitentasche, [
			Vector3(0.047,0.021,0.056), Vector3(0.047,0.045,0.056)
		], Color("29394b"))
	bau.generate_normals()
	bau.index()
	var netz := bau.commit()
	var stoff := StandardMaterial3D.new()
	stoff.vertex_color_use_as_albedo = true
	stoff.vertex_color_is_srgb = true
	stoff.roughness = 0.89
	netz.surface_set_material(0, stoff)
	_westen[farbe] = netz
	return netz


func _uniform() -> void:
	var schwer := militaer or (polizei != null and polizei.sterne >= 4)
	if schwer:
		leben = 140
	var dunkel := Color("242b31") if schwer else Color("24374e")
	if militaer:
		dunkel = FELDGRUEN
		_figur.faerbe({"Worker_Vest":dunkel, "Worker_Yellow":Color("596449"), "Brown":Color("343e2c"),
				"Brown2":Color("303927"), "LightBrown":Color("868260"), "Grey":Color("272b22")})
	else:
		_figur.faerbe({"Worker_Vest":dunkel, "Worker_Yellow":Color("274267"), "Brown2":Color("151f30")})
	var skelette := _figur.find_children("*","Skeleton3D",true,false)
	if skelette.is_empty():
		return
	var sk: Skeleton3D = skelette[0]
	_greifarm = Greifarm.new()
	_greifarm.oben = sk.find_bone("UpperArm.L")
	_greifarm.unten = sk.find_bone("LowerArm.L")
	_greifarm.hand = sk.find_bone("Wrist.L")
	_greifarm.active = false
	sk.add_child(_greifarm)
	var brust := sk.find_bone("Chest")
	if brust < 0:
		return
	var weste := MeshInstance3D.new()
	weste.mesh = _schnitt(schwer, dunkel)
	var lokal := sk.global_transform.affine_inverse() * _figur.global_transform
	var halter := _figur._halter(sk,"Chest",brust)
	halter.add_child(weste)
	weste.transform = lokal * Transform3D(Basis.IDENTITY, Vector3(0,1.27,-0.015))
	for seite: float in [-1.0,1.0]:
		var schrift := Label3D.new()
		schrift.text = "WACHE" if militaer else "POLIZEI"
		if militaer:
			schrift.modulate = Color("efe7c5")
		schrift.font_size = 42
		schrift.pixel_size = 0.00133
		schrift.position = Vector3(0,0.012,0.156 * seite)
		schrift.rotation.y = PI if seite < 0 else 0
		weste.add_child(schrift)
	const B = preload("res://scripts/besorgungen.gd")
	B._box(weste,Vector3(-0.109,-0.093,-0.155),Vector3(0.068,0.115,0.04),Color("111821"))
	B._box(weste,Vector3(-0.131,0.003,-0.167),Vector3(0.009,0.098,0.009),Color.BLACK)
	if militaer:
		for i in 3:
			var fach := Vector3(-0.02+i*0.058,-0.132,-0.138)
			B._box(weste, fach, Vector3(0.052,0.104,0.041), Color("323826"))
			B._box(weste, fach+Vector3(0,0.03,-0.023), Vector3(0.055,0.032,0.013), Color("686d4b"))
	else:
		B._box(weste,Vector3(0.105,-0.064,-0.154),Vector3(0.043,0.054,0.012),Color("dfbd6c"))


## Das Modell sitzt in Ruhe am Gürtel. Beim Ziehen und Zielen folgt der
## Griff der animierten rechten Hand. Der Rückstoß klingt nach jedem Schuss ab.
func _fuehre_waffe() -> void:
	if _anschlag == 0.0 or _figur == null:
		pistole.position = Vector3(0.258, 1.014, 0.024)
		pistole.rotation = Vector3(-1.43, 0, 0)
		return
	var hand := _figur.hand_ort()
	if not hand.is_finite():
		hand = to_global(Vector3(0.16, 1.32, -0.51))
	var blick := (_ziel - hand).normalized()
	var oben := global_basis.x if absf(blick.y) > 0.998 else Vector3.UP
	pistole.global_basis = Basis.looking_at(blick, oben) * Basis(Vector3.RIGHT, _rueckstoss * 0.6)
	pistole.global_position = hand + pistole.global_basis * Vector3(0, 0.045, -0.028)


func _process(_delta: float) -> void:
	if _anschlag > 0.0:
		_fuehre_waffe()


## Die Streife verwendet das gemeinsame Waffenmodell und die Effekte. Sie
## löst weder Fahndung, Trefferstatistik noch einen Auftrag aus.
func _feuere(ziel: PhysicsBody3D) -> bool:
	_fuehre_waffe()
	var von := pistole.global_position
	var richtung := (_ziel - von).normalized()
	var ort := pistole.muendung() if militaer else von + richtung * 0.17
	var raum := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.34,
			ort, 1 | 8 | Verkehr.PARK_EBENE, [get_rid()])
	if not raum.intersect_ray(q).is_empty():
		return false
	q.from = ort
	q.to = von + richtung * (_reichweite() + 1.0)
	var treffer := raum.intersect_ray(q)
	# Die Mündung liegt seitlich neben der Blickachse. Auch dort muss der
	# Weg bis zum Ziel frei sein, besonders wenn der Partner vorbeiläuft.
	if not treffer.is_empty() and treffer.collider != ziel and (
			treffer.collider.is_in_group("verletzbar") or ort.distance_squared_to(treffer.position) <= ort.distance_squared_to(_ziel)):
		return false
	_rueckstoss = 0.23
	pistole.schuesse += 1
	Ton.einmal(get_tree(), Waffe.SCHUSSKLANG[pistole.art], ort, -5.0, randf_range(0.94, 1.04))
	pistole._blitz(ort, richtung)
	if not is_instance_valid(pistole.huelsen):
		pistole.huelsen = preload("res://scripts/huelsen.gd").new()
		pistole.add_child(pistole.huelsen)
	pistole._auswerfen(self, richtung)
	get_tree().call_group("passanten", "hoere_schuss", ort)
	get_tree().call_group("verkehrsauto", "hoere_schuss", ort)
	if treffer.get("collider") == ziel:
		if ziel is Spieler:
			ziel.verletze(6.0 + polizei.sterne, richtung, Schaden.Art.BESCHUSS)
		elif militaer and ziel is Auto:
			ziel.verletze(2.4, richtung, Schaden.Art.BESCHUSS)
		elif militaer and ziel is Sonderfahrzeug:
			ziel.verletze(4.5, richtung, Schaden.Art.BESCHUSS)
	return true


func _reichweite() -> float:
	if militaer:
		return 65.0
	return DISTANZ + 2.5 * maxi(polizei.sterne - 2, 0)


func _sichern(delta: float, weg: Vector3, strauchelt: bool, aufgreifen: bool) -> bool:
	_pause = maxf(0.0, _pause - delta)
	_rueckstoss = maxf(0.0, _rueckstoss - delta)
	if (aufgreifen or strauchelt or polizei.pausiert or polizei.sterne < 2
			or not is_on_floor() or _pause > 0.0 or _schlag > 0.0 or weg.length_squared() > _reichweite() * _reichweite()):
		return false
	var ziel := polizei.fokus as PhysicsBody3D
	var punkt: Vector3
	if ziel is Spieler:
		var nah := ABSTAND if polizei.sterne == 2 else 3.5
		if zugriff or not ziel.kann_interagieren() or Vector2(weg.x, weg.z).length_squared() < nah * nah:
			return false
		punkt = ziel.global_position + Vector3.UP * ziel.augenhoehe * 0.75
	elif militaer and ziel is Auto:
		# Bei stehendem Auto bleibt der Weg an die Fahrertür frei.
		if ziel.geschwindigkeit_ms().length_squared() <= 0.81 or ziel.ist_ausgeschaltet():
			return false
		punkt = ziel.to_global(Vector3.UP * ziel.halbe_huelle.y)
	elif militaer and ziel is Sonderfahrzeug:
		if ziel.ist_ausgeschaltet():
			return false
		punkt = ziel.to_global(Vector3.UP * 1.35)
	else:
		return false
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.34, punkt,
			1 | 8 | Verkehr.PARK_EBENE, [get_rid()])
	if get_world_3d().direct_space_state.intersect_ray(q).get("collider") != ziel:
		return false
	if militaer:
		_bis = _jetzt() + LEBENSDAUER
	if ziel != _zielkoerper:
		_zielkoerper = ziel
		_anschlag = 0.0
	# Nach jeder Unterbrechung erst wieder sichtbar anlegen.
	if _anschlag == 0.0:
		_warnzeit = VORWARNUNG - 0.10 * (polizei.sterne - 2)
	# In den letzten 0,16 Sekunden vor dem Schuss kann die Figur ausweichen.
	if not ziel is Spieler or _anschlag <= _warnzeit - 0.16:
		_ziel = punkt
	_anschlag += delta
	if _anschlag >= _warnzeit:
		if not _feuere(ziel):
			return false
		_anschlag = 0.01
		_warnzeit = 0.25 if militaer else 0.56 - 0.05 * (polizei.sterne - 2)
		if pistole.schuesse % 3 == 0:
			_pause = 1.3 - 0.1 * (polizei.sterne - 2)
	return true


## Ein Schritt vor dem Zugriff. Nach dem Ausholen folgt die Faust keiner
## Ausweichbewegung mehr. Die kurze Erholung gilt auch für Fehlschläge.
func _zuschlagen(delta: float, weg: Vector3) -> bool:
	var spieler := polizei.fokus as Spieler
	if spieler == null or polizei.pausiert or polizei.sterne < 3 or not spieler.kann_interagieren():
		_schlag = 0.0
		return false
	var flach := weg.slide(Vector3.UP)
	if _schlag == 0.0:
		if _griff > 0.25 or not is_on_floor() or absf(weg.y) > 0.65 or flach.length_squared() > 1.05 * 1.05 \
				or flach.normalized().dot(-global_basis.z) < 0.80 or not freier_zugriff(spieler, self):
			return false
		_faust = flach.normalized()
		if _figur != null:
			_figur.spiele("Punch_Right")
			if _figur._anim != null and _figur.clip() == "Punch_Right":
				_figur._anim.speed_scale = _figur._anim.current_animation_length / SCHLAG_DAUER
	var vorher := _schlag
	_schlag += delta
	if vorher < SCHLAG_TREFFER and _schlag >= SCHLAG_TREFFER and absf(weg.y) <= 0.65 \
			and flach.length_squared() <= 1.26 * 1.26 and flach.normalized().dot(_faust) >= 0.84 \
			and freier_zugriff(spieler, self):
		var klang := AudioStreamPlayer3D.new()
		klang.stream = Nahkampf._ton
		klang.volume_db = -5.0
		add_child(klang)
		klang.global_position = spieler.global_position + Vector3.UP * 1.2
		klang.finished.connect(klang.queue_free)
		# Dieselbe kurze Trefferreaktion wie bei der Geraden des Spielers.
		spieler.verletze(7.0 + polizei.sterne, _faust, Schaden.Art.BESCHUSS)
		klang.play()
	if _schlag >= SCHLAG_DAUER:
		_schlag = 0.0
		return false
	return true


func meldet_sicht(spieler: Spieler) -> bool:
	if is_queued_for_deletion() or ist_ausgeschaltet() or global_position.distance_squared_to(spieler.global_position) > 42.0 * 42.0:
		return false
	if not freier_zugriff(spieler, self):
		return false
	_bis = _jetzt() + LEBENSDAUER
	return true


## Auf dem gebackenen Wegenetz zum Ziel. Wo es keins gibt oder nichts hinführt, tastet sich die Streife an
## Hindernissen entlang. Ebenso, wenn sie auf dem Netz nicht vorankommt, weil dort ein Wagen hält.
func _folge_pfad(ziel: Vector3, gerade: Vector3, delta: float) -> Vector3:
	if gerade == Vector3.ZERO: return gerade
	_pfad_neu -= delta
	if _pfad_neu <= 0.0:
		_pfad_neu = randf_range(0.45, 0.65)
		_direkt = _freie_bahn(ziel)
		# Nur neu suchen, wenn das Ziel gewandert ist. Sonst springt sie zwischen zwei gleich langen Wegen hin und her.
		if not _direkt and (_punkt >= _pfad.size() or _pfad_ziel.distance_squared_to(ziel) > 2.0):
			_pfad = polizei.fusswege.weg(global_position, ziel)
			_pfad_ziel = ziel
			_punkt = 1
		else:
			polizei.fusswege.bestelle()
	if _direkt: return _umgehung.lenke(self, gerade, (ziel-global_position).slide(Vector3.UP).length(), delta)
	while _punkt < _pfad.size() and Vector2(_pfad[_punkt].x-global_position.x, _pfad[_punkt].z-global_position.z).length() < 0.45:
		_punkt += 1
	if _punkt >= _pfad.size():
		return _umgehung.lenke(self, gerade, (ziel-global_position).slide(Vector3.UP).length(), delta)
	var rest := global_position.distance_to(_pfad[_punkt])
	for i in range(_punkt+1, _pfad.size()): rest += _pfad[i-1].distance_to(_pfad[i])
	var hin := (_pfad[_punkt]-global_position).slide(Vector3.UP).normalized()
	_tasten -= delta
	_pfad_seit += delta
	if _pfad_ort.distance_squared_to(global_position) > 1.0:
		_pfad_ort = global_position
		_pfad_seit = 0.0
	elif _pfad_seit > 0.6:
		_tasten = 1.6
		_pfad_seit = 0.0
		_pfad_ziel = Vector3.INF
	return _umgehung.lenke(self, hin, rest, delta) if _tasten > 0.0 else hin


## Die letzten Meter ohne Hindernis geht es geradewegs hin, nicht über Wegpunkte.
func _freie_bahn(ziel: Vector3) -> bool:
	var hin := ziel-global_position
	if hin.length_squared() > 36.0 or absf(hin.y) > 0.8: return false
	var q := PhysicsRayQueryParameters3D.create(global_position+Vector3.UP*0.55, ziel+Vector3.UP*0.55, collision_mask, [get_rid()])
	var treffer := get_world_3d().direct_space_state.intersect_ray(q)
	return treffer.is_empty() or treffer.collider == polizei.fokus


## Bei laufender Verfolgung Abstand halten, ohne rückwärts über eine Kante zu treten.
func _ausweichen(richtung: Vector3) -> Vector3:
	var raum := get_world_3d().direct_space_state
	for seite: Vector3 in [-richtung, richtung.cross(Vector3.UP), Vector3.UP.cross(richtung)]:
		var ort := global_position + seite * 0.66
		var q := PhysicsRayQueryParameters3D.create(ort + Vector3.UP * 0.28, ort - Vector3.UP * 0.4,
				1 | Verkehr.PARK_EBENE, [get_rid()])
		var boden := raum.intersect_ray(q)
		if not boden.is_empty() and boden.normal.y > 0.72 and not test_move(global_transform, seite * 0.52):
			return seite * 2.1
	return Vector3.ZERO


func _physics_process(delta: float) -> void:
	var jetzt := _jetzt()
	if jetzt > _bis or polizei == null or polizei.fokus == null:
		queue_free()
		return
	var ziel := polizei.fokus.global_position
	var wagen := polizei.fokus as Auto
	var an_tuer := wagen != null and wagen.geschwindigkeit_ms().length_squared() <= 0.81
	if an_tuer:
		ziel = polizei.fahrerzugriff.halteort(wagen)
	var weg := ziel - global_position
	var flach := Vector3(weg.x, 0, weg.z)
	var strauchelt := jetzt < _stolpert_bis
	var richtung := flach.normalized() if flach.length() > 0.2 and not strauchelt else Vector3.ZERO
	# Wer bei zwei Sternen stehen bleibt, kann sich nach der ersten
	# Salve ergeben, auch wenn der Streifenwagen im Verkehr festhängt.
	var aufgreifen: bool = polizei.sterne==2 and pistole.schuesse>=3 and polizei.fokus is Spieler \
			and polizei.fokus.geschwindigkeit_ms().length_squared()<1.0 and polizei.fokus.kann_interagieren()
	var schlaegt := not strauchelt and _zuschlagen(delta, weg)
	var sichert := _sichern(delta, weg, strauchelt, aufgreifen)
	if not sichert and _anschlag > 0.0:
		_anschlag = 0.0
		_fuehre_waffe()
	# In der Feuerpause schließt die Streife zum Flüchtenden auf.
	if not sichert and not schlaegt:
		richtung = _folge_pfad(ziel, richtung, delta)
	var tempo := TEMPO + 0.32 * maxi(0, polizei.sterne - 1)
	var schritt := Vector3.ZERO if sichert or schlaegt else richtung * tempo
	if schlaegt:
		richtung = _faust
	var greift := polizei.fahrerzugriff.beamter == self
	if an_tuer and (greift or flach.length_squared() <= 0.22*0.22):
		schritt = Vector3.ZERO
		richtung = (polizei.fahrerzugriff.griffpunkt(wagen)-global_position).slide(Vector3.UP).normalized()
	elif an_tuer and polizei.fahrerzugriff.beamter != null and flach.length_squared() < 2.5*2.5:
		schritt = Vector3.ZERO
	var weicht := not zugriff and not aufgreifen and polizei.sterne == 2 and polizei.fokus is Spieler and not strauchelt and flach.length_squared() < ABSTAND * ABSTAND
	if weicht:
		schritt = _ausweichen(richtung)
	if strauchelt:
		schritt = _ausfallschritt
		_ausfallschritt = _ausfallschritt.move_toward(Vector3.ZERO, 9.0 * delta)
	velocity.x = schritt.x
	velocity.z = schritt.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - _schwerkraft * delta
	_umgehung.steige(self, schritt * delta)
	move_and_slide()
	if richtung != Vector3.ZERO:
		rotation.y = lerp_angle(rotation.y, atan2(-richtung.x, -richtung.z), minf(10.0 * delta, 1.0))
	if an_tuer and not greift and not strauchelt and polizei.sterne > 0 and not polizei.pausiert \
			and schritt == Vector3.ZERO and flach.length_squared() <= 0.22*0.22:
		greift = polizei.fahrerzugriff.beginne(self, wagen)
	if _greifarm != null:
		_greifarm.active = greift and not strauchelt and mini(_greifarm.oben,mini(_greifarm.unten,_greifarm.hand)) >= 0
		if _greifarm.active:
			var t := polizei.fahrerzugriff.zeit
			_greifarm.ziel = polizei.fahrerzugriff.handziel()
			_greifarm.influence = smoothstep(0.0,0.17,t)-smoothstep(1.59,1.89,t)
	if _figur != null and not strauchelt and not schlaegt:
		if greift:
			_figur.spiele("Idle")
		elif sichert:
			_figur.spiele("Gun_Shoot" if _rueckstoss > 0.0 else "Idle_Gun_Pointing")
		elif weicht and schritt != Vector3.ZERO:
			_figur.spiele("Run_Back", 0.65)
		else:
			if schritt != Vector3.ZERO:
				_figur.spiele("Run", tempo / TEMPO)
			else:
				_figur.spiele("Idle")
	# Zuvor löste schon die erste Berührung in 1,70 m Entfernung die Festnahme
	# aus. Der Treffer einer Geraden kommt erst nach dem Ausholen bei 1,35 m.
	if wagen != null or polizei.fokus is Sonderfahrzeug:
		_griff = 0.0
		return
	var abstand := ziel - global_position
	var zu_fuss := polizei.fokus is Spieler
	if strauchelt or polizei.pausiert or (polizei.sterne<3 and not (zugriff or aufgreifen)) or polizei.sterne<1 or absf(abstand.y) >= (1.2 if zu_fuss else 2.5) \
			or abstand.x * abstand.x + abstand.z * abstand.z >= KONTAKT_M * KONTAKT_M:
		_griff = 0.0
		return
	if zu_fuss:
		if not (polizei.fokus as Spieler).kann_interagieren() or not freier_zugriff(polizei.fokus as Spieler, self):
			_griff = 0.0
			return
		_griff += delta
		if _griff < GRIFF_DAUER:
			return
	_griff = 0.0
	kontakte += 1
	polizei.kontakt(self)


## Ein Hindernis unterbricht einen Griff ebenso wie einen Faustschlag.
static func freier_zugriff(spieler: Spieler, ziel: PhysicsBody3D) -> bool:
	var auge := spieler.global_position + Vector3.UP * spieler.augenhoehe
	var brust := ziel.global_position + Vector3.UP * 1.12
	var strahl := PhysicsRayQueryParameters3D.create(auge, brust, 1 | 8 | Verkehr.PARK_EBENE,
			[spieler.get_rid(), ziel.get_rid()])
	return spieler.get_world_3d().direct_space_state.intersect_ray(strahl).is_empty()
