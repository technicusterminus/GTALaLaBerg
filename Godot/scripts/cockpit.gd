extends Node3D
# Ein Atlas fuer drei Instrumente, nur im gefahrenen Auto.
var blick := Camera3D.new()
var spiegel := SubViewport.new()
var rueckblick := Camera3D.new()
var spiegel_takt := 0.0
var atlas := SubViewport.new()
var tafel := Control.new()
var wagen: Auto
var karte: Karte
var netz: Polizei
var kmh := 0
var route := PackedVector3Array()
var _weg := PackedVector3Array()   ## die berechnete Route ohne den Startpunkt
var _stelle := 0                   ## Abschnitt von _weg, auf dem der Wagen gerade ist
var berechnet := 0                 ## zählt die Neuberechnungen
var ziel := Vector3.INF
var start := Vector3.INF
var rest := 0.0
var takt := 0.0
var titel := ""
var _letzter_titel := ""
const M := Vector2(256,181)
const BLAU := Color("091628")
const HELL := Color("53e0ff")
const GOLD := Color("ffad44")

func einbauen(a: Auto, k: Karte, n: Polizei) -> void:
	wagen = a
	karte = k
	netz = n
	a._huelle.add_child(self)
	var p := Wagenmesh._profil(a.modell)
	var x: float = (0.5-p.windschutz[0])*p.laenge
	var g: float = p.gurt
	var i := roundi((float(p.windschutz[1])+float(p.heckscheibe[0]))*0.5*(p.dach.size()-1))
	var z: float = -(p.halbe_breite[i]+0.013)*0.405
	add_child(blick)
	blick.near = 0.04
	blick.far = 3000
	blick.fov = 73
	blick.position = Vector3(x-1.134,minf(g+0.215,p.dach[i]-0.124),z+0.09)
	blick.basis = Basis.looking_at(Vector3(1,-0.185,0.13).normalized(),Vector3.UP)
	blick.make_current()
	_spiegel(p.laenge)
	var licht := OmniLight3D.new()
	licht.position = Vector3(x-0.67,g+0.08,0)
	licht.light_color = Color("bddcff")
	licht.light_energy = 0.058
	licht.omni_range = 0.94
	licht.omni_attenuation = 0.75
	add_child(licht)
	atlas.size = Vector2i(1024,320)
	atlas.disable_3d = true
	atlas.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(atlas)
	tafel.size = Vector2(atlas.size)
	atlas.add_child(tafel)
	tafel.draw.connect(_zeichnen)
	_schirm(Vector3(x-0.53,g-0.056,0),Vector2(0.27,0.168),Rect2(0,0,512,320))
	for j in 2:
		_schirm(Vector3(x-0.529,g+0.018,z+0.077*(2*j-1)),Vector2(0.114,0.114),Rect2(512+j*256,0,256,256))

# Gemeinsame Spielwelt, Blick nach hinten. Die Nahgrenze schneidet
# die eigene Karosserie ab. Die Spiegelflaeche bleibt aus dem Bild.
func _spiegel(laenge: float) -> void:
	var mesh := wagen._karosserie.mesh
	if Wagenmesh.Flotte.TYPEN.has(wagen.modell):
		var platz := MeshInstance3D.new()
		mesh = Wagenmesh.fahrerplatz(wagen.modell)
		platz.mesh = mesh
		add_child(platz)
	if not mesh.has_meta("spiegel"):
		return
	var ort: Vector3 = mesh.get_meta("spiegel")
	spiegel.size = Vector2i(384,100)
	spiegel.render_target_update_mode = SubViewport.UPDATE_ONCE
	spiegel.positional_shadow_atlas_size = 0
	add_child(spiegel)
	spiegel.add_child(rueckblick)
	rueckblick.keep_aspect = Camera3D.KEEP_WIDTH
	rueckblick.fov = 69
	rueckblick.near = laenge*0.5+0.14
	rueckblick.far = 72
	spiegel.mesh_lod_threshold = 4.0
	spiegel.use_occlusion_culling = get_viewport().use_occlusion_culling
	var umgebung := get_world_3d().environment
	if umgebung != null:
		rueckblick.environment = umgebung.duplicate()
		rueckblick.environment.ssao_enabled = false
		rueckblick.environment.glow_enabled = false
	rueckblick.set_cull_mask_value(20,false)
	rueckblick.make_current()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = spiegel.get_texture()
	m.albedo_color = Color("d2dfec")
	m.uv1_scale = Vector3(-1,1,1)
	m.uv1_offset = Vector3(1,0,0)
	var q := QuadMesh.new()
	q.size = Vector2(0.236,0.061)
	q.material = m
	var glas := MeshInstance3D.new()
	glas.mesh = q
	glas.layers = 1<<19
	glas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glas.position = ort-Vector3.RIGHT*0.022
	glas.rotation.y = -PI/2
	add_child(glas)


