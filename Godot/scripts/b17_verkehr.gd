extends RefCounted
## Fahrweise auf einem Rundkurs der B 17: Tempo nach Straße und Kurve, vorausschauender Abstand,
## Vorfahrt der Bundesstraße an der LL 18 und am Zubringer. Zwei Kurse teilen sich den Süden: einer kommt
## aus der Stadt, einer vom Autobahnkreisel durch die Unterführung. Ist die Figur an der Bundesstraße, fahren Wagen
## von weit hinten wieder in Sichtweite ein, damit in beiden Richtungen Verkehr ist.
const B17 := preload("res://scripts/b17.gd")
const VERZUG := 2.4
const EINFAHRT := Vector2(520.0,900.0)   ## so weit vor oder hinter der Figur
var route := PackedVector3Array()
var meter := PackedFloat32Array()
var lang := 0.0
var _v := PackedFloat32Array()
var _sued := 0
var _west := 0
var _zubringer := 0
var _einfahrt := 0
var _ring := []                  ## Mitte und Halbmesser des Autobahnkreisels
var _queren := []                ## ebenerdige Kreuzungen mit Stadtstraßen: [x, z, Stelle hin, Stelle zurück]
var _quer := {}                  ## querender Wagen -> [eigenes Tempo, Solltempo]
var marke := "b17"
var andere := []                 ## Regelungen der anderen Kurse
var _reihe := []                 ## [Lage auf dem Kurs, Wagen]
var _verkehr: Verkehr
var _uhr := 0.0
var _zug_uhr := 0.0
var _eigenes := {}               ## Wagen -> [Tempo vor dem Rundkurs, Fahrweise]
var _soll := {}
var umgesetzt := 0


func beginne(v: Verkehr, d: Dictionary, kennung: String) -> void:
	_verkehr = v
	marke = kennung
	_zubringer = int(d.zubringer)
	_einfahrt = int(d.get("einfahrt",0))
	_ring = d.get("ring",[])
	_queren = d.get("queren",[])
	for a in v.autos:
		if a.has_meta(marke):
			route = a.weg.route
			break
	for i in route.size():
		meter.append(lang)
		lang += route[i].distance_to(route[(i+1)%route.size()])
	_v = PackedFloat32Array(d.v)
	_sued = int(d.vorfahrt[0])
	_west = int(d.vorfahrt[1])


func ist_hier(a: Verkehrsauto) -> bool:
	return is_instance_valid(a) and a.weg.rund and a.weg.route.size()==route.size() and a.weg.route[0]==route[0]


func ort(a: Verkehrsauto) -> float:
	var i := a.weg.index
	return fposmod(meter[i]-a.weg.ort.distance_to(route[i]),lang)


func _voraus(von: float, bis: float) -> float:
	return fposmod(bis-von,lang)


func regle(dt: float, kamera: Camera3D) -> void:
	_uhr -= dt
	if _uhr<=0.0:
		_uhr = 0.2
		_plane()
	for a: Verkehrsauto in _soll:
		if is_instance_valid(a):
			a.tempo_ms = move_toward(a.tempo_ms,_soll[a],(1.9 if _soll[a]>a.tempo_ms else 5.0)*dt)
	for a in _quer.keys():
		if not is_instance_valid(a):
			_quer.erase(a)
			continue
		var t: Array = _quer[a]
		a.tempo_ms = move_toward(a.tempo_ms,t[1],(1.9 if t[1]>a.tempo_ms else 5.0)*dt)
		if t[1]==t[0] and a.tempo_ms==t[0]:
			_quer.erase(a)
	_zug_uhr -= dt
	if _zug_uhr<=0.0:
		_zug_uhr = 0.5
		_ziehe_nach(kamera)


