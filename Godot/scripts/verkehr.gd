class_name Verkehr
extends Node3D
## Liest daten/verkehr.json und stellt KI-Autos, Passanten und geparkte Autos
## in die Stadt. Geparkte Autos teilen sich je Modell und Straßenabschnitt ein
## MultiMesh. Die Instanzfarbe ist in beiden Entfernungsstufen gleich.

const PARKRASTER := 48.0
## Parker am Bordstein außerhalb der Katharinenvorstadt, dazu die Fahrspuren neben ihnen
## (Tools/baue_strassenparker.py).
const STRASSENPARKER := preload("res://strecke/strassenparker.json")
const PARKORDNUNG := preload("res://strecke/parkordnung.json")
const Brueckenplan := preload("res://scripts/brueckenplan.gd")
## Fahrzeuge und Geschosse nutzen dieselbe Ebene. Bodenstrahlen bleiben auf 1,
## damit das Ausrichten weder das eigene Dach noch einen Nachbarn trifft.
const PARK_EBENE := 16
const PARKNAH := 60.0
const PARKSICHT := 380.0
# Drei Gehwege am Danziger Platz. Höhen an der Gehwegoberfläche,
# vor den Einmündungen wenden, keine Abkürzung über die Fahrspuren.
const DANZIGER_WEGE := [
	[
		Vector3(-1048.6, 24.932, 752), Vector3(-1045.4, 24.957, 758),
		Vector3(-1042.1, 24.984, 764), Vector3(-1038.7, 25.012, 770),
		Vector3(-1037.1, 25.026, 773), Vector3(-1035.80, 25.033, 776.46),
		Vector3(-1033.8, 25.051, 779),
	],
	[
		Vector3(-994, 25.042, 795.8), Vector3(-991, 25.016, 797.7),
		Vector3(-988, 24.988, 799.3), Vector3(-985, 24.96, 800.6),
		Vector3(-979, 24.898, 803.4), Vector3(-976, 24.865, 804.8),
	],
	[
		Vector3(-1015.5, 25.051, 822), Vector3(-1014.2, 25.021, 830),
		Vector3(-1012.9, 24.989, 838), Vector3(-1011.6, 24.957, 846),
		Vector3(-1010.3, 24.925, 854),
	],
]

const PLATZWEGE := [
	[Vector3(-25, 7.685, 31), Vector3(-24, 7.658, 20), Vector3(-15, 8.201, 11),
		Vector3(-9, 8.601, 3), Vector3(-8, 8.709, -10)],
	[Vector3(-20, 8.125, -18), Vector3(-22, 7.797, -28), Vector3(-15, 7.864, -39),
		Vector3(-4, 8.599, -34), Vector3(10, 9.722, -30), Vector3(19, 10.453, -23)],
]
const LACKE := [
	Color(0.55, 0.06, 0.05), Color(0.08, 0.12, 0.30), Color(0.75, 0.75, 0.77),
	Color(0.10, 0.10, 0.11), Color(0.80, 0.78, 0.70), Color(0.12, 0.30, 0.18),
	Color(0.92, 0.92, 0.90), Color(0.45, 0.47, 0.50), Color(0.62, 0.34, 0.10),
	Color(0.20, 0.38, 0.55), Color(0.70, 0.55, 0.12), Color(0.35, 0.06, 0.20),
]
## Fahrzeugmodelle im Verkehr mit Gewicht: meist Alltagsautos, seltener Sportwagen und
## Supercars, ganz selten ein Rennwagen. Geparkt stehen keine Rennwagen.
const MISCHUNG := {
	"klein": 24, "limousine": 22, "kombi": 22, "bus": 9, "sport": 12, "super": 7, "renn": 4,
	"motorrad": 3, "tourer": 2, "roller": 2, "fahrrad": 8,
}
## Nicht unter den geparkten Wagen (die stehen auf Autoparkplaetzen).
const NICHT_GEPARKT := ["renn", "fahrrad"]
## Lack fuer die Sportler: kraeftiger als der Alltagslack.
const SPORTLACKE := [
	Color(0.85, 0.08, 0.04), Color(0.95, 0.75, 0.05), Color(0.05, 0.25, 0.75),
	Color(0.92, 0.92, 0.92), Color(0.06, 0.06, 0.07), Color(0.20, 0.65, 0.25),
	Color(0.95, 0.40, 0.05),
]

var autos: Array[Verkehrsauto] = []
var ampeln: Array[Ampel] = []
var passanten: Array[Passant] = []
var geparkt := 0
var _start_auto := Vector3.ZERO
var startverkehr := {}


