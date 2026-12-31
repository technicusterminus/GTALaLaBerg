extends SkeletonModifier3D
## Im MPFB-Skelett ist +X die linke Seite, +Y zeigt zum Kopf und +Z zur Nase.
## Bei Bauchlage bedeutet +Y also vorwärts und +Z zum Flussbett.
## Der Spieler kippt das Modell um das Becken, der Aufsatz bewegt nur Gelenke.

const Schwimmspur := preload("res://scripts/schwimmspur.gd")
const BRUST_TAKT := 0.72
const KRAUL_TAKT := 0.88
const TRETEN_TAKT := 0.55

# Geschlossene Kurven der Ober- und Unterarme. Die Stützpunkte sind Richtungen
# im Skelett, keine Positionen. Deshalb bleiben Arme jeder Körpergröße gleich lang.
# Brust: Strecken, Wasser fassen, Hände unter der Brust sammeln, vorschieben.
const BRUST_OBEN := [
	Vector3(-0.15,1,0.10), Vector3(0.36,0.94,0.10), Vector3(0.87,0.39,0.24),
	Vector3(0.87,-0.23,0.41), Vector3(0.44,-0.50,0.74), Vector3(0.06,0.18,0.95),
	Vector3(-0.12,0.90,0.43), Vector3(-0.18,1,0.11), Vector3(-0.19,1,0.09), Vector3(-0.18,1,0.09)]
const BRUST_UNTEN := [
	Vector3(-0.19,1,0.17), Vector3(0.35,0.92,0.20), Vector3(0.26,0.53,0.80),
	Vector3(-0.60,0.27,0.75), Vector3(-0.80,0.55,0.14), Vector3(-0.48,0.87,-0.09),
	Vector3(-0.27,1,0.02), Vector3(-0.19,1,0.16), Vector3(-0.18,1,0.16), Vector3(-0.18,1,0.16)]
# Kraul: Ellbogen stehen lassen, Hand unter dem Körper durchziehen, zur
# Hüfte drücken und im Rückholbogen mit locker abgewinkeltem Unterarm vor.
const KRAUL_OBEN := [
	Vector3(0.01,1,0.05), Vector3(0.10,1,0.12), Vector3(0.40,0.87,0.28),
	Vector3(0.64,0.45,0.54), Vector3(0.54,-0.26,0.77), Vector3(0.29,-0.78,0.55),
	Vector3(0.15,-1,0.12), Vector3(0.43,-0.83,-0.38), Vector3(0.68,-0.32,-0.65),
	Vector3(0.73,0.46,-0.49), Vector3(0.48,0.85,-0.18), Vector3(0.12,1,0.02)]
const KRAUL_UNTEN := [
	Vector3(-0.12,1,0.15), Vector3(-0.09,0.95,0.31), Vector3(-0.14,0.49,0.86),
	Vector3(-0.44,0.01,0.87), Vector3(-0.63,-0.41,0.63), Vector3(-0.42,-0.89,0.17),
	Vector3(-0.09,-1,-0.05), Vector3(0.42,-0.81,0.35), Vector3(0.80,-0.10,0.50),
	Vector3(0.26,0.83,0.48), Vector3(-0.26,0.90,0.32), Vector3(-0.24,0.93,0.24)]

var phase := 0.0
var bewegt := false
var kraul := false
var mischung := 0.0
var neigung := 0.0
var _lage := 0.0
var _spur: Schwimmspur
var _stil := 0.0
var _treten := 0.0
var _runde := 0
var _heben := 0.0
var _atmen := 0.0
var _rolle := 0.0
var _becken := Vector3.ZERO
var _rumpf := 0.0
var _id := {}
var _ruhe: Array[Transform3D] = []
var _finger := PackedInt32Array()
var _fingerhaltung: Array[Quaternion] = []


func einrichten(sk: Skeleton3D, figur: Node3D) -> void:
	for i in sk.get_bone_count():
		var name := String(sk.get_bone_name(i))
		_id[name] = i
		_ruhe.append(sk.get_bone_global_rest(i))
		if name.get_slice("_",0) in ["index","middle","ring","pinky","thumb"]:
			_finger.append(i)
			_fingerhaltung.append(sk.get_bone_rest(i).basis.get_rotation_quaternion())
	for teil in ["pelvis","head","spine_01","spine_02","spine_03","neck_01"]:
		if not _id.has(teil):
			return
	for seite in ["_l","_r"]:
		for teil in ["clavicle","upperarm","lowerarm","hand","middle_01","thigh","calf","foot","ball"]:
			if not _id.has(teil + seite):
				return
	var zentrum := sk.to_global(_ruhe[_id["pelvis"]].origin)
	_becken = figur.to_local(zentrum)
	_rumpf = figur.to_local(sk.to_global(_ruhe[_id["head"]].origin)).y - _becken.y


