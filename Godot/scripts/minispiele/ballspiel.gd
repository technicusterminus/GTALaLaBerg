extends RefCounted
## Lokale Platzkoordinaten, in Metern. X quer, Z längs. Jede Mannschaft
## greift auf einen eigenen Korb an. Das Spiel benötigt keinen Szenenbaum.
signal ton(name: String, ort: Vector3)
signal korb(team: int, wert: int)

const TAKT := 1.0 / 120.0
const SCHWERKRAFT := 9.81
const OPTIMUM := 0.68
const RADIUS := 0.12
const RING := 0.225
const DRAHT := 0.009
const BRETT := 8.975
const FELD := Vector3(5, 0, 9.5)
const ZIELE := [Vector3(0,3.05,-8.60), Vector3(0,3.05,8.60)]
const ZIELPUNKTE := 11
const DISTANZBOGEN := 4.43  # Markierung des kompakten Klinikplatzes in platz.gd


class Akteur:
	var ort := Vector3.ZERO
	var tempo := Vector3.ZERO
	var blick := Vector3.FORWARD
	var team := 0
	var mensch := false
	var aktion := "stehen"
	var zeit := 0.0
	var dauer := 0.0
	var wurfzeit := 0.0
	var dribbel := 0.0
	var absicht := Vector3.ZERO
	var ziel := Vector3.ZERO
	var phase := 0.0
	var hand := 1.0
	var sperre := 0.0
	var impuls := Vector3.ZERO
	var auftrag := ""
	var reaktion := 0.0
	var loslassen := 0.0
	var schritt := 0.0

	func pose(name: String, laenge: float) -> void:
		if name != aktion or laenge > 0.0:
			zeit = 0.0
		aktion = name
		dauer = laenge


var feld: Array[Akteur] = []
var ball := Vector3.ZERO
var besitz := -1
var punkte: Array[int] = [0,0]
var spielzeit := 0.0
var sieger := -1
var stufe := 1
var streuung := 0.0
var _rest := 0.0
var _zufall := RandomNumberGenerator.new()
var _flug := Vector3.ZERO
var _zuvor := -1
var _angriff := 0
var _wert := 1
var _frei := 0.0
var _einwurf := -1
var _pause := 0.0
var _wurf := false
var _annahme_bis := 0.0
var _passziel := -1
var _passpause := 0.0


## Ein abgelenkter Ball gehört noch niemandem. Die Kamera wechselt
## erst bei gesichertem Ballbesitz oder zugesprochenem Einwurf die Seite.
func angriff() -> int:
	return _angriff


func zielkorb(team: int) -> Vector3:
	return ZIELE[team]


func neu(menschen: Array = [0], teamgroesse := 1, schwierig := 1, startwert := 102) -> bool:
	if teamgroesse not in [1,2] or schwierig < 0 or schwierig > 2:
		return false
	for i in menschen:
		if not i is int or i < 0 or i >= teamgroesse*2 or menschen.count(i) != 1:
			return false
	feld.clear()
	punkte = [0,0]
	sieger = -1
	spielzeit = 0.0
	_rest = 0.0
	_zufall.seed = startwert
	stufe = schwierig
	_pause = 0.0
	_einwurf = -1
	streuung = 0.0
	_passpause = 0.0
	_annahme_bis = 0.0
	for i in teamgroesse*2:
		var s := Akteur.new()
		s.team = i%2
		s.mensch = i in menschen
		s.blick = Vector3.FORWARD if s.team == 0 else Vector3.BACK
		s.ort = -s.blick * 1.9
		if teamgroesse == 2:
			s.ort.x = -1.65 if i < 2 else 1.65
		feld.append(s)
	_nehmen(0)
	return true


func abbrechen() -> void:
	for s in feld:
		s.absicht = Vector3.ZERO
		s.ziel = Vector3.ZERO
		if s.aktion == "laden":
			s.pose("stehen",0)
			s.wurfzeit = 0.0


func lenken(i: int, bewegung: Vector3, ziel: Vector3) -> void:
	if i < 0 or i >= feld.size() or not feld[i].mensch or sieger >= 0:
		return
	feld[i].absicht = _flach(bewegung).limit_length()
	feld[i].ziel = _flach(ziel).normalized()


func aktion(i: int, name: String, an: bool) -> void:
	if i >= 0 and i < feld.size() and feld[i].mensch and sieger < 0:
		_aktion(i,name,an)