func _ready() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://daten/verkehr.json"))
	if d == null:
		push_warning("daten/verkehr.json fehlt: python3 Tools/konvertiere_sektoren.py ausfuehren")
		return
	_lade_kreuzungen(d["kreuzungen"])
	if not "--ohne-strassenparker" in OS.get_cmdline_user_args():
		# Einige ursprüngliche Wagen standen auf einer Fahrlinie.
		var weg := {}
		for o: Array in STRASSENPARKER.data.entfernt:
			weg[Vector2i(o[0], o[1])] = true
		d["geparkt"] = d["geparkt"].filter(func(g: Dictionary) -> bool: return not weg.has(Vector2i(g["x"], g["y"])))
		var belegt := {}
		for kurs: Dictionary in [preload("res://scripts/b17.gd").kurs(), preload("res://scripts/b17.gd").nordkurs()]:
			for o: Array in kurs.get("frei", []):
				belegt[Vector2i(o[0], o[1])] = true
		for g: Dictionary in STRASSENPARKER.data.geparkt:
			if belegt.has(Vector2i(g["x"], g["y"])):
				continue
			g["strasse"] = true
			d["geparkt"].append(g)
		d["geparkt"].append_array(preload("res://scripts/unterdiessen_leben.gd").parker())
		for nr: String in STRASSENPARKER.data.spuren:
			if int(nr) < d["autos"].size():
				d["autos"][int(nr)].merge(STRASSENPARKER.data.spuren[nr], true)
	var breite_route := 0
	for a: Dictionary in d["autos"]:
		var route := _route(a["p"], Brueckenplan.NETZHOEHE)
		if route.size() < 2:
			continue
		var auto := Verkehrsauto.new()
		auto.tempo_ms = randf_range(28.0, 46.0) / 3.6
		auto.modell = waehle_modell(autos.size() * 7919 + 17, true)
		# Stadtbusse nur auf durchgehend breiten Umläufen. Auf schmalen
		# Nebenstraßen übernehmen Radfahrer einen Teil der bisherigen Fahrten.
		var breiten: Array = a.get("bp", [])
		if not breiten.is_empty() and breiten.size()==route.size():
			if float(breiten.min())>=5.6:
				auto.modell = "lkw" if breite_route%3==1 else "stadtbus"
				breite_route += 1
				auto.tempo_ms = randf_range(26.0,33.0)/3.6
			elif auto.modell=="bus" or (int(a.get("klasse",0))==2 and autos.size()%5==1):
				auto.modell = "fahrrad" if Wagenmesh.hat_modell("fahrrad") else "klein"
		if auto.modell=="klein" and autos.size()%2==0:
			auto.modell="city"
		auto.lack = LACKE[autos.size() % LACKE.size()]
		if auto.modell in ["sport", "super", "renn", "motorrad"]:
			auto.lack = SPORTLACKE[autos.size() % SPORTLACKE.size()]
			auto.tempo_ms *= 1.12
		elif auto.modell == "roller":
			auto.tempo_ms = minf(13.5,auto.tempo_ms*0.86)
		elif auto.modell == "fahrrad":
			auto.tempo_ms = randf_range(15.0, 23.0) / 3.6
		auto.breiten = PackedFloat32Array(a.get("bp", []))
		auto.klasse = int(a.get("klasse", 3))
		auto.klassen = PackedInt32Array(a.get("kp", []))
		auto.kreuzungen = PackedInt32Array(a.get("kreuzungen", []))
		# Die Spurdaten gelten nur, wenn sie zu den Wegpunkten passen.
		if auto.breiten.size() != route.size() or auto.klassen.size() != route.size():
			auto.breiten = PackedFloat32Array()
			auto.klassen = PackedInt32Array()
		# Neben Parkern (Konverter: spuren_an_parkern) eine eigene Spurlage.
		auto.spurversatz = PackedFloat32Array(a.get("sp", []))
		auto.spurrand = PackedFloat32Array(a.get("rr", []))
		auto.spurversatz_gegen = PackedFloat32Array(a.get("sg", []))
		auto.spurrand_gegen = PackedFloat32Array(a.get("rg", []))
		for liste in [auto.spurrand, auto.spurversatz_gegen, auto.spurrand_gegen]:
			if liste.size() != auto.spurversatz.size():
				auto.spurversatz = PackedFloat32Array()
		if auto.spurversatz.size() != route.size():
			auto.spurversatz = PackedFloat32Array()
		for k in auto.kreuzungen:
			if not Verkehrsauto.kreuzung_autos.has(k):
				Verkehrsauto.kreuzung_autos[k] = []
			Verkehrsauto.kreuzung_autos[k].append(auto)
		auto.weg.setze(route, a.get("rund", false))
		autos.append(auto)
		add_child(auto)
	for p: Dictionary in d["passanten"]:
		_stelle_passant(_gehweg(p["p"]))
	for weg: Array in PLATZWEGE:
		var route := PackedVector3Array(weg)
		for i in 3:
			_stelle_passant(route, i * 8.0 + 1.0)
		var gegenrichtung := route.duplicate()
		gegenrichtung.reverse()
		for i in 2:
			_stelle_passant(gegenrichtung, i * 9.0 + 4.5)
	_belebe_gehwege(d["passanten"])
	const Alltag = preload("res://scripts/tagesweg.gd")
	for nr in Alltag.ZIELE.size():
		var index: int = Alltag.ZIELE[nr][1]
		if index>=d["passanten"].size():
			continue
		var gast := Alltag.new()
		if not gast.einrichten(nr,_gehweg(d["passanten"][index].p)):
			gast.free()
			continue
		passanten.append(gast)
		add_child(gast)
		const Nachbar=preload("res://scripts/nachbarn.gd")
		if nr<Nachbar.LEUTE.size():
			var person := Nachbar.new()
			person.starte(nr,gast.weg.route)
			for i in 8+nr: person.weg.bewege(1.0)
			passanten.append(person)
			add_child(person)
	_danziger_spaziergang()
	for a: Dictionary in d["ampeln"]:
		var ampel := Ampel.new()
		ampel.gruppe = int(a["gruppe"])
		ampel.phase = int(a["phase"])
		ampel.anzahl_phasen = int(a.get("phasen", 2))
		if a.has("mast"):
			ampel.mast_versatz = Vector2(a["mast"][0], a["mast"][1])
		# Am Danziger Platz liegen die importierten Haltepunkte teils
		# hinter der Aufweitung. Die KI behält die Haltepunkte.
		match Vector2i(int(a["x"]),int(a["y"])):
			Vector2i(-99620,80460):
				ampel.mast_versatz = Vector2(-9.0,-0.03)
				ampel.gegenseite = true
			Vector2i(-100970,81870):
				ampel.mast_versatz = Vector2(-13.8,-0.082)
			Vector2i(-102820,79090):
				ampel.mast_versatz = Vector2(-5.35,-0.178)
		ampel.verkehrt = Vector2i(int(a["x"]),int(a["y"])) in [Vector2i(-100970,81870),Vector2i(-11740,-65310),Vector2i(-100080,87330)]
		add_child(ampel)
		ampel.global_position = Vector3(a["x"], a["z"], a["y"]) / 100.0
		# Das Modell schaut nach +X; die Gier (Grad) dreht in Unreal +X Richtung +Y.
		ampel.rotation.y = -deg_to_rad(float(a["gier"]))
		ampeln.append(ampel)
	# Nur belegte Buchten aus beiden statischen Sichtstufen nehmen.
	var besetzt := {}
	const Tour = preload("res://scripts/besorgungen.gd")
	for nr in Tour.HALTE.size():
		var plan: Array = Tour.HALTE[nr]
		var randtour := plan[0] is String
		if not randtour and (plan[0]>=d["autos"].size() or plan[0]>=autos.size()):
			continue
		var wagen := Tour.new()
		if not wagen.einrichten(null if randtour else autos[plan[0]],nr):
			wagen.free()
			continue
		if plan[4]!=Vector2i.ZERO:
			besetzt[plan[4]] = true
		for k in wagen.kreuzungen:
			Verkehrsauto.kreuzung_autos[k].append(wagen)
		autos.append(wagen)
		add_child(wagen)
	preload("res://scripts/bundesstrasse.gd").stelle_wagen(self)
	preload("res://scripts/unterdiessen_leben.gd").stelle_wagen(self)
	_stelle_geparkte(d["geparkt"].filter(func(g): return not besetzt.has(Vector2i(g.x,g.y))))
	if not autos.is_empty():
		_start_auto = autos[0].weg.ort
		startverkehr = preload("res://scripts/startverkehr.gd").verteile(self)
	print("LALABERG_VERKEHR autos=%d passanten=%d geparkt=%d ampeln=%d kreuzungen=%d"
			% [autos.size(), passanten.size(), geparkt, ampeln.size(),
			Verkehrsauto.kreuzung_orte.size()])


