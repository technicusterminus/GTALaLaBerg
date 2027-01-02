class_name Wagenmesh
extends RefCounted
## Karosserie-Netz aus daten/wagen.json (Quelle der Unreal-Version), geteilt
## zwischen dem fahrbaren Auto, den KI-Autos und den geparkten Autos.
## Die Quelldaten schauen nach +X, das Netz behaelt diese Richtung.

const SHADER := preload("res://shader/flach.gdshader")
const SHADER_INSTANZ := preload("res://shader/flach_instanz.gdshader")

const AUTO_SHADER := preload("res://shader/auto.gdshader")
const ZWEIRAD_SHADER := preload("res://shader/auto_zweirad.gdshader")
const GLAS_SHADER := preload("res://shader/auto_glas.gdshader")
const RING := 18   ## Punkte je Querschnitt: Mitte unten, rechte Haelfte hinauf, linke herunter

static var _cache := {}
static var _wagen = null
static var _profil_daten = null


## Fahrzeugmodelle: "klein" ist der Kleinwagen (daten/auto_profil.json, texturen/auto_*),
## die anderen kommen aus Tools/baue_auto_modelle.py (daten/auto_profil_<modell>.json,
## texturen/auto_<modell>_*).
## Holme des Kleinbusses zwischen den Seitenfenstern (Meter ab Bug, wie in auto_gemein).
const BUS_HOLME := [Vector2(2.09,2.32),Vector2(3.53,3.76),Vector2(4.79,4.96),Vector2(5.45,5.9)]
const MODELLE := ["klein", "limousine", "kombi", "bus", "sport", "renn", "super"]
const Motorraeder := preload("res://scripts/motorradbau.gd")
const Flotte := preload("res://scripts/lieferaufbau.gd")
const RAD_BREITE := 0.24

static var _rad_cache := {}
static var _kabinen := {}


## lack: Farbe der lackierten Teile. instanziert: Lack kommt aus der Instanzfarbe eines
## MultiMesh (dann ist "lack" ohne Bedeutung). mit_raedern = false: die Raeder fehlen, der
## Aufrufer haengt sie einzeln an (rad_netz, radlagen) und dreht sie.
static func netz(lack: Color, instanziert := false, modell := "klein",
		mit_raedern := true) -> ArrayMesh:
	var schluessel := "%s|%s|%s|%s" % [lack.to_html(false), instanziert, modell, mit_raedern]
	if _cache.has(schluessel):
		return _cache[schluessel]
	var profil := _profil(modell)
	if Flotte.TYPEN.has(modell):
		var karosse := Flotte.new().baue(modell,lack)
		if mit_raedern:
			_fernraeder(karosse,modell)
		_cache[schluessel] = karosse
		return karosse
	if profil.get("einspurig", false):
		var zwei := _zweirad(lack, instanziert, profil, modell, mit_raedern)
		_cache[schluessel] = zwei
		return zwei
	if not profil.is_empty():
		var neu := _karosserie(lack, instanziert, profil, modell, mit_raedern)
		_cache[schluessel] = neu
		return neu
	if _wagen == null:
		_wagen = JSON.parse_string(FileAccess.get_file_as_string("res://daten/wagen.json"))
	var netz := ArrayMesh.new()
	if _wagen == null:
		push_error("daten/wagen.json fehlt: python3 Tools/konvertiere_sektoren.py ausfuehren")
		return netz
	for teil: Dictionary in _wagen["teile"]:
		var roh: Array = teil["positions"]
		var ecken := PackedVector3Array()
		ecken.resize(roh.size() / 3)
		for i in ecken.size():
			# Zentimeter, (x vorwaerts, y rechts, z oben) -> Meter, (x, y oben, z)
			ecken[i] = Vector3(roh[i * 3], roh[i * 3 + 2], roh[i * 3 + 1]) / 100.0
		var roh_idx: Array = teil["indices"]
		var indizes := PackedInt32Array()
		indizes.resize(roh_idx.size())
		for i in indizes.size():
			indizes[i] = int(roh_idx[i])
		var felder := []
		felder.resize(Mesh.ARRAY_MAX)
		felder[Mesh.ARRAY_VERTEX] = ecken
		felder[Mesh.ARRAY_INDEX] = indizes
		netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, felder)

		var lackiert: bool = teil.get("lack", false)
		var c: Array = teil["color"]
		var m := ShaderMaterial.new()
		m.shader = SHADER_INSTANZ if instanziert else SHADER
		m.set_shader_parameter("farbe", Vector3(c[0], c[1], c[2]))
		if instanziert:
			m.set_shader_parameter("lackiert", lackiert)
		elif lackiert:
			m.set_shader_parameter("farbe", Vector3(lack.r, lack.g, lack.b))
		var glatt: bool = teil["klasse"] == "Glas" or lackiert
		m.set_shader_parameter("rauheit", 0.25 if glatt else 0.8)
		m.set_shader_parameter("glanz", 1.0 if glatt else 0.0)
		netz.surface_set_material(netz.get_surface_count() - 1, m)
	_cache[schluessel] = netz
	return netz


# --- Neue Karosserie aus den Umrissen der Konstruktionszeichnung --------------------

static func _profil(modell := "klein") -> Dictionary:
	if _profil_daten == null:
		_profil_daten = {}
	if Motorraeder.TYPEN.has(modell) and not _profil_daten.has(modell):
		_profil_daten[modell] = Motorraeder.profil(modell)
	if Flotte.TYPEN.has(modell) and not _profil_daten.has(modell):
		_profil_daten[modell] = Flotte.profil(modell)
	if not _profil_daten.has(modell):
		var pfad := "res://daten/auto_profil.json" if modell == "klein" \
				else "res://daten/auto_profil_%s.json" % modell
		var d = JSON.parse_string(FileAccess.get_file_as_string(pfad)) \
				if FileAccess.file_exists(pfad) else null
		_profil_daten[modell] = d if d is Dictionary else {}
		if modell != "klein" and (_profil_daten[modell] as Dictionary).is_empty():
			_profil_daten[modell] = _profil("klein")   # fehlt das Modell: Kleinwagen
		elif not _profil_daten[modell].get("einspurig", false):
			# Die Umrisse stammen aus Fotos: Aussenspiegel und Dachantenne stecken als
			# schmale Buckel darin und beulten das Blech aus.
			_profil_daten[modell]["halbe_breite"] = _glaette(_ohne_buckel(_profil_daten[modell]["halbe_breite"], 4), 3)
			_profil_daten[modell]["dach"] = _glaette(_ohne_buckel(_profil_daten[modell]["dach"], 3), 1)
			if modell == "super":
				# Der Umriss hielt den Motordeckel fuer die Heckscheibe.
				_profil_daten[modell]["heckscheibe"] = [0.68, 0.845]
				_profil_daten[modell]["seitenfenster"][1] = 0.86
			elif modell == "bus":
				# Frontscheibe nur bis zum Ansatz des Hochdachs, Guertellinie unter den Fenstern.
				_profil_daten[modell]["gurt"] = 1.30
				_profil_daten[modell]["windschutz"] = [0.139, 0.25]
				_profil_daten[modell]["seitenfenster"][0] = 0.182
				# Heck fast senkrecht bis unter die Fenster.
				var bd: Array = _profil_daten[modell]["dach"]
				for k in 4:
					bd[bd.size()-5+k] = [2.80,2.74,2.45,1.42][k]
	return _profil_daten[modell]


## Entfernt Erhebungen, die schmaler als 2 * r + 1 Schnitte sind, und laesst alles andere stehen.
static func _ohne_buckel(werte: Array, r: int) -> Array:
	var n := werte.size()
	var tief := []
	for i in n:
		var m := INF
		for k in range(maxi(0, i - r), mini(n, i + r + 1)):
			m = minf(m, float(werte[k]))
		tief.append(m)
	var ergebnis := []
	for i in n:
		var m := -INF
		for k in range(maxi(0, i - r), mini(n, i + r + 1)):
			m = maxf(m, float(tief[k]))
		ergebnis.append(m)
	return ergebnis


## Bug und Heck (je drei Schnitte) behalten ihre Rundung.
static func _glaette(werte: Array, mal: int) -> Array:
	var a := werte.duplicate()
	for runde in mal:
		var neu := a.duplicate()
		for i in range(3, a.size() - 3):
			neu[i] = (float(a[i - 1]) + 2.0 * float(a[i]) + float(a[i + 1])) * 0.25
		a = neu
	return a


## Gibt es dieses Modell (Profil vorhanden)?
static func hat_modell(modell: String) -> bool:
	return Motorraeder.TYPEN.has(modell) or Flotte.TYPEN.has(modell) or modell == "klein" or FileAccess.file_exists("res://daten/auto_profil_%s.json" % modell)


## Laenge und Breite des Modells in Metern (fuer Kollision und Abstaende).
static func masse(modell := "klein") -> Vector2:
	var p := _profil(modell)
	if p.is_empty():
		return Vector2(4.3, 1.8)
	var b := 0.0
	for w in p["halbe_breite"]:
		b = maxf(b, float(w))
	return Vector2(float(p["laenge"]), b*2.0 if Flotte.TYPEN.has(modell) else minf(b * 2.0, 2.1))


## Radmitten im Netz (x vorwaerts, y oben, z rechts): vorn links, vorn rechts, hinten links,
## hinten rechts; w = Radius.
static func radlagen(modell := "klein") -> Array:
	var p := _profil(modell)
	var r: Array = []
	if p.is_empty():
		return r
	var n: int = (p["dach"] as Array).size()
	if p.get("einspurig", false):
		# Zweirad: vorn, hinten, beide auf der Mittellinie.
		for rad: Dictionary in p["raeder"]:
			var uu: float = rad["u"]
			r.append(Vector4((0.5 - uu) * float(p["laenge"]), float(rad["r"]), 0.0, float(rad["r"])))
		return r
	for rad: Dictionary in p["raeder"]:
		var u: float = rad["u"]
		var i := clampi(roundi(u * (n - 1)), 0, n - 1)
		var spur := _spur(p, i)
		for s in [-1.0, 1.0]:
			r.append(Vector4((0.5 - u) * float(p["laenge"]), float(rad["r"]), s * spur, float(rad["r"])))
	return r


## Abstand der Radmitte von der Mittellinie: die Aussenseite des Rads schliesst mit der
## Karosserie ab.
static func _spur(p: Dictionary, i: int) -> float:
	var b: float = maxf(float(p["halbe_breite"][i]), 0.25)
	return b * 0.97 - RAD_BREITE * 0.5


