extends RefCounted
## Eine Streife kann genau einen Fahrer herausführen. Bis zum Griff an den
## Fahrer ist Losfahren möglich. Ein verlorener Kontakt setzt den Vorgang zurück.

signal ausstieg_begonnen

const GRIFF := 0.65
const DAUER := 1.90
const MASKE := 1 | 8 | Verkehr.PARK_EBENE

var beamter: Polizist
var zeit := 0.0
var fluegel: Node3D
var _wagen: Auto
var _fahrer: Spieler
var _original: Mesh
var _offen: Mesh
var _start := Vector3.ZERO
var _ausstieg := Vector3.ZERO
var _sitz := Vector3.ZERO
var _waffe_sichtbar := false
var _gezeigt := false
var _raum := BoxShape3D.new()
var _pedale: Pedalhaltung


## Der Sitzclip stellt die Schuhe senkrecht unter die Knie wie auf einer Bank.
## Im Wagen liegen sie weiter vorne und höher. Hüfte, Rücken und Kopf behalten
## ihre Sitzposition, nur die Beine werden bis zum Aussteigen angewinkelt.
class Pedalhaltung extends SkeletonModifier3D:
	var rumpf: Node3D
	var beine: Array[PackedInt32Array] = []

	func _process_modification_with_delta(_dt: float) -> void:
		var sk := get_skeleton()
		if not is_instance_valid(rumpf):
			return
		var lokal := sk.global_transform.affine_inverse()*rumpf.global_transform
		for i in beine.size():
			var k := beine[i]
			var oben := sk.get_bone_global_pose(k[0])
			var unten := sk.get_bone_global_pose(k[1])
			var fuss := sk.get_bone_global_pose(k[2])
			var l := oben.origin.distance_to(unten.origin)
			var r := unten.origin.distance_to(fuss.origin)
			var seite := -1.0 if i == 0 else 1.0
			var ziel := lokal*Vector3(seite*0.135, 0.41, -0.61)
			var achse := (ziel-oben.origin).normalized()
			if minf(l,r)<0.0001 or achse.is_zero_approx():
				continue
			var d := clampf(oben.origin.distance_to(ziel),absf(l-r)+0.0001,(l+r)*0.998)
			var x := (l*l-r*r+d*d)/(2.0*d)
			var richtung := (lokal.basis*Vector3(seite*0.09,1,0)).slide(achse).normalized()
			var knie := oben.origin+achse*x+richtung*sqrt(maxf(0.0,l*l-x*x))
			var knoechel := oben.origin+achse*d
			oben.basis = Basis(Quaternion((unten.origin-oben.origin).normalized(), (knie-oben.origin).normalized()))*oben.basis
			unten.basis = Basis(Quaternion((fuss.origin-unten.origin).normalized(), (knoechel-knie).normalized()))*unten.basis
			unten.origin = knie
			fuss.origin = knoechel
			sk.set_bone_global_pose(k[0], oben)
			sk.set_bone_global_pose(k[1], unten)
			sk.set_bone_global_pose(k[2], fuss)


func _fuesse_an_pedale() -> void:
	var skelette := _fahrer._figur.find_children("*","Skeleton3D",true,false)
	if skelette.is_empty():
		return
	var sk := skelette[0] as Skeleton3D
	var beine: Array[PackedInt32Array] = []
	for seite: String in ["_l", "_r"]:
		var k := PackedInt32Array([sk.find_bone("thigh"+seite), sk.find_bone("calf"+seite), sk.find_bone("foot"+seite)])
		if k.has(-1):
			return
		beine.append(k)
	_pedale = Pedalhaltung.new()
	_pedale.rumpf = _fahrer._koerper
	_pedale.beine = beine
	sk.add_child(_pedale)


func fuehrt_heraus() -> bool:
	return zeit >= GRIFF


func handziel() -> Vector3:
	var griff := fluegel.to_global(Vector3(-0.94, 1.09, -0.035)) if is_instance_valid(fluegel) else griffpunkt(_wagen)
	var schulter := _fahrer.global_position + Vector3.UP*1.33 - _fahrer._koerper.global_basis.x*0.17
	return griff.lerp(schulter, smoothstep(0.64, 1.04, zeit))