func _plane() -> void:
	_soll.clear()
	var reihe := []
	for a in _verkehr.autos:
		if ist_hier(a) and not a.geparkt:
			if not _eigenes.has(a):
				var schwer: bool = a.modell in ["lkw","bus","stadtbus"]
				_eigenes[a] = [a.tempo_ms,randf_range(0.80,0.86) if schwer else randf_range(0.92,1.04)]
			reihe.append([ort(a),a])
		elif is_instance_valid(a) and _eigenes.has(a):
			a.tempo_ms = _eigenes[a][0]
			_eigenes.erase(a)
	for a in _eigenes.keys():
		if not is_instance_valid(a):
			_eigenes.erase(a)
	reihe.sort_custom(func(x,y): return x[0]<y[0])
	var figur := Verkehrsauto.fokus
	var f := Vector3.ZERO
	var fv := Vector3.ZERO
	if is_instance_valid(figur):
		f = figur.global_position
		if figur.has_method("geschwindigkeit_ms"):
			fv = figur.geschwindigkeit_ms()
		elif figur is RigidBody3D:
			fv = figur.linear_velocity
	_reihe = reihe
	# Haltelinien: die LL 18 für beide, der Zubringer nur für den Kurs aus der Stadt.
	var linien := []
	if not _kreuzung_frei(route[_west],f,fv,false):
		linien.append(meter[_west]-10.5)
	if marke=="b17" and not _kreuzung_frei(route[_zubringer],f,fv,true):
		linien.append(meter[_zubringer]-9.5)
	if _ring.size()==3 and not _ring_frei(f,fv):
		linien.append(meter[_einfahrt]-17.0)
	_querverkehr(f,fv)
	var sperre := _sperre()
	for i in reihe.size():
		var a: Verkehrsauto = reihe[i][1]
		var s: float = reihe[i][0]
		var soll: float = _v[a.weg.index]*_eigenes[a][1]
		if reihe.size()>1:
			var vorn: Array = reihe[(i+1)%reihe.size()]
			var luecke: float = _voraus(s,vorn[0])-7.0-a.mehrlaenge-vorn[1].mehrlaenge
			soll = minf(soll,_folge(luecke,vorn[1].geschwindigkeit_ms().length()))
		# Die Figur oder ihr Wagen auf der eigenen Spur.
		var diff := f-a.position_jetzt()
		if diff.length_squared()<130.0*130.0 and absf(diff.y)<4.0:
			var vor := a.vorwaerts()
			var quer := absf(diff.dot(Vector3(-vor.z,0,vor.x)))
			var weit := diff.dot(vor)
			if weit>0.0 and quer<2.2+weit*0.012:
				soll = minf(soll,_folge(weit-7.0,maxf(fv.dot(vor),0.0)))
		if a._gasse>0.0:
			soll = minf(soll,18.5)
		if sperre.is_finite():
			var hin := sperre-a.position_jetzt()
			var bis := hin.dot(a.vorwaerts())
			if bis>0.0 and bis<140.0 and hin.length()<bis+8.0:
				soll = minf(soll,_folge(bis-8.0,0.0))
		soll = minf(soll,_hinter_fremden(a))
		for halt: float in linien:
			var linie := _voraus(s,halt)
			if linie<70.0:
				soll = minf(soll,sqrt(2.0*VERZUG*maxf(linie-0.6,0.0)))
		_soll[a] = maxf(soll,0.0)


## Wagen der Stadt queren die Bundesstraße erst, wenn aus beiden Richtungen acht Sekunden lang niemand kommt.
func _querverkehr(f: Vector3, fv: Vector3) -> void:
	for a in _quer:
		if is_instance_valid(a):
			_quer[a][1] = _quer[a][0]
	for q: Array in _queren:
		var ort_ := Vector2(q[0],q[1])
		var frei := _quer_frei(q,f,fv)
		for a in _verkehr.autos:
			if not is_instance_valid(a) or a.geparkt or a.polizei or a.has_meta("b17") or a.has_meta("b17nord"):
				continue
			var p: Vector3 = a.position_jetzt()
			var hin := ort_-Vector2(p.x,p.z)
			if hin.length_squared()>60.0*60.0:
				continue
			var vor: Vector3 = a.vorwaerts()
			var weit := hin.dot(Vector2(vor.x,vor.z))
			# Wer die Haltelinie schon überfahren hat, räumt die Kreuzung.
			var linie: float = weit-10.6-a.mehrlaenge
			if frei or linie<-0.8 or hin.length()>weit+6.0:
				continue
			if not _quer.has(a):
				_quer[a] = [a.tempo_ms,a.tempo_ms]
			_quer[a][1] = minf(_quer[a][0],sqrt(2.0*VERZUG*maxf(linie-0.4,0.0)))


func _quer_frei(q: Array, f: Vector3, fv: Vector3) -> bool:
	for e: Array in _reihe:
		if not is_instance_valid(e[1]):
			continue
		for stelle: int in [int(q[2]),int(q[3])]:
			if _voraus(e[0]-8.0,meter[stelle])<8.0+maxf(40.0,e[1].geschwindigkeit_ms().length()*8.0):
				return false
	var diff := Vector3(q[0],f.y,q[1])-f
	var weit := diff.length()
	return not (weit<200.0 and weit>9.0 and fv.dot(diff/weit)*8.0>weit)


## Am Autobahnkreisel hat der Ring Vorfahrt. Der Winkel nimmt in Fahrtrichtung ab, Wagen des eigenen Kurses
## fahren vor der Einfahrt ab und zählen nicht.
func _ring_frei(f: Vector3, fv: Vector3) -> bool:
	if _kommt_im_ring(f,fv):
		return false
	for a in _verkehr.autos:
		if is_instance_valid(a) and not a.geparkt and not a.has_meta(marke) and _kommt_im_ring(a.position_jetzt(),a.geschwindigkeit_ms()):
			return false
	return true


func _kommt_im_ring(p: Vector3, tempo: Vector3) -> bool:
	var mitte := Vector2(_ring[0],_ring[1])
	var hin := Vector2(p.x,p.z)-mitte
	if absf(hin.length()-float(_ring[2]))>8.0 or absf(p.y-route[_einfahrt].y)>5.0:
		return false
	var bogen := fposmod(hin.angle()-(Vector2(route[_einfahrt].x,route[_einfahrt].z)-mitte).angle(),TAU)*float(_ring[2])
	return bogen<15.0+Vector2(tempo.x,tempo.z).length()*4.5