## Ein Rad (Achse entlang Z, Mitte im Ursprung), als echtes 3D-Teil: Reifen mit gewoelbter
## Flanke und Schulter, Felge mit Horn, Bett und Speichen in einer Schuessel (die Nabe steht
## vor), dahinter eine dunkle Rueckwand. links: die Aussenseite zeigt nach -Z.
## Eine Flaeche; welches Teil (Gummi, Felge, Innen) steht in UV2.x, die Farben im Material.
## grob: einfache Fassung fuer die fest eingebauten Raeder geparkter Wagen (Hunderte).
static func rad_netz(modell := "klein", nr := 0, links := false, grob := false) -> ArrayMesh:
	var p := _profil(modell)
	var schluessel := "%s|%d|%s|%s" % [modell, nr, links, grob]
	if _rad_cache.has(schluessel):
		return _rad_cache[schluessel]
	if p.get("einspurig", false):
		_rad_cache[schluessel] = _zweirad_rad(modell, _radius(p, nr))
		return _rad_cache[schluessel]
	var r := _radius(p, nr)
	var s := -1.0 if links else 1.0
	var h := RAD_BREITE * 0.5
	# Felgengroesse (Anteil am Raddurchmesser): Sportler grosse Felge, flacher Reifen.
	var fg := (0.77 if modell in ["sport", "super", "renn"] else 0.72) / 0.67
	if not grob:
		_rad_cache[schluessel] = _feines_rad(modell, r, s, h, fg)
		return _rad_cache[schluessel]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Reifen: Profil (Radius, z) vom inneren zum aeusseren Wulst, weich schattiert.
	st.set_smooth_group(0)
	var wulst := 0.66 * fg
	var flanke := lerpf(wulst, 1.0, 0.55)
	var reifen := [Vector2(wulst, -0.92), Vector2(flanke, -1.0), Vector2(0.98, -0.82),
			Vector2(1.0, -0.45), Vector2(1.0, 0.45), Vector2(0.98, 0.82), Vector2(flanke, 1.0),
			Vector2(wulst, 0.92)]
	for j in reifen.size() - 1:
		_drehflaeche(st, Vector2(reifen[j].x * r, reifen[j].y * h * s),
				Vector2(reifen[j + 1].x * r, reifen[j + 1].y * h * s), 24, TEIL_GUMMI, 0)
	# Felge: hart schattiert.
	st.set_smooth_group(-1)
	var horn := 0.93 * h * s
	_drehflaeche(st, Vector2(0.67 * fg * r, horn), Vector2(0.62 * fg * r, horn), 24, TEIL_FELGE, 2, s)
	_drehflaeche(st, Vector2(0.62 * fg * r, horn), Vector2(0.62 * fg * r, 0.78 * h * s), 24, TEIL_FELGE, 1)
	_drehflaeche(st, Vector2(0.60 * fg * r, 0.78 * h * s), Vector2(0.60 * fg * r, -0.7 * h * s), 24,
			TEIL_INNEN, 1)
	_drehflaeche(st, Vector2(0.60 * fg * r, -0.2 * h * s), Vector2(0.0, -0.2 * h * s), 24,
			TEIL_INNEN, 2, s)
	# Speichen: Sportler zehn schmale, sonst fuenf breite; vorn gewoelbt (Nabe steht vor).
	var anzahl := _speichen(modell)
	var breit_innen := 0.96 / float(anzahl)
	var breit_aussen := (1.12 if modell in ["bus","lkw","stadtbus","transporter"] else 0.52) / float(anzahl)
	for k in anzahl:
		var w := TAU * float(k) / anzahl
		if modell in ["limousine","super"]:
			w += 0.145 if k % 2 == 0 else -0.145
		var innen := 0.14 * fg * r
		var aussen := 0.615 * fg * r
		var z_innen := 0.86 * h * s
		var z_aussen := 0.91 * h * s
		var tief := -0.05 * s
		var e := [
			_polar(innen, w - breit_innen, z_innen), _polar(innen, w + breit_innen, z_innen),
			_polar(aussen, w + breit_aussen, z_aussen), _polar(aussen, w - breit_aussen, z_aussen)]
		var vorn := Vector3(0, 0, s)
		_viereck(st, e[0], e[1], e[2], e[3], vorn, TEIL_FELGE)
		for seite in [[0, 3], [1, 2]]:
			var a: Vector3 = e[seite[0]]
			var b: Vector3 = e[seite[1]]
			var mitte := (a + b) * 0.5
			var quer := Vector3(mitte.x, mitte.y, 0).cross(Vector3(0, 0, 1)).normalized()
			if seite[0] == 0:
				quer = -quer
			_viereck(st, a, b, b + Vector3(0, 0, tief), a + Vector3(0, 0, tief), quer, TEIL_FELGE)
	# Nabe mit Deckel.
	_drehflaeche(st, Vector2(0.15 * fg * r, 0.86 * h * s), Vector2(0.15 * fg * r, 0.92 * h * s), 12,
			TEIL_FELGE, 0)
	_drehflaeche(st, Vector2(0.15 * fg * r, 0.92 * h * s), Vector2(0.0, 0.92 * h * s), 12,
			TEIL_FELGE, 2, s)
	var netz := ArrayMesh.new()
	_anfuegen(netz, st, _radmaterial(modell))
	_rad_cache[schluessel] = netz
	return netz


static func _speichen(modell: String) -> int:
	match modell:
		"bus", "stadtbus", "lkw": return 8
		"kombi", "transporter": return 6
		"limousine", "sport", "super", "renn": return 10
	return 5


## Rad fuer fahrende Wagen: runde Reifenschulter mit Profil (Shader, ueber UV), Felgenhorn,
## nach innen gewoelbte Speichen mit Fase, Radschrauben und Nabendeckel.
static func _feines_rad(modell: String, r: float, s: float, h: float, fg: float) -> ArrayMesh:
	const SEG := 36
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv(Vector2.ZERO)
	st.set_smooth_group(0)
	var wulst := 0.66 * fg
	var reifen := [Vector2(wulst, -0.90), Vector2(lerpf(wulst, 1.0, 0.45), -1.0),
			Vector2(0.955, -0.93), Vector2(0.988, -0.80), Vector2(1.0, -0.55), Vector2(1.0, 0.55),
			Vector2(0.988, 0.80), Vector2(0.955, 0.93), Vector2(lerpf(wulst, 1.0, 0.45), 1.0),
			Vector2(wulst, 0.90)]
	for j in reifen.size() - 1:
		var p0: Vector2 = reifen[j]
		var p1: Vector2 = reifen[j + 1]
		# UV.y: 1..2 Laufflaeche quer, 3..4 Flanke vom Wulst zur Schulter, 0 ohne Zeichnung.
		var lauf := p0.x > 0.95 and p1.x > 0.95
		var v0 := 1.5 + p0.y * 0.5 if lauf else 3.0 + (p0.x - wulst) / (1.0 - wulst)
		var v1 := 1.5 + p1.y * 0.5 if lauf else 3.0 + (p1.x - wulst) / (1.0 - wulst)
		for k in SEG:
			var ecken := []
			for e: Array in [[p0, k, v0], [p0, k + 1, v0], [p1, k + 1, v1], [p1, k, v1]]:
				var q: Vector2 = e[0]
				ecken.append([_polar(q.x * r, TAU * float(e[1] % SEG) / SEG, q.y * h * s),
						Vector2(float(e[1]) / SEG, e[2])])
			var mitte: Vector3 = (ecken[0][0] + ecken[2][0]) * 0.5
			for tri: Array in [[0, 1, 2], [0, 2, 3]]:
				var a: Vector3 = ecken[tri[0]][0]
				var u: Vector3 = ecken[tri[1]][0]
				var v: Vector3 = ecken[tri[2]][0]
				if (v - a).cross(u - a).dot(mitte) < 0.0:
					tri = [tri[0], tri[2], tri[1]]
				for i: int in tri:
					st.set_uv2(Vector2(TEIL_GUMMI, 0))
					st.set_uv(ecken[i][1])
					st.add_vertex(ecken[i][0])
	st.set_uv(Vector2.ZERO)
	# Felgenhorn, Fase, Bett und dunkle Rueckwand.
	st.set_smooth_group(2)
	_drehflaeche(st, Vector2(0.675 * fg * r, 0.90 * h * s), Vector2(0.655 * fg * r, 0.97 * h * s), SEG, TEIL_FELGE, 2, s)
	_drehflaeche(st, Vector2(0.655 * fg * r, 0.97 * h * s), Vector2(0.635 * fg * r, 0.93 * h * s), SEG, TEIL_FELGE, 2, s)
	_drehflaeche(st, Vector2(0.635 * fg * r, 0.93 * h * s), Vector2(0.615 * fg * r, 0.70 * h * s), SEG, TEIL_FELGE, 1)
	st.set_smooth_group(4)
	_drehflaeche(st, Vector2(0.615 * fg * r, 0.70 * h * s), Vector2(0.60 * fg * r, -0.2 * h * s), SEG, TEIL_FLANKE, 1)
	st.set_smooth_group(-1)
	_drehflaeche(st, Vector2(0.60 * fg * r, -0.2 * h * s), Vector2(0.0, -0.2 * h * s), 24, TEIL_INNEN, 2, s)
	var anzahl := _speichen(modell)
	var nutz := modell in ["bus", "lkw", "stadtbus", "transporter"]
	var halb_innen := 0.30 / float(anzahl) * r
	var halb_aussen := (0.62 if nutz else 0.36) / float(anzahl) * fg * r
	const STUFEN := 4
	for k in anzahl:
		var w := TAU * float(k) / anzahl
		if modell in ["limousine", "super"]:
			w += 0.145 if k % 2 == 0 else -0.145
		var laengs := Vector3(cos(w), sin(w), 0)
		var quer := Vector3(-sin(w), cos(w), 0)
		var alt := []
		for stufe in STUFEN + 1:
			var t := float(stufe) / STUFEN
			var mitte := laengs * lerpf(0.13, 0.625, t) * fg * r
			var halb := lerpf(halb_innen, halb_aussen, t * t)
			# Schuessel: an der Nabe tief, erst zum Horn hin nach aussen gezogen.
			var z := lerpf(0.66, 0.92, 1.0 - (1.0 - t) * (1.0 - t)) * h
			var ring := []
			for q: Vector2 in [Vector2(-1, -0.030), Vector2(-1, -0.006), Vector2(-0.66, 0),
					Vector2(0.66, 0), Vector2(1, -0.006), Vector2(1, -0.030)]:
				ring.append(mitte + quer * q.x * halb + Vector3(0, 0, (z + q.y) * s))
			if stufe > 0:
				for j in 5:
					var rand := j == 0 or j == 4
					st.set_smooth_group(-1 if rand else 3)
					_viereck(st, alt[j], alt[j + 1], ring[j + 1], ring[j],
							quer * (-1.0 if j == 0 else 1.0) if rand else Vector3(0, 0, s),
							TEIL_FLANKE if rand else TEIL_FELGE)
			alt = ring
	# Nabe, Schrauben und Deckel.
	st.set_smooth_group(-1)
	var nabe := 0.20 * fg * r
	_drehflaeche(st, Vector2(nabe, 0.45 * h * s), Vector2(nabe, 0.67 * h * s), 20, TEIL_FLANKE, 0)
	_drehflaeche(st, Vector2(nabe, 0.67 * h * s), Vector2(nabe * 0.9, 0.70 * h * s), 20, TEIL_FELGE, 2, s)
	_drehflaeche(st, Vector2(nabe * 0.9, 0.70 * h * s), Vector2(0.0, 0.70 * h * s), 20, TEIL_FELGE, 2, s)
	_drehflaeche(st, Vector2(nabe * 0.44, 0.70 * h * s), Vector2(nabe * 0.40, 0.80 * h * s), 14, TEIL_FLANKE, 0)
	_drehflaeche(st, Vector2(nabe * 0.40, 0.80 * h * s), Vector2(0.0, 0.82 * h * s), 14, TEIL_FLANKE, 2, s)
	var schrauben := 8 if nutz else 5
	for k in schrauben:
		var ort := _polar(nabe * 0.68, TAU * (k + 0.5) / schrauben, 0.70 * h * s)
		var kopf := ort + Vector3(0, 0, 0.007 * s)
		for e in 6:
			var a := _polar(0.0105, TAU * e / 6.0, 0)
			var c := _polar(0.0105, TAU * (e + 1) / 6.0, 0)
			_viereck(st, ort + a, ort + c, kopf + c, kopf + a, a + c, TEIL_FLANKE)
			_dreieck(st, kopf + a, kopf + c, kopf, Vector3(0, 0, s), TEIL_SCHEIBE)
	var netz := ArrayMesh.new()
	_anfuegen(netz, st, _radmaterial(modell))
	return netz