func _zeigen() -> void:
	if _gezeigt:
		return
	_gezeigt = true
	_waffe_sichtbar = _fahrer.waffe.visible
	_fahrer.waffe.hide()
	_fahrer.show()
	if _fahrer._figur != null:
		_fahrer._figur.ziele_im_gehen(false)


## Das Karosserienetz zeigt entlang +X, der Fahrzeugkörper entlang -Z.
## Gleiche Scharnierposition wie beim Einsteigen, immer vorne links.
func _achse(a: Auto) -> float:
	return float({"transporter":1.02, "stadtbus":3.55, "lkw":2.21, "bus":1.6}.get(a.modell, 0.12))


func halteort(a: Auto) -> Vector3:
	# Hinter dem Türbogen bleiben. Zwischen Beamtem und Scharnier ist Platz
	# für einen Schritt aus dem Wagen. Auch am Zweirad greift man von links.
	return a.to_global(Vector3(-a.halbe_huelle.x-0.53, -a._radius, -_achse(a)+1.16))


func griffpunkt(a: Auto) -> Vector3:
	return a.to_global(Vector3(-a.halbe_huelle.x, 1.05-a._radius, -_achse(a)+0.36))


func _erreichbar(p: Polizist, a: Auto) -> bool:
	if not is_instance_valid(p) or p.is_queued_for_deletion() or not p.is_on_floor() \
			or p.ist_ausgeschaltet() or p._jetzt() < p._stolpert_bis or not is_instance_valid(a) \
			or a.is_queued_for_deletion() or a.ist_ausgeschaltet() or a.global_basis.y.y < 0.77 \
			or a.geschwindigkeit_ms().length_squared() > 0.81 or a.angular_velocity.length_squared() > 0.36:
		return false
	var ab := p.global_position - halteort(a)
	if absf(ab.y) > 0.55 or ab.x*ab.x + ab.z*ab.z > 0.34*0.34:
		return false
	var raum := p.get_world_3d().direct_space_state
	var ohne: Array[RID] = [p.get_rid(), a.get_rid()]
	var q := PhysicsRayQueryParameters3D.create(p.global_position+Vector3.UP*1.14, griffpunkt(a), MASKE, ohne)
	q.hit_from_inside = true
	if not raum.intersect_ray(q).is_empty():
		return false
	var rad := Wagenmesh.ist_einspurig(a.modell)
	var ziel := a.to_global(Vector3(-a.halbe_huelle.x-0.62, -a._radius, -_achse(a)+0.30))
	q.from = ziel + Vector3.UP*0.60
	q.to = ziel - Vector3.UP*0.58
	var boden := raum.intersect_ray(q)
	if boden.is_empty() or boden.normal.y < 0.68 or absf(boden.position.y-p.global_position.y) > 0.43:
		return false
	_ausstieg = boden.position
	# Auch der Schwenkbereich des äußeren Türendes muss frei sein.
	var frei := PhysicsShapeQueryParameters3D.new()
	frei.exclude = ohne
	frei.collision_mask = MASKE
	_raum.size = Vector3(1.02, 1.44, 0.80) if rad else Vector3(1.19, 1.44, 1.37)
	frei.shape = _raum
	var mitte := a.to_global(Vector3(-a.halbe_huelle.x-0.54, 0, -_achse(a)+(0.30 if rad else 0.04)))
	mitte.y = _ausstieg.y + 1.07
	frei.transform = Transform3D(Basis(Vector3.UP, a.global_rotation.y), mitte)
	return raum.intersect_shape(frei, 1).is_empty()


