class_name Gras
extends Node
## Bewuchs um die Kamera: Gras, Blumen, Bodendecker unter Baeumen, Unkraut in Pflasterfugen.
##
## Wiese ist, was die Shader als Rasen malen: Gelaendeflaechen (stil 1) in gruener Farbe,
## in der Innenstadt wie am Stadtrand. Beim Laden eines Sektors merkt sich dieses Skript
## deren Dreiecke in einem Raster aus 12-m-Zellen, dazu die harten Flaechen (Strasse, Platz,
## Gehweg, Wasser) - unter ihnen waechst kein Gras, auf Pflaster und Gehweg aber in den Fugen
## etwas Unkraut. Um die Kamera werden bis 36 m Zellen schrittweise gefuellt,
## entfernte geraeumt. Die Hoehe kommt aus dem Dreieck selbst, kein Strahl noetig.
##
## - Gras: Bueschel auf einem Raster mit Zufallsversatz (gleichmaessig, ohne Luecken);
##   gemaehte Felder kuerzer
## - Blumen in Bluehflecken: Gaensebluemchen, Loewenzahn, Klee, Hahnenfuss, selten Mohn
## - unter Baeumen und Straeuchern Efeu und Giersch, zum Stamm hin dichter, dazu Falllaub
## - auf Pflaster und Gehwegen in Gruppen Loewenzahnrosetten und Grasbueschel in den Fugen

const ZELLE := 12.0
const WEIT := 36.0
const DICHTE := 10.0                 ## Grasbueschel je Quadratmeter Wiese
const UNKRAUT := 0.35                ## Unkraut je Quadratmeter Pflaster (in Gruppen)
## Blumen: Name, Anteil, Bluetenfarbe
const BLUMEN := [["gaense", 0.38, Color(0.96, 0.95, 0.92)], ["loewenzahn", 0.24, Color(0.98, 0.78, 0.08)],
		["klee", 0.18, Color(0.78, 0.45, 0.62)], ["hahnenfuss", 0.16, Color(0.98, 0.86, 0.12)],
		["mohn", 0.04, Color(0.85, 0.10, 0.06)]]

var stadt: Stadt
var _auftrag := -1
var _zelle_im_aufbau := false
var bueschel_zahl := 0               ## gerade stehende Pflanzen, fuer Rauchtest und Messung
var _wiese := {}                     ## Sektorwurzel -> {Vector2i: Array [a, b, c, farbe, Rect2]}
var _hart := {}                      ## Sektorwurzel -> {Vector2i: Array [a, b, c, pflaster, Rect2]}
var _zellen := {}                    ## Vector2i -> Node3D (oder null: nichts zu tun)
var _netze := {}                     ## Sorte -> Mesh
var _materialien := {}               ## Sorte -> ShaderMaterial

## Belagsplaene (wie in stadtrand.gdshader): Dort ist Fahrbahn, Radweg oder Pflaster nur auf das
## Wiesengelaende gemalt. Ohne diese Abfrage wuchs Gras mitten durch den Asphalt.
var _belaege: Array = []             ## je Plan [Image, Ursprung, Groesse, gedreht]


func _belaege_laden() -> void:
	for plan: Array in [["katharinenachse_freiflaechen", Vector2(-215.0, -95.0), Vector2(400.0, 1305.0), true],
			["katharinen_freiflaechen", Vector2(-912.0, 836.0), Vector2(446.0, 499.0), false],
			["hartmann_freiflaechen", Vector2(-1940.0, -148.0), Vector2(660.0, 898.0), false]]:
		var pfad := "res://daten/texturen/%s.tga" % plan[0]
		if not ResourceLoader.exists(pfad, "Texture2D"):
			continue
		var bild := (load(pfad) as Texture2D).get_image()
		if bild != null and not bild.is_empty():
			if bild.is_compressed():
				bild.decompress()
			_belaege.append([bild, plan[1], plan[2], plan[3]])


# Gleiche Achse wie viertelbelag() einschließlich der gepflasterten Seitenwege.
static func _hartmannweg(p: Vector2) -> bool:
	if p.x< -1632 or p.x> -1480 or p.y<336.1 or p.y>717.7:
		return false
	var achse := -1605.8+(p.y-373.5)*0.3553
	if p.y<373.5:
		achse = -1620.1+(p.y-336.1)*0.38235
	elif p.y>520.7:
		achse = -1553.5+(p.y-520.7)*0.3269
	return absf(p.x-achse)*0.944<5.92


func _gemalt_hart(p: Vector2) -> bool:
	return _belag_an(p, _belaege)