func _folge(luecke: float, tempo: float) -> float:
	# Eine Sekunde Abstand, davor sanft auf das Tempo des Vorderen hinunter.
	return sqrt(tempo*tempo+2.0*VERZUG*maxf(luecke-4.0-tempo*0.9,0.0)) if luecke>4.0 else minf(tempo*0.7,maxf(luecke-1.0,0.0))


func _sperre() -> Vector3:
	var p := _verkehr.get_tree().get_first_node_in_group("polizei")
	return p.sperr_ort if p!=null and p.sperre_steht else Vector3.INF


## Abstand zum Wagen eines anderen Kurses auf derselben Spur.
func _hinter_fremden(a: Verkehrsauto) -> float:
	var hier := a.position_jetzt()
	var vor := a.vorwaerts()
	var soll := INF
	for o in andere:
		for e: Array in o._reihe:
			if not is_instance_valid(e[1]):
				continue
			var hin: Vector3 = e[1].position_jetzt()-hier
			if hin.length_squared()>130.0*130.0 or absf(hin.y)>3.2+hin.length()*0.05:
				continue
			var weit := hin.dot(vor)
			if weit>0.0 and absf(hin.dot(Vector3(-vor.z,0,vor.x)))<2.2+weit*0.012 and e[1].vorwaerts().dot(vor)>0.3:
				soll = minf(soll,_folge(weit-7.0-a.mehrlaenge-e[1].mehrlaenge,e[1].geschwindigkeit_ms().length()))
	return soll


## Wer einbiegt, wartet, solange auf der Bundesstraße jemand in den nächsten sechs Sekunden kommt.
func _kreuzung_frei(stelle: Vector3, f: Vector3, fv: Vector3, am_zubringer: bool) -> bool:
	for o in ([] if am_zubringer else [self])+andere:
		var dort: float = o.meter[o._zubringer if am_zubringer else o._sued]
		for e: Array in o._reihe:
			if not is_instance_valid(e[1]):
				continue
			var bis: float = o._voraus(e[0]-8.0,dort)
			if bis<8.0+maxf(40.0,e[1].geschwindigkeit_ms().length()*6.5):
				return false
	var diff := stelle-f
	diff.y = 0.0
	var weit := diff.length()
	return not (weit<150.0 and weit>9.0 and fv.dot(diff/weit)*6.5>weit)


func naechster(p: Vector3, von: int, bis: int) -> int:
	var bester := von
	var nah := INF
	for i in range(von,bis,3):
		var d := Vector2(route[i].x-p.x,route[i].z-p.z).length_squared()
		if d<nah:
			nah = d
			bester = i
	return bester


func _ziehe_nach(kamera: Camera3D) -> void:
	if kamera==null:
		return
	var p := kamera.global_position
	# Im gemeinsamen Süden sorgt der Kurs aus der Stadt für Verkehr.
	if p.z<2350.0 if marke=="b17" else p.z>3000.0:
		return
	var hin := naechster(p,0,_west)
	if Vector2(route[hin].x-p.x,route[hin].z-p.z).length()>260.0:
		return
	var zurueck := naechster(p,_west,route.size())
	# Je Richtung vier Wagen im Umkreis. Fehlt einer, kommt der fernste vom Rand der Sicht.
	var zahl := [0,0]
	var fern: Verkehrsauto = null
	var weit := 1150.0
	for a in _verkehr.autos:
		if not ist_hier(a) or a.ist_ausgeschaltet():
			continue
		var d := a.position_jetzt().distance_to(p)
		if d<1000.0:
			zahl[0 if a.weg.index<_west else 1] += 1
		elif d>weit and a.has_meta(marke):
			weit = d
			fern = a
	if fern==null:
		return
	var r := 0 if zahl[0]<=zahl[1] else 1
	if zahl[r]>=5:
		return
	# Entgegenkommende von vorn, Mitfahrende von hinten: beide fahren auf die Figur zu.
	var ziel := hin if r==0 else zurueck
	var s := fposmod(meter[ziel]-randf_range(EINFAHRT.x,EINFAHRT.y),lang)
	var i := clampi(meter.bsearch(s),1,route.size()-1)
	var stelle := route[i-1]
	if (marke=="b17" and stelle.z<2330.0) or stelle.distance_to(p)<EINFAHRT.x*0.85:
		return
	if _sperre().distance_to(stelle)<150.0:
		return
	for a in _verkehr.autos:
		if is_instance_valid(a) and a.position_jetzt().distance_squared_to(stelle)<55.0*55.0:
			return
	var blick := (route[i]-stelle).slide(Vector3.UP).normalized()
	fern.setze_lage(stelle+Vector3(-blick.z,0,blick.x)*fern.spurversatz[i],blick)
	fern.weg.ort = stelle
	fern.weg.index = i
	fern.weg.richtung = 1
	fern.weg.blick = blick
	fern._seitversatz = fern.spurversatz[i]
	fern._kurve_index = -1
	fern._ueberholt = null
	fern._blockiert = 0.0
	fern._fern_schritte = 1
	fern._fern_zeit = 0.0
	fern.tempo_ms = _v[i]*0.95
	fern.reset_physics_interpolation()
	umgesetzt += 1
