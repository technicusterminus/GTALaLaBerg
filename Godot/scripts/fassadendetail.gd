class_name Fassadendetail
extends Node
## Was an einer Hauswand vorsteht: Fensterbaenke, Fensterlaeden, Regenrinnen, Fallrohre und
## Nasenschilder - echte Geometrie vor der Shader-Fassade (shader/stadt.gdshader).
##
## Die Fenster malt der Shader aus der Weltposition (Achse 2,4 m in der Altstadt, 2,7 m
## draussen, Geschoss 3,25 m ab 0,4 m). Dieses Skript rechnet dasselbe Raster nach und setzt
## unter jedes Fenster ab dem ersten Stock eine Fensterbank aus Stein, ausserhalb der Altstadt
## an manchen Haeusern gruene oder braune Holzlaeden. Oben an der Traufe laeuft eine
## Regenrinne, an einer Hausecke kommt das Fallrohr herunter; in der Altstadt haengt an
## manchen Haeusern ein Nasenschild ueber dem Laden.
##
## Gesetzt wird nach dem Laden eines Sektors (wie die Laternen): welche Seite einer Wand
## draussen ist, sagt ein Strahl nach oben vor der Wand - draussen frei, drinnen das Dach.
## Alles als MultiMesh je Sektor und Teil.

const ALTSTADT_MITTE := Vector2(110.0, -40.0)   ## wie shader/stadt.gdshader
const ALTSTADT_R := 330.0
const RATHAUS := Vector2(-49.8, -30.6)
const SCHMALZTURM := Vector2(49.5, -18.5)
const GESCHOSS := 3.25
const ROHR_ECKE := 0.12   # Abstand des Fallrohrs von der Hausecke
static var _maske: Image
const WOHNZEILEN := preload("res://scripts/wohnzeilen.gd")   ## Codex: eigene Balkone und Eingänge
const SICHT := 260.0                ## weiter weg ist eine Fensterbank kein Pixel

const Hausformen := preload("res://scripts/hausformen.gd")
var stadt: Stadt
# Geladene Randsektoren erst bei Annaeherung ausstatten.
var _wartend := {}

var gesetzt := 0                    ## Fensterbaenke, fuer den Rauchtest
var _teile := {}                    ## Name -> Mesh
var _zaehler := {}                  ## Ausschlussgruende, fuer die Fehlersuche
var eingaenge := 0                  ## Hauseingaenge der Siedlung, fuer den Rauchtest
# Kein Sektor darf die gesamte Physikzeit fuer sich beanspruchen.
# Dekorationen erscheinen bis 416 m, daher vor der Sichtgrenze beginnen.
const VORLAUF := 560.0
var scheibe_us := 1100              ## je Bild; der Fotomodus nimmt sich mehr
var in_arbeit := 0                  ## Sektoren, deren Teile gerade entstehen
var _baubild := -1
var _frist_us := 0
var _wurzel: Node3D                 ## Sektor, der gerade bestueckt wird


# Mehrere Sektoren und Physikschritte teilen sich ein Zeitfenster
# pro gerendertem Bild. Strahltests bleiben im Physikschritt.
func _budget_verbraucht() -> bool:
	var bild := Engine.get_process_frames()
	if bild != _baubild:
		_baubild = bild
		_frist_us = Time.get_ticks_usec() + scheibe_us
	return Time.get_ticks_usec() >= _frist_us


func _physics_process(_delta: float) -> void:
	if _wartend.is_empty() or not is_instance_valid(stadt.fokus):
		return
	var p := Vector2(stadt.fokus.global_position.x,stadt.fokus.global_position.z)
	for id: String in _wartend.keys():
		var eintrag: Array = _wartend[id]
		if not is_instance_valid(eintrag[0]) or eintrag[0] != stadt.wurzel_von(id):
			_wartend.erase(id)
			continue
		if (eintrag[1] as Rect2).grow(VORLAUF).has_point(p):
			_wartend.erase(id)
			in_arbeit += 1
			await _verarbeite(eintrag[0],eintrag[2],false)
			in_arbeit -= 1
			break


## Steht im Umkreis des Fokus noch Fassadenarbeit aus?
func beschaeftigt() -> bool:
	if in_arbeit > 0:
		return true
	if not is_instance_valid(stadt.fokus):
		return false
	var p := Vector2(stadt.fokus.global_position.x,stadt.fokus.global_position.z)
	for eintrag: Array in _wartend.values():
		if is_instance_valid(eintrag[0]) and (eintrag[1] as Rect2).grow(VORLAUF).has_point(p):
			return true
	return false


var _zeilenbereich := Rect2()


func _ready() -> void:
	# Weit ausserhalb der Wohnzeilen entfaellt die Suche an allen Hauskanten.
	for sektor: Array in WOHNZEILEN.ZEILEN.values():
		for zeile: Array in sektor:
			var start: Vector3 = zeile[0]
			var a := Vector2(start.x,start.z)
			var b: Vector2 = zeile[1]
			var bereich := Rect2(a,b-a).abs().grow(2.51)
			_zeilenbereich = bereich if not _zeilenbereich.has_area() else _zeilenbereich.merge(bereich)
	# Aufnahmen als gemeinsame Vorgabe auch fuer die vorgebackenen Materialien.
	for shader: Shader in [preload("res://shader/stadt.gdshader"), preload("res://shader/hausblock.gdshader"), preload("res://shader/stadtrand.gdshader")]:
		shader.set_default_texture_parameter("glas_altstadt", preload("res://texturen/gegenblick_katharinenstrasse.jpg"))
		shader.set_default_texture_parameter("glas_wohnhof", preload("res://texturen/gegenblick_nord.jpg"))
	_baue_teile()
	stadt.sektor_bereit.connect(_sektor_bereit)


func _sektor_bereit(id: String) -> void:
	var wurzel := stadt.wurzel_von(id)
	if wurzel == null:
		return
	stadt.vormerken(wurzel,235.0,_ladenband.bind(wurzel))
	# Die Kollision des Sektors steht erst nach Physikschritten im Raum.
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_instance_valid(wurzel):
		return
	if wurzel.get_meta("index") == Vector2i(-4,-1):
		_wohnhoftore(wurzel)
	# Alle Netze des Sektors: die Abschnittsnetze (eigenes Material je Fläche) und die
	# Gebäudeblöcke aus haeuserblock.gd (ein Netz, Art in UV2). Die Fernstufe der Blöcke
	# (material_override) teilt das Netz mit der Nahstufe und bleibt außen vor.
	var netze: Array[MeshInstance3D] = []
	var box := AABB()
	for k in wurzel.get_children():
		var inst := k as MeshInstance3D
		if inst == null or not inst.mesh is ArrayMesh or inst.get_meta("ferne", false):
			continue
		# Gebackene Pakete setzen das Material als Override, der direkte Aufbau am Netz. Nur
		# Waende im Stadtshader tragen das Fensterraster dieser Teile: Fernstufe und
		# Stadtrand-Shader (Exporterhaeuser mit eigenen UV-Fenstern) bleiben ohne.
		var stoff := inst.material_override as ShaderMaterial
		if stoff == null:
			stoff = inst.mesh.surface_get_material(0) as ShaderMaterial if inst.mesh.get_surface_count() > 0 else null
		if stoff == null or stoff.shader == null or stoff.shader.resource_path.get_file() not in ["stadt.gdshader", "hausblock.gdshader"]:
			continue
		box = inst.get_aabb() if netze.is_empty() else box.merge(inst.get_aabb())
		netze.append(inst)
	if netze.is_empty():
		wurzel.set_meta(&"fassaden_fertig",true)
		return
	var bereich := Rect2(box.position.x,box.position.z,box.size.x,box.size.z)
	# Auch in dauerhaft geladenen Sektoren erst vor der Sichtgrenze
	# bestuecken. Der Vorlauf deckt den groessten Sichtbereich (416 m) ab.
	if stadt.fokus == null or "--wandvergleich" in OS.get_cmdline_user_args():
		_verarbeite(wurzel,netze,true)
	else:
		_wartend[id] = [wurzel,bereich,netze]


# Die vorbereiteten Wanddaten sparen den synchronen Rueckweg von der GPU.
# Der Netzpfad bleibt fuer aeltere Pakete und als Vergleich beim Test.
func _verarbeite(wurzel: Node3D, netze: Array[MeshInstance3D], sofort: bool) -> void:
	var daten: Dictionary = wurzel.get_meta("wanddaten",{})
	if not daten.is_empty() and not "--wandvergleich" in OS.get_cmdline_user_args():
		wurzel.remove_meta("wanddaten")
		if not daten.punkte.is_empty():
			await _bestuecke(wurzel,daten.punkte,daten.blind)
	else:
		await _ausstatten(wurzel,netze,sofort)
	# Erst jetzt stehen alle Türen. strassendetail.gd hält sie frei.
	if is_instance_valid(wurzel):
		wurzel.set_meta(&"fassaden_fertig",true)