# Die meisten Gehwege sind paarweise erfasst. Zusätzliche Starts auf
# langen Wegen nach Laufmetern verteilen, ohne neue Querungen zu erfinden.
func _belebe_gehwege(wege: Array) -> void:
	var belegt := {}
	for person in passanten:
		belegt[Vector2i(floori(person.weg.ort.x/30.0),floori(person.weg.ort.z/30.0))] = true
	for eintrag: Dictionary in wege:
		var route := _gehweg(eintrag.p)
		if route.size()<2:
			continue
		var meter := 0.0
		var ziel := 45.0+float(posmod(hash(route[0]),54))
		for i in range(1,route.size()):
			var laenge := route[i-1].distance_to(route[i])
			while meter+laenge>=ziel and laenge>0.0:
				var p := route[i-1].lerp(route[i],(ziel-meter)/laenge)
				var feld := Vector2i(floori(p.x/30.0),floori(p.z/30.0))
				var zentral := p.x> -1950 and p.x<680 and p.z> -550 and p.z<980
				if zentral and not belegt.has(feld) and absf(route[i].y-route[i-1].y)<laenge*0.26:
					_stelle_passant(route,ziel)
					# Zu zweit hintereinander bleiben beide auf dem erfassten Gehweg.
					if posmod(hash(feld),5)==0 and ziel-meter>1.9:
						var vorne := passanten.back() as Passant
						_stelle_passant(route,ziel-1.52)
						var hinten := passanten.back() as Passant
						hinten.tempo_ms = vorne.tempo_ms
						# Unterschiedliche Silhouetten, keine Sonderrollen mit langen Standzeiten.
						var typen: Array = [[0,7],[4,5],[3,12],[6,1],[8,2],[9,0],[11,3],[5,2]]
						var duo: Array = typen[posmod(hash(feld+Vector2i(7,3)),typen.size())]
						vorne.modellwunsch = duo[0]
						hinten.modellwunsch = duo[1]
						vorne.begleitung = hinten
						hinten.begleitung = vorne
					belegt[feld] = true
				ziel+=84.0 if zentral else 240.0
			meter+=laenge


