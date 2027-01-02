extends RefCounted
## Brücken und Schutzplanken der Straßenzüge aus strecke/nordwest/plan.json und b17_stadt.json: Überbau mit
## Kappen, Geländer, Widerlager und W-Profil-Planken. Querschnitte entlang der Punkte des Zuges.
## Eine Brücke ist [Zug, von, bis], dazu auf Wunsch die Breite der Kappe in cm und 1 für ein blaues Füllstabgeländer.
const KAPPE := 1.5              ## so weit ragt der Überbau über die Fahrbahn hinaus
const DICKE := 1.1
static var _beton: StandardMaterial3D
static var _stahl: StandardMaterial3D
static var _blau: StandardMaterial3D
static var _zink: StandardMaterial3D


static func ausstatten(g: Node3D, plan: Dictionary, nr: int, a: int, b: int) -> void:
	_stoffe()
	var zug: Dictionary = plan.zuege[nr]
	for br: Array in plan.get("bruecken",[]):
		if int(br[0])==nr and int(br[1])<b and int(br[2])>a:
			_bruecke(g,zug,br,a,b,plan.get("ohnekappe",[]).filter(func(o: Array) -> bool: return int(o[0])==nr))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wand := PackedVector3Array()
	for pl: Array in plan.get("planken",[]):
		if int(pl[0])==nr and int(pl[2])<b and int(pl[3])>a:
			_planke(st,wand,zug,-1.0 if int(pl[1])==0 else 1.0,int(pl[2]),int(pl[3]),a,b,float(pl[4])*0.01 if pl.size()>4 else 1.0)
	if wand.is_empty():
		return
	_zeige(g,st,"Schutzplanken",_zink,700.0)
	_fest(g,wand,"Schutzplanken")


## So weit ragt der Überbau an diesem Punkt über die Fahrbahn hinaus, 0 neben den Brücken.
static func kappe_an(plan: Dictionary, nr: int, k: int) -> float:
	for br: Array in plan.get("bruecken",[]):
		if int(br[0])==nr and k>=int(br[1]) and k<=int(br[2]):
			return _kappe(br)
	return 0.0


static func _kappe(br: Array) -> float:
	return float(br[3])*0.01 if br.size()>3 else KAPPE


static func _stoffe() -> void:
	if _beton!=null:
		return
	_beton = StandardMaterial3D.new()
	_beton.albedo_color = Color(0.56,0.55,0.52)
	_beton.albedo_texture = preload("res://texturen/putz.jpg")
	_beton.uv1_triplanar = true
	_beton.uv1_world_triplanar = true
	_beton.uv1_scale = Vector3.ONE*0.31
	_beton.roughness = 0.9
	_stahl = StandardMaterial3D.new()
	_stahl.albedo_color = Color(0.20,0.27,0.27)
	_stahl.metallic = 0.25
	_stahl.roughness = 0.55
	_blau = _stahl.duplicate()
	_blau.albedo_color = Color(0.10,0.24,0.47)
	_zink = StandardMaterial3D.new()
	_zink.albedo_color = Color(0.60,0.62,0.63)
	_zink.metallic = 0.55
	_zink.roughness = 0.42
	_zink.cull_mode = BaseMaterial3D.CULL_DISABLED


## Ort, Richtung nach rechts, halbe Breite, Höhe in der Mitte und Quergefälle am Punkt k.
static func _schnitt(zug: Dictionary, k: int) -> Array:
	var n: int = zug.h.size()
	var c := maxi(k-1,0)
	var d := mini(k+1,n-1)
	var vor := Vector2(zug.p[d*2]-zug.p[c*2],zug.p[d*2+1]-zug.p[c*2+1]).normalized()
	var halb: float = zug.h[k]*0.01
	var yl: float = zug.y[k*2]*0.01
	var yr: float = zug.y[k*2+1]*0.01
	return [Vector2(zug.p[k*2],zug.p[k*2+1])*0.01,Vector2(-vor.y,vor.x),halb,(yl+yr)*0.5,(yr-yl)/(2.0*halb)]


static func _ort(s: Array, q: float, dy: float) -> Vector3:
	var o: Vector2 = s[0]+s[1]*q
	return Vector3(o.x,float(s[3])+float(s[4])*q+dy,o.y)