func _aktion(i: int, name: String, an: bool) -> void:
	var s := feld[i]
	if _pause > 0 or s.aktion == "irritiert":
		return
	if not an:
		if name == "wurf" and besitz == i and s.aktion == "laden":
			_werfen(i)
		return
	if s.aktion == "laden" or s.dauer > 0.0:
		return
	match name:
		"wurf":
			if besitz == i:
				s.wurfzeit = 0.0
				s.pose("laden",0)
		"pass":
			if besitz == i and feld.size() == 4:
				_passen(i)
		"sprung":
			s.pose("sprung",0.58)
		"block":
			if besitz != i:
				s.pose("block",0.6)
		"steal":
			if besitz != i:
				s.pose("steal",0.38)
		"crossover","dribbling","finte":
			if besitz == i:
				_trick(i,name)


## Die Mannschaften stehen abwechselnd in der Liste, 0 mit 2 und 1 mit 3.
## Auf den Laufweg zielen. Der Ball bleibt auf der Flugbahn frei abfangbar.
func _passen(i: int) -> void:
	var s := feld[i]
	_passziel = i ^ 2
	var partner := feld[_passziel]
	var dist := s.ort.distance_to(partner.ort)
	var zeit := clampf(0.13 + dist*0.058,0.22,0.98)
	var ziel := partner.ort + partner.tempo*zeit + Vector3.UP*1.14
	ziel.x = clampf(ziel.x,-4.7,4.7)
	ziel.z = clampf(ziel.z,-9.2,9.2)
	s.blick = _flach(ziel-s.ort).normalized()
	ball = s.ort + Vector3.UP*1.35 + s.blick*0.36
	_los((ziel-ball)/zeit + Vector3.UP*(SCHWERKRAFT*zeit*0.5),false)
	_passpause = 1.4
	s.pose("pass",0.37)


func _trick(i: int, name: String) -> void:
	var s := feld[i]
	s.pose(name,0.44)
	if name != "finte":
		s.hand *= -1.0
		s.impuls = s.blick.cross(Vector3.UP) * s.hand * (3.4 if name == "crossover" else 1.5)
		ton.emit("schuh",s.ort)
	for v in feld:
		if v.team == s.team or v.mensch or v.dauer > 0 or v.ort.distance_to(s.ort) > 2.45:
			continue
		if _zufall.randf() < [0.92,0.63,0.34][stufe]:
			v.pose("irritiert",0.78 - 0.13 * stufe)
			v.impuls = v.blick * -1.4 if name == "finte" else -s.impuls * 0.65
			v.reaktion = v.dauer


func schritt(delta: float) -> void:
	if delta <= 0 or feld.is_empty() or sieger >= 0:
		return
	_rest += delta
	while _rest + 0.00000001 >= TAKT and sieger < 0:
		_rest -= TAKT
		spielzeit += TAKT
		_passpause = maxf(0.0,_passpause-TAKT)
		for i in feld.size():
			if not feld[i].mensch:
				_ki(i)
			_bewege(i)
		_abstand()
		_ball()


func _bewege(i: int) -> void:
	var s := feld[i]
	s.zeit += TAKT
	s.sperre = maxf(0.0,s.sperre-TAKT)
	if s.dauer > 0.0 and s.zeit >= s.dauer:
		s.impuls = Vector3.ZERO
		s.pose("stehen",0)
	if s.aktion == "laden":
		s.wurfzeit += TAKT
		if not s.mensch and s.wurfzeit >= s.loslassen:
			_aktion(i,"wurf",false)
	elif s.dauer == 0.0:
		s.pose("dribbeln" if besitz == i else ("laufen" if s.tempo.length() > 0.3 else "stehen"),0)
	var faktor := 1.0
	if s.aktion == "irritiert":
		faktor = 0.0
	elif s.aktion in ["laden","wurf","block","steal","finte"]:
		faktor = 0.25
	var wunsch := s.absicht * (4.4 if besitz == i else 5.0) * faktor + s.impuls
	s.tempo = s.tempo.move_toward(wunsch.limit_length(5.2),TAKT * 19.0)
	s.ort += s.tempo * TAKT
	var blick := s.absicht.normalized() if s.ziel.is_zero_approx() else s.ziel
	if not blick.is_zero_approx() and s.aktion != "irritiert":
		s.blick = s.blick.rotated(Vector3.UP,clampf(s.blick.signed_angle_to(blick,Vector3.UP),-TAKT*10,TAKT*10))
	s.ort.y = 0.0
	if s.aktion in ["sprung","block","wurf","rebound"]:
		var t := s.zeit / s.dauer
		s.ort.y = 4.0*t*(1.0-t)*(0.51 if s.aktion == "block" else 0.36)
	s.schritt += s.tempo.length()*TAKT
	if s.schritt >= 1.35 and s.ort.y <= 0.01:
		s.schritt = 0.0
		ton.emit("schuh",s.ort)
	if s.aktion == "steal" and s.zeit >= 0.12 and s.zeit < 0.12 + TAKT and besitz >= 0:
		var gegner := feld[besitz]
		var r := _flach(gegner.ort-s.ort)
		if gegner.team != s.team and r.length() < 1.38 and s.blick.dot(r.normalized()) > 0.2 and gegner.aktion == "dribbeln":
			gegner.sperre = 0.47
			_los(s.blick * 1.2 + Vector3.UP*0.8,false)
			ton.emit("ball",ball)