func _danziger_spaziergang() -> void:
	# Versetzte Starts und Aufenthalte, ein Paar geht gemeinsam zur Ecke.
	for i in DANZIGER_WEGE.size():
		var weg := PackedVector3Array(DANZIGER_WEGE[i])
		_stelle_passant(weg, 6.0 + 4.0*i)
		var hin: Passant = passanten.back()
		hin.halt_am_ziel = Vector2(1.5+i, 3.5+i)
		if i == 1:
			_stelle_passant(weg, 8.5)
			var partner: Passant = passanten.back()
			partner.tempo_ms = hin.tempo_ms
			partner.begleitung = hin
			hin.begleitung = partner
			partner.halt_am_ziel = hin.halt_am_ziel
		else:
			weg.reverse()
			_stelle_passant(weg, 3.0 + 2.5*i)
			var zurueck: Passant = passanten.back()
			zurueck.halt_am_ziel = Vector2(4.0, 1.5+i)


func _stelle_passant(route: PackedVector3Array, start_m := 0.0) -> void:
	if route.size() < 2:
		return
	var passant := Passant.new()
	passant.tempo_ms = randf_range(4.2, 5.6) / 3.6
	passant.farbe = passanten.size()
	passant.weg.setze(route, false)
	if start_m > 0:
		# bewege() verarbeitet pro Physiktakt höchstens acht Wegpunkte.
		# Beim Einsetzen direkt das richtige Teilstück wählen.
		for i in range(1,route.size()):
			var laenge := route[i-1].distance_to(route[i])
			if start_m<=laenge:
				passant.weg.index = i
				passant.weg.ort = route[i-1]
				passant.weg.bewege(start_m)
				break
			start_m-=laenge
	passant.add_to_group("stadtspaziergang")
	passanten.append(passant)
	add_child(passant)


## Ein Modell nach MISCHUNG, fest aus einer Zahl (gleiche Zahl, gleiches Modell).
## Fehlt ein Modell in den Daten, nimmt der Wagen den Kleinwagen. fahrend = false: ohne die
## Modelle aus NICHT_GEPARKT.
static func waehle_modell(samen: int, fahrend: bool) -> String:
	var summe := 0
	for m: String in MISCHUNG:
		if fahrend or not m in NICHT_GEPARKT:
			summe += MISCHUNG[m]
	var wahl := posmod(hash(samen), summe)
	for m: String in MISCHUNG:
		if not fahrend and m in NICHT_GEPARKT:
			continue
		wahl -= MISCHUNG[m]
		if wahl < 0:
			return m if Wagenmesh.hat_modell(m) else "klein"
	return "klein"


