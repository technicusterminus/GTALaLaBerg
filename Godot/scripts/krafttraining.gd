extends Node
## Haus 102. Die Figur geht selbst zur Ablage. Das gleiche Paar Kurzhanteln
## wird angehoben, zu den Schultern geführt, gestemmt und wieder abgelegt.
const STAND := Vector3(-1.30,0,2.30)
const FREI := 2.45
const ENDE := 8.52
var aktiv := false
var zeit := 0.0
var abbruch := false
var _zurueck := false
var _laufzeit := 0.0
var _weg := PackedVector3Array()
var _spieler: Spieler
var _keller: Node3D
var _kamera: Camera3D
var _pose: Heben
var _sichtbar := false
var _verstaut := false


func _ready() -> void:
	set_physics_process(false)
	set_process_unhandled_input(false)


func beginne(s: Spieler, keller: Node3D) -> void:
	if aktiv or not s.kann_interagieren() or s._figur == null or not s._figur.echt \
			or Nahkampf.schlag >= 0 or Deckung.aktiv() or Waffenrad.offen or not s.ducke(false):
		return
	var sk := s._figur._hand_sk
	if not is_instance_valid(sk) or not s.is_on_floor(): return
	_keller = keller
	_spieler = s
	_pose = Heben.new()
	sk.add_child(_pose)
	_pose.einrichten(sk,keller)
	_sichtbar = s.waffe.visible
	_verstaut = s._weggesteckt
	s._weggesteckt = true
	s._zielt_bis = 0.0
	s.waffe.hide()
	s.gesperrt = true
	s.velocity = Vector3.ZERO
	# Zuerst um den Fuß der Bank herum, dann an den Ständer. Die Kapsel
	# behält auf dem ganzen Weg ihre normale Kollision mit dem Mobiliar.
	var p := keller.to_local(s.global_position)
	_weg.clear()
	if p.z < 2.04 and p.x > -1.05:
		if p.z < -0.5: _weg.append(Vector3(0.45,0,p.z))
		_weg.append(Vector3(0.45,0,STAND.z))
	_weg.append(STAND)
	zeit = 0.0
	_laufzeit = 0.0
	_zurueck = false
	abbruch = false
	aktiv = true
	set_physics_process(true)
	set_process_unhandled_input(true)
	Schaden.rueckmeldung(get_tree(),"Kurzhanteln · E zum Abbrechen")


func _unhandled_input(e: InputEvent) -> void:
	if aktiv and (e.is_action_pressed("ansprechen") or e.is_action_pressed("springen")):
		get_viewport().set_input_as_handled()
		abbruch = true


func _gehe(ziel: Vector3) -> float:
	var rest := (_keller.to_global(ziel)-_spieler.global_position).slide(Vector3.UP)
	_spieler._gang.zug = (rest*8.0).limit_length(1.48)
	return rest.length()


func _physics_process(dt: float) -> void:
	if not aktiv: return
	_laufzeit += dt
	if not is_instance_valid(_keller) or not is_instance_valid(_spieler) or not is_instance_valid(_pose) \
			or not is_instance_valid(_spieler._figur) or not _spieler.is_inside_tree() \
			or _spieler._figur._hand_sk != _pose.get_skeleton() or _spieler.ist_ausgeschaltet() \
			or _spieler._liegt_noch > 0.0 or not _spieler._aktiv or not _spieler.gesperrt \
			or _spieler._warte_boden or _keller.to_local(_spieler.global_position).distance_to(STAND)>4.4 \
			or absf(_spieler.global_position.y-_keller.global_position.y)>0.48:
		_beenden(false)
		return
	if not _weg.is_empty():
		if abbruch or _laufzeit > 5.5:
			_beenden(false)
			return
		if _gehe(_weg[0]) > (0.025 if _weg.size() == 1 else 0.12): return
		_weg.remove_at(0)
		if not _weg.is_empty(): return
		_spieler._gang.blick = -_keller.global_basis.x
		_kamera = Camera3D.new()
		_kamera.position = Vector3(-2.31,1.42,4.27)
		_kamera.near = 0.055
		_kamera.fov = 62.0
		_keller.add_child(_kamera)
		_kamera.make_current()
	# Bei Abbruch zuerst das Gewicht kontrolliert zur Brust zurückführen.
	# Das Ablegen ist dieselbe Bewegung wie das Aufnehmen in umgekehrter Folge.
	if not _zurueck and (abbruch or zeit >= ENDE):
		_pose.loesen = minf(1.0,_pose.loesen+dt/0.75)
		if zeit <= FREI or _pose.loesen >= 1.0:
			zeit = minf(zeit,FREI)
			_zurueck = true
	elif _zurueck:
		zeit = maxf(0.0,zeit-dt)
		if zeit <= 0.0:
			_beenden(not abbruch)
			return
	else:
		zeit += dt
	_pose.zeit = zeit
	var schritt := smoothstep(1.24,FREI,zeit)
	_gehe(STAND+Vector3.RIGHT*(0.78*schritt))
	_kamera.position.z = 4.27-0.51*schritt
	_kamera.look_at(_keller.to_global(Vector3(-1.37+0.69*schritt,1.13,STAND.z)))