func wasserlinie(dt: float, koerper: Node3D, wasser, pegel: float) -> void:
	if _rumpf <= 0.0:
		return
	if _spur == null:
		_spur = Schwimmspur.new()
		koerper.add_child(_spur)
	_spur.folge(dt,wasser,pegel,phase,smoothstep(0.0,1.0,_lage),mischung,clampf(_rumpf/0.65,0.67,1.15))


func _exit_tree() -> void:
	if is_instance_valid(_spur) and not _spur.is_queued_for_deletion():
		_spur.queue_free()


func aufrichten(anteil: float) -> void:
	influence = minf(influence,1.0-anteil)
	if is_instance_valid(_spur):
		_spur.hide()


func zuruecksetzen() -> void:
	aufrichten(1.0)
	active = false
	_lage = 0.0
	phase = 0.0
	_stil = 0.0
	_treten = 0.0
	_runde = 0


## Nur einmal pro Physiktakt, auch wenn mehrere Kameras die Pose abfragen.
func fortschritt(dt: float, figur: Node3D, tiefe: float) -> void:
	if _rumpf <= 0.0:
		return
	active = true
	influence = move_toward(influence,1.0,dt*4.5)
	_lage = move_toward(_lage,1.0 if bewegt else 0.0,dt*2.35)
	_stil = move_toward(_stil,1.0 if kraul else 0.0,dt*2.7)
	mischung = smoothstep(0.0,1.0,_stil)
	var fahrt := smoothstep(0.0,1.0,_lage)
	_treten = fposmod(_treten + dt*TAU*TRETEN_TAKT,TAU)
	phase += dt * lerpf(BRUST_TAKT,KRAUL_TAKT,mischung) * fahrt
	if phase >= 1.0:
		phase -= 1.0
		_runde = (_runde+1)%3
	# Beim Kraulen einmal alle drei Armzüge abwechselnd links und rechts atmen.
	var links := _puls(phase,0.47,0.67,0.88) if _runde == 0 else 0.0
	var rechts := _puls(phase,0.01,0.17,0.39) if _runde == 2 else 0.0
	_atmen = fahrt * mischung * (links-rechts)
	_heben = fahrt * (1.0-mischung) * _puls(phase,0.09,0.35,0.62)
	_rolle = -0.56 * sin(phase*TAU) * fahrt * mischung
	neigung = lerpf(-0.16,lerpf(-1.44,-1.425,mischung),fahrt) + 0.14*_heben
	# Beim Aufrichten sinkt das Becken gerade so weit, dass die Schultern im
	# Wasser bleiben. Die tatsächliche Rumpflänge berücksichtigt auch Kinder.
	var kopf := lerpf(0.16 + sin(_treten*2.0)*0.018,0.018,fahrt)
	kopf += 0.032 * _heben + 0.036 * absf(_atmen)
	var hub := tiefe + kopf - _rumpf*cos(neigung)
	figur.rotation = Vector3(neigung*influence,0,0)
	figur.position = (Vector3.UP*hub - figur.basis*_becken) * influence


static func _puls(t: float, anfang: float, spitze: float, ende: float) -> float:
	return smoothstep(anfang,spitze,t) * (1.0-smoothstep(spitze,ende,t))


static func _kurve(werte: Array, t: float) -> Vector3:
	var x := t * werte.size()
	var n := werte.size()
	var i := int(x)%n
	var von: Vector3 = werte[i]
	return von.cubic_interpolate(werte[(i+1)%n],werte[i-1],werte[(i+2)%n],x-floorf(x))