func _ausstatten(wurzel: Node3D, netze: Array[MeshInstance3D], beim_laden := false) -> void:
	var dreiecke := PackedVector3Array()
	var blind := PackedByteArray()   # je Dreieck: 1 = ohne Fenster
	for inst in netze:
		var netz := inst.mesh as ArrayMesh
		for s in netz.get_surface_count():
			var m := inst.get_active_material(s) as ShaderMaterial
			if m == null or m.shader == null or m.shader.resource_path.get_file() not in ["stadt.gdshader", "hausblock.gdshader"]:
				continue
			# UV2 kodiert bei Gebaeudebloecken die Art pro Dreieck.
			# Bei einfachen Netzen reichen die Materialparameter zur Vorauswahl.
			if not (netz.surface_get_format(s) & Mesh.ARRAY_FORMAT_TEX_UV2):
				var typ = m.get_shader_parameter("stil")
				var front = m.get_shader_parameter("fassade")
				if typ == null or int(typ)!=3 or (front!=null and int(front)!=0):
					continue
			var a := netz.surface_get_arrays(s)
			var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			# Ohne Indexliste stehen die Dreiecksecken direkt hintereinander.
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if idx.is_empty():
				idx.resize(pos.size())
				for j in pos.size():
					idx[j] = j
			var arten = a[Mesh.ARRAY_TEX_UV2]
			if arten is PackedVector2Array and not arten.is_empty():
				# Gebäudeblock: nur Putzwand der Bürgerhäuser (Art 3, Fassade 0; 0,25 = blinde Felder
				# ohne Fenster, sie zählen nur für den Wandumriss).
				for i in range(0, idx.size() - 2, 3):
					while not beim_laden and i%768==0 and _budget_verbraucht():
						await get_tree().physics_frame
						if not is_instance_valid(wurzel):
							return
					if arten[idx[i]].is_equal_approx(Vector2(3, 0)) or arten[idx[i]].is_equal_approx(Vector2(3, 0.25)):
						dreiecke.append(pos[idx[i]])
						dreiecke.append(pos[idx[i + 1]])
						dreiecke.append(pos[idx[i + 2]])
						blind.append(1 if arten[idx[i]].y > 0.1 else 0)
				continue
			# Nicht gesetzte Parameter kommen als null (Standard: stil 0, fassade 0 = Buergerhaus).
			var stil = m.get_shader_parameter("stil")
			var fassade = m.get_shader_parameter("fassade")
			if stil == null or int(stil) != 3 or (fassade != null and int(fassade) != 0):
				continue
			for i in range(0, idx.size() - 2, 3):
				while not beim_laden and i%768==0 and _budget_verbraucht():
					await get_tree().physics_frame
					if not is_instance_valid(wurzel):
						return
				dreiecke.append(pos[idx[i]])
				dreiecke.append(pos[idx[i + 1]])
				dreiecke.append(pos[idx[i + 2]])
				blind.append(0)
	if "--wandvergleich" in OS.get_cmdline_user_args():
		var daten: Dictionary = wurzel.get_meta("wanddaten",{})
		var gleich: bool = not daten.is_empty() and daten.punkte==dreiecke and daten.blind==blind
		print("WANDTEST ",wurzel.name," gleich=",gleich," n=",blind.size()," neu=",daten.get("blind",[]).size())
	if dreiecke.is_empty():
		_zaehle("sektor_ohne_wand")
		return
	await _bestuecke(wurzel, dreiecke, blind)


## Fasst die Dreiecke zu Wandflaechen zusammen und setzt deren Teile.
func _bestuecke(wurzel: Node3D, d: PackedVector3Array, blind: PackedByteArray) -> void:
	var flaechen := {}
	for i in range(0, d.size(), 3):
		while i%192==0 and _budget_verbraucht():
			await get_tree().physics_frame
			if not is_instance_valid(wurzel):
				return
		var a := d[i]
		var b := d[i + 1]
		var c := d[i + 2]
		var n := (b - a).cross(c - a)
		if n.length_squared() < 1e-6:
			continue
		n = n.normalized()
		if absf(n.y) > 0.12:
			continue
		# Richtung wie im Shader auf 0,5 Grad gerastet, auf [0, PI) gefaltet.
		var w := atan2(n.x, -n.z)
		w = roundf(w / 0.0087266) * 0.0087266
		if w < 0.0:
			w += PI
		if w >= PI - 0.0001:
			w -= PI
		var nn := Vector2(sin(w), -cos(w))
		var ebene := Vector2(a.x, a.z).dot(nn)
		var schluessel := Vector2i(roundi(w / 0.0087266), roundi(ebene / 0.08))
		# Liegt eine Wand genau auf der 8-cm-Rundung, zerfiele sie sonst in zwei Flaechen mit je
		# eigenem Umriss, Fallrohr und eigenen Fensterverzierungen.
		for versatz: Vector2i in [Vector2i.ZERO, Vector2i(0, -1), Vector2i(0, 1)]:
			if flaechen.has(schluessel + versatz) and absf(flaechen[schluessel + versatz]["ebene"] - ebene) < 0.04:
				schluessel += versatz
				break
		if not flaechen.has(schluessel):
			flaechen[schluessel] = {"w": w, "ebene": ebene, "tri": [], "fenster": []}
		var t := Vector2(cos(w), sin(w))
		var eck := [Vector2(Vector2(a.x, a.z).dot(t), a.y), Vector2(Vector2(b.x, b.z).dot(t), b.y),
				Vector2(Vector2(c.x, c.z).dot(t), c.y)]
		(flaechen[schluessel]["tri"] as Array).append(eck)
		if blind[i / 3] == 0:
			(flaechen[schluessel]["fenster"] as Array).append(eck)
	var raum := wurzel.get_world_3d().direct_space_state
	_wurzel = wurzel
	var lagen := {}   # Teilname -> Array[Transform3D]
	for f: Dictionary in flaechen.values():
		while _budget_verbraucht():
			await get_tree().physics_frame
			if not is_instance_valid(wurzel):
				return
			_wurzel = wurzel
			raum = wurzel.get_world_3d().direct_space_state
		_flaeche(f, raum, lagen)
	if "--fassadenzahl" in OS.get_cmdline_user_args():
		print("LALABERG_FASSADE ", wurzel.name, " flaechen=", flaechen.size(), " baenke=", gesetzt, " ", _zaehler)
	var licht := PackedVector3Array()
	for name: String in lagen:
		if name=="leuchte" or name.begins_with("portal_"):
			for lage: Transform3D in lagen[name]:
				licht.append(lage * (Vector3(0,0,0.35) if name=="leuchte" else Vector3(0,2.32,0.57)))
		while _budget_verbraucht():
			await get_tree().physics_frame
			if not is_instance_valid(wurzel):
				return
		_mehrfach(wurzel, name, lagen[name])
	_lichtpunkte(wurzel,licht,"haustueren")


