class_name Verkehrsbremse
extends RefCounted
## Wann ein KI-Auto bremst. Jeder Faktor liegt zwischen 0 (Stillstand) und 1 (freie
## Fahrt); das Auto nimmt den kleinsten. Keine echte Verkehrssimulation, sondern
## kontinuierliches Vorrang-Bremsen: vor einem Auto voraus, vor Rot und Gelb, in
## der Kurve, vor dem Spieler und an Kreuzungen vor Wartepflichtigen.

const ABSTAND_AUTO := 9.0     ## so nah voraus bremst ein Wagen fuer den naechsten
const SPIEGEL := 2.1           ## Mittenabstand, mit dem sich zwei Wagen ohne Zögern begegnen
const SPIEGEL_ENG := 1.75     ## so eng fahren sie aneinander vorbei, wenn sonst beide stehen blieben
const ANDERE_EBENE := 3.2    ## so viel höher oder tiefer fährt ein Wagen über die Brücke oder darunter durch
const KURVEN_SICHT := 25.0    ## so weit voraus zaehlt die Richtungsaenderung


## Bremst, wenn ein anderer Verkehrswagen naeher als 9 m voraus steht; sonst
## faehrt jeder stur durch jeden hindurch.
static func vor_auto(auto: Verkehrsauto, ausser: Node3D = null) -> float:
	var vor := auto.vorwaerts()
	var ort := auto.position_jetzt()
	var beste := ABSTAND_AUTO
	auto.freier_rand = INF
	for eintrag in Verkehrsauto.umgebung(ort, ABSTAND_AUTO+auto.mehrlaenge+2.5):
		if not is_instance_valid(eintrag): continue
		var a := eintrag as Verkehrsauto
		if a == auto or a.geparkt or a.gestuerzt or a == ausser:
			continue
		var diff := a.position_jetzt() - ort
		var dist := diff.length()
		var zusatz := auto.mehrlaenge+a.mehrlaenge
		if dist > ABSTAND_AUTO+zusatz or dist < 0.01 or absf(diff.y) > ANDERE_EBENE:
			continue
		if a.am_strassenrand and absf(diff.y)<1.8 and diff.dot(vor)>-4.8 and vor.dot(a.vorwaerts())>0.83:
			var rechts := Vector3(-vor.z,0,vor.x)
			var rand := (a.position_jetzt()-auto.weg.ort).dot(rechts)
			if rand>1.5:
				auto.freier_rand = minf(auto.freier_rand,maxf(0.0,rand-2.24))
				if diff.dot(vor)>0 and absf(diff.dot(rechts))<2.08:
					beste = minf(beste,dist-zusatz-1.8)
				continue
		if diff.dot(vor) / dist < 0.5:
			continue  # nicht voraus
		# Gegenverkehr auf der anderen Spur mit freiem Spiegelabstand. Sonst bleiben auf Straßen
		# unter 6 m Breite beide voreinander stehen und dahinter wächst ein Stau.
		if vor.dot(a.vorwaerts()) < -0.7 and absf(diff.dot(Vector3(-vor.z,0,vor.x))) > (SPIEGEL_ENG if auto.eng_zeit>ENGE_S else SPIEGEL)+auto.mehrbreite+a.mehrbreite:
			continue
		beste = minf(beste, dist-zusatz)
	if beste >= ABSTAND_AUTO:
		return 1.0
	return clampf((beste - 4.9) / 4.1, 0.0, 1.0)


## Vor einer roten oder gelben Ampel bis zum Stillstand abbremsen. Keine
## Zuordnung zu einer Kreuzung: die naechste Ampel auf dem Fahrweg zaehlt.
static func vor_ampel(auto: Verkehrsauto) -> float:
	var vor := auto.vorwaerts()
	var ort := auto.position_jetzt()
	var bremse := 1.0
	for a: Ampel in Ampel.umgebung(auto.get_tree(),ort,14.0):
		if not a.haelt_an():
			continue
		var diff := a.global_position - ort
		var dist := diff.length()
		if dist > 14.0 or dist < 0.01:
			continue
		if diff.dot(vor) / dist < 0.7:
			continue  # nicht voraus auf der Strecke
		# Nur die Ampel der eigenen Fahrtrichtung gilt. Vor dem Rot der Querstraße oder der
		# Gegenrichtung blieben Wagen sonst mitten auf der Kreuzung stehen und sperrten sie.
		if a.gilt_fuer(vor) < 0.35:
			continue
		bremse = minf(bremse, clampf((dist - 3.5) / 9.0, 0.0, 1.0))
	return bremse