func beginne(p: Polizist, a: Auto) -> bool:
	if is_instance_valid(beamter) or a.gesperrt or not a.fahrer is Spieler or a.fahrer.ist_ausgeschaltet() \
			or not _erreichbar(p, a):
		return false
	var rad := Wagenmesh.ist_einspurig(a.modell)
	var breite := Wagenmesh.masse(a.modell).y
	var x := _achse(a)
	if not rad:
		if not is_instance_valid(a._karosserie) or a._karosserie.mesh == null:
			return false
		_original = a._karosserie.mesh
		fluegel = Auto.Technik.tuer(a._karosserie, Vector3(x+0.59, 0, -breite*0.49), -1.0)
		_offen = a._karosserie.mesh
	beamter = p
	_fahrer = a.fahrer as Spieler
	_wagen = a
	_start = a.global_position
	_sitz = Vector3(0.0 if rad else -breite*0.22, -a._radius+(0.27 if rad else 0.14), -x)
	if not rad and _fahrer._figur != null and _fahrer._figur.kann_bank_nutzen():
		_sitz.y = -a._radius+0.02
		_zeigen()
		_fahrer.global_position = a.to_global(_sitz)
		_fahrer._koerper.global_rotation.y = a.global_rotation.y
		# Sofort im Sitz beginnen, damit keine stehende Zwischenpose durch das Dach ragt.
		_fahrer._figur.spiele("Sitzen")
		_fahrer._figur._anim.play("Sitting_Idle", 0.0)
		_fahrer._figur._anim.advance(0.0)
		_fuesse_an_pedale()
	a.karosserie_wird_verformt.connect(abbrechen)
	zeit = 0.0
	return true


## Liefert nur im letzten Takt des abgeschlossenen Herausführens true.
func weiter(dt: float, fokus: Node3D) -> bool:
	if _fahrer == null and _wagen == null:
		return false
	if not is_instance_valid(_wagen) or fokus != _wagen or not is_instance_valid(_fahrer) \
			or _wagen.fahrer != _fahrer or _fahrer.ist_ausgeschaltet() or _wagen.global_position.distance_squared_to(_start) > 0.36 \
			or (_offen != null and (not is_instance_valid(fluegel) or _wagen._karosserie.mesh != _offen)) \
			or not _erreichbar(beamter, _wagen):
		abbrechen()
		return false
	var vorher := zeit
	zeit += dt
	if is_instance_valid(_pedale):
		_pedale.influence = 1.0-smoothstep(GRIFF+0.07, GRIFF+0.49, zeit)
		_pedale.active = _pedale.influence > 0.0
	if is_instance_valid(fluegel):
		fluegel.rotation.y = -1.12*(smoothstep(0.10, 0.58, zeit)-smoothstep(1.46, 1.86, zeit))
		if _gezeigt and not fuehrt_heraus():
			_fahrer.global_position = _wagen.to_global(_sitz)
	if vorher < GRIFF and fuehrt_heraus():
		_wagen.gesperrt = true
		_zeigen()
		if _fahrer._figur != null:
			_fahrer._figur.spiele("Sitting_Exit", 1.65)
		ausstieg_begonnen.emit()
	if fuehrt_heraus():
		var schritt := smoothstep(GRIFF, 1.37, zeit)
		_fahrer.global_position = _wagen.to_global(_sitz).lerp(_ausstieg, schritt)
		_fahrer._koerper.global_rotation.y = _wagen.global_rotation.y + PI*0.5*smoothstep(GRIFF, 1.12, zeit)
		if vorher < 1.38 and zeit >= 1.38 and _fahrer._figur != null:
			_fahrer._figur.spiele("Idle")
	if zeit < DAUER:
		return false
	beamter.kontakte += 1
	abbrechen()
	return true


func abbrechen() -> void:
	if is_instance_valid(_pedale):
		_pedale.active = false
		_pedale.queue_free()
	_pedale = null
	if is_instance_valid(beamter) and beamter._greifarm != null:
		beamter._greifarm.active = false
	if is_instance_valid(fluegel):
		fluegel.hide()
		fluegel.queue_free()
	if is_instance_valid(_wagen):
		if _wagen.karosserie_wird_verformt.is_connected(abbrechen):
			_wagen.karosserie_wird_verformt.disconnect(abbrechen)
		if _offen != null and is_instance_valid(_wagen._karosserie) and _wagen._karosserie.mesh == _offen:
			_wagen._karosserie.mesh = _original
		if fuehrt_heraus():
			_wagen.gesperrt = false
	if _gezeigt and is_instance_valid(_fahrer):
		_fahrer.waffe.visible = _waffe_sichtbar
		if not _fahrer._aktiv:
			_fahrer.hide()
	_gezeigt = false
	zeit = 0.0
	beamter = null
	fluegel = null
	_original = null
	_offen = null
	_wagen = null
	_fahrer = null