func _flaeche(f: Dictionary, raum: PhysicsDirectSpaceState3D, lagen: Dictionary) -> void:
	var w: float = f["w"]
	var ebene: float = f["ebene"]
	var tri: Array = f["tri"]
	var fenster: Array = f["fenster"]   # nur Felder, auf denen der Shader Fenster malt
	var t := Vector2(cos(w), sin(w))
	var nn := Vector2(sin(w), -cos(w))
	var u0 := INF
	var u1 := -INF
	var y0 := INF
	var y1 := -INF
	for dr: Array in tri:
		for p: Vector2 in dr:
			u0 = minf(u0, p.x)
			u1 = maxf(u1, p.x)
			y0 = minf(y0, p.y)
			y1 = maxf(y1, p.y)
	if u1 - u0 < 2.0 or y1 - y0 < 4.0:
		_zaehle("klein")
		return
	var welt := func(u: float, y: float, raus: float) -> Vector3:
		var xz := t * u + nn * (ebene + raus)
		return Vector3(xz.x, y, xz.y)
	# Draussen ist, wo es vor der Wand nach oben frei ist.
	var mu := (u0 + u1) * 0.5
	var my := y0 + minf(6.0, (y1 - y0) * 0.5)
	var plus := _frei_nach_oben(raum, welt.call(mu, my, 0.8))
	var minus := _frei_nach_oben(raum, welt.call(mu, my, -0.8))
	if plus == minus:
		_zaehle("seite_unklar_%s" % plus)
		return
	var aussen := 1.0 if plus else -1.0
	var mitte_xz: Vector2 = t * mu + nn * ebene
	var altstadt_d := mitte_xz.distance_to(ALTSTADT_MITTE)
	# Fronten direkt hinter der Stadtmauer: Gitter und Bänke ragten durch die Steine.
	if preload("res://scripts/hallendetail.gd").an_der_stadtmauer(mitte_xz,0.9):
		return
	if HauptplatzDaten.hat_eigene_front(mitte_xz, t):
		return
	if mitte_xz.distance_to(RATHAUS) < 14.0 or mitte_xz.distance_to(SCHMALZTURM) < 8.0 \
			or mitte_xz.distance_to(Vector2(376.35,111.04)) < 7.0 \
			or mitte_xz.distance_to(Vector2(398.7,108.2)) < 6.0:
		return
	# Der Shader wechselt das Raster hart bei ALTSTADT_R: nur Waende, die darueber reichen, fallen aus.
	var ende0: Vector2 = t * u0 + nn * ebene
	var ende1: Vector2 = t * u1 + nn * ebene
	if (ende0.distance_to(ALTSTADT_MITTE) < ALTSTADT_R) != (ende1.distance_to(ALTSTADT_MITTE) < ALTSTADT_R):
		return
	var altstadt := altstadt_d < ALTSTADT_R
	var achse := 2.4 if altstadt else 2.7
	# Basis: lokal X entlang der Wand, Z nach draussen, Y nach oben.
	var raus3 := Vector3(nn.x, 0, nn.y) * aussen
	var lang3 := Vector3(t.x, 0, t.y)
	var basis := Basis(lang3, Vector3.UP, raus3)
	if basis.determinant() < 0.0:
		basis = Basis(-lang3, Vector3.UP, raus3)
	var haus := _hash(Vector2(roundf(mu), roundf(ebene)))
	# An den Wohnzeilen und entlang der Stadtstrecke sind die Fenster breiter (Maske im
	# Shader); Klapplaeden laegen dort auf dem Glas.
	var wohnzeile := _von_wohnzeile(mitte_xz)
	var breit := wohnzeile or _breite_fenster(mitte_xz)
	var laeden := not altstadt and haus > 0.5 and not breit
	# Je Haus eine eigene Handschrift: Verdachungen ueber den Fenstern, ein Gurtgesims ueber
	# dem Laden - nicht jedes Haus hat alles.
	var zweit := _hash(Vector2(roundf(ebene), roundf(mu)) + Vector2(3.1, 7.7))
	# Ein Motiv pro Front. Bei Giebeln und kurzen Wandstuecken unten
	# pruefen, ob das komplette Profil auf der Wand Platz findet.
	var bekroenung := "verdachung"
	if altstadt and zweit > 0.24:
		bekroenung = "stichbogen" if zweit < 0.56 else "dreieck"
	var verdachung := zweit < (0.79 if altstadt else 0.38)
	var gurt := zweit > 0.55
	var bankname := "bank_alt" if altstadt else "bank"
	# --- Hauseingaenge (Nachkriegssiedlung) ------------------------------------------
	# Je Treppenhaus eine Tuer an der Traufseite, die zum Gehweg schaut: Holztuer mit
	# Oberlicht, Vordach (Betonplatte oder Glas auf Stahl), Stufe und Wandleuchte. Die
	# Tuer sitzt auf einer Fensterachse und verdeckt das unterste Fenster dort.
	var tueren := {}    # Achse i -> Oberkante der Tuer
	var balkone := {}   # Achse i -> Unterkante der ersten Balkontuer (Fensterunterkante)
	# Die neuen Teile nutzen dieselben Ausschlussflaechen wie die Fenster.
	var frei := not breit and not fenster.is_empty() and u1-u0>=6.4 and y1-y0>=5.4
	var erker_achse := floori(lerpf(u0,u1,0.36+0.28*haus)/achse)
	var erker_offen := frei and zweit<(0.63 if altstadt else 0.32)
	var siedlungswand := Rect2(Siedlungshof.GEBIET).has_point(mitte_xz) and u1 - u0 >= 7.0 \
			and _traufseite(tri, y1) and not wohnzeile
	var strassenseite := siedlungswand and _zum_gehweg(raum, welt, mu, aussen)
	if siedlungswand and not strassenseite:
		_balkone(lagen, basis, welt, raum, tri, u0, u1, y0, achse, aussen, ebene, balkone)
	if frei and not siedlungswand and (altstadt or _traufseite(tri,y1)):
		# In der Altstadt liegt die Tuer auf einem Schaufensterpfeiler,
		# in den Wohnstrassen auf einer ganzen Fensterachse.
		var i := floori(mu/achse)
		var pfeiler := -0.204*aussen   # das Schaufensterraster des Shaders laeuft von aussen gesehen gegen t
		var um := roundf((mu-pfeiler)/3.4)*3.4+pfeiler if altstadt else (i+0.5)*achse
		var boden := _boden(raum,welt.call(um,y0+5.5,aussen*0.53),y0)
		if is_finite(boden) and um>u0+1.17 and um<u1-1.17 and _innen(tri,Vector2(um,boden+1.5)):
			var weg := false
			for dist in [3.4,6.4,9.4]:
				if Gras.auf_fahrbahn(_wurzel,welt.call(um,boden,aussen*dist)):
					weg=true
					break
			var platz := weg or (altstadt and haus<0.7)
			for seite in [-0.87,0.87]:
				if not platz: break
				var y := _boden(raum,welt.call(um+seite,boden+3.0,aussen*0.38),boden)
				platz = is_finite(y) and absf(y-boden)<0.078 and _innen(tri,Vector2(um+seite,boden+2.85))
			if platz:
				if altstadt:
					var portal: String = ["portal_gruen","portal_eiche","portal_blau"][int(haus*3.0)]
					_lege(lagen,portal,Transform3D(basis,welt.call(um,boden,0.0)))
					eingaenge+=1
				elif _innen(fenster,Vector2(um,boden+1.65)):
					var fuss := 0.4+(ceilf((boden-0.4)/GESCHOSS-0.27)+0.27)*GESCHOSS
					var top := maxf(boden+2.75,fuss+1.64)
					if top-boden<3.55 and top<y1-0.65:
						tueren[i]=boden
						_eingang(lagen,basis,welt,um,boden,top,haus)
	if strassenseite:
		var zahl := maxi(1, roundi((u1 - u0) / 15.0))
		for e in zahl:
			var i := floori((u0 + (u1 - u0) * (e + 0.5) / zahl) / achse)
			var um := (i + 0.5) * achse
			var boden := _boden(raum, welt.call(um, y0 + 9.0, aussen * 1.2), y0)
			if is_nan(boden) or not (_innen(tri, Vector2(um - 0.8, boden + 0.3)) and _innen(tri, Vector2(um + 0.8, boden + 0.3))):
				continue
			# Oben bis ueber das unterste Fenster, das die Tuer verdeckt (Raster wie unten).
			var top := boden + 2.75
			for n in range(n_unten(boden), n_unten(boden) + 2):
				var fu := 0.4 + (n + 0.27) * GESCHOSS
				if fu < boden + 2.9 and fu + 1.55 + 0.08 > top:
					top = fu + 1.55 + 0.08
			if top - boden > 4.6 or not _innen(tri, Vector2(um, top + 0.5)):
				continue
			tueren[i] = boden
			_eingang(lagen, basis, welt, um, boden, top, _hash(Vector2(um, ebene) + Vector2(5.3, 1.9)))
	# --- Fenster -------------------------------------------------------------------
	var n0 := int(ceil((y0 + 2.2 - 0.4) / GESCHOSS))
	var n1 := int(floor((y1 - 0.4) / GESCHOSS))
	var i0 := int(floor(u0 / achse))
	var i1 := int(floor(u1 / achse))
	# Die Breite einer Fensterachse bleibt ueber alle Geschosse gleich.
	var breite_felder := PackedByteArray()
	for i in range(i0, i1 + 1):
		var um := (i + 0.5) * achse
		breite_felder.append(int(wohnzeile or _breites_feld(t * um + nn * ebene)))
	for n in range(n0, n1 + 1):
		var unten := 0.4 + (n + 0.27) * GESCHOSS
		var oben := unten + 1.55
		for i in range(i0, i1 + 1):
			var um := (i + 0.5) * achse
			if tueren.has(i) and unten < float(tueren[i]) + 2.9:
				continue
			# Hinter der Balkonbruestung: Balkontuer, keine Fensterbank.
			if balkone.has(i) and unten >= float(balkone[i]) - 0.01:
				continue
			# Je Fensterfeld wie im Shader: am Rand der Strecke stehen beide Arten in einer Wand.
			var feld_breit := breite_felder[i-i0] != 0
			var halb := 1.025 if laeden else (0.78 if feld_breit else 0.616)
			if not (_innen(fenster, Vector2(um, unten + 0.5)) and _innen(tri, Vector2(um - halb, unten - 0.1)) and _innen(tri, Vector2(um + halb, unten - 0.1))
					and _innen(tri, Vector2(um - halb, oben + 0.1)) and _innen(tri, Vector2(um + halb, oben + 0.1))):
				continue
			# LoD2-Ladenfronten folgen dem Gelaende bis 2,85 m ueber dem
			# Gehweg. Die Wand dahinter reicht bis unter die Strasse. Keine
			# Wohnungsrahmen auf dem Glas oder mitten im Schaufenstersockel.
			if altstadt and unten < y0 + 7.0:
				var vorplatz := _boden(raum, welt.call(um, unten + 1.75, aussen * 0.65), unten - 1.0)
				if not is_nan(vorplatz) and unten - 0.1 < vorplatz + 2.85:
					continue
			# Genau ein Erker pro geeigneter Front. Keine Ueberlagerung
			# mit Laeden, Fensterbank, Balkon, Vordach oder Fallrohr.
			if erker_offen and i==erker_achse and um>u0+1.23 and um<u1-1.23 and not tueren.has(i) and not balkone.has(i):
				var grund := _boden(raum,welt.call(um,unten+0.4,aussen*0.84),y0)
				if is_finite(grund) and unten-grund>=4.15 and unten-grund<8.4 and oben+0.74<y1:
					if _innen(tri,Vector2(um-0.91,oben+0.36)) and _innen(tri,Vector2(um+0.91,oben+0.36)):
						_lege(lagen,"erker_holz" if haus<0.5 else "erker_kalk",Transform3D(basis,welt.call(um,unten,0.0)))
						erker_offen=false
						continue
			_lege(lagen, bankname, Transform3D(basis, welt.call(um, unten - 0.03, 0.0) + raus3 * 0.0))
			gesetzt += 1
			if not feld_breit:
				var sockel := Transform3D(basis,welt.call(um,unten,0.0))
				if not laeden:
					_lege(lagen,"fasche_alt" if altstadt else "fasche",sockel)
				# Keine Kaesten im Erdgeschoss oder vor Tueren und Balkonen.
				if n>n0 and _hash(Vector2(um,unten+ebene)) < (0.27 if altstadt else 0.16):
					_lege(lagen,"blumen",sockel)
				elif n>n0 and not laeden and zweit<0.54 and (i-i0+int(haus*5))%3==0 and _innen(tri,Vector2(um,unten-0.36)):
					_lege(lagen,"gitter_alt" if altstadt else "gitter",sockel)
			if verdachung and not feld_breit and _innen(tri, Vector2(um, oben + 0.47)) \
					and _innen(tri,Vector2(um-0.68,oben+0.27)) and _innen(tri,Vector2(um+0.68,oben+0.27)):
				_lege(lagen, bekroenung, Transform3D(basis, welt.call(um, oben + 0.16, 0.0)))
			if laeden:
				var farbe := "laden_blau" if haus < 0.64 else ("laden_gruen" if haus < 0.85 else "laden_braun")
				_lege(lagen, farbe, Transform3D(basis, welt.call(um - 0.475 - 0.25, unten, 0.0)))
				_lege(lagen, farbe, Transform3D(basis, welt.call(um + 0.475 + 0.25, unten, 0.0)))
	# --- Gurtgesims ueber dem Erdgeschoss --------------------------------------------
	if gurt:
		var gy := 0.4 + n0 * GESCHOSS - 0.25
		var a := u0 + 0.05
		var b := u1 - 0.05
		if gy > y0 + 2.6 and _innen(tri, Vector2(a + 0.1, gy)) and _innen(tri, Vector2(b - 0.1, gy)):
			_lege(lagen, "gurt", Transform3D(basis * Basis.from_scale(Vector3(b - a, 1, 1)), welt.call((a + b) * 0.5, gy, 0.0)))
	# --- Regenrinne und Fallrohr -----------------------------------------------------
	# Waagerechte Oberkanten: Traufe. Daran die Rinne, an einem Ende das Fallrohr.
	var traufen: Array = []
	for dr: Array in tri:
		for k in 3:
			var p: Vector2 = dr[k]
			var q: Vector2 = dr[(k + 1) % 3]
			if absf(p.y - q.y) < 0.04 and p.y > y1 - 0.06 and absf(p.x - q.x) > 0.2:
				traufen.append([minf(p.x, q.x), maxf(p.x, q.x), p.y])
	traufen = _traufzuege(traufen, (u1 - u0) * 0.3)
	var rohr_gesetzt := false
	for tr: Array in traufen:
		var a: float = tr[0]
		var b: float = tr[1]
		var y: float = tr[2]
		if frei and b-a>7.5 and haus<0.59 and y-y0>5.5:
			var anzahl := mini(3,maxi(1,floori((b-a)/6.6)))
			for g in anzahl:
				var u := lerpf(a,b,(g+0.5)/anzahl)
				var mitte: Vector3 = welt.call(u,y,-aussen*1.48)
				_dachplatz(raum,lagen,basis,mitte,zweit>0.54)
		var s := Transform3D(basis * Basis.from_scale(Vector3(b - a, 1, 1)), welt.call((a + b) * 0.5, y - 0.06, 0.0))
		_lege(lagen, "rinne_kupfer" if haus > 0.8 else "rinne", s)
		# Traufgesims: profiliertes Putzband unter der Rinne.
		_lege(lagen, "traufgesims", Transform3D(basis * Basis.from_scale(Vector3(b - a, 1, 1)), welt.call((a + b) * 0.5, y - 0.12, 0.0)))
		if not rohr_gesetzt:
			rohr_gesetzt = true
			# An die Hausecke: bevorzugt das Traufende, das auch Wandende ist.
			var links_frei := a - u0 < 0.3
			var rechts_frei := u1 - b < 0.3
			var links_rohr := haus < 0.5 if links_frei == rechts_frei else links_frei
			var ru := a + ROHR_ECKE if links_rohr else b - ROHR_ECKE
			if not links_frei and not rechts_frei:
				ru = clampf(roundf(ru / achse) * achse, a, b)   # zwischen zwei Fensterachsen
			var hoehe := y - 0.1 - y0
			_zaehle("rohr_ende" if minf(ru - u0, u1 - ru) < 0.35 else "rohr_mitten")
			_lege(lagen, "rohr_kupfer" if haus > 0.8 else "rohr",
					Transform3D(basis * Basis.from_scale(Vector3(1, hoehe, 1)), welt.call(ru, y0, 0.0)))
	# Giebelseite ohne Traufe: das Fallrohr an der Ecke, wo die Dachkante am tiefsten ist.
	if not rohr_gesetzt and y1 - y0 > 7.0:
		# Halbe Giebel (Nachbarhaus an der Firstlinie) haben eine hohe Seite: dort liefe das
		# Rohr mitten durch die Doppelfassade bis zur Spitze.
		var links := _oberkante(tri, u0 + 0.15)
		var rechts := _oberkante(tri, u1 - 0.15)
		var ecke := u0 + ROHR_ECKE if (haus < 0.5 if absf(links - rechts) < 0.5 else links < rechts) else u1 - ROHR_ECKE
		var ecke_oben := _oberkante(tri, ecke)
		if ecke_oben - y0 > 4.0:
			_lege(lagen, "rohr_kupfer" if haus > 0.8 else "rohr",
					Transform3D(basis * Basis.from_scale(Vector3(1, ecke_oben - 0.1 - y0, 1)), welt.call(ecke, y0, 0.0)))
	# --- Nasenschild -----------------------------------------------------------------
	if altstadt and haus > 0.55 and haus < 0.8 and u1 - u0 > 5.0:
		var su := mu + (haus - 0.67) * 8.0
		var sy := y0 + 3.3
		if _innen(tri, Vector2(su, sy + 0.6)) and _innen(tri, Vector2(su, sy - 0.5)):
			_lege(lagen, "schild_arm", Transform3D(basis, welt.call(su, sy, 0.0)))
			var farben := ["schild_gruen", "schild_rot", "schild_blau", "schild_gold"]
			_lege(lagen, farben[int(haus * 97.0) % farben.size()], Transform3D(basis, welt.call(su, sy, 0.0)))