func _lade_kreuzungen(liste: Array) -> void:
	Verkehrsauto.kreuzung_orte = PackedVector2Array()
	Verkehrsauto.kreuzung_klassen = PackedInt32Array()
	Verkehrsauto.kreuzung_breiten = PackedFloat32Array()
	Verkehrsauto.kreuzung_autos = {}
	for k: Dictionary in liste:
		Verkehrsauto.kreuzung_orte.append(Vector2(k["x"], k["y"]) / 100.0)
		Verkehrsauto.kreuzung_klassen.append(int(k["klasse"]))
		# Fehlt die Breite (alte Staende), gilt 3,8 m wie die mittlere Klasse.
		Verkehrsauto.kreuzung_breiten.append(float(k.get("breite", 3.8)))


## Wie weit sich das erste KI-Auto seit dem Start bewegt hat (Rauchtest).
func bewegung() -> float:
	if autos.is_empty() or not is_instance_valid(autos[0]):
		return 0.0
	return autos[0].weg.ort.distance_to(_start_auto)


## Wie weit sich der Knoten des ersten KI-Autos bewegt hat: prueft, dass das Auto
## wirklich fuer die Physik und das Auge faehrt und nicht nur auf seiner Route.
func bewegung_knoten() -> float:
	if autos.is_empty() or not is_instance_valid(autos[0]):
		return 0.0
	return autos[0].global_position.distance_to(_start_auto)


## Quelle: Zentimeter (x, y, z oben) in dreier-Gruppen -> Meter (x, z, y).
# Katharinenstraße 25: Die erfasste Fußlinie liegt in der Lieferbucht.
# Die beiden Nachbarpunkte auf den Gehsteig führen. Der mittlere Punkt
# bleibt längs um gut einen Meter vom Weg des Paketboten getrennt.
func _gehweg(zahlen: Array) -> PackedVector3Array:
	var r := _route(zahlen)
	for i in r.size():
		var p := r[i]
		if absf(p.x+415.56)>3.0 or absf(p.z-410.43)>6.0:
			continue
		var abstand := p.z-410.43
		if absf(p.x+415.56+abstand*0.425)>0.18:
			continue
		r[i] += Vector3(2.26,0.06,0.96)
		if absf(abstand)<0.1:
			r[i] += Vector3(0.58,-0.019,-1.36)
	return r


func _route(zahlen: Array, ueber_asphalt := 0.0) -> PackedVector3Array:
	var r := PackedVector3Array()
	for i in range(0, zahlen.size() - 2, 3):
		r.append(Vector3(zahlen[i], zahlen[i + 2], zahlen[i + 1]) / 100.0 - Vector3(0, ueber_asphalt, 0))
	Brueckenplan.hoehen(r)
	return r


# Stellplätze aus dem Luftbild. Die alten Mittelpunkte belegten die Durchfahrt
# und den Rasen. Schlüssel bleiben in Zentimetern wie in verkehr.json.
const WERKSTATT_PARKER := {
	Vector2i(-144720,-12020):Vector3(28.66,17.84,0),
	Vector2i(-145260,-11970):Vector3(12.86,16.14,90),
	Vector2i(-145790,-11920):Vector3(10.42,16.14,90),
	Vector2i(-144500,-12580):Vector3(28.66,12.64,180),
	Vector2i(-145040,-12530):Vector3(28.66,10.04,0),
	Vector2i(-145570,-12480):Vector3(15.29,10.86,-90),
	Vector2i(-146110,-12430):Vector3(7.99,10.86,-90),
}