func _beenden(erfolg: bool) -> void:
	set_physics_process(false)
	set_process_unhandled_input(false)
	aktiv = false
	if is_instance_valid(_pose):
		_pose.ablegen()
		_pose.active = false
		_pose.queue_free()
	if is_instance_valid(_kamera):
		if _kamera.current and is_instance_valid(_spieler): _spieler.kamera.aktivieren()
		_kamera.queue_free()
	if not is_instance_valid(_spieler): return
	_spieler._gang.zug = Vector3.INF
	_spieler._gang.blick = Vector3.ZERO
	_spieler.gesperrt = false
	_spieler._weggesteckt = _verstaut
	_spieler.waffe.visible = _sichtbar and _spieler.kann_interagieren()
	if erfolg:
		Konto.uebe(Konto.Wert.AUSDAUER,15)
		Schaden.rueckmeldung(get_tree(),"Heben und Stemmen geschafft · Ausdauer verbessert")
	elif abbruch:
		Schaden.rueckmeldung(get_tree(),"Hanteln abgelegt")


class Heben extends SkeletonModifier3D:
	var zeit := 0.0
	var loesen := 0.0
	var gewichte: Array[Node3D] = []
	var ablage := PackedVector3Array()
	var griff := PackedVector3Array([Vector3.ZERO,Vector3.ZERO])
	var arme: Array[PackedInt32Array] = []
	var finger := PackedInt32Array()
	var geschlossen: Array[Quaternion] = []
	var ruecken := -1
	var keller: Node3D

	func einrichten(sk: Skeleton3D, raum: Node3D) -> void:
		keller = raum
		ruecken = sk.find_bone("spine_01")
		for seite: String in ["l","r"]:
			var hantel := raum.get_node("Kurzhantel%d"%gewichte.size()) as Node3D
			gewichte.append(hantel)
			ablage.append(hantel.position)
			var kette := PackedInt32Array()
			for teil: String in ["upperarm","lowerarm","hand","middle_01"]:
				kette.append(sk.find_bone(teil+"_"+seite))
			arme.append(kette)
			for name_finger: String in ["index","middle","ring","pinky","thumb"]:
				for glied in 3:
					var i := sk.find_bone("%s_0%d_%s"%[name_finger,glied+1,seite])
					if i < 0: continue
					var winkel: float = [0.98,1.19,0.73][glied] if name_finger!="thumb" else [0.38,0.51,0.42][glied]
					finger.append(i)
					geschlossen.append(sk.get_bone_rest(i).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,winkel))

	func ablegen() -> void:
		for i in gewichte.size():
			if is_instance_valid(gewichte[i]): gewichte[i].position = ablage[i]

	func _exit_tree() -> void:
		ablegen()

	func _drehe(sk: Skeleton3D, i: int, basis: Basis, anteil: float) -> void:
		var eltern := sk.get_bone_global_pose(sk.get_bone_parent(i)).basis.orthonormalized()
		var ziel := (eltern.transposed()*basis.orthonormalized()).get_rotation_quaternion()
		sk.set_bone_pose_rotation(i,sk.get_bone_pose_rotation(i).slerp(ziel,anteil))

	func _process_modification_with_delta(_dt: float) -> void:
		if zeit <= 0.0 or not is_instance_valid(keller): return
		var sk := get_skeleton()
		var inv := sk.global_transform.affine_inverse()
		var oben := (inv.basis*Vector3.UP).normalized()
		var vor := (inv.basis*(-keller.global_basis.x)).normalized()
		var rechts := vor.cross(oben).normalized()
		var greifen := smoothstep(0.10,0.83,zeit)
		var heben := smoothstep(1.12,1.82,zeit)
		var tragen := smoothstep(0.86,1.12,zeit)
		var faust := smoothstep(0.55,0.88,zeit)
		var frei := 1.0-smoothstep(0.0,1.0,loesen)
		# Zwei Curls mit langsamerem Absenken. Aus der zweiten Beugung
		# heraus drehen die Ellenbogen nach außen für die Schulterpresse.
		var curl := smoothstep(3.08,4.02,zeit)-smoothstep(4.14,5.25,zeit)+smoothstep(5.26,6.35,zeit)
		var weit := smoothstep(5.72,6.46,zeit)*frei
		var hoch := (smoothstep(6.52,7.36,zeit)-smoothstep(7.50,8.52,zeit))*frei
		var winkel := lerpf(1.92,0.35+2.12*curl,smoothstep(2.42,3.04,zeit)*frei)
		var neigung := -0.62*greifen*(1.0-heben)+0.044*hoch
		_drehe(sk,ruecken,Basis(rechts,neigung)*sk.get_bone_global_pose(ruecken).basis,1.0)
		for j in finger.size():
			var i := finger[j]
			sk.set_bone_pose_rotation(i,sk.get_bone_pose_rotation(i).slerp(geschlossen[j],faust))
		for i in 2:
			var aussen := rechts if i==1 else -rechts
			# Die Schulter hebt sich mit dem Arm. Am höchsten Punkt bleiben
			# rund 21° Beugung und eine Handbreit Luft zwischen den Scheiben.
			var schulter := sk.get_bone_parent(arme[i][0])
			var achse := aussen.cross(oben).normalized()
			_drehe(sk,schulter,Basis(achse,hoch*0.28)*sk.get_bone_global_pose(schulter).basis,1.0)
			var ober := (-oben+vor*0.16+aussen*0.44).normalized()
			var unter := (-oben*cos(winkel)+vor*sin(winkel)+aussen*0.16).normalized()
			ober = ober.slerp((aussen*0.85-oben*0.45+vor*0.40).normalized(),weit)
			ober = ober.slerp((oben+aussen*0.52+vor*0.10).normalized(),hoch)
			unter = unter.slerp((oben-aussen*0.12+vor*0.06).normalized(),weit)
			unter = unter.slerp((oben+aussen*0.105+vor*0.18).normalized(),hoch)
			_arm(sk,i,inv,aussen,vor,oben,ober,unter,greifen,tragen,heben)

	# Die Armlängen kommen aus der aktuellen Pose. Auf der Ablage erzwingt
	# der Griffpunkt die Lage des Ellenbogens, danach führt die Hand das Gewicht.
	func _arm(sk: Skeleton3D, i: int, inv: Transform3D, aussen: Vector3, vor: Vector3, oben: Vector3,
			ober: Vector3, unter: Vector3, greifen: float, tragen: float, heben: float) -> void:
		var arm := arme[i]
		var a := sk.get_bone_global_pose(arm[0])
		var b := sk.get_bone_global_pose(arm[1])
		var hand := sk.get_bone_global_pose(arm[2])
		var l := a.origin.distance_to(b.origin)
		var r := b.origin.distance_to(hand.origin)
		var mass := sk.get_bone_rest(arm[3]).origin.length()
		var s := 1.0 if i==1 else -1.0
		var innen := Vector3(-0.26*s,0.83,0.018)*mass
		# Die Stange liegt quer zu den Fingern und parallel zur Knöchelreihe.
		var quer := Vector3(0.81*s,0,0.59).normalized()
		var y := (vor-oben*0.42).normalized().slerp(unter,heben).slide(aussen).normalized()
		var faust := Basis(-aussen,y,(-aussen).cross(y))*Basis(quer,Vector3.UP,quer.cross(Vector3.UP)).transposed()
		var punkt := inv*keller.to_global(ablage[i]+Vector3.UP*0.105*tragen)
		var zum_griff := punkt-faust*innen-a.origin
		var achse := zum_griff.normalized()
		var d := clampf(zum_griff.length(),absf(l-r)+0.001,l+r-0.001)
		var x := (l*l-r*r+d*d)/(2.0*d)
		var knick := (aussen*0.45-oben).slide(achse).normalized()
		var elle := achse*x+knick*sqrt(maxf(0.0,l*l-x*x))
		var u := elle.normalized().slerp(ober,heben).normalized()
		var v := (achse*d-elle).normalized().slerp(unter,heben).normalized()
		# Das MPFB-Rig beugt beide Ellenbogen um die lokale X-Achse.
		# Zwei unabhängige Drehungen aus der Ruhepose können beim Überkopf-
		# stemmen gegenläufig kippen und die Jacke am Gelenk zusammendrillen.
		var gelenk := u.cross(v)
		if gelenk.length_squared()<0.00001: gelenk = (aussen*0.45-oben).cross(u)
		gelenk = gelenk.normalized()
		_drehe(sk,arm[0],Basis(gelenk,u,gelenk.cross(u)),greifen)
		_drehe(sk,arm[1],Basis(gelenk,v,gelenk.cross(v)),greifen)
		_drehe(sk,arm[2],faust,greifen)
		griff[i] = sk.global_transform*(sk.get_bone_global_pose(arm[2])*innen)
		gewichte[i].position = ablage[i].lerp(keller.to_local(griff[i]),tragen)