# Nur auf durchgehenden, zur Traufe geneigten Dachflaechen. Beide
# Wangen muessen aufliegen, das hintere Ende im Dach verschwinden.
func _dachplatz(raum: PhysicsDirectSpaceState3D, lagen: Dictionary, basis: Basis, mitte: Vector3, breit: bool) -> void:
	var halb := 1.06 if breit else 0.74
	var vorn := _boden(raum,mitte+Vector3.UP*9.0,mitte.y)
	if not is_finite(vorn) or vorn-mitte.y<0.85 or vorn-mitte.y>2.63:
		return
	for s in [-halb,halb]:
		var ecke: Vector3 = mitte+basis.x*s+Vector3.UP*9.0
		var y := _boden(raum,ecke,mitte.y)
		if not is_finite(y) or absf(y-vorn)>0.09:
			return
		var hinten := _boden(raum,ecke-basis.z*1.93,vorn)
		if not is_finite(hinten) or hinten-vorn<1.47 or hinten-vorn>2.61:
			return
	mitte.y=vorn
	_lege(lagen,"gaube_doppel" if breit else "gaube_zink",Transform3D(basis,mitte))


## Die Wand ist an den Fensterfeldern geteilt, ihre Traufe besteht aus vielen kurzen Kanten:
## zu durchgehenden Zuegen verbinden. Was kuerzer als mindestens ist (gekappte Giebelspitze), ist
## keine Traufe. Der laengste Zug steht vorn, an ihm haengt das Fallrohr.
func _traufzuege(kanten: Array, mindestens: float) -> Array:
	kanten.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var zuege: Array = []
	for k: Array in kanten:
		if not zuege.is_empty() and k[0] < zuege[-1][1] + 0.05:
			zuege[-1][1] = maxf(zuege[-1][1], k[1])
			zuege[-1][2] = maxf(zuege[-1][2], k[2])
		else:
			zuege.append(k.duplicate())
	zuege = zuege.filter(func(z: Array) -> bool: return z[1] - z[0] >= mindestens)
	zuege.sort_custom(func(p: Array, q: Array) -> bool: return p[1] - p[0] > q[1] - q[0])
	return zuege