# Bei entgegengesetzten Zugrichtungen die Hände während des Wechsels
# in einem Bogen nach außen führen. So wird die Richtung nie sprunghaft.
func _wechsel(brust: Vector3, schnell: Vector3) -> Vector3:
	var seite := smoothstep(0.08,0.75,-brust.dot(schnell))
	var bogen := 4.0*mischung*(1.0-mischung)*seite
	return brust.lerp(schnell,mischung) + Vector3(0.41,0.0,0.36)*bogen


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _rumpf <= 0.0:
		return
	var fahrt := smoothstep(0.0,1.0,_lage)
	var kopf := lerpf(-0.17,-0.08,fahrt) - 0.91*_heben - 0.19*absf(_atmen)
	var bogen := -0.20*_heben - 0.06*absf(_atmen)
	# Die Wirbelsäule hat drei Äste. Die Drehung an der Ruhelage ansetzen,
	# damit weder das erste Schlüsselbein noch der Standclip den Rumpf kippt.
	var becken: int = _id["pelvis"]
	sk.set_bone_pose_position(becken,sk.get_bone_rest(becken).origin)
	_drehe(sk,"pelvis",Basis(Vector3.UP,_rolle*0.36))
	_drehe(sk,"spine_01",Basis(Vector3.UP,_rolle*0.51)*Basis(Vector3.RIGHT,bogen*0.25))
	_drehe(sk,"spine_02",Basis(Vector3.UP,_rolle*0.73)*Basis(Vector3.RIGHT,bogen*0.60))
	var brust := Basis(Vector3.UP,_rolle)*Basis(Vector3.RIGHT,bogen)
	_drehe(sk,"spine_03",brust)
	_drehe(sk,"neck_01",Basis(Vector3.UP,_rolle+0.45*_atmen)*Basis(Vector3.RIGHT,kopf*0.65))
	_drehe(sk,"head",Basis(Vector3.UP,_rolle*(0.14+0.86*absf(_atmen))+0.99*_atmen)*Basis(Vector3.RIGHT,kopf))
	for i in _finger.size():
		sk.set_bone_pose_rotation(_finger[i],_fingerhaltung[i])
	var anziehen := _puls(phase,0.24,0.49,0.70)
	var schlag := _puls(phase,0.47,0.62,0.81)
	for s: float in [1.0,-1.0]:
		var seite := "_l" if s > 0 else "_r"
		var w := fposmod(phase + (0.5 if s < 0 else 0.0),1.0)
		var t := _treten + (PI if s < 0 else 0.0)
		var oben := _wechsel(_kurve(BRUST_OBEN,phase),_kurve(KRAUL_OBEN,w))
		var unten := _wechsel(_kurve(BRUST_UNTEN,phase),_kurve(KRAUL_UNTEN,w))
		oben = Vector3(0.85,-0.48,0.33+0.31*sin(t)).lerp(oben,fahrt)
		unten = Vector3(0.40+0.40*cos(t),-0.09,0.85).lerp(unten,fahrt)
		oben.x *= s
		unten.x *= s
		var schulter := brust * Basis(Vector3.BACK,s*0.25*maxf(oben.y,0.0))
		_drehe(sk,"clavicle"+seite,schulter)
		# Beim Sammeln zeigen die Finger schon nach vorn, damit sich die
		# Hände unter dem Kinn berühren und nicht durcheinander schieben.
		var sammeln := _puls(phase,0.25,0.42,0.62) * fahrt * (1.0-mischung)
		var hand := (unten + Vector3(0,-0.08,0.10)).lerp(Vector3(0,1.0,0.08),sammeln)
		_kette(sk,seite,"upperarm","lowerarm","hand","middle_01",oben,unten,hand)
		var tritt := w*TAU*3.0
		var bein := Vector3(0.04+0.31*anziehen+0.36*schlag,-1.0+0.52*anziehen,0.60*anziehen)
		var wade := Vector3(0.04+0.54*anziehen+0.34*schlag,-1.0+1.50*anziehen,-0.59*anziehen)
		var fuss := Vector3(0.75*anziehen,-1.0+0.44*anziehen,0.09+0.41*anziehen)
		bein = bein.lerp(Vector3(0.03,-1,0.16*sin(tritt)),mischung)
		wade = wade.lerp(Vector3(0.03,-1,0.19*sin(tritt-0.84)-0.04),mischung)
		fuss = fuss.lerp(Vector3(0,-1,0.17*sin(tritt-1.10)),mischung)
		bein = Vector3(0.29,-0.85,0.52+0.37*sin(t)).lerp(bein,fahrt)
		wade = Vector3(0.10,-0.94,-0.27+0.47*sin(t-1.2)).lerp(wade,fahrt)
		fuss = Vector3(0.24,-0.64,0.55).lerp(fuss,fahrt)
		bein.x *= s
		wade.x *= s
		fuss.x *= s
		_kette(sk,seite,"thigh","calf","foot","ball",bein,wade,fuss)


## Gelenke von der Ruhelage aus drehen. Kein Versetzen oder Strecken einzelner
## Glieder. Das Handgelenk folgt dem Mittelfinger, der Fuß dem Fußballen.
func _kette(sk: Skeleton3D, seite: String, a: String, b: String, c: String, ende: String,
		oben: Vector3, unten: Vector3, spitze: Vector3) -> void:
	var dreh := _richte(sk,a+seite,b+seite,oben,Basis.IDENTITY)
	dreh = _richte(sk,b+seite,c+seite,unten,dreh)
	_richte(sk,c+seite,ende+seite,spitze,dreh)


func _richte(sk: Skeleton3D, name: String, ende: String, ziel: Vector3, vor: Basis) -> Basis:
	var alt := _ruhe[_id[ende]].origin - _ruhe[_id[name]].origin
	var dreh := Basis(Quaternion((vor*alt).normalized(),ziel.normalized())) * vor
	_drehe(sk,name,dreh)
	return dreh


func _drehe(sk: Skeleton3D, name: String, dreh: Basis) -> void:
	var i: int = _id[name]
	var eltern := sk.get_bone_parent(i)
	var vorher := sk.get_bone_global_pose(eltern).basis.orthonormalized()
	sk.set_bone_pose_rotation(i,(vorher.transposed()*dreh*_ruhe[i].basis).get_rotation_quaternion())