## Vor einer Kurve langsamer werden: die Bewegung ist kinematisch, es gibt keine
## Fliehkraft, die von selbst bremste. Summiert die Richtungsaenderung der
## naechsten rund 25 m Route auf; eine volle Abbiegung (90 Grad) bremst auf 45
## Prozent.
static func in_kurve(weg: Wegfolger) -> float:
	if not weg.gueltig():
		return 1.0
	var anzahl := weg.route.size()
	var strecke := 0.0
	var summe := 0.0
	var letzte := Vector3.ZERO
	var i := weg.index
	# Schrittzahl begrenzt: auf einem Rundkurs liefe die Vorausschau sonst endlos
	# im Kreis, wenn der Ring kuerzer als die Vorausschau ist.
	for schritt in anzahl:
		if strecke >= KURVEN_SICHT:
			break
		var naechster := i + weg.richtung
		if weg.rund:
			naechster = (naechster + anzahl) % anzahl
		if i < 0 or i >= anzahl or naechster < 0 or naechster >= anzahl:
			break
		var segment := weg.route[naechster] - weg.route[i]
		i = naechster
		var laenge := Vector2(segment.x, segment.z).length()
		if laenge < 0.01:
			continue
		var richtung := segment / laenge
		if letzte != Vector3.ZERO:
			summe += rad_to_deg(acos(clampf(letzte.dot(richtung), -1.0, 1.0)))
		letzte = richtung
		strecke += laenge
	return clampf(1.0 - summe / 164.0, 0.45, 1.0)


## Beamte und Fliehende laufen quer über die Fahrbahn. Ohne Halt schob ein Wagen sie 100 m weit vor sich her.
static var laeufer: Array[Node3D] = []


static func vor_laeufern(auto: Verkehrsauto) -> float:
	var ort := auto.position_jetzt()
	var vor := auto.vorwaerts().slide(Vector3.UP).normalized()
	var rechts := Vector3(-vor.z,0,vor.x)
	var masse := Wagenmesh.masse(auto.modell)
	var frei := INF
	for mensch in laeufer:
		if not is_instance_valid(mensch): continue
		var diff: Vector3 = mensch.global_position-ort
		var abstand := diff.dot(vor)
		if abstand <= 0.0 or abstand > 25.0 or absf(diff.y) > 2.4 or absf(diff.dot(rechts)) > masse.y*0.5+0.5: continue
		frei = minf(frei,abstand-masse.x*0.5-1.1)
	return clampf(frei/maxf(5.0,auto.tempo_ms*0.9),0.0,1.0)