func _schirm(ort: Vector3, masse: Vector2, feld: Rect2) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = atlas.get_texture()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var s := feld.size/Vector2(atlas.size)
	var o := feld.position/Vector2(atlas.size)
	m.uv1_scale = Vector3(s.x,s.y,1)
	m.uv1_offset = Vector3(o.x,o.y,0)
	var q := QuadMesh.new()
	q.size = masse
	q.material = m
	var inst := MeshInstance3D.new()
	inst.mesh = q
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.position = ort
	inst.rotation.y = -PI/2
	add_child(inst)

func _process(delta: float) -> void:
	takt -= delta
	spiegel_takt -= delta
	if blick.current and spiegel_takt<=0 and spiegel.is_inside_tree():
		spiegel_takt = clampf(delta*3,1.0/12,0.35)
		rueckblick.global_transform = global_transform*Transform3D(
				Basis.looking_at(Vector3(-1,-0.045,0).normalized(),Vector3.UP),Vector3(0,blick.position.y,0))
		spiegel.render_target_update_mode = SubViewport.UPDATE_ONCE
		# Atlas und Rueckblick nicht gemeinsam neu zeichnen. Die Zeit bis zum
		# naechsten Instrumentenbild laeuft weiter, auch im Spiegel-Frame.
		if takt > -0.025:
			return
	if takt>0 or not blick.current:
		return
	takt = maxf(0.01,takt+0.05)
	kmh = roundi(wagen.tempo_ms*3.6)
	var ort := wagen.global_position
	var neu := karte.markierung
	titel = "Markierung"
	if not neu.is_finite():
		neu = karte.auftraege.hole_wegpunkt()
		titel = karte.auftraege.hole_zielname()
		if titel.is_empty():
			titel = "Auftragsstart"
	if _delta(neu,ort).length()>=12 and (not ziel.is_finite() or ort.distance_to(start)>12 or ziel.distance_to(neu)>5 or titel!=_letzter_titel):
		_letzter_titel = titel
		var gleiches_ziel := ziel.is_finite() and ziel.distance_to(neu)<=5
		start = ort
		ziel = neu
		# Außerhalb der Straßennetze zeigt das Navi die direkte Entfernung (Polizei.fuehrt).
		if not (gleiches_ziel and _folgt(ort)):
			if (karte.im_stadtgebiet(ort) and karte.im_stadtgebiet(ziel)) or netz.fuehrt(ort, ziel):
				route = netz.route(ort, ziel)
			else:
				route.clear()
			_weg = route.slice(1)
			_stelle = 0
			berechnet += 1
	var direkt := _delta(neu,ort).length()
	rest = 0
	var von := ort
	for i in range(1,route.size()):
		rest += _delta(route[i],von).length()
		von = route[i]
	if direkt<12:
		ziel = neu
		titel = "Ziel erreicht"
		route.clear()
		_weg.clear()
		start = Vector3.INF
		rest = direkt
		karte.markierung = Vector3.INF
	elif route.is_empty():
		rest = direkt
		titel = "Luftlinie"
	tafel.queue_redraw()
	atlas.render_target_update_mode = SubViewport.UPDATE_ONCE