static func _bruecke(g: Node3D, zug: Dictionary, br: Array, a: int, b: int, ohne: Array) -> void:
	var von := int(br[1])
	var bis := int(br[2])
	var kappe := _kappe(br)
	var fuellstab: bool = br.size()>4 and int(br[4])==1
	var beton := SurfaceTool.new()
	beton.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stahl := SurfaceTool.new()
	stahl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var koerper := PackedVector3Array()
	var anfang := maxi(von,a)
	var ende := mini(bis,b)
	for k in range(anfang,ende):
		var s := _schnitt(zug,k)
		var t := _schnitt(zug,k+1)
		var ohne_links := ohne.any(func(o: Array) -> bool: return int(o[1])==0 and k>=int(o[2]) and k<int(o[3]))
		var ohne_rechts := ohne.any(func(o: Array) -> bool: return int(o[1])==1 and k>=int(o[2]) and k<int(o[3]))
		var ps := _profil(s[2],kappe,ohne_links,ohne_rechts)
		var pt := _profil(t[2],kappe,ohne_links,ohne_rechts)
		for i in ps.size()-1:
			if i==3:
				continue            # zwischen den Kappen liegt die Fahrbahn
			var ecken := [_ort(s,ps[i].x,ps[i].y),_ort(s,ps[i+1].x,ps[i+1].y),_ort(t,pt[i+1].x,pt[i+1].y),_ort(t,pt[i].x,pt[i].y)]
			_viereck(beton,koerper,ecken)
		for stirn: int in ([k] if k==von else [])+([k+1] if k+1==bis else []):
			# Stirnseiten der Kappen schließen.
			for eck: int in [0,6]:
				var e := []
				for j: int in [0,1,2,-1]:
					var q0: Vector2 = (ps if stirn==k else pt)[eck+j] if j>=0 else Vector2((ps if stirn==k else pt)[eck+(2 if eck==0 else 0)].x,-0.55)
					e.append(_ort(s if stirn==k else t,q0.x,q0.y))
				if stirn==k:
					e.reverse()
				_viereck(beton,koerper,e)
		for seite: float in [-1.0,1.0]:
			if ohne_links if seite<0.0 else ohne_rechts:
				continue
			var q := seite*(float(s[2])+kappe-(0.22 if kappe>1.0 else 0.12))
			var r := seite*(float(t[2])+kappe-(0.22 if kappe>1.0 else 0.12))
			for hoch: float in ([0.14,1.14] if fuellstab else [0.45,0.78,1.14]):
				_stab(stahl,_ort(s,q,hoch+0.16),_ort(t,r,hoch+0.16),0.055 if hoch>1.0 else 0.032)
			for u: float in [0.0,0.5]:
				_stab(stahl,_ort(s,q,0.1).lerp(_ort(t,r,0.1),u),_ort(s,q,1.28).lerp(_ort(t,r,1.28),u),0.045)
			if fuellstab:
				# Stäbe alle 14 cm: niemand rutscht zwischen Holm und Kappe hindurch.
				var zahl := maxi(roundi((_ort(t,r,0.0)-_ort(s,q,0.0)).length()/0.14),1)
				for u in zahl:
					_stab(stahl,_ort(s,q,0.3).lerp(_ort(t,r,0.3),float(u)/zahl),_ort(s,q,1.3).lerp(_ort(t,r,1.3),float(u)/zahl),0.016)
			var unten := [_ort(s,q,0.1),_ort(t,r,0.1),_ort(t,r,1.3),_ort(s,q,1.3)]
			for j: int in [0,1,2,0,2,3]:
				koerper.append(unten[j])
	# Widerlager: eine Wand quer unter jedem Ende, tief im Hang.
	for k: int in [von,bis]:
		if k<anfang or k>ende:
			continue
		var s := _schnitt(zug,k)
		var nach := (_schnitt(zug,clampi(k+(1 if k==von else -1),0,zug.h.size()-1))[0]-s[0]) as Vector2
		var tief := Vector3(nach.x,0,nach.y).normalized()*0.7
		var w: float = float(s[2])+kappe-minf(0.15,kappe*0.3)
		var kasten := []
		for dy: float in [-DICKE+0.25,-8.0]:
			for e: Vector2 in [Vector2(-w,-1),Vector2(w,-1),Vector2(w,1),Vector2(-w,1)]:
				kasten.append(_ort(s,e.x,dy)+tief*e.y)
		for f: Array in [[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7]]:
			var ecken := [kasten[f[0]],kasten[f[1]],kasten[f[2]],kasten[f[3]]]
			var mitte: Vector3 = (kasten[0]+kasten[2]+kasten[4]+kasten[6])*0.25
			var normal: Vector3 = (ecken[1]-ecken[0]).cross(ecken[2]-ecken[0])
			if normal.dot((ecken[0]+ecken[2])*0.5-mitte)>0.0:      # außen im Uhrzeigersinn
				ecken.reverse()
			_viereck(beton,koerper,ecken)
	_zeige(g,beton,"Brücke",_beton,1400.0,true)
	_zeige(g,stahl,"Geländer",_blau if fuellstab else _stahl,520.0)
	_fest(g,koerper,"Brücke")