## Bremst vor dem Spieler wie vor einem anderen Verkehrswagen, zu Fuss wie im Wagen.
static func vor_spieler(auto: Verkehrsauto, ausser: Node3D = null, freifahrt := 0.0, delta := 0.0) -> float:
	var fokus := Verkehrsauto.fokus
	if not is_instance_valid(fokus):return 1.0
	var diff := fokus.global_position-auto.position_jetzt()
	if diff.length_squared()>1600 or absf(diff.y)>2.4: return 1.0
	var vor := auto.vorwaerts().slide(Vector3.UP).normalized()
	var rechts := Vector3(-vor.z,0,vor.x)
	var abstand := diff.dot(vor)
	var quer := absf(diff.dot(rechts))
	var masse := Wagenmesh.masse(auto.modell)
	var breite := masse.y*0.5+0.36
	var laenge := masse.x*0.5+0.38
	if fokus is Auto:
		var karosse:Vector3=fokus.halbe_huelle
		var b := fokus.global_basis
		breite+=absf(b.x.dot(rechts))*karosse.x+absf(b.z.dot(rechts))*karosse.z
		laenge+=absf(b.x.dot(vor))*karosse.x+absf(b.z.dot(vor))*karosse.z
	if abstand<=0.0 or quer>breite: return 1.0
	var frei := abstand-laenge-0.95
	if freifahrt>0.0 and fokus is Spieler and not auto.polizei:
		return fussgaengerbremse(frei,freifahrt,auto.geschwindigkeit_ms().dot(vor),delta)
	if frei<0.08: return 0.0
	if auto.polizei and auto.weg.ort.z>1950.0 and fokus.has_method("geschwindigkeit_ms"):
		# Verfolgung auf der Landstraße: nur der Tempounterschied zählt, sonst pendelt die Streife.
		var mit: float = maxf(fokus.geschwindigkeit_ms().dot(vor),0.0)
		return clampf((mit+frei*1.1)/maxf(5,auto.tempo_ms),0.0,1.0)
	return clampf(frei/maxf(5,auto.tempo_ms*0.9),0.0,1.0)


## Bei weiter Sicht bleibt Reserve zum Anhalten. Tritt die Figur erst
## im Bremsweg auf die Straße, kann das Tempo pro Takt höchstens um
## 9 m/s² abnehmen. Andere Verkehrshindernisse behalten Vorrang.
static func fussgaengerbremse(frei: float, freifahrt: float, vorher: float, delta: float) -> float:
	var ziel := sqrt(2.0*5.5*maxf(0.0,frei-0.08))
	var rest := maxf(0.0,vorher-9.0*delta)
	return minf(1.0,maxf(rest,ziel)/maxf(freifahrt,0.01))


const GEDULD_S := 6.0
const ENGE_S := 3.0           ## so lange stehen zwei voreinander, dann tasten sie sich vorbei

## Vorfahrt an den Kreuzungen der eigenen Route: ein Auto bremst bis zum
## Stillstand, wenn ein anderes an derselben Kreuzung von der wichtigeren Strasse
## (niedrigere Klasse) naht. Bei gleicher Klasse zaehlt der Abstand zur Kreuzung
## als Naeherung fuer die Ankunft (wer naeher dran ist, war zuerst da); nur bei
## echtem Gleichstand (unter 3 m Unterschied) entscheidet Rechts-vor-Links.
static func vor_kreuzung(auto: Verkehrsauto) -> float:
	var bremse := 1.0
	var ort := auto.position_jetzt()
	var ort2 := Vector2(ort.x, ort.z)
	for k: int in auto.kreuzungen_am(ort2):
		var kreuz := Verkehrsauto.kreuzung_orte[k]
		var eigener := ort2.distance_to(kreuz)
		# Anhalteabstand nach der Kreuzungsbreite: halbe Breite bis zum eigenen
		# Fahrbahnrand plus die halbe Wagenlaenge (rund 2,1 m).
		var puffer := Verkehrsauto.kreuzung_breiten[k] * 0.5 + 2.1
		var relevanz := puffer + 11.0
		# Wer die Haltelinie schon hinter sich hat, räumt die Kreuzung.
		if eigener > relevanz or eigener < puffer - 1.0:
			continue
		# Erst die Gültigkeit prüfen, dann typisieren. Bei bereits gelöschten
		# Einträgen würde sonst schon der Schleifenkopf scheitern.
		for eintrag in Verkehrsauto.kreuzung_autos.get(k, []):
			if not is_instance_valid(eintrag): continue
			var andere := eintrag as Verkehrsauto
			if andere == auto or andere.geparkt \
					or not andere.weg.gueltig():
				continue
			var ao := andere.position_jetzt()
			if absf(ao.y-ort.y) > ANDERE_EBENE:
				continue
			var andere2 := Vector2(ao.x, ao.z)
			var anderer := andere2.distance_to(kreuz)
			if anderer > relevanz:
				continue
			# Warten zwei aufeinander, stünde die Kreuzung für immer. Nach einer Weile fährt
			# einer los, und der andere wartet, weil nun einer fährt.
			if auto.geduld > GEDULD_S and andere.geschwindigkeit_ms().length() < 0.5:
				continue
			var meine_klasse := auto.klasse_jetzt()
			var klasse := andere.klasse_jetzt()
			var muss := klasse < meine_klasse
			if not muss and klasse == meine_klasse:
				if anderer < eigener - 3.0:
					muss = true
				elif absf(anderer - eigener) <= 3.0:
					muss = auto.rechts2().dot((andere2 - ort2).normalized()) > 0.3
			if muss:
				bremse = minf(bremse, clampf((eigener - puffer) / 11.0, 0.0, 1.0))
	return bremse