static func _belag_an(p: Vector2, plaene: Array) -> bool:
	if _hartmannweg(p):
		return true
	for plan: Array in plaene:
		var ort := p
		if plan[3]:
			var d := p - Vector2(-1014.70, 788.60)
			ort = Vector2(d.dot(Vector2(0.55, 0.8351647)), d.dot(Vector2(0.8351647, -0.55)))
		var karte: Vector2 = (ort - plan[1]) / plan[2]
		if karte.x <= 0.0 or karte.y <= 0.0 or karte.x >= 1.0 or karte.y >= 1.0:
			continue
		var bild: Image = plan[0]
		var c := bild.get_pixel(int(karte.x * bild.get_width()), int(karte.y * bild.get_height()))
		if c.a > 0.5 and not (c.g > c.r * 1.2 and c.g > c.b):
			return true
	return false


func _ready() -> void:
	_belaege_laden()
	var shader := preload("res://shader/gras.gdshader")
	for sorte: String in ["gras", "blume", "decker", "unkraut", "laub"]:
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("sorte", ["gras", "blume", "decker", "unkraut", "laub"].find(sorte))
		_materialien[sorte] = m
	_netze["gras"] = _baue_bueschel(16, 0.14, 0.07, 0.17)
	_netze["salbei"] = _salbei()
	_netze["unkraut"] = _baue_unkraut()
	_netze["decker"] = _baue_decker()
	_netze["laub"] = _baue_laub()
	for b: Array in BLUMEN:
		_netze[b[0]] = _baue_blume(b[0])
	stadt.sektor_bereit.connect(_sektor_bereit)


# --- Flaechen merken ----------------------------------------------------------------

func _sektor_bereit(id: String) -> void:
	var wurzel := stadt.wurzel_von(id)
	if wurzel == null:
		return
	var wiese: Dictionary = wurzel.get_meta(&"wiesenraster", {})
	var hart: Dictionary = wurzel.get_meta(&"harte_bodenflaechen", {})
	# Die Straßenmöbel nutzen dasselbe Höhenraster wie die Grashalme.
	var fronten := wurzel.get_node_or_null("Strassenfronten")
	if fronten!=null:
		for e: PackedVector3Array in fronten.get_meta("gartenbelaege",[]):
			_eintragen(hart,e[0],e[1],e[2],Vector3.ZERO)
			_eintragen(hart,e[0],e[2],e[3],Vector3.ZERO)
	if not wiese.is_empty() or not hart.is_empty():
		# Eine Zelle kann während der Anfahrt schon vor ihrem Gelände geprüft worden sein.
		for zelle: Vector2i in _zellen.keys():
			if _zellen[zelle] == null and (wiese.has(zelle) or hart.has(zelle)):
				_zellen.erase(zelle)
		_wiese[wurzel] = wiese
		_hart[wurzel] = hart


## Materialeigenschaften werden auf dem Hauptthread gelesen. Der Ladethread
## bekommt ausschließlich Werte und die endgültigen, zugeschnittenen Dreiecke.
static func bodenauftrag(m: ShaderMaterial, pos: PackedVector3Array, idx: PackedInt32Array) -> Array:
	var stil = m.get_shader_parameter("stil")
	var stil_i := 0 if stil == null else int(stil)
	var farbe = m.get_shader_parameter("farbe")
	var rand := m.shader.resource_path.ends_with("stadtrand.gdshader")
	var ist_wiese := false
	var basis := Vector3.ZERO
	if stil_i == 1 and farbe is Vector3:
		# stadt.gdshader rechnet sRGB -> linear, stadtrand.gdshader nimmt die Farbe linear.
		var f: Vector3 = farbe
		var lin := f if rand else Vector3(pow(f.x, 2.2), pow(f.y, 2.2), pow(f.z, 2.2))
		ist_wiese = lin.y > lin.x * 1.05 and lin.y > lin.z
		basis = lin
	# Hart: Wasser, Pflaster, Strasse (Innenstadt); am Stadtrand alles Waagerechte ausser Gelaende.
	var ist_hart: bool = stil_i in [2, 5, 6] if not rand else (m.get_shader_parameter("oben") == true and stil_i != 1)
	if not ist_wiese and not ist_hart:
		return []
	var fahrbahn: bool = m.get_shader_parameter("streckenfahrbahn") == true
	var pflaster: bool = stil_i == 5 if not rand else (ist_hart and farbe is Vector3 and (farbe as Vector3).x > 0.2)
	return [pos, idx, ist_wiese, basis, fahrbahn, pflaster]


static func rastere(auftraege: Array) -> Dictionary:
	var wiese := {}
	var hart := {}
	for abschnitt: Array in auftraege:
		var pos: PackedVector3Array = abschnitt[0]
		var idx: PackedInt32Array = abschnitt[1]
		var ist_wiese: bool = abschnitt[2]
		var basis: Vector3 = abschnitt[3]
		var fahrbahn: bool = abschnitt[4]
		for i in range(0, idx.size() - 2, 3):
			var p0 := pos[idx[i]]
			var p1 := pos[idx[i + 1]]
			var p2 := pos[idx[i + 2]]
			var n := (p1 - p0).cross(p2 - p0)
			if n.length_squared() < 1e-6:
				continue
			if ist_wiese and absf(n.normalized().y) < 0.85:
				continue          # steile Boeschung: keine Halme
			var ziel := wiese if ist_wiese else hart
			_eintragen(ziel,p0,p1,p2,basis,fahrbahn,abschnitt[5])
	return {"wiese": wiese, "hart": hart}