## Solange der Wagen auf der Route bleibt, wird sie nur gekürzt. Sonst spränge sie an
## getrennten Richtungsspuren auf die Gegenspur. Wer abbiegt oder wendet, bekommt eine neue.
func _folgt(ort: Vector3) -> bool:
	var p := Vector2(ort.x,ort.z)
	var nah := 100.0
	var treffer := -1
	for i in range(_stelle,mini(_stelle+8,_weg.size()-1)):
		var q := Geometry2D.get_closest_point_to_segment(p,Vector2(_weg[i].x,_weg[i].z),Vector2(_weg[i+1].x,_weg[i+1].z))
		var d := q.distance_squared_to(p)
		if d<nah:
			nah = d
			treffer = i
	if treffer<0:
		return false
	_stelle = treffer
	route = PackedVector3Array([ort])+_weg.slice(treffer+1)
	return true


func _delta(a: Vector3,b: Vector3) -> Vector2:
	return Vector2(a.x-b.x,a.z-b.z)

func _text(p: Vector2, text: String, px: int, farbe: Color, breite: float) -> void:
	tafel.draw_string(ThemeDB.fallback_font,p,text,HORIZONTAL_ALIGNMENT_CENTER,breite,px,farbe)

func _zeichnen() -> void:
	tafel.draw_rect(Rect2(0,0,1024,320),BLAU)
	var ort := wagen.global_position
	var vor := -wagen.global_basis.z
	var richtung := Vector2(vor.x,vor.z).normalized()
	var faktor := lerpf(1.75,0.82,clampf(kmh/110.0,0,1))
	if karte.hat_karte():
		var bild := karte._bild
		var skala := karte._m_je_px*faktor
		tafel.draw_texture_rect(bild,Rect2(M-karte.atlaspunkt(ort)*skala,bild.get_size()*skala),false,Color(0.86,0.95,1.0))
	if route.size()>1:
		var linie := PackedVector2Array([M])
		for i in range(1,route.size()):
			linie.append(M+_delta(route[i],ort)*faktor)
			# Auf langen Strecken endet die Linie knapp außerhalb des Bildschirms.
			if linie[-1].distance_squared_to(M)>900.0*900.0:
				break
		tafel.draw_polyline(linie,BLAU,18,true)
		tafel.draw_polyline(linie,HELL,10,true)
	var d := _delta(ziel,ort)*faktor
	var marke := M+d/maxf(1,maxf(absf(d.x)/234,absf(d.y)/115))
	tafel.draw_circle(marke,16,BLAU)
	tafel.draw_circle(marke,11,GOLD)
	var r := richtung.orthogonal()
	tafel.draw_circle(M,24,BLAU)
	tafel.draw_colored_polygon(PackedVector2Array([M+richtung*22,M-richtung*14+r*15,M-richtung*8,M-richtung*14-r*15]),Color.WHITE)
	tafel.draw_rect(Rect2(0,0,512,54),BLAU)
	_text(Vector2(8,39),titel,34,Color.WHITE,316)
	_text(Vector2(330,39),("%.1f km"%(rest/1000.0)) if rest>=1000 else "%d m"%roundi(rest),36,HELL,175)
	tafel.draw_rect(Rect2(512,0,512,320),BLAU)
	for j in 2:
		var c := Vector2(640+256*j,128)
		var wert := float(kmh)/180.0 if j==0 else fposmod(richtung.angle()+PI/2,TAU)/TAU
		var a := -PI*1.26 if j==0 else -PI/2
		var b := PI*1.52 if j==0 else TAU
		tafel.draw_arc(c,112,a,a+b,64,Color("395168"),9,true)
		if j==0 and kmh>0:
			tafel.draw_arc(c,112,a,a+b*minf(wert,1.0),64,HELL,9,true)
		for i in (19 if j==0 else 16):
			var v := Vector2.from_angle(a+b*i/(18.0 if j==0 else 16.0))
			tafel.draw_line(c+v*88,c+v*105,Color.WHITE,4,true)
		var zeiger := Vector2.from_angle(a+b*minf(wert,1.0))
		tafel.draw_line(c+zeiger*58,c+zeiger*109,GOLD,10,true)
		_text(c+Vector2(-100,21),str(kmh) if j==0 else ["N","NO","O","SO","S","SW","W","NW"][roundi(wert*8)%8],68,Color.WHITE,200)
		if j==0:
			_text(c+Vector2(-75,66),"km/h",28,HELL,150)