## Bremsscheibe und Bremssattel hinter der Felge: dreht nicht mit, lenkt aber.
static func bremse_netz(modell := "klein", nr := 0, links := false) -> ArrayMesh:
	var p := _profil(modell)
	var schluessel := "bremse|%s|%d|%s" % [modell, nr, links]
	if _rad_cache.has(schluessel):
		return _rad_cache[schluessel]
	if p.get("einspurig", false):
		_rad_cache[schluessel] = _zweirad_bremse(modell, _radius(p, nr), nr)
		return _rad_cache[schluessel]
	var r := _radius(p, nr)
	var s := -1.0 if links else 1.0
	var h := RAD_BREITE * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var fg := (0.77 if modell in ["sport", "super", "renn"] else 0.72) / 0.67
	_drehflaeche(st, Vector2(0.55 * fg * r, 0.25 * h * s), Vector2(0.20 * r, 0.25 * h * s), 20,
			TEIL_SCHEIBE, 2, s)
	_drehflaeche(st, Vector2(0.55 * fg * r, 0.05 * h * s), Vector2(0.55 * fg * r, 0.25 * h * s),
			20, TEIL_SCHEIBE, 0)
	# Sattel hinten oben ueber der Scheibe, ihrer Rundung folgend (zwei schraege Kloetze).
	for k in 2:
		var w := 2.15 + 0.32 * k
		var mitte := _polar(0.50 * fg * r, w, (0.25 * h + 0.012) * s)
		_quader(st, Transform3D(Basis(Vector3.BACK, w), mitte),
				Vector3(0.13 * r, 0.17 * r, 0.048), TEIL_SATTEL)
	var netz := ArrayMesh.new()
	_anfuegen(netz, st, _radmaterial(modell))
	_rad_cache[schluessel] = netz
	return netz


## Zweirad-Rad: schmaler Reifen, Felgenring; Motorrad fuenf Speichen aus Guss, Fahrrad
## 28 duenne Drahtspeichen; durchsichtig (keine Rueckwand). Achse entlang Z.
static func _zweirad_rad(modell: String, r: float) -> ArrayMesh:
	var rad := modell == "fahrrad"
	var h := 0.019 if rad else (0.062 if modell == "roller" else 0.085)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var wulst := 0.90 if rad else 0.66
	var reifen := [Vector2(wulst, -0.9), Vector2(lerpf(wulst, 1.0, 0.5), -1.0), Vector2(0.99, -0.7),
			Vector2(1.0, 0.0), Vector2(0.99, 0.7), Vector2(lerpf(wulst, 1.0, 0.5), 1.0),
			Vector2(wulst, 0.9)]
	for j in reifen.size() - 1:
		_drehflaeche(st, Vector2(reifen[j].x * r, reifen[j].y * h),
				Vector2(reifen[j + 1].x * r, reifen[j + 1].y * h), 28, TEIL_GUMMI, 0)
	st.set_smooth_group(-1)
	var ring := wulst - 0.02
	for s in [1.0, -1.0]:
		_drehflaeche(st, Vector2(wulst * r, 0.8 * h * s), Vector2(ring * r, 0.8 * h * s), 28,
				TEIL_FELGE, 2, s)
	_drehflaeche(st, Vector2(ring * r, 0.8 * h), Vector2(ring * r, -0.8 * h), 28, TEIL_FELGE, 1)
	var nabe := 0.06 * r if rad else 0.16 * r
	_drehflaeche(st, Vector2(nabe, 1.4 * h), Vector2(nabe, -1.4 * h), 10, TEIL_FELGE, 0)
	if rad:
		# Drahtspeichen, abwechselnd zu beiden Nabenflanschen gekreuzt.
		for k in 28:
			var w := TAU * float(k) / 28.0
			var zs := 1.2 * h * (1.0 if k % 2 == 0 else -1.0)
			var a := _polar(nabe, w + 0.25 * (1.0 if k % 2 == 0 else -1.0), zs)
			var b := _polar(ring * r, w, 0.0)
			var quer := Vector3(0, 0, 0.0016)
			var seit := (b - a).cross(Vector3(0, 0, 1)).normalized() * 0.0016
			_viereck(st, a - seit, b - seit, b + seit, a + seit, Vector3(0, 0, 1), TEIL_FELGE)
			_viereck(st, a - seit, b - seit, b + seit, a + seit, Vector3(0, 0, -1), TEIL_FELGE)
			_viereck(st, a - quer, b - quer, b + quer, a + quer, seit, TEIL_FELGE)
	else:
		var anzahl := 8 if modell=="tourer" else (4 if modell=="roller" else 5)
		for k in anzahl:
			var w := TAU * float(k) / anzahl
			for s in [1.0, -1.0]:
				var e := [_polar(nabe, w - 0.22, 0.5 * h * s), _polar(nabe, w + 0.22, 0.5 * h * s),
						_polar(ring * r, w + 0.07, 0.3 * h * s), _polar(ring * r, w - 0.07, 0.3 * h * s)]
				_viereck(st, e[0], e[1], e[2], e[3], Vector3(0, 0, s), TEIL_FELGE)
	var netz := ArrayMesh.new()
	_anfuegen(netz, st, _radmaterial(modell))
	return netz