func _abstand() -> void:
	for i in feld.size():
		var s := feld[i]
		for j in range(i+1,feld.size()):
			var r := _flach(feld[j].ort-s.ort)
			var abstand := r.length()
			if abstand < 0.72:
				var achse := r.normalized() if abstand > 0.0001 else Vector3.RIGHT
				var diff := achse * (0.72-abstand)*0.5
				s.ort -= diff
				feld[j].ort += diff
		s.ort.x = clampf(s.ort.x,-4.73,4.73)
		s.ort.z = clampf(s.ort.z,-9.23,9.23)


func _flach(v: Vector3) -> Vector3:
	return Vector3(v.x,0,v.z)


func _nehmen(i: int) -> void:
	_passziel = -1
	_einwurf = -1
	besitz = i
	_angriff = feld[i].team
	_zuvor = i
	_wurf = false
	_frei = 0.0
	_flug = Vector3.ZERO
	_wert = 1
	var s := feld[i]
	s.phase = 0.5
	s.dribbel = 1.0
	s.wurfzeit = 0.0
	ball = s.ort + Vector3.UP * 1.1 + s.blick * 0.35


func _los(v: Vector3, wurf: bool) -> void:
	_zuvor = besitz
	besitz = -1
	_wurf = wurf
	_frei = 0.0
	_flug = v


func _druck(i: int) -> float:
	var druck := 0.0
	for v in feld:
		if v.team == feld[i].team or v.aktion == "irritiert":
			continue
		var nah := clampf(1.0 - v.ort.distance_to(feld[i].ort)/2.5,0.0,1.0)
		druck = maxf(druck,nah*(1.5 if v.aktion == "block" else 1.0))
	return druck


func _werfen(i: int) -> void:
	var s := feld[i]
	var ziel := zielkorb(s.team)
	var richtung := _flach(ziel-s.ort)
	var abstand := richtung.length()
	_wert = 2 if abstand >= DISTANZBOGEN else 1
	var fehler := minf(1.0,absf(s.wurfzeit-OPTIMUM))
	var daneben := 0.0 if s.ziel.is_zero_approx() else 1.0 - richtung.normalized().dot(s.ziel)
	streuung = 0.012 + abstand*abstand*0.0014 + fehler*1.25 + _druck(i)*0.16 + s.tempo.length()*0.03 + daneben*0.37
	var winkel := _zufall.randf_range(-PI,PI)
	ziel += Vector3(cos(winkel),0,sin(winkel)) * _zufall.randf_range(0.28,1.0) * streuung
	s.blick = richtung.normalized() if abstand > 0.1 else s.blick
	ball = s.ort + Vector3.UP * 2.08 + s.blick * 0.28
	var dauer := 0.82 + abstand * 0.058
	_los((ziel-ball)/dauer + Vector3.UP*(SCHWERKRAFT*dauer*0.5),true)
	s.pose("wurf",0.51)