static func _eintragen(ziel: Dictionary,p0: Vector3,p1: Vector3,p2: Vector3,basis: Vector3,fahrbahn := false,pflaster := false) -> void:
	# Inverse Projektion einmal je Dreieck; pro Halm genügen danach zwei Skalarprodukte.
	var a := Vector2(p0.x, p0.z)
	var ab := Vector2(p1.x-p0.x, p1.z-p0.z)
	var ac := Vector2(p2.x-p0.x, p2.z-p0.z)
	var det := ab.cross(ac)
	if absf(det) < 0.000001:
		return
	var koeff_b := Vector2(ac.y, -ac.x) / det
	var koeff_c := Vector2(-ab.y, ab.x) / det
	var eintrag := [a, koeff_b, koeff_c, basis, fahrbahn, Vector3(p0.y, p1.y-p0.y, p2.y-p0.y), pflaster]
	var lo := Vector2i(floori(minf(p0.x, minf(p1.x, p2.x)) / ZELLE), floori(minf(p0.z, minf(p1.z, p2.z)) / ZELLE))
	var hi := Vector2i(floori(maxf(p0.x, maxf(p1.x, p2.x)) / ZELLE), floori(maxf(p0.z, maxf(p1.z, p2.z)) / ZELLE))
	if (hi.x - lo.x + 1) * (hi.y - lo.y + 1) > 400:
		return            # riesige Dreiecke (Gelaendeplatte am Rand): auslassen
	for zx in range(lo.x, hi.x + 1):
		for zz in range(lo.y, hi.y + 1):
			var k := Vector2i(zx, zz)
			if not ziel.has(k):
				ziel[k] = []
			(ziel[k] as Array).append(eintrag)


# --- Zellen um die Kamera -------------------------------------------------------------

func _process(_delta: float) -> void:
	var kam := get_viewport().get_camera_3d()
	if kam == null:
		return
	var hier := kam.global_position
	for w in _wiese.keys():
		if not is_instance_valid(w):
			_wiese.erase(w)
			_hart.erase(w)
	var mitte := Vector2i(floori(hier.x / ZELLE), floori(hier.z / ZELLE))
	var fahrend := stadt.fokus is VehicleBody3D
	var reichweite := 24.0 if fahrend else WEIT
	var r := int(ceil(reichweite / ZELLE))
	for k: Vector2i in _zellen.keys():
		var zm := (Vector2(k) + Vector2(0.5, 0.5)) * ZELLE
		if zm.distance_to(Vector2(hier.x, hier.z)) > WEIT + ZELLE:
			var n = _zellen[k]
			if n != null and is_instance_valid(n):
				bueschel_zahl -= int(n.get_meta("zahl", 0))
				n.queue_free()
			_zellen.erase(k)
	if _zelle_im_aufbau:
		return
	var neu: Array = []
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var k := mitte + Vector2i(dx, dz)
			if _zellen.has(k):
				continue
			var zm := (Vector2(k) + Vector2(0.5, 0.5)) * ZELLE
			var d := zm.distance_to(Vector2(hier.x, hier.z))
			if d <= reichweite + ZELLE * 0.5:
				neu.append([d, k])
	neu.sort_custom(func(a, b): return a[0] < b[0])
	if not neu.is_empty():
		_zelle_im_aufbau = true
		await _fuelle(neu[0][1])
		_zelle_im_aufbau = false