## Erste Fensterreihe, deren Unterkante ueber dem Boden liegt (Raster wie im Shader).
func n_unten(boden: float) -> int:
	return int(floor((boden - 0.4) / GESCHOSS - 0.27))


## Traufseite: die Wand hat eine waagerechte Oberkante (an der Giebelseite steigt sie an).
func _traufseite(tri: Array, y1: float) -> bool:
	var lang := 0.0   # die Wand ist an den Fensterfeldern geteilt: Stuecke zusammenzaehlen
	for dr: Array in tri:
		for k in 3:
			var p: Vector2 = dr[k]
			var q: Vector2 = dr[(k + 1) % 3]
			if absf(p.y - q.y) < 0.04 and p.y > y1 - 0.06:
				lang += absf(p.x - q.x)
	return lang > 3.0


## Liegt vor der Wand (3 bis 14 m) ein Gehweg oder eine Strasse? Dann ist das die Hausseite.
func _zum_gehweg(raum: PhysicsDirectSpaceState3D, welt: Callable, mu: float, aussen: float) -> bool:
	for raus in [3.0, 5.5, 8.0, 11.0, 14.0]:
		for du in [-3.0, 0.0, 3.0]:
			var p: Vector3 = welt.call(mu + du, 0.0, aussen * raus)
			var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 400, 0), p - Vector3(0, 100, 0))
			q.collision_mask = 1
			var treffer := raum.intersect_ray(q)
			if treffer.is_empty():
				continue
			if Gras.auf_fahrbahn(_wurzel, treffer["position"]):
				return true
	return false