## Das Hindernis, das den Wagen auf seiner Spur aufhaelt: ein stehendes oder sehr langsames
## Auto (oder der Spieler im Wagen) in der Fahrlinie bis 14 m voraus; sonst null.
static func hindernis_voraus(auto: Verkehrsauto) -> Node3D:
	var vor := auto.vorwaerts()
	var rechts := Vector3(-vor.z, 0.0, vor.x)
	var ort := auto.position_jetzt()
	var bestes: Node3D = null
	var beste := 14.0
	# Schon ein Millimeter Gefälle löste eine Suche in der ganzen Stadt aus.
	# Auf der eigenen Fahrbahn reichen 14 m längs, 2 m quer und 3 m Höhe.
	var normal := rechts.cross(vor).normalized()
	var kandidaten := Verkehrsauto.umgebung(ort, 15.0)
	if is_instance_valid(Verkehrsauto.fokus):
		kandidaten.append(Verkehrsauto.fokus)
	for eintrag in kandidaten:
		if not is_instance_valid(eintrag): continue
		var k := eintrag as Node3D
		if k == auto or (k is Verkehrsauto and (k.geparkt or k.gestuerzt)):
			continue
		var p: Vector3 = k.position_jetzt() if k is Verkehrsauto else k.global_position
		var diff := p - ort
		var voraus := diff.dot(vor)
		if voraus < 1.0 or voraus > beste or absf(diff.dot(rechts)) > 2.0 or absf(diff.dot(normal)) > 3.0:
			continue
		var tempo := 0.0
		if k.has_method("geschwindigkeit_ms"):
			tempo = k.geschwindigkeit_ms().length()
		if tempo > 2.5:
			continue
		beste = voraus
		bestes = k
	return bestes


## Kommt auf der Gegenspur etwas entgegen? Fahrzeuge bis weite Meter voraus, deren Fahrt
## der eigenen entgegengerichtet ist (auch der Spieler im Wagen).
static func gegenverkehr(auto: Verkehrsauto, weite: float) -> bool:
	var vor := auto.vorwaerts()
	var ort := auto.position_jetzt()
	for eintrag in Verkehrsauto.umgebung(ort, weite):
		if not is_instance_valid(eintrag): continue
		var a := eintrag as Verkehrsauto
		if a == auto or a.geparkt or a.gestuerzt:
			continue
		var diff := a.position_jetzt() - ort
		if diff.dot(vor) > 0.0 and diff.length() < weite and a.vorwaerts().dot(vor) < -0.3:
			return true
	var fokus := Verkehrsauto.fokus
	if is_instance_valid(fokus) and fokus.has_method("geschwindigkeit_ms"):
		var v: Vector3 = fokus.geschwindigkeit_ms()
		var diff := fokus.global_position - ort
		if diff.dot(vor) > 0.0 and diff.length() < weite and v.length() > 2.0 \
				and v.normalized().dot(vor) < -0.3:
			return true
	return false


## Haelt eine Ampel voraus an (bis weite Meter)? Vor einer roten Ampel wird nicht ueberholt.
static func ampel_haelt_voraus(auto: Verkehrsauto, weite: float) -> bool:
	var vor := auto.vorwaerts()
	var ort := auto.position_jetzt()
	for a: Ampel in Ampel.umgebung(auto.get_tree(),ort,weite):
		if not a.haelt_an():
			continue
		var diff := a.global_position - ort
		if diff.length() < weite and diff.dot(vor) > 0.0:
			return true
	return false