## Zweirad-Bremse: Motorrad mit grosser Scheibe und Sattel (vorn beidseitig), Fahrrad nur
## eine kleine Nabenbremse.
static func _zweirad_bremse(modell: String, r: float, nr: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	if modell == "fahrrad":
		_drehflaeche(st, Vector2(0.09 * r, 0.03), Vector2(0.09 * r, -0.03), 10, TEIL_SCHEIBE, 0)
	else:
		var seiten := [1.0, -1.0] if nr == 0 else [1.0]
		for s in seiten:
			var z: float = 0.075 * s
			_drehflaeche(st, Vector2(0.52 * r, z), Vector2(0.24 * r, z), 20, TEIL_SCHEIBE, 2, s)
			var w := 2.3 if nr == 0 else 3.9
			_quader(st, Transform3D(Basis(Vector3.BACK, w), _polar(0.48 * r, w, z + 0.02 * s)),
					Vector3(0.1, 0.17, 0.04), TEIL_SATTEL)
	var netz := ArrayMesh.new()
	_anfuegen(netz, st, _radmaterial(modell))
	return netz


## Gibt es dieses Modell als Zweirad?
static func ist_einspurig(modell: String) -> bool:
	return bool(_profil(modell).get("einspurig", false))


const TEIL_GUMMI := 0
const TEIL_FELGE := 1
const TEIL_SCHEIBE := 2
const TEIL_SATTEL := 3
const TEIL_INNEN := 4
const TEIL_FLANKE := 17   ## dunkel lackierte Flanken von Speichen, Bett und Schrauben


static func _radius(p: Dictionary, nr: int) -> float:
	var raeder: Array = p["raeder"]
	return float(raeder[mini(nr, raeder.size() - 1)]["r"])


static func _polar(radius: float, winkel: float, z: float) -> Vector3:
	return Vector3(cos(winkel) * radius, sin(winkel) * radius, z)


## Ein Dreieck mit der Vorderseite in Richtung "aussen" (Godot: Vorderseite im Uhrzeigersinn).
static func _dreieck(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, aussen: Vector3,
		teil: int) -> void:
	if (c - a).cross(b - a).dot(aussen) < 0.0:
		var t := b
		b = c
		c = t
	for v in [a, b, c]:
		if teil >= 0:   # -1: Flaeche ohne UV2 (Lack)
			st.set_uv2(Vector2(teil, 0))
		st.add_vertex(v)


static func _viereck(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		aussen: Vector3, teil: int) -> void:
	_dreieck(st, a, b, c, aussen, teil)
	_dreieck(st, a, c, d, aussen, teil)


## Drehflaeche um die Z-Achse zwischen zwei Profilpunkten (Radius, z). Vorderseite:
## 0 vom Ursprung weg, 1 zur Achse hin, 2 in Richtung z * vorz.
static func _drehflaeche(st: SurfaceTool, p0: Vector2, p1: Vector2, segmente: int, teil: int,
		art: int, vorz := 1.0) -> void:
	for k in segmente:
		var w0 := TAU * float(k) / segmente
		var w1 := TAU * float(k + 1) / segmente
		var a := _polar(p0.x, w0, p0.y)
		var b := _polar(p0.x, w1, p0.y)
		var c := _polar(p1.x, w1, p1.y)
		var d := _polar(p1.x, w0, p1.y)
		var mitte := (a + b + c + d) * 0.25
		var aussen := mitte
		if art == 1:
			aussen = -Vector3(mitte.x, mitte.y, 0.0)
		elif art == 2:
			aussen = Vector3(0, 0, vorz)
		if p0.x < 0.001 or p1.x < 0.001:
			_dreieck(st, a if p0.x > 0.001 else d, b if p0.x > 0.001 else c,
					d if p0.x > 0.001 else a, aussen, teil)
		else:
			_viereck(st, a, b, c, d, aussen, teil)


## Quader mit Vorderseiten nach aussen.
static func _quader(st: SurfaceTool, t: Transform3D, groesse: Vector3, teil: int) -> void:
	var g := groesse * 0.5
	for achse in 3:
		for vz in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[achse] = vz
			var u := Vector3.ZERO
			var v := Vector3.ZERO
			u[(achse + 1) % 3] = 1.0
			v[(achse + 2) % 3] = 1.0
			var m := n * g[achse]
			var du := u * g[(achse + 1) % 3]
			var dv := v * g[(achse + 2) % 3]
			_viereck(st, t * (m - du - dv), t * (m + du - dv), t * (m + du + dv),
					t * (m - du + dv), t.basis * n, teil)


## Material fuer Rad und Bremse: Felgenfarbe aus der Zeichnung (Mittel um die Radmitte),
## Bremssattel bei Sportlern rot.
static func _radmaterial(modell: String) -> ShaderMaterial:
	var schluessel := "material|" + modell
	if _rad_cache.has(schluessel):
		return _rad_cache[schluessel]
	var m := ShaderMaterial.new()
	m.shader = AUTO_SHADER
	m.set_shader_parameter("rad_teile", true)
	m.set_shader_parameter("felge_farbe", _felgenfarbe(modell))
	var sportlich := modell in ["sport", "super", "renn"]
	m.set_shader_parameter("sattel_farbe",
			Vector3(0.75, 0.05, 0.03) if sportlich else Vector3(0.25, 0.25, 0.26))
	# Innenraum: Leder oder Stoff je Modell.
	var innen := {"limousine": Vector3(0.34, 0.28, 0.21), "kombi": Vector3(0.14, 0.14, 0.15),
			"sport": Vector3(0.30, 0.04, 0.03), "super": Vector3(0.36, 0.20, 0.10),
			"renn": Vector3(0.04, 0.04, 0.045), "bus": Vector3(0.12, 0.13, 0.16)}
	m.set_shader_parameter("innen_farbe", innen.get(modell, Vector3(0.09, 0.09, 0.10)))
	_rad_cache[schluessel] = m
	return m


static func _felgenfarbe(modell: String) -> Vector3:
	if Motorraeder.TYPEN.has(modell):
		return Vector3(0.135,0.144,0.16) if modell=="motorrad" else Vector3(0.48,0.49,0.48)
	if Flotte.TYPEN.has(modell):
		return Vector3(0.47,0.49,0.51)
	var tex := _textur(modell, "seite")
	var p := _profil(modell)
	if tex == null or p.is_empty():
		return Vector3(0.62, 0.63, 0.65)
	var bild := tex.get_image()
	if bild == null:
		return Vector3(0.62, 0.63, 0.65)
	if bild.is_compressed():
		bild.decompress()
	var rad: Dictionary = p["raeder"][0]
	var hoehe: float = p.get("seite_hoehe", 1.59)
	var r: float = rad["r"]
	var mx := float(rad["u"]) * bild.get_width()
	var my := (1.0 - r / hoehe) * bild.get_height()
	var px_je_m := bild.get_height() / hoehe
	var summe := Vector3.ZERO
	var n := 0
	for k in 48:
		var w := TAU * float(k) / 48.0
		for rr in [0.3, 0.4, 0.5]:
			var x := int(mx + cos(w) * rr * r * px_je_m)
			var y := int(my + sin(w) * rr * r * px_je_m)
			if x < 0 or y < 0 or x >= bild.get_width() or y >= bild.get_height():
				continue
			var c := bild.get_pixel(x, y)
			summe += Vector3(c.r, c.g, c.b)
			n += 1
	if n == 0:
		return Vector3(0.62, 0.63, 0.65)
	# Etwas heller als gemittelt: zwischen den Speichen liegt Dunkles mit im Mittel.
	var c := (summe / n * 1.35).clamp(Vector3.ZERO, Vector3.ONE)
	# Nie ganz schwarz: auch dunkle Felgen sind lackiertes Metall mit Glanz.
	var hell := (c.x + c.y + c.z) / 3.0
	if hell < 0.28:
		c += Vector3.ONE * (0.28 - hell)
	return c


static func _textur(modell: String, ansicht: String) -> Texture2D:
	var pfad := "res://texturen/auto_%s.png" % ansicht if modell == "klein" \
			else "res://texturen/auto_%s_%s.png" % [modell, ansicht]
	return load(pfad) if ResourceLoader.exists(pfad) else null


static func _material(farbe: Color, lackiert := false, instanziert := false, glas := false,
		rauheit := 0.4, metall := 0.0, leuchten := Vector3.ZERO, shader: Shader = AUTO_SHADER) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("farbe", Vector3(farbe.r, farbe.g, farbe.b))
	m.set_shader_parameter("lackiert", lackiert)
	m.set_shader_parameter("instanziert", instanziert)
	m.set_shader_parameter("glas", glas)
	m.set_shader_parameter("rauheit", rauheit)
	m.set_shader_parameter("metall", metall)
	m.set_shader_parameter("leuchten", leuchten)
	return m


## Querschnitt an einer Stelle: 10 Punkte der rechten Haelfte (Seite, Hoehe), von der Mitte
## unten ueber Schwelle, Radlauf, Tuer, Schulter, Fensterband und Dach bis zur Dachmitte.
## bogen: Hoehe des Radlaufs an dieser Stelle (Punkt 3).
static func _halbring(dach: float, breite: float, schwelle: float, gurt: float,
		bogen: float) -> Array:
	var top := maxf(dach, schwelle + 0.3)
	var gurtlinie := minf(top, gurt)
	var kabine := clampf((top - gurtlinie - 0.02) / 0.12, 0.0, 1.0)
	var hp := []
	hp.append(Vector2(0.0, schwelle))
	hp.append(Vector2(breite * 0.9, schwelle))
	hp.append(Vector2(breite, schwelle + 0.14))
	hp.append(Vector2(breite, clampf(bogen, schwelle + 0.16, gurtlinie - 0.12)))
	hp.append(Vector2(breite, gurtlinie - 0.1))
	hp.append(Vector2(breite * 0.96, gurtlinie))
	# Ohne Kabine (Haube, Heck): flach gewoelbt; mit Kabine: einziehende Seitenwand.
	hp.append(Vector2(lerpf(breite * 0.88, breite * 0.86, kabine),
			lerpf(top, gurtlinie + 0.03, kabine)))
	hp.append(Vector2(lerpf(breite * 0.78, breite * 0.76, kabine),
			lerpf(top + 0.005, top - 0.07, kabine)))
	hp.append(Vector2(lerpf(breite * 0.68, breite * 0.68, kabine), top + 0.01 * (1.0 - kabine)))
	hp.append(Vector2(0.0, top + 0.025 * (1.0 - kabine)))
	return hp


## Fernmodell eines geparkten Wagens. Silhouette, Achsstand, Lack und Scheiben
## stammen aus demselben Profil und derselben Zeichnung wie in der Nahansicht.
static func parkferne(modell: String) -> ArrayMesh:
	var key := "parkferne/" + modell
	if not _cache.has(key):
		var profil := _profil(modell)
		if Motorraeder.TYPEN.has(modell):
			var fern := Motorraeder.new().baue(modell,Color.WHITE,true,true)
			_zweiradraeder(fern,modell,radlagen(modell))
			_cache[key] = fern
			return fern
		if Flotte.TYPEN.has(modell) or profil.is_empty() or ist_einspurig(modell):
			return netz(Color.WHITE, true, modell)
		_cache[key] = _karosserie(Color.WHITE, true, profil, modell, true, true)
	return _cache[key]


static func _karosserie(lack: Color, instanziert: bool, p: Dictionary, modell: String,
		mit_raedern: bool, ferne := false) -> ArrayMesh:
	var laenge: float = p["laenge"]
	var dach: Array = p["dach"]
	var breiten: Array = p["halbe_breite"]
	# Geparkte Autos (Hunderte, instanziert) mit jedem zweiten Schnitt: halb so viele Dreiecke,
	# auf Abstand nicht zu unterscheiden.
	if instanziert:
		dach = _jeder_zweite(dach)
		breiten = _jeder_zweite(breiten)
	if ferne:
		dach = _jeder_zweite(dach)
		breiten = _jeder_zweite(breiten)
	var n := dach.size()
	var schwelle: float = p["schwelle"]
	var gurt: float = p["gurt"]
	var seite: Array = p["seitenfenster"]
	var wind: Array = p["windschutz"]
	var heck: Array = p["heckscheibe"]
	# Radlaeufe: Mitte (x) und Radius je Rad; dort bleibt die Flanke offen, der Bogen folgt
	# dem Rad mit etwas Luft.
	var laeufe: Array = []
	for rad: Dictionary in p["raeder"]:
		laeufe.append(Vector2((0.5 - float(rad["u"])) * laenge, float(rad["r"]) * 1.12))
	# Gitter der Punkte: Schnitt i, Ringpunkt j. Vorne liegt u = 0 (Fahrtrichtung +X).
	var gitter: Array = []
	var halbringe: Array = []
	for i in n:
		var u := float(i) / float(n - 1)
		var x := (0.5 - u) * laenge
		var bogen := float(p["raeder"][0]["r"]) * 2.0 + 0.06
		for l: Vector2 in laeufe:
			var dx := absf(x - l.x)
			# Auch der letzte Schnitt am Radlauf muss unten am Bogen
			# enden. Sonst springt die Kante wieder auf die volle Reifenhoehe.
			if dx <= l.y + 0.5 * laenge / float(n - 1):
				bogen = l.y / 1.12 + sqrt(maxf(0.0, l.y * l.y - dx * dx))
		# Den Umriss der Vorlage an der Schulter halten, darunter das Blech
		# einziehen. Die Woelbung der Radhaeuser folgt den echten Achsen.
		var sport := modell in ["sport","renn","super"]
		var breite := maxf(breiten[i],0.25)
		var muskel := 0.0
		for rad: Vector2 in laeufe:
			muskel = maxf(muskel, 1.0-smoothstep(rad.y*0.64,rad.y*1.78,absf(x-rad.x)))
		var hp := _halbring(dach[i], breite, schwelle, gurt, bogen)
		var auszug := (0.039 if sport else 0.022) * muskel
		hp[2].x += auszug - 0.028
		hp[3].x += auszug
		hp[4].x += 0.013
		hp[5].x += 0.015
		if float(dach[i]) > gurt + 0.12:
			var einzug := 0.062 if sport else (-0.066 if modell == "bus" else 0.018)
			hp[7].x -= einzug
			hp[8].x -= einzug
			hp[8].y -= 0.023
			if modell == "bus":
				# Kastenwagen: Flanke ohne Absatz bis ans Dach, nur leicht eingezogen.
				hp[6].x = breite*0.965
				hp[7].x = breite*0.905
				hp[8].x = breite*0.77
		elif u < 0.31 and modell != "bus":
			# Lichtkante entlang der Haube, nach vorne weich auslaufend.
			hp[7].y += 0.026*smoothstep(0.0,0.11,u)*(1.0-smoothstep(0.21,0.31,u))
		halbringe.append(hp)
		var ring := PackedVector3Array()
		for k in 10:
			ring.append(Vector3(x, hp[k].y, hp[k].x))
		for k in range(8, 0, -1):
			ring.append(Vector3(x, hp[k].y, -hp[k].x))
		gitter.append(ring)
	# Mit Zeichnung kommen die Scheiben aus der Textur (der Shader macht sie glatt); eine
	# eigene Glasflaeche gibt es nur ohne.
	var mit_zeichnung := _textur(modell, "seite") != null
	var lackflaeche := SurfaceTool.new()
	var glasflaeche := SurfaceTool.new()
	var unterbau := SurfaceTool.new()
	# Mit Zeichnung: das Glashaus (Fensterband, Dachkante, Scheiben vorn und hinten) ist eine
	# eigene, leicht eingesetzte Flaeche; die Glasmaske macht dort Scheiben durchsichtig, Saeulen
	# und Rahmen bleiben deckend.
	var scheiben := SurfaceTool.new()
	for st in [lackflaeche, glasflaeche, unterbau, scheiben]:
		(st as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	# Weg ueber das Dach: daran misst der Shader die Scheibenhoehe, auch an steilen Hecks.
	var weg := PackedFloat32Array([0.0])
	for i in range(1, n):
		weg.append(weg[i-1]+Vector2(laenge/float(n-1),float(dach[i])-float(dach[i-1])).length())
	for i in n - 1:
		var u := float(i) / float(n - 1)
		var kabine: bool = dach[i] > minf(dach[i], gurt) + 0.1
		var seitenglas: bool = kabine and u >= seite[0] and u <= seite[1]
		var frontglas: bool = kabine and ((u >= wind[0] and u <= wind[1]) \
				or (u >= heck[0] and u <= heck[1]))
		var xm := (0.5 - (float(i) + 0.5) / float(n - 1)) * laenge
		var im_radlauf := false
		for l: Vector2 in laeufe:
			im_radlauf = im_radlauf or absf(xm - l.x) < l.y
		if im_radlauf and not ferne:
			# Dunkler Falz am Kotfluegel, direkt am Blech entlang.
			# Mit dem Unterbau gebuendelt, kein eigener Zeichenaufruf.
			for punkt in [3, RING - 3]:
				var a: Vector3 = gitter[i][punkt]
				var b: Vector3 = gitter[i+1][punkt]
				var seite_rad := Vector3.BACK * signf(a.z)
				var lippe := seite_rad * 0.009 + Vector3.DOWN * 0.019
				_viereck(unterbau,a,b,b+lippe,a+lippe,seite_rad,-1)
		for j in RING:
			var halb := j if j <= 8 else 17 - j
			var ziel := lackflaeche
			if halb == 0:
				ziel = unterbau
			elif (halb == 1 or halb == 2) and im_radlauf:
				continue   # Radlauf: offen, dahinter das Rad und die dunkle Radhausschale
			elif halb == 6 and seitenglas and not mit_zeichnung:
				ziel = glasflaeche
			elif (halb == 7 or halb == 8) and frontglas and not mit_zeichnung:
				ziel = glasflaeche
			var eingesetzt := mit_zeichnung and not ferne and kabine \
					and (halb == 6 or halb == 7 or (halb == 8 and frontglas))
			if modell == "bus" and u > 0.5 and float(dach[i+1]) < gurt+0.1:
				eingesetzt = false   # unter den Heckscheiben: Tuerblech
			if eingesetzt:
				ziel = scheiben
			var j2 := (j + 1) % RING
			var a0: Vector3 = gitter[i][j]
			var a1: Vector3 = gitter[i][j2]
			var b0: Vector3 = gitter[i + 1][j]
			var b1: Vector3 = gitter[i + 1][j2]
			for tri in [[a0, b0, a1], [a1, b0, b1]]:
				for v: Vector3 in tri:
					# Gemeinsame Naht von Lack und Glas. Separate Verschiebungen
					# pro Dreieck erzeugten Lichtspalte an den Scheiben.
					if eingesetzt:
						var schnitt := i if (v == a0 or v == a1) else i + 1
						var rand_z: float = (halbringe[schnitt][7] as Vector2).x
						ziel.set_uv(Vector2(absf(v.z)/maxf(rand_z,0.1),0.0 if halb == 6 else 1.0))
						ziel.set_uv2(Vector2(rand_z,weg[schnitt]))
					ziel.add_vertex(v)
	# Bug und Heck schliessen: Faecher zum Mittelpunkt.
	for ende in [0, n - 1]:
		var ring: PackedVector3Array = gitter[ende]
		var mitte := Vector3.ZERO
		for v in ring:
			mitte += v
		mitte /= ring.size()
		for j in RING:
			var a := ring[j]
			var b := ring[(j + 1) % RING]
			var tri := [a, b, mitte] if ende == 0 else [b, a, mitte]
			for v: Vector3 in tri:
				lackflaeche.add_vertex(v)
	var netz := ArrayMesh.new()
	var lackmaterial := _material(lack, true, instanziert, false, 0.3)
	_zeichnung_zuweisen(lackmaterial, p, modell)
	lackmaterial.set_shader_parameter("eigene_scheiben", mit_zeichnung and not ferne)
	_anfuegen(netz, lackflaeche, lackmaterial)
	if not mit_zeichnung:
		_anfuegen(netz, glasflaeche, _material(Color(0.02, 0.03, 0.04), false, false, true))
	_anfuegen(netz, unterbau, _material(Color(0.02, 0.02, 0.022), false, false, false, 0.9))
	if ferne:
		_fernraeder(netz, modell)
		return netz
	if mit_zeichnung:
		var glasmaterial := _material(lack, true, instanziert, false, 0.3, 0.0, Vector3.ZERO, GLAS_SHADER)
		_zeichnung_zuweisen(glasmaterial, p, modell)
		glasmaterial.set_shader_parameter("eigene_scheiben", true)
		glasmaterial.set_shader_parameter("glashaus", true)
		# Die Scheiben enden dort, wo das Glashaus auf die Guertellinie trifft.
		var erster := n - 1
		var letzter := 0
		for i in n:
			if float(dach[i]) > gurt + 0.1:
				erster = mini(erster, i)
				letzter = maxi(letzter, i)
		var marken := Vector4()
		var grenzen := [maxf(float(wind[0])*(n-1),erster), float(wind[1])*(n-1),
				float(heck[0])*(n-1), minf(float(heck[1])*(n-1),letzter+1)]
		for k in 4:
			var ort: float = clampf(grenzen[k],0.0,n-1.001)
			marken[k] = lerpf(weg[int(ort)],weg[int(ort)+1],ort-floorf(ort))
		if modell == "bus":
			# Die Hecktueren stehen fast senkrecht: Scheiben nach der Hoehe einpassen.
			for k in 2:
				var ziel_y: float = [2.06,1.40][k]
				for i in range(int(0.85*n),n-1):
					if float(dach[i]) >= ziel_y and float(dach[i+1]) < ziel_y:
						marken[2+k] = lerpf(weg[i],weg[i+1],inverse_lerp(float(dach[i]),float(dach[i+1]),ziel_y))
		glasmaterial.set_shader_parameter("scheibenweg", marken)
		_innenraum(netz, p, modell, halbringe, dach, gitter)
		_anfuegen(netz, scheiben, glasmaterial)
	_raeder_und_licht(netz, p, halbringe, modell, mit_raedern)
	return netz


static func _fernraeder(netz: ArrayMesh, modell: String) -> void:
	var rad := SurfaceTool.new()
	rad.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGMENTE := 12
	for lage: Vector4 in radlagen(modell):
		var mitte := Vector3(lage.x, lage.y, lage.z)
		var aussen := Vector3(0, 0, signf(lage.z))
		var deckel := mitte + aussen * RAD_BREITE * 0.5
		var innen := mitte - aussen * RAD_BREITE * 0.5
		for i in SEGMENTE:
			var a := _polar(lage.w, TAU * i / SEGMENTE, 0)
			var b := _polar(lage.w, TAU * (i+1) / SEGMENTE, 0)
			_viereck(rad, deckel+a, innen+a, innen+b, deckel+b, a+b, 0)
			_viereck(rad, deckel+a, deckel+b, deckel+b*0.56, deckel+a*0.56, aussen, 0)
			_dreieck(rad, deckel, deckel+a*0.56, deckel+b*0.56, aussen, 1)
	_anfuegen(netz, rad, _radmaterial(modell))


## Zweirad: der Rahmen als Scheibe mit den Umrissen der Seitenansicht (Ober- und Unterkante je
## Schnitt, schmal; der Shader schneidet den weissen Grund aus, so bleiben nur Rohre, Tank,
## Motor, Sitz), ueber den Raedern offen; dazu Gabel, Schwinge bzw. Streben und Lenker als
## Rohre, vorn und hinten die Raeder (bei geparkten fest eingebaut).
static func _zweirad(lack: Color, instanziert: bool, p: Dictionary, modell: String,
		mit_raedern: bool) -> ArrayMesh:
	if Motorraeder.TYPEN.has(modell):
		var motor := Motorraeder.new().baue(modell,lack,instanziert)
		if mit_raedern:
			_zweiradraeder(motor,modell,radlagen(modell))
		return motor
	var laenge: float = p["laenge"]
	var dach: Array = p["dach"]
	var unten: Array = p["unten"]
	var breiten: Array = p["halbe_breite"]
	var n := dach.size()
	var rad := modell == "fahrrad"
	var hoechstbreite := 0.03 if rad else 0.2
	var lagen := radlagen(modell)
	var rahmen := SurfaceTool.new()
	rahmen.begin(Mesh.PRIMITIVE_TRIANGLES)
	var schnitte: Array = []
	for i in n:
		var x := (0.5 - float(i) / float(n - 1)) * laenge
		var y0 := float(unten[i])
		for l: Vector4 in lagen:
			var dx := absf(x - l.x)
			if dx < l.w:
				y0 = maxf(y0, l.y + sqrt(l.w * l.w - dx * dx) + 0.01)
		var y1 := maxf(float(dach[i]), y0)
		var b := clampf(float(breiten[i]), 0.012, hoechstbreite)
		schnitte.append([Vector3(x, y0, -b), Vector3(x, y0, b), Vector3(x, y1, b), Vector3(x, y1, -b)])
	for i in n - 1:
		var a: Array = schnitte[i]
		var c: Array = schnitte[i + 1]
		if (a[2] as Vector3).y - (a[1] as Vector3).y < 0.005 and (c[2] as Vector3).y - (c[1] as Vector3).y < 0.005:
			continue
		# rechts (+Z), links (-Z), oben, unten
		_viereck(rahmen, a[1], c[1], c[2], a[2], Vector3(0, 0, 1), -1)
		_viereck(rahmen, a[0], c[0], c[3], a[3], Vector3(0, 0, -1), -1)
		_viereck(rahmen, a[3], c[3], c[2], a[2], Vector3.UP, -1)
		_viereck(rahmen, a[0], c[0], c[1], a[1], Vector3.DOWN, -1)
	for ende in [0, n - 1]:
		var q: Array = schnitte[ende]
		_viereck(rahmen, q[0], q[1], q[2], q[3], Vector3(1.0 if ende == 0 else -1.0, 0, 0), -1)
	var netz := ArrayMesh.new()
	var lackmaterial := _material(lack, true, instanziert, false, 0.3, 0.0, Vector3.ZERO, ZWEIRAD_SHADER)
	_zeichnung_zuweisen(lackmaterial, p, modell)
	lackmaterial.set_shader_parameter("ausschneiden", true)
	_anfuegen(netz, rahmen, lackmaterial)
	# Rohre: Gabel (Motorrad gold), Schwinge/Streben, Lenker mit Griffen.
	var rohre := SurfaceTool.new()
	rohre.begin(Mesh.PRIMITIVE_TRIANGLES)
	rohre.set_smooth_group(0)
	var vorn: Vector4 = lagen[0]
	var hinten: Vector4 = lagen[1]
	var lenker: Dictionary = p["lenker"]
	var x_lenker := (0.5 - float(lenker["u"])) * laenge
	var y_lenker := float(lenker["hoehe"])
	var gabel_oben := Vector3(lerpf(vorn.x, x_lenker, 0.85), lerpf(vorn.y, y_lenker, 0.85), 0.0)
	var gabel_z := 0.045 if rad else 0.09
	for s in [1.0, -1.0]:
		_rohr(rohre, Vector3(vorn.x, vorn.y, s * gabel_z), gabel_oben + Vector3(0, 0, s * gabel_z),
				0.012 if rad else 0.025, TEIL_SATTEL if not rad else TEIL_FELGE)
		var schwinge_vorn := Vector3(hinten.x + (0.42 if rad else 0.55), (0.3 if rad else 0.42), 0.0)
		_rohr(rohre, Vector3(hinten.x, hinten.y, s * gabel_z), schwinge_vorn + Vector3(0, 0, s * 0.03),
				0.011 if rad else 0.03, TEIL_INNEN)
		if rad:
			# Sitzstreben vom Hinterrad zum Sattelrohr.
			var sitz: Dictionary = p["sitz"]
			var x_sitz := (0.5 - float(sitz["u"])) * laenge
			_rohr(rohre, Vector3(hinten.x, hinten.y, s * gabel_z),
					Vector3(x_sitz + 0.08, float(sitz["hoehe"]) - 0.2, s * 0.015), 0.009, TEIL_FELGE)
	var halb_l := float(lenker["breite"]) * 0.5
	_rohr(rohre, Vector3(x_lenker, y_lenker - 0.02, -halb_l), Vector3(x_lenker, y_lenker - 0.02, halb_l),
			0.012 if rad else 0.014, TEIL_INNEN)
	for s in [1.0, -1.0]:
		_rohr(rohre, Vector3(x_lenker, y_lenker - 0.02, s * (halb_l - 0.12)),
				Vector3(x_lenker, y_lenker - 0.02, s * halb_l), 0.018, TEIL_GUMMI)
	if not rad:
		_rohr(rohre, gabel_oben + Vector3(0, 0, -gabel_z), gabel_oben + Vector3(0, 0, gabel_z), 0.03,
				TEIL_INNEN)
	_anfuegen(netz, rohre, _radmaterial(modell))
	if mit_raedern:
		_zweiradraeder(netz,modell,lagen)
	return netz


static func _zweiradraeder(netz: ArrayMesh,modell: String,lagen: Array) -> void:
	var alle := SurfaceTool.new()
	for k in lagen.size():
		var l: Vector4 = lagen[k]
		var t := Transform3D(Basis(), Vector3(l.x, l.y, l.z))
		alle.append_from(rad_netz(modell, k), 0, t)
		alle.append_from(bremse_netz(modell, k), 0, t)
	alle.commit(netz)
	netz.surface_set_material(netz.get_surface_count() - 1, _radmaterial(modell))


## Ein Rohr (sechseckig) von a nach b.
static func _rohr(st: SurfaceTool, a: Vector3, b: Vector3, radius: float, teil: int) -> void:
	var achse := (b - a).normalized()
	var u := achse.cross(Vector3.UP if absf(achse.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := achse.cross(u)
	for k in 6:
		var w0 := TAU * float(k) / 6.0
		var w1 := TAU * float(k + 1) / 6.0
		var d0 := (u * cos(w0) + v * sin(w0)) * radius
		var d1 := (u * cos(w1) + v * sin(w1)) * radius
		_viereck(st, a + d0, b + d0, b + d1, a + d1, (d0 + d1), teil)


## Innenraum hinter den Scheiben: Verkleidung und Himmel (Innenseite des Glashauses), Boden,
## Armaturenbrett, Lenkrad (links), Sitze mit Lehnen und Kopfstuetzen; Sportler zwei Sitze,
## der Bus mehrere Reihen. Eine Flaeche mit dem Radmaterial (Teil in UV2).
static func _anzeige(st: SurfaceTool, ort: Vector3, groesse: Vector2, teil: int) -> void:
	# Blick vom Fahrer nach vorne (+X).
	for uv: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
		st.set_uv(uv)
		st.set_uv2(Vector2(teil,0))
		st.add_vertex(ort+Vector3(0,(0.5-uv.y)*groesse.y,(uv.x-0.5)*groesse.x))
	st.set_uv(Vector2.ZERO)


# Gerundete Rechteckprofile mit weichem Uebergang zu den Stirnflaechen.
static func _weich(st: SurfaceTool, lage: Transform3D, masse: Vector3, teil: int, radius: float) -> void:
	var h := masse*0.5
	var r := minf(radius,minf(h.x,h.z)*0.96)
	var k := minf(h.y*0.48,r*0.8)
	var alt := PackedVector3Array()
	st.set_smooth_group(1)
	for schnitt in 6:
		var oben := schnitt >= 3
		var w := (schnitt-3 if oben else 2-schnitt)*PI/4
		var y := (h.y-k+k*cos(PI/2-w))*(1 if oben else -1)
		var ring := PackedVector3Array()
		for e in 4:
			var cx := (h.x-r)*(1 if e==0 or e==3 else -1)
			var cz := (h.z-r)*(1 if e<2 else -1)
			for j in 4:
				var a := (e+j/3.0)*PI/2
				var rad := r-k*(1.0-cos(w))
				ring.append(lage*Vector3(cx+rad*cos(a),y,cz+rad*sin(a)))
		for i in 16:
			var j := (i+1)%16
			if schnitt>0:
				var n := (ring[i]+ring[j]+alt[i]+alt[j])*0.25-lage.origin
				var stoff := teil==5 and i==15 and schnitt==3 and masse.z>0.32
				_viereck(st,alt[i],alt[j],ring[j],ring[i],n,14 if stoff else teil)
			if schnitt==0 or schnitt==5:
				_dreieck(st,ring[i],ring[j],lage*Vector3(0,y,0),lage.basis.y*y,teil)
		alt = ring
	st.set_smooth_group(-1)


static func _polster(st: SurfaceTool, lage: Transform3D, masse: Vector3) -> void:
	_weich(st,lage,masse,5,0.057)


static func _kranz(st: SurfaceTool, lage: Transform3D) -> void:
	var alt := PackedVector3Array()
	st.set_smooth_group(2)
	for i in 49:
		var a := TAU*(i%48)/48.0
		var radial := Vector3(0,sin(a),cos(a))
		var ring := PackedVector3Array()
		for j in 10:
			var w := TAU*j/10.0
			var griff := 0.0165+0.004*pow(absf(cos(a)),8)
			ring.append(lage*(radial*(0.164+griff*cos(w))+Vector3.RIGHT*griff*sin(w)))
		if i>0:
			for j in 10:
				var k := (j+1)%10
				var n := ring[j]-lage*(radial*0.164)
				_viereck(st,alt[j],alt[k],ring[k],ring[j],n,15)
		alt = ring
	st.set_smooth_group(-1)


## Zusätzliche Geometrie nur bei aktiver Innenansicht aufbauen.
static func fahrerplatz(modell: String) -> ArrayMesh:
	var key := "fahrerplatz/"+modell
	if _cache.has(key):
		return _cache[key]
	var d: Array = Flotte.TYPEN[modell]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	st.set_uv(Vector2.ZERO)
	var halter := Vector3(d[7]-0.74,d[2]-0.145,0)
	var ort := _armaturen(st,d[7],d[7]-1.64,d[6],d[6]-0.55,(d[1]+0.013)*0.9,halter)
	var platz := ArrayMesh.new()
	_anfuegen(platz,st,_radmaterial(modell))
	platz.set_meta("spiegel",ort)
	_cache[key]=platz
	return platz


static func _armaturen(st: SurfaceTool, x_vorn: float, x_hinten: float, gurt: float,
		boden: float, b: float, halter: Vector3) -> Vector3:
	var spiegel := Vector3(x_vorn-0.67,minf(halter.y-0.044,maxf(gurt+0.395,halter.y-0.12)),-0.027)
	var spiegelfuss := spiegel+Vector3(0.014,0.028,0)
	var arm := halter-spiegelfuss
	_quader(st,Transform3D(Basis.looking_at(arm.normalized(),Vector3.UP),(halter+spiegelfuss)*0.5),Vector3(0.016,0.016,arm.length()),7)
	_weich(st,Transform3D(Basis(),spiegel),Vector3(0.035,0.079,0.258),7,0.016)
	_quader(st,Transform3D(Basis(),spiegel-Vector3.RIGHT*0.018),Vector3(0.006,0.061,0.236),9)
	# Durchgehende Fussraumverkleidung bis zur Unterkante der Tueren.
	for seite in [-1.0,1.0]:
		var kante := Vector3((x_vorn+x_hinten)/2,boden+(gurt-boden)*0.25,seite*(b-0.024))
		_quader(st,Transform3D(Basis(),kante),Vector3(x_vorn-x_hinten,(gurt-boden)*0.58,0.058),7)
	var x_brett := x_vorn - 0.28
	_weich(st, Transform3D(Basis(), Vector3(x_brett, gurt - 0.08, 0.0)),
			Vector3(0.42, 0.20, b * 1.9), 7,0.075)
	_quader(st, Transform3D(Basis(), Vector3(x_brett - 0.45, boden + 0.15, 0.0)),
			Vector3(0.6, 0.22, 0.2), 7)
	# Instrumentenhaube, eingefasstes Display, Duesen, Schaltknauf.
	var front := x_brett-0.213
	# Bodenanschluss der Mittelkonsole und durchgehende Tuerauflagen.
	var sockel := maxf(0.12,gurt-boden-0.28)
	_quader(st,Transform3D(Basis(),Vector3(front+0.016,boden+sockel*0.5,0.026)),Vector3(0.185,sockel,0.279),7)
	for s in [-1.0,1.0]:
		var auflage := Vector3(x_vorn-0.85,gurt-0.225,b*s*0.91)
		_weich(st,Transform3D(Basis(),auflage),Vector3(0.615,0.075,0.124),7,0.035)
		_quader(st,Transform3D(Basis(),auflage+Vector3(0.095,0.098,0.0)),Vector3(0.128,0.022,0.052),13)
	var fahrer := -b*0.45
	_weich(st,Transform3D(Basis(),Vector3(front+0.053,gurt+0.041,fahrer)),Vector3(0.15,0.104,0.39),7,0.045)
	_weich(st,Transform3D(Basis(),Vector3(front+0.09,gurt-0.202,0)),Vector3(0.21,0.18,b*1.82),7,0.033)
	_quader(st,Transform3D(Basis(),Vector3(front-0.012,gurt-0.143,0)),Vector3(0.018,0.007,b*1.82),13)
	_quader(st,Transform3D(Basis(),Vector3(front-0.017,gurt-0.151,0)),Vector3(0.011,0.004,b*1.79),16)
	_quader(st,Transform3D(Basis(),Vector3(front-0.017,gurt-0.26,0.026)),Vector3(0.064,0.207,0.30),7)
	for z: float in [fahrer-0.077,fahrer+0.077]:
		_quader(st,Transform3D(Basis(),Vector3(front-0.023,gurt+0.018,z)),Vector3(0.012,0.108,0.119),10)
		_anzeige(st,Vector3(front-0.031,gurt+0.018,z),Vector2(0.108,0.108),11)
	_weich(st,Transform3D(Basis(),Vector3(front,gurt-0.056,0)),Vector3(0.05,0.205,0.304),7,0.018)
	_anzeige(st,Vector3(front-0.029,gurt-0.056,0),Vector2(0.267,0.165),12)
	for i in 5:
		_quader(st,Transform3D(Basis(),Vector3(front-0.053,gurt-0.19,0.026+(i-2)*0.048)),Vector3(0.017,0.021,0.038),13)
	for z: float in [-b*0.78,b*0.78,0.27]:
		for k in 3:
			_quader(st,Transform3D(Basis(),Vector3(front-0.004,gurt-0.046-k*0.021,z)),Vector3(0.016,0.008,0.119),13)
	_quader(st,Transform3D(Basis(),Vector3(front-0.25,boden+0.295,0)),Vector3(0.043,0.13,0.039),13)
	_weich(st,Transform3D(Basis(),Vector3(front-0.25,boden+0.37,0)),Vector3(0.076,0.057,0.068),7,0.026)
	# Geschlossener Lenkradkranz mit drei Speichen und Lenksaeule.
	var zentrum := Vector3(front-0.195,gurt-0.164,fahrer)
	var schraeg := Basis(Vector3.BACK,0.29)
	var lenker := Transform3D(schraeg,zentrum)
	_kranz(st,lenker)
	for w: float in [-0.17,PI+0.17,-PI/2]:
		var speiche := lenker*Transform3D(Basis(Vector3.RIGHT,-w),Vector3(0,sin(w)*0.105,cos(w)*0.105))
		_weich(st,speiche,Vector3(0.023,0.035,0.115),13,0.01)
	_weich(st,lenker,Vector3(0.076,0.106,0.146),15,0.036)
	_weich(st,lenker*Transform3D(Basis(),Vector3(-0.039,0,0)),Vector3(0.005,0.018,0.038),13,0.002)
	_quader(st,Transform3D(Basis(),zentrum+Vector3(0.117,-0.051,0)),Vector3(0.234,0.058,0.056),7)
	return spiegel


static func _innenraum(netz: ArrayMesh, p: Dictionary, modell: String, halbringe: Array,
		dach: Array, gitter: Array) -> void:
	# Polster, Instrumente und Spiegel sind unabhaengig von der Lackfarbe.
	if _kabinen.has(modell):
		var kabine: Dictionary = _kabinen[modell]
		netz.set_meta("spiegel",kabine.ort)
		netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,kabine.daten)
		netz.surface_set_material(netz.get_surface_count()-1,_radmaterial(modell))
		return
	var laenge: float = p["laenge"]
	var schwelle: float = p["schwelle"]
	var gurt: float = p["gurt"]
	var wind: Array = p["windschutz"]
	var heck: Array = p["heckscheibe"]
	var n := dach.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	st.set_uv(Vector2.ZERO)
	var x_vorn := (0.5 - float(wind[0])) * laenge
	var x_hinten := (0.5 - float(heck[1])) * laenge
	var i_mitte := clampi(roundi((float(wind[1]) + float(heck[0])) * 0.5 * (n - 1)), 0, n - 1)
	var b: float = (halbringe[i_mitte][4] as Vector2).x * 0.9
	var boden := schwelle + 0.2
	# Verkleidung und Himmel: die Karosserie im Kabinenbereich 5 cm nach innen versetzt, von
	# innen sichtbar (Vorderseiten zur Mitte); vorn und hinten mit einer Wand geschlossen.
	var i0 := clampi(roundi(float(wind[0]) * (n - 1)), 0, n - 2)
	var i1 := clampi(roundi(float(heck[1]) * (n - 1)), i0 + 1, n - 1)
	var innen_ring := func(i: int) -> PackedVector3Array:
		var ring: PackedVector3Array = gitter[i]
		var r := PackedVector3Array()
		var mitte_y := boden + (float(dach[i]) - boden) * 0.45
		for v in ring:
			var w := Vector3(v.x, maxf(v.y, boden), v.z)
			var zur_mitte := Vector3(0.0, mitte_y, 0.0) - Vector3(0.0, w.y, w.z)
			r.append(w + zur_mitte.normalized() * 0.05)
		return r
	for i in range(i0, i1):
		var ra: PackedVector3Array = innen_ring.call(i)
		var rb: PackedVector3Array = innen_ring.call(i + 1)
		for j in RING:
			var halb := j if j <= 8 else 17 - j
			if halb < 3:
				continue
			var j2 := (j + 1) % RING
			var mitte_q := (ra[j] + ra[j2] + rb[j] + rb[j2]) * 0.25
			var achse := Vector3(mitte_q.x, boden + (float(dach[i]) - boden) * 0.45, 0.0)
			# Freier Durchblick statt eines geschlossenen Innenkastens.
			if modell == "bus" and (halb == 6 or halb == 7) and i >= int(float(wind[1])*n) and i < int(float(heck[0])*n):
				# Holme und Dachseite auch von innen, sonst saehe man durch die Wand ins Freie.
				var xs := (float(i)+0.5)/float(n-1)*laenge
				var holm := halb == 7
				for h: Vector2 in BUS_HOLME:
					holm = holm or (xs > h.x and xs < h.y)
				var unten := [ra[j],rb[j],rb[j2],ra[j2]]
				if not holm:
					# Nur der Streifen ueber der Fensteroberkante.
					for paar in [[0,3],[1,2]]:
						var tief: int = paar[0] if unten[paar[0]].y < unten[paar[1]].y else paar[1]
						var hoch: int = paar[1] if tief == paar[0] else paar[0]
						var t := clampf((2.10-unten[tief].y)/maxf(unten[hoch].y-unten[tief].y,0.01),0.0,1.0)
						unten[tief] = unten[tief].lerp(unten[hoch],t)
				_viereck(st,unten[0],unten[1],unten[2],unten[3],achse-mitte_q,8)
				continue
			if halb >= 6 and (halb < 8 or i < int(float(wind[1])*n) or i >= int(float(heck[0])*n)):
				continue
			var teil := 6 if halb >= 8 else 8
			_viereck(st, ra[j], rb[j], rb[j2], ra[j2], achse - mitte_q, teil)
	for ende in [i0, i1]:
		var ring: PackedVector3Array = innen_ring.call(ende)
		var mitte_w := Vector3.ZERO
		for v in ring:
			mitte_w += v
		mitte_w /= ring.size()
		var nach_innen := Vector3(-1.0 if ende == i0 else 1.0, 0.0, 0.0)
		for k in ring.size():
			ring[k].y = minf(gurt-0.04,ring[k].y)
		mitte_w.y = minf(mitte_w.y,gurt-0.04)
		for j in RING:
			_dreieck(st, ring[j], ring[(j + 1) % RING], mitte_w, nach_innen, 8)
	# Gerade Verkleidungen enden, wo sich das Heck verjuengt; sonst stehen ihre Ecken heraus.
	var i_heck := i1
	while i_heck > i_mitte and halbringe[i_heck][2].x < b+0.03:
		i_heck -= 1
	var x_gerade := maxf(x_hinten, (0.5-float(i_heck)/(n-1))*laenge)
	# Boden, dahinter schmaler bis zur Rueckwand.
	var b_heck := minf(b, (halbringe[i1][2] as Vector2).x-0.06)
	_viereck(st, Vector3(x_vorn, boden, -b), Vector3(x_vorn, boden, b),
			Vector3(x_gerade, boden, b), Vector3(x_gerade, boden, -b), Vector3.UP, 7)
	if x_gerade > x_hinten + 0.02:
		_viereck(st, Vector3(x_gerade, boden, -b), Vector3(x_gerade, boden, b),
				Vector3(x_hinten, boden, b_heck), Vector3(x_hinten, boden, -b_heck), Vector3.UP, 7)
	# Armaturenbrett unter der Windschutzscheibe, Mittelkonsole.
	# Die Dachholme folgen der Neigung der beiden Fensterenden.
	var dachstart := clampi(int(float(wind[1])*n),i0+1,i1-1)
	var dachende := clampi(int(float(heck[0])*n),dachstart+1,i1)
	# Fusspunkt erst dort, wo das Dach die Guertellinie verlaesst: davor laege der Holm aussen.
	var fuss_vorn := i0
	while fuss_vorn < dachstart-1 and float(dach[fuss_vorn]) < gurt+0.07:
		fuss_vorn += 1
	var fuss_hinten := i1
	while fuss_hinten > dachende+1 and float(dach[fuss_hinten]) < gurt+0.07:
		fuss_hinten -= 1
	# Der Kleinbus hat hinten senkrechte Tueren, seine Holme stehen schon in der Seitenwand.
	for paar in ([[fuss_vorn,dachstart]] if modell == "bus" else [[fuss_vorn,dachstart],[fuss_hinten,dachende]]):
		var unten: int = paar[0]
		var oben: int = paar[1]
		for seite in [-1.0,1.0]:
			var a := Vector3((0.5-float(unten)/(n-1))*laenge,gurt-0.02,seite*(halbringe[unten][6].x-0.064))
			# Exakter Anschluss an die Innenkante des Dachhimmels.
			var himmel: PackedVector3Array = innen_ring.call(oben)
			var bogen := himmel[8 if seite>0 else 10]
			if modell == "bus":
				bogen += Vector3(-0.05,-0.07,0.0)
			var richtung := bogen-a
			var basis := Basis.looking_at(richtung.normalized(),Vector3.UP)
			_quader(st,Transform3D(basis,(a+bogen)*0.5),Vector3(0.066,0.061,richtung.length()+0.028),8)
	var dachrand: PackedVector3Array = innen_ring.call(dachstart)
	var halter := dachrand[9]
	var spiegel := _armaturen(st,x_vorn,x_gerade,gurt,boden,b,halter)
	netz.set_meta("spiegel",spiegel)
	# Sitze: Hoehe nach dem Platz unter dem Dach ueber der Reihe (Kopfstuetzen sollen nicht
	# durch eine schraege Heckscheibe stossen).
	var dach_bei := func(x: float) -> float:
		var uu := clampf(0.5 - x / laenge, 0.0, 1.0) * (n - 1)
		var k := mini(floori(uu), n - 2)
		return lerpf(float(dach[k]), float(dach[k + 1]), uu - k)
	var reihen: Array = [x_vorn - 0.95]
	if modell == "bus":
		var x := x_vorn - 1.95
		while x - 0.4 > x_hinten:
			reihen.append(x)
			x -= 0.9
	elif not modell in ["sport", "super", "renn"]:
		if x_vorn - 1.9 - 0.35 > x_hinten:
			reihen.append(x_vorn - 1.9)
	for r in reihen.size():
		var x_sitz: float = reihen[r]
		var oben := minf(float(dach_bei.call(x_sitz - 0.4)), float(dach_bei.call(x_sitz)))
		var platz := clampf((oben - 0.1 - boden) / 1.05, 0.45, 1.0)
		var plaetze := [-0.45, 0.45] if r == 0 or modell != "bus" else [-0.6, 0.0, 0.6]
		if r > 0 and modell != "bus":
			plaetze = [-0.5, 0.0, 0.5]
		for zf in plaetze:
			var z: float = float(zf) * b
			var breite := 0.48 if plaetze.size() == 2 else 0.42
			var y0 := boden + 0.25 * platz
			_polster(st, Transform3D(Basis(Vector3.BACK,PI/2), Vector3(x_sitz, y0, z)),
					Vector3(0.12, 0.5, breite))
			var lehne := Basis(Vector3.BACK,0.22)
			if r == 0:
				for seite in [-1.0,1.0]:
					var rand: float = z+seite*(breite*0.43)
					_polster(st,Transform3D(lehne,Vector3(x_sitz-0.249,y0+0.31*platz,rand)),Vector3(0.136,0.54*platz,0.082))
					_quader(st,Transform3D(lehne,Vector3(x_sitz-0.38,y0+0.632*platz,z+seite*0.064)),Vector3(0.015,0.125,0.015),13)
			_polster(st, Transform3D(lehne, Vector3(x_sitz - 0.3, y0 + 0.33 * platz, z)),
					Vector3(0.12, 0.62 * platz, breite))
			_polster(st, Transform3D(lehne, Vector3(x_sitz - 0.39, y0 + 0.72 * platz, z)),
					Vector3(0.135, 0.17, breite * 0.59))
	st.generate_normals()
	st.index()
	var daten := st.commit_to_arrays()
	_kabinen[modell] = {"daten":daten,"ort":spiegel}
	netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,daten)
	netz.surface_set_material(netz.get_surface_count()-1,_radmaterial(modell))


## Hat die Linienzeichnung (Texturen aus Tools/baue_auto_profil.py), liegt sie auf dem Lack.
# Abstand zur Laengsachse und Hoehe der Projektoren in der Frontaufnahme.
static func linsenort(modell: String) -> Vector2:
	if Motorraeder.TYPEN.has(modell):
		return Vector2(0,1.057 if modell=="roller" else (0.93 if modell=="tourer" else 0.88))
	if Flotte.TYPEN.has(modell):
		var d: Array = Flotte.TYPEN[modell]
		return Vector2(d[1]-0.299,d[8])
	match modell:
		"klein": return Vector2(0.64,0.73)
		"limousine": return Vector2(0.66,0.68)
		"kombi": return Vector2(0.69,0.71)
		"bus": return Vector2(0.71,1.29)
		"sport": return Vector2(0.72,0.70)
		"renn": return Vector2(0.65,0.53)
		"super": return Vector2(0.71,0.67)
	return Vector2(0.0,0.68)


static func _zeichnung_zuweisen(m: ShaderMaterial, p: Dictionary, modell: String) -> void:
	for ansicht in ["seite", "oben", "front", "heck"]:
		if _textur(modell, ansicht) == null:
			return
	for ansicht in ["seite", "oben", "front", "heck"]:
		m.set_shader_parameter("tex_" + ansicht, _textur(modell, ansicht))
		m.set_shader_parameter("maske_" + ansicht, _textur(modell, ansicht + "_maske"))
	m.set_shader_parameter("front_breite", p.get("front_breite", 2.08))
	m.set_shader_parameter("heck_breite", p.get("heck_breite", 2.08))
	m.set_shader_parameter("laenge", p["laenge"])
	m.set_shader_parameter("seite_hoehe", p.get("seite_hoehe", 1.59))
	m.set_shader_parameter("linse",linsenort(modell))
	# Linsenradius, Abstand der Doppelprojektoren und Steigung der Lichtleiste.
	var optik: Vector3 = {
		"klein":Vector3(0.057,0.0,0.16),
		"limousine":Vector3(0.036,0.096,0.17),
		"kombi":Vector3(0.044,0.0,0.10),
		"bus":Vector3(0.068,0.0,0.32),
		"sport":Vector3(0.033,0.088,0.21),
		"renn":Vector3(0.031,0.084,0.13),
		"super":Vector3(0.027,0.0,0.39)
	}.get(modell,Vector3(0.05,0.0,0.15))
	m.set_shader_parameter("optik",optik)
	if not p.get("einspurig",false):
		var seite: Array = p["seitenfenster"]
		var wind: Array = p["windschutz"]
		var heck: Array = p["heckscheibe"]
		m.set_shader_parameter("fenster",Vector4(seite[0],wind[1],heck[0],seite[1]))
		m.set_shader_parameter("gurt",p["gurt"])
		m.set_shader_parameter("bus",modell=="bus")
		m.set_shader_parameter("rennwagen",modell=="renn")
		m.set_shader_parameter("coupe",modell in ["sport","renn","super"])
	m.set_shader_parameter("oben_breite", p.get("oben_breite", 1.94))
	m.set_shader_parameter("detail_an", true)


static func _jeder_zweite(a: Array) -> Array:
	var r: Array = []
	for i in range(0, a.size(), 2):
		r.append(a[i])
	if (a.size() - 1) % 2 != 0:
		r.append(a[a.size() - 1])
	return r


static func _anfuegen(netz: ArrayMesh, st: SurfaceTool, material: Material) -> void:
	st.generate_normals()
	# Erst nach der Beleuchtungsgeometrie zusammenfassen. Dadurch bleiben
	# Kanten mit verschiedenen Normalen und Materialgrenzen getrennt.
	st.index()
	st.commit(netz)
	netz.surface_set_material(netz.get_surface_count() - 1, material)


## Raeder (oder nur die Radhausschalen), Spiegel und ein Heckfluegel, wenn das Profil einen
## hat; Lichter, Grill und Kennzeichen kommen aus der Textur.
static func _raeder_und_licht(netz: ArrayMesh, p: Dictionary, halbringe: Array, modell: String,
		mit_raedern: bool) -> void:
	var laenge: float = p["laenge"]
	var schalen := SurfaceTool.new()
	var anbau := SurfaceTool.new()
	for st in [schalen, anbau]:
		(st as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	schalen.set_smooth_group(-1)   # flache Normalen: die Gegenwicklung hebt sie sonst auf
	var n: int = halbringe.size()
	# Radhausschale: obere Haelfte eines Zylinders um das Rad, innen sichtbar (dunkel).
	for rad: Dictionary in p["raeder"]:
		var x: float = (0.5 - float(rad["u"])) * laenge
		var r: float = float(rad["r"]) * 1.12
		var i := clampi(roundi(float(rad["u"]) * (n - 1)), 0, n - 1)
		var b: float = (halbringe[i][2] as Vector2).x
		for k in 10:
			var w0 := PI * float(k) / 10.0
			var w1 := PI * float(k + 1) / 10.0
			var a0 := Vector3(x + cos(w0) * r, float(rad["r"]) + sin(w0) * r, 0.0)
			var a1 := Vector3(x + cos(w1) * r, float(rad["r"]) + sin(w1) * r, 0.0)
			var z := Vector3(0, 0, b)
			# Beide Wicklungen: von aussen durch den Radlauf sieht man die Innenseite.
			for tri in [[a0 - z, a1 - z, a0 + z], [a1 - z, a1 + z, a0 + z],
					[a0 - z, a0 + z, a1 - z], [a1 - z, a0 + z, a1 + z]]:
				for v: Vector3 in tri:
					schalen.set_uv2(Vector2.ZERO)   # gleiches Format wie die Spiegel (_quader)
					schalen.add_vertex(v)
	# Anbauteile teilen die Oberflaeche der Radhaeuser. Die UV2-Kennung
	# trennt Metall, Dichtung und Spiegelglas ohne neue Zeichenaufrufe.
	var fenster: Array = p["seitenfenster"]
	var spiegel_u := float(fenster[0])+0.023
	var sp := roundi(spiegel_u*(n-1))
	var hoehe: float = p["gurt"]
	# Mittelpunkte in der Seitenvorlage (u von vorne, v von unten).
	var griffe: Array = {
		"klein":[Vector2(0.542,0.57),Vector2(0.754,0.591)],
		"kombi":[Vector2(0.501,0.50),Vector2(0.703,0.514)],
		"limousine":[Vector2(0.507,0.54),Vector2(0.710,0.579)],
		"sport":[Vector2(0.577,0.583)]
	}.get(modell,[])
	for s in [1.0,-1.0]:
		var seitlich := Vector3.BACK * float(s)
		var fuss: Vector3 = Vector3((0.5-spiegel_u)*laenge,hoehe-0.07,0)+seitlich*halbringe[sp][5].x
		var spiegel := fuss+seitlich*0.13+Vector3(-0.05,0.052,0)
		var dreh := Basis(Vector3.UP,s*0.25)
		_quader(schalen,Transform3D(Basis(Vector3.RIGHT,-s*0.46),fuss+seitlich*0.056),
				Vector3(0.078,0.044,0.188),7)
		# Abgerundete, nach vorn verjuengte Kappe mit zurueckgesetztem Glas.
		if modell == "bus":
			# Hoher Transporterspiegel.
			dreh = dreh*Basis.from_scale(Vector3(1.3,2.5,1.15))
			spiegel += Vector3.UP*0.085
		var t := Transform3D(dreh,spiegel)
		var kontur := [Vector2(-0.080,-0.047),Vector2(0.064,-0.047),Vector2(0.096,-0.027),
				Vector2(0.098,0.019),Vector2(0.065,0.051),Vector2(-0.051,0.057),
				Vector2(-0.092,0.031),Vector2(-0.098,-0.021)]
		for k in kontur.size():
			var a: Vector2 = kontur[k]
			var b: Vector2 = kontur[(k+1)%kontur.size()]
			var va := Vector3(0,a.y,a.x)
			var vb := Vector3(0,b.y,b.x)
			var na := t * (va+Vector3.LEFT*0.046)
			var nb := t * (vb+Vector3.LEFT*0.046)
			var ga := t * (va*0.82+Vector3.LEFT*0.041)
			var gb := t * (vb*0.82+Vector3.LEFT*0.041)
			var vorn := Vector3.RIGHT*0.041
			var fa := t * (va*0.74+vorn)
			var fb := t * (vb*0.74+vorn)
			schalen.set_smooth_group(5)
			_viereck(schalen,na,nb,fb,fa,dreh*(va+vb),7)
			_dreieck(schalen,fa,fb,t*(vorn*1.55),dreh.x,7)
			schalen.set_smooth_group(-1)
			_viereck(schalen,na,nb,gb,ga,-dreh.x,7)
			_dreieck(schalen,ga,gb,t*(-vorn),-dreh.x,9)
		for griff: Vector2 in griffe:
			var j := roundi(griff.x*(n-1))
			var y := griff.y*float(p["seite_hoehe"])
			var ort: Vector3 = Vector3((0.5-griff.x)*laenge,y,0)+seitlich*halbringe[j][3].x
			_quader(schalen,Transform3D(Basis(),ort),Vector3(0.198,0.046,0.043),7)
			_quader(schalen,Transform3D(Basis(),ort+seitlich*0.021+Vector3.UP*0.007),
					Vector3(0.164,0.027,0.032),TEIL_FELGE)
		# Schweller zwischen den Reifen, unmittelbar unter der Tuerhaut.
		var vorn: Dictionary = p["raeder"][0]
		var hinten: Dictionary = p["raeder"][1]
		var start := (0.5-float(vorn["u"]))*laenge-1.15*float(vorn["r"])
		var ende := (0.5-float(hinten["u"]))*laenge+1.15*float(hinten["r"])
		var leiste: Vector3 = Vector3((start+ende)*0.5,float(p["schwelle"])+0.072,0)
		leiste += seitlich*(halbringe[n/2][2].x-0.024)
		_quader(schalen, Transform3D(Basis(),leiste),Vector3(start-ende,0.066,0.092),7)
		if modell == "kombi":
			# Dachreling mit drei Fuessen, der Dachlinie folgend.
			var alt := Vector3.ZERO
			for k in 7:
				var j := roundi((0.47+0.35*k/6.0)*(n-1))
				var punkt: Vector3 = Vector3((0.5-float(j)/(n-1))*laenge,halbringe[j][8].y+0.052,0)+seitlich*0.55
				if k%3 == 0:
					_quader(schalen,Transform3D(Basis(),punkt-Vector3.UP*0.034),Vector3(0.13,0.066,0.026),TEIL_FELGE)
				if k>0:
					var achse := alt-punkt
					_quader(schalen,Transform3D(Basis(Vector3.BACK,atan2(achse.y,achse.x)),(alt+punkt)*0.5),
							Vector3(achse.length()+0.004,0.026,0.034),TEIL_FELGE)
				alt = punkt
	# Zwei Wischer am unteren Scheibenrand, der Woelbung nach. Arm und Blatt getrennt.
	var wi: Array = p["windschutz"]
	var auf_scheibe := func(u: float, quer: float) -> Vector3:
		var i := clampi(int(u*(n-1)),0,n-2)
		var t := u*(n-1)-i
		var r: Array = [halbringe[i],halbringe[i+1]]
		var y := 0.0
		for k in 2:
			var innen: Vector2 = r[k][8]
			var mitte: Vector2 = r[k][9]
			y += lerpf(mitte.y,innen.y,minf(1.0,absf(quer)/maxf(innen.x,0.1)))*(t if k == 1 else 1.0-t)
		return Vector3((0.5-u)*laenge,y+0.016,quer)
	if not p.get("einspurig", false):
		for wz: float in ([-0.08] if modell == "renn" else [-0.60,0.06]):
			var spanne := float(wi[1])-float(wi[0])
			var u0 := float(wi[0])
			while u0 < float(wi[1]) and halbringe[int(u0*(n-1))][9].y < hoehe+0.115:
				u0 += 0.005
			u0 += spanne*0.07
			var alt_w: Vector3 = auf_scheibe.call(u0,wz)
			for k in range(1,5):
				var neu_w: Vector3 = auf_scheibe.call(u0+spanne*0.035*k,wz+0.13*k)
				var weg_w := neu_w-alt_w
				var basis_w := Basis.looking_at(weg_w,Vector3.UP)
				_quader(schalen,Transform3D(basis_w,(alt_w+neu_w)*0.5),Vector3(0.016,0.018,weg_w.length()+0.004),7)
				alt_w = neu_w
	if p.has("fluegel"):
		var f: Dictionary = p["fluegel"]
		var x0: float = (0.5 - float(f["u"][0])) * laenge
		var x1: float = (0.5 - float(f["u"][1])) * laenge
		var hoch: float = f["hoehe"]
		var unter: float = f["unter"]
		var halb_b := 0.0
		for wb in p["halbe_breite"]:
			halb_b = maxf(halb_b, float(wb))
		var tiefe := absf(x0 - x1) * 0.55
		var xm := (x0 + x1) * 0.5 - absf(x0 - x1) * 0.15
		anbau.append_from(_kasten(Vector3(tiefe, 0.03, halb_b * 1.9)), 0,
				Transform3D(Basis(Vector3.BACK, 0.08), Vector3(xm, hoch - 0.02, 0)))
		for s in [1.0, -1.0]:
			anbau.append_from(_kasten(Vector3(tiefe * 1.1, 0.16, 0.01)), 0,
					Transform3D(Basis(), Vector3(xm, hoch - 0.06, s * halb_b * 0.95)))
			anbau.append_from(_kasten(Vector3(0.06, hoch - unter + 0.04, 0.015)), 0,
					Transform3D(Basis(), Vector3(xm + 0.05, (hoch + unter) * 0.5, s * halb_b * 0.4)))
	# Radhausschalen und Spiegel teilen sich eine dunkle Flaeche (ein Zeichenaufruf weniger).
	_anfuegen(netz, schalen, _radmaterial(modell))
	if p.has("fluegel"):
		_anfuegen(netz, anbau, _material(Color(0.03, 0.03, 0.035), false, false, false, 0.35, 0.2))
	if not mit_raedern:
		return
	# Fest eingebaute Raeder (geparkte Autos): dieselben Netze wie die drehbaren.
	# Alle vier mit Bremsen in einer Flaeche (gleiches Format, gleiches Material).
	var lagen := radlagen(modell)
	var alle := SurfaceTool.new()
	for k in lagen.size():
		var l: Vector4 = lagen[k]
		var t := Transform3D(Basis(), Vector3(l.x, l.y, l.z))
		alle.append_from(rad_netz(modell, k / 2, k % 2 == 0, true), 0, t)
		alle.append_from(bremse_netz(modell, k / 2, k % 2 == 0), 0, t)
	alle.commit(netz)
	netz.surface_set_material(netz.get_surface_count() - 1, _radmaterial(modell))


static func _kasten(groesse: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = groesse
	return b
