extends Node3D
# Ein Atlas fuer drei Instrumente, nur im gefahrenen Auto.
var blick := Camera3D.new()
var atlas := SubViewport.new()
var tafel := Control.new()
var wagen: Auto
var karte: Karte
var netz: Polizei
var kmh := 0
var route := PackedVector3Array()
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
	if takt>0 or not blick.current:
		return
	takt = 0.05
	kmh = roundi(wagen.tempo_ms*3.6)
	var ort := wagen.global_position
	var neu := karte.markierung
	titel = "Markierung"
	if not neu.is_finite():
		neu = karte.auftraege.hole_wegpunkt()
		titel = karte.auftraege.hole_zielname()
		if titel.is_empty():
			titel = "Auftragsstart"
	if not ziel.is_finite() or (ort.distance_to(start)>12 and _delta(neu,ort).length()>=12) or ziel.distance_to(neu)>5 or titel!=_letzter_titel:
		_letzter_titel = titel
		start = ort
		ziel = neu
		route = netz.route(ort,ziel)
	var direkt := _delta(neu,ort).length()
	rest = 0
	var von := ort
	for i in range(1,route.size()):
		rest += _delta(route[i],von).length()
		von = route[i]
	if direkt<12:
		titel = "Ziel erreicht"
		route.clear()
		start = Vector3.INF
		rest = direkt
		karte.markierung = Vector3.INF
	elif route.is_empty():
		rest = direkt
		titel = "Luftlinie"
	tafel.queue_redraw()
	atlas.render_target_update_mode = SubViewport.UPDATE_ONCE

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
		tafel.draw_texture_rect(bild,Rect2(M-karte.bild_punkt(ort)*skala,bild.get_size()*skala),false,Color(0.86,0.95,1.0))
	if route.size()>1:
		var linie := PackedVector2Array([M])
		for i in range(1,route.size()):
			linie.append(M+_delta(route[i],ort)*faktor)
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