## Bodenhoehe vor der Tuer (Strahl von oben), NAN ohne Treffer nahe der Wandunterkante.
func _boden(raum: PhysicsDirectSpaceState3D, p: Vector3, y0: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(p, Vector3(p.x, y0 - 3.0, p.z))
	q.collision_mask = 1
	var treffer := raum.intersect_ray(q)
	if treffer.is_empty():
		return NAN
	var y: float = treffer["position"].y
	return y if y < y0 + 4.0 else NAN


## Gartenseite der Siedlungshaeuser: je Treppenhaus links und rechts ein Balkon pro
## Obergeschoss (Betonplatte, Bruestung aus farbigen Platten, an manchen Haeusern
## Blumenkaesten mit Geranien). Die Balkontuer ist das Shaderfenster dahinter.
func _balkone(lagen: Dictionary, basis: Basis, welt: Callable, raum: PhysicsDirectSpaceState3D,
		tri: Array, u0: float, u1: float, y0: float, achse: float, aussen: float, ebene: float,
		balkone: Dictionary) -> void:
	var w := _hash(Vector2(roundf(ebene), roundf(u0)) + Vector2(9.1, 2.3))
	if w < 0.15:
		return    # nicht jedes Haus hat Balkone
	var farbe: String = ["balkon_grau", "balkon_gelb", "balkon_gruen", "balkon_blau", "balkon_rot", "balkon_grau"][int(w * 6.0) % 6]
	var blumen := fmod(w * 13.0, 1.0) < 0.45
	var zahl := maxi(1, roundi((u1 - u0) / 15.0))
	for e in zahl:
		var mitte := floori((u0 + (u1 - u0) * (e + 0.5) / zahl) / achse)
		var boden := _boden(raum, welt.call((mitte + 0.5) * achse, y0 + 9.0, aussen * 2.0), y0)
		if is_nan(boden):
			continue
		for i: int in [mitte - 1, mitte + 1]:
			var um := (i + 0.5) * achse
			var n := n_unten(boden) + 1
			while n < 40:
				var unten := 0.4 + (n + 0.27) * GESCHOSS
				n += 1
				if unten < boden + 2.9:
					continue
				# Platz fuer die Balkontuer (Fenster) und die Platte daneben auf der Wand.
				if not (_innen(tri, Vector2(um - 1.3, unten - 0.95)) and _innen(tri, Vector2(um + 1.3, unten - 0.95))
						and _innen(tri, Vector2(um - 0.6, unten + 1.65)) and _innen(tri, Vector2(um + 0.6, unten + 1.65))):
					break
				if not balkone.has(i):
					balkone[i] = unten
				var lage := Transform3D(basis, welt.call(um, unten - 0.92, 0.0))
				_lege(lagen, farbe, lage)
				if blumen and _hash(Vector2(um, unten)) < 0.6:
					_lege(lagen, "blumenkasten", lage)


func _eingang(lagen: Dictionary, basis: Basis, welt: Callable, um: float, boden: float, top: float, w: float) -> void:
	var tuer: String = ["tuer_braun", "tuer_gruen", "tuer_rot", "tuer_weiss", "tuer_braun"][int(w * 5.0) % 5]
	# Die Sockelschale steht 10 cm vor der Wand: Blatt und Oberlicht sitzen davor im Futter.
	var vor := basis.z * 0.095
	_lege(lagen, tuer, Transform3D(basis, welt.call(um, boden + 0.17, 0.0) + vor))
	var licht := top - (boden + 2.42)
	if licht > 0.12:
		_lege(lagen, "oberlicht", Transform3D(basis * Basis.from_scale(Vector3(1, licht, 1)),
				welt.call(um, boden + 2.42, 0.0) + vor))
	_lege(lagen, "tuerrahmen", Transform3D(basis * Basis.from_scale(Vector3(1, top - boden, 1)),
			welt.call(um, boden, 0.0)))
	_lege(lagen, "tuersturz", Transform3D(basis, welt.call(um, top, 0.0)))
	_lege(lagen, "vordach_glas" if fmod(w * 7.0, 1.0) < 0.35 else "vordach_beton",
			Transform3D(basis, welt.call(um, top + 0.12, 0.0)))
	_lege(lagen, "stufe", Transform3D(basis, welt.call(um, boden, 0.0)))
	_lege(lagen, "leuchte", Transform3D(basis, welt.call(um + (0.95 if w < 0.5 else -0.95), boden + 2.05, 0.0)))
	eingaenge += 1
	if "--fassadenzahl" in OS.get_cmdline_user_args():
		print("LALABERG_TUER ", tuer, " ", welt.call(um, boden, 0.0), " raus ", basis.z)


## Dieselbe Maske wie "wohnung" in stadtoberflaeche.gdshaderinc (Blaukanal, 1 m je Pixel).
func _breite_fenster(punkt: Vector2) -> bool:
	if _maske == null:
		_maske = preload("res://strecke/stadtstrecke.png").get_image()
		if _maske.is_compressed():
			_maske.decompress()
	for dx in [-1.0, 0.0, 1.0]:
		for dz in [-1.0, 0.0, 1.0]:
			var p := Vector2i((punkt + Vector2(1500.0 + dx, 64.0 + dz)).floor())
			if Rect2i(Vector2i.ZERO, _maske.get_size()).has_point(p) and roundi(_maske.get_pixelv(p).b * 255.0 / 40.0) > 0:
				return true
	return false


## Wie hauspunkt in stadtoberflaeche.gdshaderinc, abgefragt in der Mitte des Fensterfelds.
func _breites_feld(punkt: Vector2) -> bool:
	if _maske == null:
		_breite_fenster(punkt)
	if _maske == null:
		return false
	var p := Vector2i((punkt + Vector2(1500.0, 64.0)).floor())
	return Rect2i(Vector2i.ZERO, _maske.get_size()).has_point(p) and roundi(_maske.get_pixelv(p).b * 255.0 / 40.0) > 0


## Liegt die Wand auf einer Wohnzeile von Codex (wohnzeilen.gd)? Dann baut sie ihre
## Balkone und Eingänge selbst; hier entfällt alles, damit nichts doppelt steht.
func _von_wohnzeile(punkt: Vector2) -> bool:
	if not _zeilenbereich.has_point(punkt):
		return false
	for k: Vector2i in WOHNZEILEN.ZEILEN:
		for zeile: Array in WOHNZEILEN.ZEILEN[k]:
			var a: Vector3 = zeile[0]
			var ende: Vector2 = zeile[1]
			var a2 := Vector2(a.x, a.z)
			var b2 := Vector2(ende.x, ende.y)
			var seg := b2 - a2
			var t := clampf((punkt - a2).dot(seg) / maxf(seg.length_squared(), 0.0001), 0.0, 1.0)
			if punkt.distance_to(a2 + seg * t) < 2.5:
				return true
	return false


func _zaehle(was: String) -> void:
	_zaehler[was] = int(_zaehler.get(was, 0)) + 1


var _dachfrage := PhysicsRayQueryParameters3D.new()


func _frei_nach_oben(raum: PhysicsDirectSpaceState3D, p: Vector3) -> bool:
	# Von oben herab: die Kollision zaehlt nur Vorderseiten, ein Strahl von innen nach oben
	# ginge durchs Dach.
	_dachfrage.from = p + Vector3(0, 80, 0)
	_dachfrage.to = p
	_dachfrage.collision_mask = 1
	return raum.intersect_ray(_dachfrage).is_empty()


## Liegt p (u, y) in einer der Dreiecksflaechen?
func _innen(tri: Array, p: Vector2) -> bool:
	for dr: Array in tri:
		if Geometry2D.point_is_inside_triangle(p, dr[0], dr[1], dr[2]):
			return true
	return false


## Hoechster Punkt der Wand bei u (Giebelkante).
func _oberkante(tri: Array, u: float) -> float:
	var y := -INF
	for dr: Array in tri:
		for k in 3:
			var p: Vector2 = dr[k]
			var q: Vector2 = dr[(k + 1) % 3]
			if (p.x - u) * (q.x - u) <= 0.0 and absf(p.x - q.x) > 0.001:
				y = maxf(y, lerpf(p.y, q.y, (u - p.x) / (q.x - p.x)))
	return y


func _hash(p: Vector2) -> float:
	return fposmod(sin(p.dot(Vector2(12.9898, 78.233))) * 43758.5453, 1.0)


func _lege(lagen: Dictionary, name: String, t: Transform3D) -> void:
	if not lagen.has(name):
		lagen[name] = [] as Array[Transform3D]
	(lagen[name] as Array).append(t)


# Punktwolken statt eigener Nodes pro Leuchte. Der Sektor nimmt die
# Quellen beim Entladen automatisch aus der Auswahl.
func _lichtpunkte(wurzel: Node3D, punkte: PackedVector3Array, art: String) -> void:
	if punkte.is_empty():
		return
	wurzel.set_meta(art, punkte)
	wurzel.add_to_group("lichtpunkte")


func _ladenband(wurzel: Node3D) -> void:
	var raster: Vector2i = wurzel.get_meta("index")
	var e := stadt.eintrag_fuer(Vector3(raster.x+0.5,0,raster.y+0.5)*stadt.sektorgroesse)
	# Auch bei gebackenen Sektoren nur das Ladenband holen (vier
	# Sektoren, jeweils unter 100 kB). Die übrigen Abschnitte überspringen.
	var laeden := PackedVector3Array()
	var offset := 0
	for a: Dictionary in e.get("abschnitte",[]):
		var n := int(a.v)
		if a.n == "LoD2_Laden" and n % 8 == 0:
			var datei := FileAccess.open("res://daten/sektoren/%s.msh" % e.id, FileAccess.READ)
			if datei:
				datei.seek(offset)
				laeden = stadt._zu_vec3(datei.get_buffer(n * 12).to_float32_array())
			break
		offset += n * (20 if a.get("uv",false) else 12) + int(a.i) * 4
	if not laeden.is_empty():
		await _ladenzeilen(wurzel,laeden)
	if is_instance_valid(wurzel):
		wurzel.set_meta(&"laeden_fertig",true)


var verdeckte_laeden := 0   ## Schaufenster, vor denen unmittelbar eine Mauer steht


func _ladenzeilen(wurzel: Node3D, ecken: PackedVector3Array) -> void:
	var rahmen: Array[Transform3D] = []
	var licht := PackedVector3Array()
	for i in range(0,ecken.size()-7,8):
		var a := ecken[i]
		var b := ecken[i+1]
		var breite := a.distance_to(b)
		if breite<0.92:
			continue
		# Jeweils nur einen Teil des Viertels pro Bild aufbauen.
		if i%384==376:
			await get_tree().process_frame
			if not is_instance_valid(wurzel):
				return
		# Die letzten beiden Ecken liegen in der Wand, 3 cm hinter der Scheibe.
		var vorne := a-ecken[i+6]
		if vorne.length_squared()<0.0001:
			continue
		var rechts := Vector3.UP.cross(vorne).normalized()
		var basis := Basis(rechts,Vector3.UP,rechts.cross(Vector3.UP))
		var mitte := a.lerp(b,0.5)
		var punkt := Vector2(mitte.x,mitte.z)
		# Der geschlossene LoD2-Sockel liefert auch Schaufenster in der Toröffnung.
		# Beide Stirnseiten und die Gewölbewangen bleiben über die volle Höhe frei.
		var turm := punkt-Vector2(49.74,-18.59)
		if absf(turm.dot(Vector2(0.9265,0.3763)))<4.2 and absf(turm.dot(Vector2(-0.3763,0.9265)))<4.1:
			continue
		if HauptplatzDaten.hat_eigene_front(punkt,Vector2(rechts.x,rechts.z)):
			continue
		# Direkt hinter der Stadtmauer sieht niemand einen Laden, nur sein Rahmen ragte durch die Steine.
		if preload("res://scripts/hallendetail.gd").an_der_stadtmauer(punkt,0.9):
			verdeckte_laeden += 1
			continue
		# Vorhandene Schreinerarbeit der Bergstraße freilassen.
		var bestand := false
		if Rect2(79,1,54,44).has_point(punkt):
			for paar in preload("res://scripts/bergstrasse.gd").ZEILEN:
				var start: Vector3 = paar[0]
				if mitte.distance_squared_to(start.lerp(paar[1],0.5))<0.04:
					bestand = true
					break
		if not bestand:
			rahmen.append(Transform3D(basis*Basis.from_scale(Vector3(breite-0.04,1,1)),mitte))
		if breite>1.36:
			licht.append(mitte+basis.z*0.53+Vector3.UP*1.15)
	if not rahmen.is_empty():
		_mehrfach(wurzel,"laden_rahmen",rahmen)
	if "--fassadenzahl" in OS.get_cmdline_user_args():
		print("LALABERG_LADEN ",wurzel.name," rahmen=",rahmen.size()," verdeckt gesamt=",verdeckte_laeden)
	_lichtpunkte(wurzel,licht,"auslagen")


func _mehrfach(wurzel: Node3D, name: String, lagen: Array) -> void:
	# Eine Sichtgrenze am Sektormittelpunkt blendet nahe Haeuser am Rand
	# aus. Lokale Gruppen lassen sich ausserdem hinter der Kamera verwerfen.
	if not name.begins_with("gitter") and not name.begins_with("laden_") and not name.begins_with("portal_") and not name.begins_with("erker_") and name not in ["fasche","fasche_alt","blumen","bank","bank_alt","stichbogen","dreieck"]:
		_gruppe(wurzel,name,lagen)
		return
	var gruppen := {}
	for lage: Transform3D in lagen:
		var zelle := Vector2i(floori(lage.origin.x/128.0),floori(lage.origin.z/128.0))
		if not gruppen.has(zelle):
			gruppen[zelle] = []
		gruppen[zelle].append(lage)
	for gruppe: Array in gruppen.values():
		_gruppe(wurzel,name,gruppe)


func _gruppe(wurzel: Node3D, name: String, lagen: Array) -> void:
	# Die Straßenausstattung braucht diese Positionen erst deutlich später.
	# Noch hier aus den Originaldaten übernehmen, bevor das Netz an die GPU geht.
	if name.begins_with("tuer") or name.begins_with("portal") or name.begins_with("laden"):
		var raster: Dictionary = wurzel.get_meta(&"zugangsraster",{})
		for lage: Transform3D in lagen:
			var p := lage.origin
			var feld := zugangsfeld(p)
			if not raster.has(feld):
				raster[feld] = PackedVector3Array()
			raster[feld].append(p)
		wurzel.set_meta(&"zugangsraster",raster)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _teile[name]
	mm.instance_count = lagen.size()
	for i in lagen.size():
		mm.set_instance_transform(i, lagen[i])
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.name = "Fassade_" + name
	inst.visibility_range_end = SICHT
	if name in ["blumen","fasche_alt","fasche","stichbogen","dreieck","gitter","gitter_alt"]:
		inst.visibility_range_end = 118.0
		inst.visibility_range_end_margin = 8.0
	elif name.begins_with("portal_") or name.begins_with("erker_"):
		inst.visibility_range_end = 165.0
	elif name.begins_with("laden_"):
		inst.visibility_range_end = 152.0
	# Flache Teile liegen wenige Zentimeter vor der Wand, Rinnen im Schatten der Traufe. Ihr
	# eigener Schatten fällt kaum auf, kostet aber je Schattenstufe einen Zeichenaufruf.
	var flach := name in ["gurt","tuersturz","tuerrahmen","oberlicht","leuchte","stufe","fasche","fasche_alt"] \
			or name.begins_with("rinne") or name.begins_with("rohr") or name.begins_with("tuer_") or name.begins_with("schild_") or name.begins_with("gitter")
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if flach else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var weit := name == "gurt" or name.begins_with("rinne") or name.begins_with("rohr")
	if flach and not weit and inst.visibility_range_end >= 200.0:
		inst.visibility_range_end = 140.0
	if inst.visibility_range_end >= 140.0 and not (name.begins_with("portal_") or name.begins_with("erker_") or name.begins_with("laden_")):
		# Weit sichtbare Teile in Feldern von 250 m: Auch in der Feldecke bleiben sie bis 80 m
		# sicher stehen, bei einem Bruchteil der Zeichenaufrufe kleiner Felder.
		preload("res://scripts/sichtfeld.gd").haenge(wurzel,inst,250.0 if inst.visibility_range_end >= 200.0 else 0.0,lagen)
	else:
		wurzel.add_child(inst)


static func zugangsfeld(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/8.0),floori(p.z/8.0))