## Je Sektor und Modell ein MultiMesh.
func _stelle_geparkte(liste: Array) -> void:
	# Tools/pruefe_parkordnung.py prüft die wirklichen Fahrspuren, Tore und
	# Stellflächen. Die Auswahl gilt vor Aufbau beider Sichtstufen und Hüllen.
	var klassen := {}
	for art: String in PARKORDNUNG.data:
		for p: Array in PARKORDNUNG.data[art]:
			klassen[Vector2i(int(p[0]),int(p[1]))] = art
	var gruppen := {}  # [Vector2i, modell] -> Array
	for g: Dictionary in liste:
		var bucht: String = klassen.get(Vector2i(int(g.x),int(g.y)),"")
		if bucht=="frei":
			continue
		# Westlicher Zufahrtsweg: die alte Parkreihe liegt quer auf dem Weg.
		# Nur diese Reihe aus beiden Sichtstufen nehmen, die Hofseite bleibt.
		var weg := Vector2(g["x"],g["y"])/100.0 - Vector2(-1801.13,34.51)
		if Vector2(g["x"],g["y"]) == Vector2(-181005,1145) or (
				weg.y >= -0.1 and weg.y <= 60.1 and absf(weg.x-0.3146*weg.y)<0.15):
			continue
		var k := Vector2i(floori(g["x"] / 100.0 / PARKRASTER), floori(g["y"] / 100.0 / PARKRASTER))
		var samen := int(g["x"]) * 31 + int(g["y"])
		if g.has("strasse"):
			# Höchstens zwei Modelle je Feld: gleiche Wagen zeichnet die Grafikkarte in einem Zug.
			samen = hash(k) + posmod(hash(samen), 2)
		var modell := waehle_modell(samen, false)
		if bucht=="kurz" and modell=="bus":
			modell = "kombi"
		elif bucht=="zweirad":
			modell = ["motorrad","tourer","roller"][posmod(samen,3)]
		var schluessel := [k, modell]
		if not gruppen.has(schluessel):
			gruppen[schluessel] = []
		gruppen[schluessel].append(g)
	for schluessel: Array in gruppen:
		var teil: Array = gruppen[schluessel]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = Wagenmesh.netz(Color.WHITE, true, schluessel[1])
		mm.instance_count = teil.size()
		var fernmodell := Wagenmesh.parkferne(schluessel[1])
		var fern: MultiMesh
		if fernmodell != mm.mesh:
			fern = MultiMesh.new()
			fern.transform_format = MultiMesh.TRANSFORM_3D
			fern.use_colors = true
			fern.mesh = fernmodell
			fern.instance_count = teil.size()
		var einzelbox := mm.mesh.get_aabb()
		var umfang := AABB()
		for i in teil.size():
			var g: Dictionary = teil[i]
			var ort := Vector3(g["x"], g["z"], g["y"]) / 100.0
			# Gier (Grad) dreht in Unreal +X Richtung +Y; auf Godots Achsen heisst das -Y-Drehung.
			var basis := Basis(Vector3.UP, -deg_to_rad(float(g["gier"])))
			if g.has("kante"):
				# Zwei Räder auf dem Bordstein (14 cm hoch), er liegt rechts in Fahrtrichtung.
				basis = basis * Basis(Vector3.RIGHT, -0.085)
				ort.y += 0.075
			var schluessel_ort := Vector2i(int(g["x"]),int(g["y"]))
			if WERKSTATT_PARKER.has(schluessel_ort):
				var feld: Vector3 = WERKSTATT_PARKER[schluessel_ort]
				var p := Stadt.HOF_ECKE + Vector2(feld.x,feld.y).rotated(-Stadt.HOF_WINKEL)
				ort = Vector3(p.x,20.642+feld.x*0.0064+feld.y*0.0218-einzelbox.position.y,p.y)
				var neigung := Basis(Vector3.RIGHT,-0.0218)*Basis(Vector3.BACK,0.0064)
				basis = Basis(Vector3.UP,Stadt.HOF_WINKEL)*neigung*Basis(Vector3.UP,deg_to_rad(feld.z))
			var lage := Transform3D(basis, ort)
			var box := lage * einzelbox
			umfang = box if i == 0 else umfang.merge(box)
			mm.set_instance_transform(i, lage)
			var c: Array = g["lack"]
			var lack := Color(c[0], c[1], c[2])
			mm.set_instance_color(i, lack)
			var feld := Vector2i((Vector2(ort.x,ort.z)/PARKRASTER).floor())
			if not parkfelder.has(feld): parkfelder[feld]=[]
			var platz := {"nah":mm,"fern":fern,"id":i,"lage":lage,"modell":schluessel[1],"lack":lack,"frei":false}
			parkfelder[feld].append(platz)
			_parkhuelle(platz)
			if fern != null:
				fern.set_instance_transform(i, lage)
				fern.set_instance_color(i, lack)
		mm.custom_aabb = umfang
		if fern == null:
			_parkgruppe(mm, 0.0, PARKSICHT)
		else:
			# Derselbe Mittelpunkt hält die Entfernungsgrenzen lückenlos, auch
			# wenn Spiegel oder Radkappen des Nahmodells etwas überstehen.
			fern.custom_aabb = umfang
			_parkgruppe(mm, 0.0, PARKNAH)
			_parkgruppe(fern, PARKNAH, PARKSICHT)
		geparkt += teil.size()