func _fuelle(k: Vector2i) -> void:
	var tris: Array = []
	var harte: Array = []
	var baeume: Array = []
	for w in _wiese:
		var z: Dictionary = _wiese[w]
		if z.has(k):
			tris.append_array(z[k])
			# Nur die neun benötigten Zellen ansehen. Die beiden Detailstufen
			# eines Baums teilen sich denselben Eintrag in Baumstaffel.
			var standorte: Dictionary = w.get_meta(&"baumstandorte",{})
			for dx in range(-1,2):
				for dz in range(-1,2):
					var feld := k+Vector2i(dx,dz)
					if standorte.has(feld):
						baeume.append_array(standorte[feld])
		var h: Dictionary = _hart[w]
		if h.has(k):
			harte.append_array(h[k])
	if tris.is_empty() and harte.is_empty():
		_zellen[k] = null
		return
	# Pro Zelle genau ein Auftrag. Der Worker liest nur die kopierten Listen
	# und unveränderlichen Belagsbilder. Szene und Renderer bleiben hier.
	var lagen := {}
	_auftrag = WorkerThreadPool.add_task(_berechne.bind(k, tris, harte, baeume, _belaege, lagen))
	while _auftrag >= 0 and not WorkerThreadPool.is_task_completed(_auftrag):
		await get_tree().process_frame
	if _auftrag < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_auftrag)
	_auftrag = -1
	var kam := get_viewport().get_camera_3d()
	if kam == null:
		return
	var mitte := (Vector2(k)+Vector2(0.5,0.5))*ZELLE
	if mitte.distance_to(Vector2(kam.global_position.x,kam.global_position.z)) > WEIT+ZELLE:
		return
	var knoten := Node3D.new()
	var gesamt := 0
	for sorte: String in lagen:
		var l: Array = lagen[sorte][0]
		var f: Array = lagen[sorte][1]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _netze[sorte]
		mm.instance_count = l.size()
		for i in l.size():
			mm.set_instance_transform(i, l[i])
			mm.set_instance_custom_data(i, f[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var mat_name := sorte if _materialien.has(sorte) else "blume"
		mi.material_override = _materialien[mat_name]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		knoten.add_child(mi)
		gesamt += l.size()
	knoten.set_meta("zahl", gesamt)
	if "--graszahl" in OS.get_cmdline_user_args():
		var t := {}
		for sorte: String in lagen:
			t[sorte] = (lagen[sorte][0] as Array).size()
		print("LALABERG_GRAS zelle=", k, " baeume=", baeume.size(), " ", t)
	add_child(knoten)
	_zellen[k] = knoten
	bueschel_zahl += gesamt


func _exit_tree() -> void:
	if _auftrag >= 0:
		WorkerThreadPool.wait_for_task_completion(_auftrag)
		_auftrag = -1


static func _berechne(k: Vector2i, tris: Array, harte: Array, baeume: Array, plaene: Array, lagen: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(k)
	var x0 := k.x * ZELLE
	var z0 := k.y * ZELLE
	var bluehstreifen := Rect2(x0,z0,ZELLE,ZELLE).intersects(Rect2(-1060,745,95,100))
	var am_platz := Rect2(x0,z0,ZELLE,ZELLE).intersects(Rect2(-1032,782,50,115))
	var bei_klinik := Rect2(x0, z0, ZELLE, ZELLE).intersects(Rect2(-1640, 91, 44, 34))
	# Wiese: Raster mit Zufallsversatz - gleichmaessig dicht, ohne Klumpen und Luecken.
	if not tris.is_empty():
		var schritt := 1.0 / sqrt(DICHTE)
		var n := int(ZELLE / schritt)
		for ix in n:
			for iz in n:
				var p := Vector2(x0 + (ix + rng.randf()) * schritt, z0 + (iz + rng.randf()) * schritt)
				var treffer = _hoehe(tris, p)
				if treffer == null:
					continue
				var y: float = treffer[0]
				var hart = _hoehe(harte, p)
				if hart != null and float(hart[0]) > y - 0.3:
					continue
				if am_platz and _hauszugang(p):
					continue
				if _belag_an(p, plaene) or (bei_klinik and Klinikum.auf_vorplatz(Vector3(p.x, 0.0, p.y))):
					continue
				# Nur auf der bereits geprüften Wiese, nie auf dem Belag oder
				# in der Zufahrt. Gruppen folgen den beiden Straßenrichtungen.
				if bluehstreifen and _platzblumen(lagen, p, y):
					continue
				var grund: Vector3 = treffer[1]
				_bewuchs(lagen, rng, p, y, grund, baeume)
	# Pflaster: Unkraut in den Fugen, in Gruppen (vor allem an Raendern und wenig betretenen Stellen).
	for t: Array in harte:
		if t.size() < 7 or not t[6]:
			continue
		var b_koeff: Vector2 = t[1]
		var c_koeff: Vector2 = t[2]
		var det := b_koeff.cross(c_koeff)
		var a: Vector2 = t[0]
		var ecke_b := a + Vector2(c_koeff.y, -c_koeff.x) / det
		var ecke_c := a + Vector2(-b_koeff.y, b_koeff.x) / det
		var lo := a.min(ecke_b).min(ecke_c)
		var rect := Rect2(lo, a.max(ecke_b).max(ecke_c) - lo)
		var flaeche := 0.5 / absf(det)
		var stueck := rect.intersection(Rect2(x0, z0, ZELLE, ZELLE))
		if stueck.get_area() <= 0.0:
			continue
		var zahl := int(flaeche * stueck.get_area() / maxf(rect.get_area(), 0.01) * UNKRAUT * 3.0)
		for i in mini(zahl, 300):
			var p := Vector2(stueck.position.x + rng.randf() * stueck.size.x, stueck.position.y + rng.randf() * stueck.size.y)
			if am_platz and _hauszugang(p):
				continue
			# Der begangene Hauptplatz ist frei, dort wächst nur am Hausfuß etwas.
			if p.y < 21.0 - p.x * 0.91 and p.y > -52.5 + 0.46 * p.x and absf(p.x) < 48.0 and absf(p.y) < 60.0:
				continue
			if _hartmannweg(p) or _gruppe(p / 2.5) < 0.62 or Stadt.auf_danziger_platz(p) or (bei_klinik and Klinikum.auf_vorplatz(Vector3(p.x, 0.0, p.y))):
				continue
			var treffer = _hoehe([t], p)
			if treffer == null:
				continue
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.6))
			_lege(lagen, "unkraut", Transform3D(b, Vector3(p.x, float(treffer[0]) + 0.004, p.y)), Color(0, 0, 0, 0))


## Was an einem Wiesenpunkt waechst: unter Baeumen Bodendecker und Laub, in Bluehflecken
## Blumen, sonst Gras.
static func _platzblumen(lagen: Dictionary, p: Vector2, y: float) -> bool:
	var q := (p - Vector2(-1040,770)).rotated(-0.588)
	var r := (p - Vector2(-989,807)).rotated(0.1565)
	var rand := absf(q.y) < 7.5 and q.x > -6.0 and q.x < 54.0
	var insel := absf(r.y) < 16.0 and absf(r.x) < 24.0
	if not rand and not insel:
		return false
	var ort := q if rand else r
	var fleck := sin(ort.x*0.95 + sin(ort.y*1.8)) + 0.68*cos(ort.y*2.7 + ort.x*0.29)
	if fleck < 0.18:
		return false
	var wert := fposmod(sin(p.dot(Vector2(12.9898,78.233)))*43758.5453,1.0)
	var rot := sin(ort.x*0.41+ort.y) > 0.27
	var art := "mohn" if rot else "hahnenfuss"
	var ton := Color("#dc5132") if rot else Color("#f5ce63")
	if fleck > 0.68 and wert > 0.28:
		art = "salbei"
		ton = Color("#8457c7") if rot else Color("#6049b4")
	elif wert < 0.24:
		art = "gaense"
		ton = Color("#faf6e3")
	var h := 0.89 + wert*0.32 if art != "gaense" else 2.0
	var breit := 1.10 if art == "salbei" else 1.65
	var basis := Basis(Vector3.UP, wert*TAU).scaled(Vector3(breit,h,breit))
	_lege(lagen, art, Transform3D(basis, Vector3(p.x,y-0.012,p.y)), ton)
	return true


static func _bewuchs(lagen: Dictionary, rng: RandomNumberGenerator, p: Vector2, y: float, grund: Vector3, baeume: Array) -> void:
	var drehung := Basis(Vector3.UP, rng.randf() * TAU)
	var farbe := Color(grund.x, grund.y, grund.z, 0.0)
	# Unter einem Baum: zum Stamm hin Efeu/Giersch statt Gras, dazwischen Laub.
	var schatten := 0.0
	for b: Array in baeume:
		var o: Vector3 = b[0]
		var r: float = b[1]
		var d := Vector2(o.x, o.z).distance_to(p)
		if d < r:
			schatten = maxf(schatten, 1.0 - d / r)
	if schatten > 0.0 and rng.randf() < smoothstep(0.0, 0.55, schatten):
		if rng.randf() < 0.12:
			_lege(lagen, "laub", Transform3D(drehung.scaled(Vector3.ONE * rng.randf_range(0.7, 1.3)), Vector3(p.x, y + 0.006, p.y)), farbe)
		elif rng.randf() < 0.55:
			var h := rng.randf_range(0.78, 1.53)
			_lege(lagen, "decker", Transform3D(drehung.scaled(Vector3(h, h * rng.randf_range(0.8, 1.2), h)), Vector3(p.x, y - 0.01, p.y)),
					Color(rng.randf(), 0, 0, 0))
		return
	# Bluehflecken: in manchen Flaechen dicht, sonst vereinzelt.
	var bluehen := smoothstep(0.35, 0.8, _gruppe(p / 14.0 + Vector2(2.0, 8.0)))
	if rng.randf() < 0.009 + 0.23 * bluehen * bluehen:
		var wahl := rng.randf()
		var summe := 0.0
		for bl: Array in BLUMEN:
			summe += float(bl[1])
			if wahl <= summe:
				var c: Color = bl[2]
				var h := rng.randf_range(0.75, 1.3)
				var g := rng.randf_range(1.1, 1.5)       # gut sichtbar wie im echten Rasen
				_lege(lagen, bl[0], Transform3D(drehung.scaled(Vector3(g, h * g, g)), Vector3(p.x, y - 0.01, p.y)), c)
				return
	var gemaeht := _gemaeht(p)
	var hoch := rng.randf_range(0.60, 1.27) * (0.56 if gemaeht else 1.04 + 0.82 * bluehen)
	var breit := rng.randf_range(0.85, 1.25)
	_lege(lagen, "gras", Transform3D(drehung.scaled(Vector3(breit, hoch, breit)), Vector3(p.x, y - 0.02, p.y)), farbe)


# Die Platten liegen als Instanzen auf dem Rasen. Abstand zum jeweiligen
# Mittelpunkt des Zugangs im lokalen Koordinatensystem der Hauswand.
static func _hauszugang(p: Vector2) -> bool:
	if p.y < 802.0:
		var q := (p-Vector2(-989.8,783.86)).rotated(0.1565)
		return absf(q.x-1.92)<1.02 and q.y>=0 and q.y<17.3
	var r := (p-Vector2(-1027.8,894.83)).rotated(1.7288)
	return minf(absf(r.x-5.47),absf(r.x-11.93))<1.45 and r.y>=0 and r.y<4.36


static func _lege(lagen: Dictionary, sorte: String, t: Transform3D, c: Color) -> void:
	# Erst die fertige Lage prüfen, damit sich der Zufallsstrom im Garten nicht ändert.
	if t.origin.x > -3377 and t.origin.x < -3107 and t.origin.z > 4728 and t.origin.z < 5010:
		if preload("res://scripts/westhof.gd").befestigt(t.origin):
			return
	if t.origin.x > -1744 and t.origin.x < -1613 and t.origin.z > -44 and t.origin.z < -4:
		if preload("res://scripts/wohnweg.gd").befestigt(Vector2(t.origin.x,t.origin.z)):
			return
	if t.origin.x> -1147 and t.origin.x< -1118 and t.origin.z> -564 and t.origin.z< -494:
		if preload("res://scripts/schulhof.gd").befestigt(t.origin):return
	if t.origin.x > -750 and t.origin.x < -728 and t.origin.z > 1055 and t.origin.z < 1076:
		if Katharinenschule.befestigt(t.origin):
			return
	if not lagen.has(sorte):
		lagen[sorte] = [[], []]
	(lagen[sorte][0] as Array).append(t)
	(lagen[sorte][1] as Array).append(c)


## Hoehe und Grundfarbe der Flaeche bei p (x, z), oder null.
static func _hoehe(tris: Array, p: Vector2, fahrbahn_y := NAN):
	for t: Array in tris:
		if is_finite(fahrbahn_y) and not t[4]:
			continue
		var rel: Vector2 = p - t[0]
		var b := rel.dot(t[1])
		var c := rel.dot(t[2])
		if b < 0.0 or c < 0.0 or b+c > 1.0:
			continue
		var h: Vector3 = t[5]
		var y := h.x + b*h.y + c*h.z
		if is_finite(fahrbahn_y) and absf(y - fahrbahn_y) > 0.50:
			continue
		return [y, t[3]]
	return null


## Ausschließlich Asphalt in der Höhe des vorgeschlagenen Standorts zählt.
## So bleiben Grünflächen unter einer Brücke oder über einem Tunnel frei nutzbar.
static func auf_fahrbahn(wurzel: Node3D, boden: Vector3) -> bool:
	if absf(boden.y-25.0) < 0.75 and Stadt.auf_danziger_platz(Vector2(boden.x,boden.z)):
		return true
	var zelle := Vector2i(floori(boden.x / ZELLE), floori(boden.z / ZELLE))
	var raster: Dictionary = wurzel.get_meta("harte_bodenflaechen", {})
	var tris: Array = raster.get(zelle, [])
	return _hoehe(tris, Vector2(boden.x, boden.z), boden.y) != null

static func _gruppe(p: Vector2) -> float:
	var i := p.floor()
	var f := p - i
	f = f * f * (Vector2(3, 3) - 2.0 * f)
	var a := _h(i)
	var b := _h(i + Vector2(1, 0))
	var c := _h(i + Vector2(0, 1))
	var d := _h(i + Vector2(1, 1))
	return lerpf(lerpf(a, b, f.x), lerpf(c, d, f.x), f.y)


static func _h(p: Vector2) -> float:
	return fposmod(sin(p.dot(Vector2(127.1, 311.7))) * 43758.5453, 1.0)


## Gemaehte Felder (60 m), wie die Maehstreifen im Rasenshader.
static func _gemaeht(p: Vector2) -> bool:
	return _h(Vector2(floorf(p.x / 60.0), floorf(p.y / 60.0)) + Vector2(4.0, 9.0)) >= 0.45


# --- Pflanzen bauen (lokal, Ursprung am Boden; Vertexfarbe: r Hoehe 0..1 fuer Wind und
# Verlauf, g Bluetenblatt, b Bluetenmitte, a Blatt) ----------------------------------------

func _baue_bueschel(halme: int, streu: float, h0: float, h1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	for i in halme:
		var w := rng.randf() * TAU
		var r := rng.randf() * streu
		_halm(st, Vector3(cos(w) * r, 0, sin(w) * r), w, rng.randf_range(h0, h1),
				rng.randf_range(0.15, 0.55), rng.randf_range(0.008, 0.014), Color(0, 0, 0, 0))
	st.index()
	return st.commit()


## Ein Halm: schmal zulaufend, nach aussen gebogen.
func _halm(st: SurfaceTool, fuss: Vector3, w: float, h: float, neig: float, breite: float, extra: Color) -> void:
	var richtung := Vector3(cos(w), 0, sin(w))
	var quer := Vector3(-sin(w + 0.4), 0, cos(w + 0.4))
	var t_werte := [0.0, 0.45, 0.8, 1.0]
	var punkte: Array[Vector3] = []
	for t: float in t_werte:
		punkte.append(fuss + Vector3(0, h * t, 0) + richtung * neig * h * t * t)
	var links: Array[Vector3] = []
	var rechts: Array[Vector3] = []
	for j in 3:
		var b: float = breite * (1.0 - float(t_werte[j]) * 0.85)
		links.append(punkte[j] - quer * b)
		rechts.append(punkte[j] + quer * b)
	var nrm := quer.cross(Vector3.UP).normalized()
	for j in 2:
		_dreieck(st, links[j], rechts[j], links[j + 1], t_werte[j], t_werte[j], t_werte[j + 1], nrm, extra)
		_dreieck(st, rechts[j], rechts[j + 1], links[j + 1], t_werte[j], t_werte[j + 1], t_werte[j + 1], nrm, extra)
	_dreieck(st, links[2], rechts[2], punkte[3], t_werte[2], t_werte[2], 1.0, nrm, extra)


func _dreieck(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ta: float, tb: float, tc: float, n: Vector3,
		extra := Color(0, 0, 0, 0)) -> void:
	for p in [[a, ta], [b, tb], [c, tc]]:
		st.set_color(Color(p[1], extra.g, extra.b, extra.a))
		st.set_normal(n)
		st.add_vertex(p[0])


## Ein Blatt als flache Raute (Laenge l, Breite b), am Fuss f, in Richtung w, Neigung n
## (0 flach am Boden .. 1 steil), Vertexfarbe a = 1.
func _blatt(st: SurfaceTool, f: Vector3, w: float, l: float, b: float, neigung: float, hoehe_t: float, art := 1.0) -> void:
	var vorn := Vector3(cos(w) * (1.0 - neigung), neigung, sin(w) * (1.0 - neigung)).normalized()
	var quer := Vector3(-sin(w), 0, cos(w))
	var spitze := f + vorn * l
	var mitte := f + vorn * l * 0.45
	var lp := mitte - quer * b
	var rp := mitte + quer * b
	var n := vorn.cross(quer).normalized()
	if n.y < 0.0:
		n = -n
	var x := Color(0, 0, 0, art)
	_dreieck(st, f, rp, lp, hoehe_t * 0.3, hoehe_t * 0.7, hoehe_t * 0.7, n, x)
	_dreieck(st, lp, rp, spitze, hoehe_t * 0.7, hoehe_t * 0.7, hoehe_t, n, x)


# Ein gemeinsames Netz für die violetten Ähren an den Platzrändern.
func _salbei() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 13:
		var w := i * 2.4
		_blatt(st, Vector3.ZERO, w, 0.16+0.045*sin(w), 0.025, 0.56+0.18*cos(w), 0.35)
	for i in 4:
		var w := i * 2.4
		var f := Vector3(cos(w),0,sin(w))*0.056
		var h := 0.33+0.055*sin(2.0*w)
		_halm(st,f,w,h,0.13,0.007,Color(0,0,0,0))
		var kopf := f*(1.0+0.13*h/0.056)+Vector3.UP*h
		# Versetzte Blütenquirle mit dunklerem Kelch, zur Spitze hin kleiner.
		var achse := Vector3(cos(w)*0.21, 1.0, sin(w)*0.21)
		for j in 6:
			var a := w+j*2.4
			var k := kopf + achse*(j*0.016)
			var radius := 0.012-j*0.0012
			for l in 3:
				var winkel := a + l*TAU/3.0
				var n := Vector3(cos(winkel),0,sin(winkel))
				var seite := n.cross(Vector3.UP)*radius*0.68
				var lippe := k+n*radius+achse*0.015
				var farbe := Color(0,0.62+0.07*j,0,0)
				_dreieck(st,k,lippe-seite,lippe+seite,1.0,1.0,1.0,(n+Vector3.UP).normalized(),farbe)
				_dreieck(st,lippe+seite,lippe-seite,k+achse*0.025,1.0,1.0,1.0,n,farbe)
	st.index()
	return st.commit()


func _baue_blume(art: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = art.hash()
	var bluete := Color(0, 1, 0, 0)
	var mitte_c := Color(0, 0, 1, 0)
	var h := 0.12
	var r := 0.018
	var blaetter := 8
	var koepfe := 1
	match art:
		"gaense":
			h = 0.07
			r = 0.012
			blaetter = 12
			koepfe = 3
		"loewenzahn":
			h = 0.18
			r = 0.022
			blaetter = 16
		"klee":
			h = 0.08
			r = 0.011
			blaetter = 10
			koepfe = 3
		"hahnenfuss":
			h = 0.30
			r = 0.012
			blaetter = 5
			koepfe = 3
		"mohn":
			h = 0.42
			r = 0.035
			blaetter = 4
	# Grundblaetter (Rosette) und ein paar Halme drumherum.
	var rosette := 7 if art == "loewenzahn" else 4
	for i in rosette:
		var w := i * TAU / rosette + rng.randf() * 0.4
		_blatt(st, Vector3.ZERO, w, rng.randf_range(0.05, 0.09) * (1.6 if art == "loewenzahn" else 1.0), 0.012, 0.25, 0.15)
	for i in 4:
		var w := rng.randf() * TAU
		_halm(st, Vector3(cos(w) * 0.04, 0, sin(w) * 0.04), w, rng.randf_range(0.06, 0.12), 0.3, 0.008, Color(0, 0, 0, 0))
	for k in koepfe:
		var w := rng.randf() * TAU
		var fuss := Vector3(cos(w), 0, sin(w)) * (0.0 if koepfe == 1 else rng.randf_range(0.02, 0.07))
		var hk := h * rng.randf_range(0.8, 1.15)
		# Stiel: duenner Halm, fast gerade.
		_halm(st, fuss, w, hk, 0.06, 0.004, Color(0, 0, 0, 0))
		var kopf := fuss + Vector3(cos(w) * 0.06 * hk, hk, sin(w) * 0.06 * hk)
		# Bluetenblaetter: ein Kranz leicht nach oben gewoelbt; Klee als Kugel aus Blaettchen.
		for j in blaetter:
			var bw := j * TAU / blaetter
			var aus := Vector3(cos(bw), 0.25 if art != "klee" else 0.9, sin(bw)).normalized()
			if art == "klee":
				aus = Vector3(cos(bw), (j % 3 - 1) * 0.8, sin(bw)).normalized()
			var quer := Vector3(-sin(bw), 0, cos(bw)) * r * 0.35
			var spitze := kopf + aus * r
			var n := Vector3.UP
			_dreieck(st, kopf - quer, kopf + quer, spitze, 1.0, 1.0, 1.0, n, bluete)
		# Mitte (gelb bei Gaensebluemchen, schwarz beim Mohn).
		if art in ["gaense", "mohn"]:
			for j in 6:
				var bw := j * TAU / 6.0
				var a := kopf + Vector3(cos(bw), 0.1, sin(bw)) * r * 0.28 + Vector3(0, 0.003, 0)
				var b := kopf + Vector3(cos(bw + TAU / 6.0), 0.1, sin(bw + TAU / 6.0)) * r * 0.28 + Vector3(0, 0.003, 0)
				_dreieck(st, kopf + Vector3(0, 0.005, 0), a, b, 1.0, 1.0, 1.0, Vector3.UP, mitte_c)
	st.index()
	return st.commit()


## Efeu und Giersch: ein Teppich aus breiten Blaettern in verschiedenen Hoehen.
func _baue_decker() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in 14:
		var w := rng.randf() * TAU
		var r := rng.randf() * 0.16
		var f := Vector3(cos(w) * r, rng.randf_range(0.0, 0.10), sin(w) * r)
		_blatt(st, f, rng.randf() * TAU, rng.randf_range(0.05, 0.085), rng.randf_range(0.025, 0.04),
				rng.randf_range(0.05, 0.35), clampf(f.y / 0.12 + 0.3, 0.0, 1.0))
	st.index()
	return st.commit()


## Falllaub: ein paar flache Blaetter am Boden (Vertexfarbe a = 0,5: Laubfarbe im Shader).
func _baue_laub() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 5:
		var w := rng.randf() * TAU
		var f := Vector3(cos(w), 0, sin(w)) * rng.randf() * 0.2
		_blatt(st, f, rng.randf() * TAU, rng.randf_range(0.05, 0.08), rng.randf_range(0.025, 0.035), 0.02, 0.0, 0.5)
	st.index()
	return st.commit()


## Unkraut in der Fuge: kleine Loewenzahnrosette und ein paar Grashalme.
func _baue_unkraut() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in 6:
		_blatt(st, Vector3.ZERO, i * TAU / 6.0 + rng.randf() * 0.5, rng.randf_range(0.04, 0.07), 0.01, 0.12, 0.2)
	for i in 6:
		var w := rng.randf() * TAU
		_halm(st, Vector3(cos(w), 0, sin(w)) * 0.02, w, rng.randf_range(0.04, 0.10), 0.4, 0.006, Color(0, 0, 0, 0))
	st.index()
	return st.commit()