## Querschnitt gegen den Uhrzeigersinn (rechts, oben), ohne die Oberseite der Fahrbahn.
## Ohne Kappe bleibt die Platte auf dieser Seite flach unter der Nachbarfahrbahn.
static func _profil(halb: float, kappe := KAPPE, ohne_links := false, ohne_rechts := false) -> PackedVector2Array:
	var w := halb+kappe
	var i := halb+0.05
	var voute := minf(0.9,w*0.45)
	var r := -0.30 if ohne_rechts else 0.16
	var l := -0.30 if ohne_links else 0.16
	return PackedVector2Array([Vector2(w,-0.55),Vector2(w,r),Vector2(i,r),Vector2(i,-0.30),
			Vector2(-i,-0.30),Vector2(-i,l),Vector2(-w,l),Vector2(-w,-0.55),
			Vector2(-w+voute,-DICKE),Vector2(w-voute,-DICKE),Vector2(w,-0.55)])


## Ecken von außen gesehen im Uhrzeigersinn: hier, nächste Profilecke, drüben.
static func _viereck(st: SurfaceTool, koerper: PackedVector3Array, e: Array) -> void:
	var normal: Vector3 = ((e[2]-e[0]) as Vector3).cross(e[1]-e[0]).normalized()
	for j: int in [0,1,2,0,2,3]:
		st.set_normal(normal)
		st.add_vertex(e[j])
		koerper.append(e[j])


static func _stab(st: SurfaceTool, a: Vector3, b: Vector3, dick: float) -> void:
	var vor := (b-a).normalized()
	var x := vor.cross(Vector3.UP if absf(vor.y)<0.9 else Vector3.RIGHT).normalized()
	var y := x.cross(vor)
	for i in 4:
		var w := i*PI/2.0
		var n := x*cos(w)+y*sin(w)
		var q := n.cross(vor)*dick*0.5
		var o := n*dick*0.5
		for p: Vector3 in [a+o-q,b+o-q,b+o+q,a+o-q,b+o+q,a+o+q]:
			st.set_normal(n)
			st.add_vertex(p)


static func _planke(st: SurfaceTool, wand: PackedVector3Array, zug: Dictionary, seite: float, von: int, bis: int, a: int, b: int, neben: float) -> void:
	const FORM := [Vector2(0.0,0.44),Vector2(0.075,0.52),Vector2(0.0,0.60),Vector2(0.075,0.68),Vector2(0.0,0.76)]
	for k in range(maxi(von,a),mini(bis,b)):
		var s := _schnitt(zug,k)
		var t := _schnitt(zug,k+1)
		var q: float = seite*(float(s[2])+neben)
		var r: float = seite*(float(t[2])+neben)
		# An den freien Enden senkt sich die Planke in den Boden.
		var hs := -0.62 if k==von else 0.0
		var ht := -0.62 if k+1==bis else 0.0
		for i in 4:
			var e := [_ort(s,q-seite*FORM[i].x,FORM[i].y+hs),_ort(s,q-seite*FORM[i+1].x,FORM[i+1].y+hs),
					_ort(t,r-seite*FORM[i+1].x,FORM[i+1].y+ht),_ort(t,r-seite*FORM[i].x,FORM[i].y+ht)]
			var normal: Vector3 = ((e[1]-e[0]) as Vector3).cross(e[2]-e[0]).normalized()
			for j: int in ([0,2,1,0,3,2] if seite>0.0 else [0,1,2,0,2,3]):
				st.set_normal(-normal if seite>0.0 else normal)
				st.add_vertex(e[j])
		_stab(st,_ort(s,q+seite*0.09,-0.5),_ort(s,q+seite*0.09,0.72+hs),0.10)
		var w := [_ort(s,q,-0.3),_ort(t,r,-0.3),_ort(t,r,0.80+ht),_ort(s,q,0.80+hs)]
		for j: int in [0,1,2,0,2,3]:
			wand.append(w[j])


static func _zeige(g: Node3D, st: SurfaceTool, titel: String, stoff: Material, weite: float, schatten := false) -> void:
	var bild := MeshInstance3D.new()
	bild.name = titel
	bild.mesh = st.commit()
	bild.material_override = stoff
	bild.visibility_range_end = weite
	bild.visibility_range_end_margin = 20.0
	bild.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if schatten else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(bild)


static func _fest(g: Node3D, dreiecke: PackedVector3Array, titel: String) -> void:
	var form := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(dreiecke)
	form.shape = shape
	var traeger := StaticBody3D.new()
	traeger.name = titel
	traeger.add_child(form)
	g.add_child(traeger)