func _ball() -> void:
	if besitz >= 0:
		var s := feld[besitz]
		if s.aktion in ["laden","finte"]:
			var anteil := minf(1.0,s.wurfzeit/OPTIMUM) if s.aktion == "laden" else sin(PI*s.zeit/s.dauer)
			ball = s.ort + Vector3.UP * (1.25 + 0.81 * anteil) + s.blick*0.34
			return
		s.phase += TAKT * (1.76 + 0.18*s.tempo.length())
		if s.phase >= 1.0:
			s.phase -= 1.0
			ton.emit("ball",ball)
		s.dribbel = 4.0 * s.phase * (1.0 - s.phase)
		var seitlich := s.hand * 0.39
		var vor := 0.29
		if s.aktion in ["dribbling","crossover"]:
			seitlich *= -cos(PI*s.zeit/s.dauer)
			if s.aktion == "dribbling":
				vor -= sin(PI*s.zeit/s.dauer)*0.66
		ball = s.ort + s.blick.cross(Vector3.UP)*seitlich + s.blick*vor + Vector3.UP*(RADIUS + 0.94*s.dribbel)
		return
	_frei += TAKT
	if _pause > 0:
		_pause -= TAKT
		ball.y = maxf(RADIUS,ball.y - 4.1*TAKT)
		if _pause <= 0:
			_einwerfen()
		return
	if _einwurf >= 0 and _frei > _annahme_bis:
		_einwurf = -1
	var alt := ball
	ball += _flug * TAKT + Vector3.DOWN * (0.5*SCHWERKRAFT*TAKT*TAKT)
	_flug.y -= SCHWERKRAFT*TAKT
	for team in 2:
		if _korbkontakt(team,alt):
			return
	if ball.y < RADIUS:
		ball.y = RADIUS
		if _flug.y < -0.75:
			ton.emit("ball",ball)
		_flug.y = -_flug.y*0.64 if _flug.y < -0.4 else 0.0
		_flug.x *= 0.91
		_flug.z *= 0.91
		_wurf = false
	if absf(ball.x) > FELD.x or absf(ball.z) > FELD.z:
		ball.x = clampf(ball.x,-FELD.x,FELD.x)
		ball.z = clampf(ball.z,-FELD.z,FELD.z)
		_wechsel(1-feld[_zuvor].team)
		return
	_fangen()


func _korbkontakt(team: int, alt: Vector3) -> bool:
	var ziel := zielkorb(team)
	var seite := signf(ziel.z)
	var distanz := ball.z * seite - BRETT
	if absf(ball.x) <= 0.9 + RADIUS and ball.y >= 2.9-RADIUS and ball.y <= 3.95+RADIUS and absf(distanz) <= RADIUS:
		var n := -seite if alt.z*seite <= BRETT else seite
		if _flug.z*n < 0:
			ball.z = seite*BRETT + n*RADIUS
			_flug.z *= -0.64
			ton.emit("brett",ball)
	var r := _flach(ball-ziel)
	if r.length() <= RING + RADIUS + 2.0*DRAHT and absf(ball.y-ziel.y) <= RADIUS+DRAHT:
		var kontakt := ziel + r.normalized()*(RING+DRAHT) if r.length_squared() > 0.000001 else ziel + Vector3.RIGHT*(RING+DRAHT)
		var normal := ball-kontakt
		if normal.length() < RADIUS+DRAHT and not normal.is_zero_approx():
			normal = normal.normalized()
			ball = kontakt + normal*(RADIUS+DRAHT)
			if _flug.dot(normal) < 0.0:
				_flug = _flug.bounce(normal)*0.69
				ton.emit("ring",ball)
	# Von unten durch das Netz ist auch beim Zurückfallen kein Treffer.
	if _wurf and alt.y < ziel.y and ball.y >= ziel.y and r.length() <= RING-RADIUS:
		_wurf = false
	if _wurf and alt.y > ziel.y and ball.y <= ziel.y:
		var schnitt := alt.lerp(ball,(alt.y-ziel.y)/(alt.y-ball.y))
		if _flach(schnitt-ziel).length() <= RING-RADIUS+0.001:
			punkte[team] += _wert
			if punkte[team] >= ZIELPUNKTE:
				sieger = team
			_wechsel(1-team)
			ton.emit("netz",ball)
			korb.emit(team,_wert)
			return true
	return false


func _wechsel(team: int) -> void:
	_wurf = false
	_flug = Vector3.ZERO
	_passziel = -1
	_einwurf = team
	_angriff = team
	if feld.size() == 4 and feld[team+2].ort.distance_to(ball) < feld[team].ort.distance_to(ball):
		_einwurf = team+2
	_pause = 0.52


func _einwerfen() -> void:
	var s := feld[_einwurf]
	var dauer := 0.28 + s.ort.distance_to(ball)*0.057
	_annahme_bis = dauer + 0.12
	_flug = (s.ort + Vector3.UP*1.06 - ball)/dauer + Vector3.UP*SCHWERKRAFT*dauer*0.5
	_frei = 0.0


func _fangen() -> void:
	for i in feld.size():
		var s := feld[i]
		if s.sperre > 0.0 or s.aktion == "irritiert":
			continue
		var nahe := _flach(ball-s.ort).length() <= 0.91
		if _einwurf >= 0:
			if i == _einwurf and nahe and ball.y <= 1.9:
				_nehmen(i)
				return
			continue
		if _wurf and s.aktion == "block" and nahe and s.team != feld[_zuvor].team and ball.y < 2.37+s.ort.y:
			_flug = s.blick*3.1 + Vector3.UP*1.2
			_wurf = false
			_zuvor = i
			_frei = 0.0
			ton.emit("ball",ball)
			return
		if (i == _zuvor and _frei < 0.35) or (_wurf and _flug.y >= 0.0):
			continue
		if nahe and ball.y < 1.72+s.ort.y and _frei > 0.06:
			var anspiel := i == _passziel
			_nehmen(i)
			if not anspiel:
				s.pose("rebound",0.29)
			return