# --- Die Teile (lokal: X entlang der Wand, Y hoch, Z nach draussen, Ursprung auf der Wand) ---

func _wohnhoftore(wurzel: Node3D) -> void:
	const Hof = preload("res://scripts/frieda_weber.gd")
	var raum := wurzel.get_world_3d().direct_space_state
	var lagen := {}
	var basis := Basis(Vector3.UP,-Hof.HOFRICHTUNG.angle())
	var breite := Hof.HOFANFANG.distance_to(Vector2(-1619.48,-43.73))/9.0
	for i in 9:
		var ort := Hof.HOFANFANG + Hof.HOFRICHTUNG * ((i+0.5)*breite)
		var fuss := ort + Hof.HOFQUER*0.38
		var dach := ort - Hof.HOFQUER*0.28
		var y := _boden(raum,Vector3(fuss.x,51,fuss.y),27.5)
		if not is_finite(y):
			continue
		var decke := _boden(raum,Vector3(dach.x,51,dach.y),y)
		if not is_finite(decke) or decke-y<2.05:
			continue
		var stil: int = [1,0,2,1,2,0,1,1,0][i]
		var key := "hoftor_"+str(stil)
		if not _teile.has(key):
			_teile[key] = Hausformen.new().hoftor(stil)
		_lege(lagen,key,Transform3D(basis,Vector3(ort.x,y,ort.y)))
	for key: String in lagen:
		_gruppe(wurzel,key,lagen[key])


func _baue_teile() -> void:
	var form := Hausformen.new()
	_teile["laden_rahmen"] = form.ladenrahmen()
	_teile["gitter_alt"] = form.fenstergitter(true)
	_teile["gitter"] = form.fenstergitter(false)
	_teile["portal_gruen"] = form.portal(0)
	_teile["portal_eiche"] = form.portal(1)
	_teile["portal_blau"] = form.portal(2)
	_teile["erker_kalk"] = form.erker(false)
	_teile["erker_holz"] = form.erker(true)
	_teile["gaube_zink"] = form.schleppgaube(false)
	_teile["gaube_doppel"] = form.schleppgaube(true)
	var stein := _mat(Color(0.70, 0.68, 0.63), 0.8)
	var zink := _mat(Color(0.56, 0.58, 0.59), 0.5, 0.6)
	var kupfer := _mat(Color(0.36, 0.50, 0.42), 0.55, 0.35)     # Patina, wie auf alten Altstadtdaechern
	var eisen := _mat(Color(0.05, 0.05, 0.05), 0.5, 0.6)
	# Fensterbank: Steinplatte 1,19 m breit, 6 cm hoch, 20 cm vor der Wand.
	_teile["bank_alt"] = form.stuecke([[Vector3(0,-0.03,0.091),Vector3(1.19,0.06,0.216),Color(0.70,0.68,0.63),Hausformen.STEIN]])
	_teile["bank"] = form.stuecke([[Vector3(0,-0.02,0.068),Vector3(1.15,0.035,0.165),Color(0.50,0.52,0.53),Hausformen.BLECH]])
	# Gesimse aus Putz (hell, wie die Faschen im Shader): gestufte Profile, die Schatten werfen.
	var putz := _mat(Color(0.80, 0.78, 0.73), 0.9)
	_teile["fasche"] = _fensterprofil(_mat(Color(0.84,0.82,0.77),0.89),false)
	_teile["fasche_alt"] = _fensterprofil(stein,true)
	_teile["blumen"] = preload("res://scripts/fenstergruen.gd").new().baue()
	var traufe := ArrayMesh.new()
	_kasten(traufe, putz, Vector3(1.0, 0.10, 0.10), Vector3(0, -0.20, 0.05))
	_kasten(traufe, putz, Vector3(1.0, 0.08, 0.18), Vector3(0, -0.11, 0.09))
	_kasten(traufe, putz, Vector3(1.0, 0.10, 0.27), Vector3(0, -0.02, 0.135))
	_teile["traufgesims"] = traufe
	var gurtnetz := ArrayMesh.new()
	_kasten(gurtnetz, putz, Vector3(1.0, 0.16, 0.06), Vector3(0, 0.0, 0.03))
	_kasten(gurtnetz, putz, Vector3(1.0, 0.06, 0.11), Vector3(0, 0.05, 0.055))
	_teile["gurt"] = gurtnetz
	var verd := ArrayMesh.new()
	_kasten(verd, putz, Vector3(1.30, 0.07, 0.14), Vector3(0, 0.035, 0.07))
	_kasten(verd, putz, Vector3(1.20, 0.10, 0.07), Vector3(0, -0.05, 0.035))
	_teile["verdachung"] = verd
	_teile["stichbogen"] = _fenstergiebel(putz, true)
	_teile["dreieck"] = _fenstergiebel(stein, false)
	_teile["laden_blau"] = form.laden(Color(0.24,0.34,0.39))
	# Fensterladen: Holz mit Lamellen (Rillen in der Farbe), 48 cm breit, Fensterhoehe.
	_teile["laden_gruen"] = form.laden(Color(0.10, 0.24, 0.13))
	_teile["laden_braun"] = form.laden(Color(0.28, 0.15, 0.08))
	# Regenrinne: halbrund (als Sechseck), 13 cm, ein Meter lang (wird gestreckt).
	_teile["rinne"] = _rinne_netz(zink)
	_teile["rinne_kupfer"] = _rinne_netz(kupfer)
	_teile["rohr"] = _rohr_netz(zink)
	_teile["rohr_kupfer"] = _rohr_netz(kupfer)
	# Hauseingang: Holztuer 1,1 x 2,25 m mit Glasausschnitt, Rahmen, Oberlicht, Vordach,
	# Betonstufe und eine runde Wandleuchte (Milchglas). Ursprung auf der Wand.
	var beton := Color(0.62, 0.61, 0.58)
	for f in [["tuer_braun", Color(0.30, 0.17, 0.08)], ["tuer_gruen", Color(0.10, 0.23, 0.15)],
			["tuer_rot", Color(0.38, 0.10, 0.07)], ["tuer_weiss", Color(0.80, 0.79, 0.74)]]:
		_teile[f[0]] = form.haustuer(f[0], f[1])
	_teile["oberlicht"] = form.oberlicht()
	_teile["tuersturz"] = form.tuersturz()
	_teile["tuerrahmen"] = form.tuerfutter()   # 1 m hoch, auf die Tuerhoehe gestreckt
	_teile["vordach_beton"] = form.stuecke([[Vector3(0,0.06,0.525),Vector3(1.90,0.12,1.05),beton,Hausformen.STEIN],
			[Vector3(0,0.10,1.06),Vector3(1.92,0.05,0.03),Hausformen.ZINK,Hausformen.BLECH]])
	var gdach := ArrayMesh.new()
	var scheibe := _mat(Color(0.62, 0.72, 0.74, 0.6), 0.05)
	scheibe.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_kasten(gdach, scheibe, Vector3(1.70, 0.02, 0.95), Vector3(0, 0.10, 0.48))
	_kasten(gdach, eisen, Vector3(1.74, 0.05, 0.04), Vector3(0, 0.07, 0.95))
	_kasten(gdach, eisen, Vector3(0.04, 0.05, 0.95), Vector3(-0.85, 0.07, 0.48))
	_kasten(gdach, eisen, Vector3(0.04, 0.05, 0.95), Vector3(0.85, 0.07, 0.48))
	_kasten(gdach, eisen, Vector3(0.025, 0.025, 0.75), Vector3(-0.80, 0.32, 0.40))
	_kasten(gdach, eisen, Vector3(0.025, 0.025, 0.75), Vector3(0.80, 0.32, 0.40))
	_teile["vordach_glas"] = gdach
	_teile["stufe"] = form.stuecke([[Vector3(0,0.085,0.25),Vector3(1.60,0.17,0.50),beton,Hausformen.STEIN]])
	var leuchte := ArrayMesh.new()
	var milch := _mat(Color(0.95, 0.93, 0.85), 0.3)
	milch.emission_enabled = true
	milch.emission = Color(1.0, 0.85, 0.6)
	milch.emission_energy_multiplier = 0.25
	_kasten(leuchte, eisen, Vector3(0.14, 0.14, 0.04), Vector3(0, 0, 0.02))
	_kasten(leuchte, milch, Vector3(0.16, 0.16, 0.12), Vector3(0, 0, 0.10))
	_teile["leuchte"] = leuchte
	# Balkon: Betonplatte 2,6 x 1,3 m, Bruestung 0,9 m aus Platten in den Farben der
	# Fuenfziger, Handlauf aus Stahl. Ursprung auf der Wand in Hoehe des Balkonbodens.
	for f in [["balkon_grau", Color(0.58, 0.58, 0.56)], ["balkon_gelb", Color(0.80, 0.68, 0.32)],
			["balkon_gruen", Color(0.36, 0.52, 0.40)], ["balkon_blau", Color(0.34, 0.46, 0.60)],
			["balkon_rot", Color(0.62, 0.30, 0.24)]]:
		_teile[f[0]] = form.balkon(f[1])
	var kasten := ArrayMesh.new()   # aussen an der Bruestung, rote und rosa Geranien
	_kasten(kasten, _mat(Color(0.45, 0.25, 0.14), 0.8), Vector3(1.6, 0.18, 0.20), Vector3(0, 0.88, 1.40))
	_kasten(kasten, _mat(Color(0.16, 0.34, 0.12), 0.9), Vector3(1.55, 0.14, 0.26), Vector3(0, 1.02, 1.40))
	var rot := _mat(Color(0.78, 0.08, 0.07), 0.7)
	var rosa := _mat(Color(0.86, 0.36, 0.52), 0.7)
	for k in 7:
		_kasten(kasten, rot if k % 3 != 1 else rosa, Vector3(0.14, 0.12, 0.16),
				Vector3(-0.66 + k * 0.22, 1.11 + 0.03 * float(k % 2), 1.38 + 0.05 * float(k % 3 - 1)))
	_teile["blumenkasten"] = kasten
	# Nasenschild: schmiedeeiserner Arm 0,9 m, darunter die Tafel.
	# Lokal Z ist "raus": der Arm steht 0,95 m von der Wand ab, die Tafel haengt quer zur
	# Wand darunter (man liest sie, wenn man die Gasse entlanggeht).
	var arm := ArrayMesh.new()
	_kasten(arm, eisen, Vector3(0.035, 0.035, 0.95), Vector3(0, 0.55, 0.475))     # Ausleger
	_kasten(arm, eisen, Vector3(0.03, 0.30, 0.03), Vector3(0, 0.40, 0.12))        # Strebe
	_kasten(arm, eisen, Vector3(0.14, 0.18, 0.02), Vector3(0, 0.50, 0.01))        # Wandplatte
	_kasten(arm, eisen, Vector3(0.015, 0.08, 0.015), Vector3(0, 0.50, 0.30))      # Ketten
	_kasten(arm, eisen, Vector3(0.015, 0.08, 0.015), Vector3(0, 0.50, 0.86))
	_teile["schild_arm"] = arm
	var gold := _mat(Color(0.62, 0.48, 0.18), 0.35, 0.8)
	for f in [["schild_gruen", Color(0.08, 0.22, 0.14)], ["schild_rot", Color(0.38, 0.06, 0.06)],
			["schild_blau", Color(0.07, 0.12, 0.28)], ["schild_gold", Color(0.55, 0.42, 0.15)]]:
		var netz := ArrayMesh.new()
		_kasten(netz, _mat(f[1], 0.6), Vector3(0.03, 0.46, 0.62), Vector3(0, 0.22, 0.58))
		_kasten(netz, gold, Vector3(0.035, 0.03, 0.66), Vector3(0, 0.46, 0.58))
		_kasten(netz, gold, Vector3(0.035, 0.03, 0.66), Vector3(0, -0.02, 0.58))
		_kasten(netz, gold, Vector3(0.035, 0.46, 0.03), Vector3(0, 0.22, 0.26))
		_kasten(netz, gold, Vector3(0.035, 0.46, 0.03), Vector3(0, 0.22, 0.90))
		_teile[f[0]] = netz


	# Gestufte Gesimse und Schilder bestehen aus mehreren Quadern mit
	# demselben Material. Pro Material reicht ein Drawcall je Gruppe.
	for name: String in _teile:
		var original := _teile[name] as ArrayMesh
		if original == null or original.get_surface_count() < 2:
			continue
		var nach_material := {}
		for i in original.get_surface_count():
			var mat := original.surface_get_material(i)
			if not nach_material.has(mat):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				st.set_material(mat)
				nach_material[mat] = st
			nach_material[mat].append_from(original,i,Transform3D.IDENTITY)
		if nach_material.size() < original.get_surface_count():
			var gemeinsam := ArrayMesh.new()
			for st: SurfaceTool in nach_material.values():
				st.commit(gemeinsam)
			_teile[name] = gemeinsam