func _parkgruppe(mm: MultiMesh, beginn: float, ende: float) -> void:
	var instanz := MultiMeshInstance3D.new()
	instanz.multimesh = mm
	instanz.visibility_range_begin = beginn
	instanz.visibility_range_end = ende
	instanz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if beginn == 0.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instanz)


var parkfelder := {}
var _parkformen := {}

## Prüft auch die noch nie besuchten Straßenzüge, unabhängig von der Kamera.
func parkhuellen_vollstaendig() -> bool:
	var anzahl := 0
	for feld: Array in parkfelder.values():
		for p: Dictionary in feld:
			if p.frei:
				if p.has("ziel"):
					return false
				continue
			var ziel: StaticBody3D = p.get("ziel")
			if not is_instance_valid(ziel) or ziel.collision_layer != PARK_EBENE or not ziel.transform.is_equal_approx(p.lage):
				return false
			anzahl += 1
	return anzahl == geparkt and anzahl > 0

func parkplatz(pos: Vector3, reichweite: float) -> Dictionary:
	var kandidat := {}
	var k := Vector2i((Vector2(pos.x,pos.z)/PARKRASTER).floor())
	for x in range(k.x-1,k.x+2):
		for z in range(k.y-1,k.y+2):
			for p in parkfelder.get(Vector2i(x,z),[]):
				if p.frei: continue
				var d := pos.distance_to(p.lage.origin)
				if d<reichweite:
					reichweite=d
					kandidat=p
	return kandidat

func uebernehme_parker(p: Dictionary,diebstahl := true) -> Auto:
	if p.frei:
		return p.wagen
	var a := Auto.new()
	a.modell=p.modell
	a.lack=p.lack
	a.uebernommen=true
	add_child(a)
	var abstand := a._radius+0.07 if Wagenmesh.ist_einspurig(a.modell) else 0.28
	a.global_transform=Transform3D(p.lage.basis*Basis(Vector3.UP,-PI/2),p.lage.origin+Vector3.UP*abstand)
	p.frei=true
	p.wagen=a
	if p.has("ziel"):
		p.ziel.set_deferred("collision_layer",0)
		p.ziel.queue_free()
		p.erase("ziel")
	for mm in [p.nah,p.fern]:
		if mm!=null: mm.set_instance_transform(p.id,Transform3D(Basis.IDENTITY,Vector3(0,-500,0)))
	geparkt-=1
	if diebstahl: Schaden.melde(get_tree(),Schaden.Tat.AUTO_GESTOHLEN)
	return a

var _park_takt := 0
var ausgerichtet := 0
var korrigiert := 0

func _physics_process(_dt: float) -> void:
	_park_takt+=1
	if _park_takt%4!=0: return
	var kamera := get_viewport().get_camera_3d()
	if kamera==null: return
	var k := Vector2i((Vector2(kamera.global_position.x,kamera.global_position.z)/PARKRASTER).floor())
	var rest := 6
	for x in range(k.x-3,k.x+4):
		for z in range(k.y-3,k.y+4):
			for p in parkfelder.get(Vector2i(x,z),[]):
				if p.frei or p.get("geprueft",false) or p.get("spaeter",0)>_park_takt: continue
				if not _parker_erden(p): p.spaeter=_park_takt+90
				rest-=1
				if rest==0: return