func _ki(i: int) -> void:
	var s := feld[i]
	s.reaktion -= TAKT
	if s.reaktion > 0:
		return
	s.reaktion = [0.36,0.23,0.13][stufe]
	if _einwurf >= 0:
		s.absicht = Vector3.ZERO
		s.auftrag = "Einwurf"
	elif besitz == i:
		s.auftrag = "Angriff"
		var weg := _flach(zielkorb(s.team)-s.ort)
		s.ziel = weg.normalized()
		s.absicht = s.ziel if weg.length() > 3.45 else Vector3.ZERO
		if feld.size() == 4 and _passpause <= 0.0 and s.aktion == "dribbeln":
			var partner := i ^ 2
			var vorteil := weg.length() - _flach(zielkorb(s.team)-feld[partner].ort).length()
			if (vorteil > 2.2 or (_druck(i) > 0.35 and _druck(partner) < 0.24)) and _passweg_frei(i,partner):
				_aktion(i,"pass",true)
				return
		if weg.length() < 3.7 and s.aktion != "laden" and s.dauer == 0.0:
			if _druck(i) > 0.30 and _zufall.randf() < 0.26:
				_aktion(i,"finte",true)
			else:
				s.loslassen = OPTIMUM + _zufall.randf_range(-1,1)*[0.24,0.125,0.055][stufe]
				_aktion(i,"wurf",true)
	elif besitz < 0:
		if i == _passziel:
			s.auftrag = "Annahme"
			s.ziel = _flach(ball-s.ort).normalized()
			return
		s.auftrag = "Abfangen" if _passziel >= 0 else "Rebound"
		s.ziel = _flach(ball-s.ort).normalized()
		s.absicht = _flach(ball + _flug*0.15 - s.ort).limit_length()
	elif s.team == feld[besitz].team:
		s.auftrag = "Freilaufen"
		var ort := feld[besitz].ort
		var seite := -1.0 if ort.x > 0.0 else 1.0
		var vorne := signf(zielkorb(s.team).z)
		var empfang := Vector3(seite*2.7,0,vorne*clampf(ort.z*vorne+3.1,-7.0,6.1))
		s.absicht = _flach(empfang-s.ort).limit_length()
		s.ziel = _flach(ort-s.ort).normalized()
	else:
		if feld.size() == 4 and _deckt_partner(i):
			return
		var angreifer := feld[besitz]
		var vor := _flach(zielkorb(angreifer.team)-angreifer.ort).normalized()
		s.auftrag = "Verteidigen"
		s.ziel = _flach(angreifer.ort-s.ort).normalized()
		s.absicht = _flach(angreifer.ort + vor*1.1 - s.ort).limit_length()
		if s.ort.distance_to(angreifer.ort) <= 1.5:
			if angreifer.aktion == "laden" and angreifer.wurfzeit > 0.34 and _zufall.randf() < 0.34+0.21*stufe:
				_aktion(i,"block",true)
			elif _zufall.randf() < 0.10+0.09*stufe:
				_aktion(i,"steal",true)


func _passweg_frei(i: int, partner: int) -> bool:
	var a := feld[i].ort
	var b := feld[partner].ort
	if a.distance_to(b) < 1.5:
		return false
	for v in feld:
		if v.team != feld[i].team:
			var nahe := Geometry3D.get_closest_point_to_segment(v.ort,a,b)
			if v.ort.distance_to(nahe) < 0.88:
				return false
	return true


## Der nähere Verteidiger geht zum Ball. Der zweite deckt die Anspielstation.
func _deckt_partner(i: int) -> bool:
	var s := feld[i]
	var partner := feld[i ^ 2]
	var dribbelnd := feld[besitz]
	var dist := _flach(dribbelnd.ort-s.ort).length_squared()
	var andere := _flach(dribbelnd.ort-partner.ort).length_squared()
	if dist < andere or (is_equal_approx(dist,andere) and i < 2):
		return false
	var frei := feld[besitz ^ 2].ort
	s.auftrag = "Passweg"
	s.absicht = _flach(frei + _flach(dribbelnd.ort-frei).normalized()*0.8 - s.ort).limit_length()
	s.ziel = _flach(dribbelnd.ort-s.ort).normalized()
	return true