func _mat(farbe: Color, rau: float, metall := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = farbe
	m.roughness = rau
	m.metallic = metall
	return m


func _kasten(netz: ArrayMesh, mat: Material, groesse: Vector3, mitte: Vector3) -> void:
	var b := BoxMesh.new()
	b.size = groesse
	var a := b.get_mesh_arrays()
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in pos.size():
		pos[i] += mitte
	a[Mesh.ARRAY_VERTEX] = pos
	netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	netz.surface_set_material(netz.get_surface_count() - 1, mat)


# Ein Netz je Profil, mit seitlichen Gewaenden und vorspringendem Sturz.
# Profilierter Sturz mit schmaler Tropfkante. Die Profile entstehen nur
# zweimal, alle Fenster eines Typs teilen Netz, Material und Zeichenaufruf.
func _fenstergiebel(mat: Material, rund: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := BoxMesh.new()
	box.size = Vector3(1.29,0.072,0.132)
	st.append_from(box,0,Transform3D(Basis.IDENTITY,Vector3(0,-0.014,0.062)))
	var segmente := 8 if rund else 2
	var a := Vector3(-0.65,0.052,0.075)
	for j in range(1,segmente+1):
		var t := j*2.0/segmente-1.0
		var b := Vector3(0.65*t,0.052+(0.147*(1.0-t*t) if rund else 0.192*(1.0-absf(t))),0.075)
		var d := b-a
		box.size = Vector3(d.length()+0.009,0.069,0.168)
		st.append_from(box,0,Transform3D(Basis(Vector3.BACK,atan2(d.y,d.x)),(a+b)*0.5))
		a=b
	box.size = Vector3(0.122,0.194,0.156)
	st.append_from(box,0,Transform3D(Basis.IDENTITY,Vector3(0,0.097,0.067)))
	st.set_material(mat)
	return st.commit()


func _fensterprofil(mat: Material, historisch: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := BoxMesh.new()
	var b := 0.118 if historisch else 0.074
	var tief := 0.154 if historisch else 0.104
	box.size = Vector3(b,1.58,tief)
	for seite in [-1,1]:
		st.append_from(box,0,Transform3D(Basis.IDENTITY,Vector3(seite*(0.477+b*0.5),0.763,tief*0.5-0.008)))
	box.size = Vector3(0.955+2*b,b,tief+0.022)
	st.append_from(box,0,Transform3D(Basis.IDENTITY,Vector3(0,1.55+b*0.5,tief*0.5)))
	if historisch:
		box.size = Vector3(0.15,0.16,0.215)
		st.append_from(box,0,Transform3D(Basis.IDENTITY,Vector3(0,1.60,0.058)))
	st.set_material(mat)
	return st.commit()


func _rinne_netz(mat: Material) -> ArrayMesh:
	var netz := ArrayMesh.new()
	_kasten(netz, mat, Vector3(1.0, 0.09, 0.13), Vector3(0, 0.0, 0.08))
	_kasten(netz, mat, Vector3(1.0, 0.03, 0.03), Vector3(0, 0.045, 0.145))    # Wulst am Rand
	return netz


func _rohr_netz(mat: Material) -> ArrayMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.05
	c.bottom_radius = 0.05
	c.height = 1.0
	c.radial_segments = 8
	c.rings = 1
	var a := c.get_mesh_arrays()
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in pos.size():
		pos[i] += Vector3(0, 0.5, 0.09)
	a[Mesh.ARRAY_VERTEX] = pos
	var netz := ArrayMesh.new()
	netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	netz.surface_set_material(0, mat)
	return netz