func _parker_erden(p: Dictionary) -> bool:
	var t: Transform3D=p.lage
	var raum := get_world_3d().direct_space_state
	var radh := PackedFloat32Array()
	var raeder := Wagenmesh.radlagen(p.modell)
	if raeder.is_empty():
		raeder=[Vector4(1,0,0,0),Vector4(-1,0,0,0)]
	for rad: Vector4 in raeder:
		var pos := t*Vector3(rad.x,0,rad.z)
		var q := PhysicsRayQueryParameters3D.create(pos+Vector3.UP*0.85,pos-Vector3.UP*9.0,1)
		var hit := raum.intersect_ray(q)
		if hit.is_empty() or not hit.collider is StaticBody3D or hit.normal.y<0.7: return false
		radh.append(hit.position.y)
	var vorne: Vector4=raeder[0]
	var hinten: Vector4=raeder[-1]
	var laengs := (radh[0]-radh[-1])/maxf(0.4,vorne.x-hinten.x)
	var quer := 0.0
	if radh.size()==4:
		laengs=(radh[0]+radh[1]-radh[2]-radh[3])*0.5/maxf(0.4,vorne.x-hinten.x)
		quer=(radh[1]+radh[3]-radh[0]-radh[2])*0.5/maxf(0.4,hinten.z-vorne.z)
	if absf(laengs)>0.32 or absf(quer)>0.32: return false
	var vor := t.basis.x.slide(Vector3.UP).normalized()
	var rechts := vor.cross(Vector3.UP)
	vor=(vor+Vector3.UP*laengs).normalized()
	var oben := (rechts+Vector3.UP*quer).cross(vor).normalized()
	t.basis=Basis(vor,oben,vor.cross(oben))
	var y := 0.0
	for i in raeder.size():
		y+=radh[i]-(t.basis*Vector3(raeder[i].x,0,raeder[i].z)).y
	y/=raeder.size()
	if absf(t.origin.y-y)>0.12: korrigiert+=1
	t.origin.y=y+0.008
	if raeder.size() == 2 and Wagenmesh.ist_einspurig(p.modell):
		t = _zweirad_am_rand(t, raeder, raum)
	p.lage=t
	p.geprueft=true
	p.ziel.transform=t
	ausgerichtet+=1
	for mm in [p.nah,p.fern]:
		if mm!=null: mm.set_instance_transform(p.id,t)
	return true


# Am Bordstein wandert der Radpunkt beim Neigen manchmal von der höheren
# Auflage auf die Fahrbahn. Die fertige Lage prüfen, nicht den alten Strahl.
func _radluft(t: Transform3D, raeder: Array, raum: PhysicsDirectSpaceState3D) -> Vector2:
	var luft := Vector2.ZERO
	for i in 2:
		var rad: Vector4 = raeder[i]
		var fuss := t * Vector3(rad.x, rad.y - rad.w, rad.z)
		var frage := PhysicsRayQueryParameters3D.create(fuss + Vector3.UP * 0.4, fuss - Vector3.UP * 0.4, 1)
		var treffer := raum.intersect_ray(frage)
		if treffer.is_empty() or not treffer.collider is StaticBody3D or treffer.normal.y < 0.7:
			return Vector2.INF
		luft[i] = fuss.y - treffer.position.y
	return luft


func _zweirad_am_rand(t: Transform3D, raeder: Array, raum: PhysicsDirectSpaceState3D) -> Transform3D:
	var luft := _radluft(t, raeder, raum)
	if not luft.is_finite() or maxf(luft.x, luft.y) <= 0.15:
		return t
	# Nur die Gier ändern. Beide Aufstandspunkte müssen danach tragen.
	for grad in [-2.0, 2.0]:
		var probe := Transform3D(t.basis.rotated(Vector3.UP, deg_to_rad(grad)), t.origin)
		var neu := _radluft(probe, raeder, raum)
		if neu.is_finite() and minf(neu.x, neu.y) >= 0.0 and maxf(neu.x, neu.y) <= 0.03:
			return probe
	return t

func _parkhuelle(p:Dictionary) -> void:
	# Nur die Bodenanpassung ist kameraabhängig. Alle Karosserien stehen von
	# Anfang an in der Physik. Die Form wird pro Modell einmal angelegt.
	if not _parkformen.has(p.modell):
		var masse := Wagenmesh.masse(p.modell)
		var umriss := BoxShape3D.new()
		# Bei Pkw schützt die Karosserie in der Hocke. Hinter dem hohen
		# Kleinbus kann man stehen. Ein Motorrad ergibt keine volle Deckung.
		var hoehe := 1.22
		if p.modell == "bus":
			hoehe = 2.64
		elif Wagenmesh.ist_einspurig(p.modell):
			hoehe = 0.84
		umriss.size = Vector3(masse.x, hoehe, maxf(0.4, masse.y))
		_parkformen[p.modell] = umriss
	var ziel := StaticBody3D.new()
	ziel.collision_layer=PARK_EBENE
	ziel.collision_mask=0
	var form := CollisionShape3D.new()
	var box: BoxShape3D = _parkformen[p.modell]
	form.shape=box
	form.position.y=0.05 + box.size.y * 0.5
	ziel.add_child(form)
	ziel.transform=p.lage
	ziel.set_meta("parkplatz",p)
	add_child(ziel)
	p.ziel=ziel
