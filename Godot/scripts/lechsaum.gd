extends RefCounted
## Anschluss an das vermessene Mauerprofil der Karolinenbrücke in S_N1_P0.
## Je Zeile z, Mauerachse x, Höhe ohne Deckstein, Landanschluss x und y.
## Am tiefen Geländeknick reicht das Pflaster über den ersten Geländepunkt hinaus.
const OST := [
	[48.55,-135.42,4.24,-125.91,4.217], [55,-134.04,4.33,-125.64,4.283],
	[60,-132.98,4.40,-125.44,4.328], [65,-131.91,4.47,-125.24,4.488],
	[68.52,-131.16,4.52,-125.11,4.536], [75,-129.64,4.52,-124.85,4.74],
	[80,-128.48,4.52,-124.64,4.899], [82,-128.01,4.52,-123.69,4.70],
	[84,-127.54,4.52,-120.59,4.872], [86,-127.07,4.52,-120.49,4.557],
	[88,-126.60,4.52,-120.39,4.186], [90,-126.14,4.52,-120.28,3.895],
	[92,-125.67,4.52,-120.15,3.946], [94.99,-124.97,4.52,-119.95,4.062],
	[98,-124.35,4.55,-119.75,4.313], [100,-123.94,4.57,-119.59,4.381],
	[102,-123.53,4.59,-119.42,4.46], [110,-121.89,4.66,-118.71,4.59],
	[115,-120.87,4.71,-118.23,4.702], [120,-119.85,4.76,-118.0,4.773],
	[121.93,-119.45,4.78,-117.60,4.81], [125,-118.83,4.75,-117.32,4.723],
	[130,-117.81,4.71,-116.08,4.524], [135,-116.80,4.67,-111.0,4.67],
	[140,-115.78,4.63,-109.77,4.039], [143.03,-115.17,4.60,-109.02,4.332],
	[148,-113.99,4.66,-107.37,4.89], [152,-113.05,4.71,-108.48,4.841],
	[156,-112.10,4.77,-107.52,5.022], [160,-111.16,4.82,-107.13,4.996],
	[165.01,-109.97,4.88,-106.66,5.01], [170,-108.71,4.91,-106.21,5.065],
	[175,-107.44,4.94,-105.79,4.906], [180,-106.18,4.97,-105.39,4.668]
]
## Westliche Wasserkante x, y, z sowie Geländehöhe 70 cm landeinwärts.
const WEST := [
	[-297.94,1.494,93,1.702], [-295.94,1.10,95,1.81],
	[-292.94,0.509,98,1.817], [-290.94,0.115,100,1.339],
	[-288.94,-0.279,102,0.443], [-287.962,-0.468,103,0.01],
	[-287.469,-0.336,105,0.142], [-286.481,-0.072,109,0.349],
	[-285.987,0.061,111,0.23], [-285.0,0.455,115,0.624],
	[-284.259,0.751,118,0.92], [-283.766,0.873,120,0.962],
	[-282.531,0.992,125,1.081], [-282.038,1.039,127,1.118],
	[-280.293,0.436,129,0.877], [-279.41,0.129,130,0.743],
	[-276.764,-0.74,133,0.342], [-275.0,-1.195,135,0.075],
	[-273.236,-1.65,137,-0.192], [-271.472,-2.106,139,-0.521],
	[-268.825,-2.789,142,-1.71]
]

var _zufall := RandomNumberGenerator.new()
var _fest := PackedVector3Array()
var _weg := SurfaceTool.new()
var _kies := SurfaceTool.new()
var _gruen := SurfaceTool.new()


func baue(sektor: Node3D) -> void:
	_zufall.seed = 987122
	var wurzel := Node3D.new()
	wurzel.name = "Lechsaum"
	sektor.add_child(wurzel)
	for st: SurfaceTool in [_weg,_kies,_gruen]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_kais()
	_westhang(wurzel)
	_zeige(wurzel,_weg,"Promenade",preload("res://texturen/pflaster.jpg"))
	_zeige(wurzel,_kies,"Kiesbank")
	var kiesel := ShaderMaterial.new()
	kiesel.shader = preload("res://shader/kiesbank.gdshader")
	kiesel.set_shader_parameter("bodenfarbe",preload("res://texturen/foto_boden_farbe.jpg"))
	kiesel.set_shader_parameter("bodenrelief",preload("res://texturen/foto_boden_relief.jpg"))
	(wurzel.get_node("Kiesbank") as MeshInstance3D).material_override = kiesel
	_zeige(wurzel,_gruen,"Schilfgürtel")
	var boden := StaticBody3D.new()
	var form := ConcavePolygonShape3D.new()
	form.backface_collision = true
	form.set_faces(_fest)
	var kollision := CollisionShape3D.new()
	kollision.shape = form
	boden.add_child(kollision)
	wurzel.add_child(boden)


func _zeige(wurzel: Node3D, st: SurfaceTool, titel: String, textur: Texture2D = null) -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_BACK if st == _gruen else BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.88
	mat.albedo_texture = textur
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var inst := MeshInstance3D.new()
	inst.mesh = st.commit()
	inst.name = titel
	inst.material_override = mat
	if st == _gruen:
		inst.visibility_range_end = 96
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wurzel.add_child(inst)


func _band(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ton: Color) -> void:
	var norm := (d-a).cross(b-a).normalized()
	for punkt: Vector3 in [a,b,c,a,c,d]:
		st.set_normal(norm)
		st.set_color(ton)
		st.set_uv(Vector2(punkt.x, punkt.z + punkt.y*0.25) * (0.49 if st == _weg else 0.61))
		st.add_vertex(punkt)


func _kais() -> void:
	var alt := PackedVector3Array()
	for zeile: Array in OST:
		var krone := Vector3(zeile[1],zeile[2]+0.17,zeile[0])
		var kontakt := Vector3(zeile[3],zeile[4]+0.012,zeile[0])
		var rand := krone + Vector3.RIGHT*0.13 - Vector3.UP*0.045
		var absatz := rand.lerp(kontakt, minf(0.25,0.28/(kontakt.x-rand.x)))
		var sockel := krone - Vector3.RIGHT*0.15
		var unten := Vector3(sockel.x,1.45,sockel.z)
		var neu := PackedVector3Array([unten,sockel,rand,absatz,kontakt,kontakt-Vector3.UP*1.5])
		if not alt.is_empty():
			for i in 5:
				if i < 4:
					_fest.append_array(PackedVector3Array([alt[i],alt[i+1],neu[i+1],alt[i],neu[i+1],neu[i]]))
				# Die bestehende Brückenmauer trägt bereits Decksteine und Sichtmauerwerk.
				if i >= 2:
					var ton := Color(0.51,0.53,0.53) if i == 3 else Color(0.24,0.25,0.23)
					_band(_weg,alt[i],alt[i+1],neu[i+1],neu[i],ton)
			# Schmale dunkle Querfugen oben und an der Sichtseite der Decksteine.
			var anfang := alt[1]+Vector3.RIGHT*0.15
			var schluss := neu[1]+Vector3.RIGHT*0.15
			var tangente := (schluss-anfang).normalized()
			var normal := tangente.cross(Vector3.UP).normalized()
			var breite := tangente*0.008
			var fuge := Color(0.083,0.072,0.059)
			var teilung := maxi(1,roundi(anfang.distance_to(schluss)/1.15))
			for j in teilung:
				var mitte := anfang.lerp(schluss,(j+0.5)/teilung)+Vector3.UP*0.005
				var links := mitte+normal*0.245
				var rechts := mitte-normal*0.236
				_band(_weg,links-breite,rechts-breite,rechts+breite,links+breite,fuge)
				_band(_weg,links-breite-Vector3.UP*0.204,links-breite,links+breite,links+breite-Vector3.UP*0.204,fuge)
			if zeile == OST[1]:
				_band(_weg,alt[0],alt[1],alt[4],alt[5],Color(0.56,0.54,0.50))
		alt = neu
	_band(_weg,alt[5],alt[4],alt[1],alt[0],Color(0.56,0.54,0.50))


func _westhang(wurzel: Node3D) -> void:
	var steine: Array[Transform3D] = []
	var farben := PackedColorArray()
	var bloecke: Array[Transform3D] = []
	var blockfarben := PackedColorArray()
	var alt := PackedVector3Array()
	for i in range(1,WEST.size()):
		var a: Array = WEST[i-1]
		var b: Array = WEST[i]
		var start := Vector3(a[0],a[1],a[2])
		var ende := Vector3(b[0],b[1],b[2])
		var anzahl := ceili(start.distance_to(ende)/0.38)
		for j in range(0 if i == 1 else 1, anzahl+1):
			var t := float(j)/anzahl
			var wasser := start.lerp(ende,t)
			var hang := lerpf(a[3],b[3],t)
			var weich := 0.5+0.5*sin(wasser.z*3.4+sin(wasser.z*2.7))
			var land := Vector3(wasser.x-0.7,hang-0.018-0.04*weich,wasser.z)
			var ufer := wasser + Vector3(_zufall.randf_range(-0.06,0.085)+0.23*weich,0.026+0.056*weich,0)
			var kies := land.lerp(ufer,0.29+0.31*weich) + Vector3.UP*_zufall.randf_range(0.017,0.045)
			var neu := PackedVector3Array([land,kies,ufer,wasser+Vector3(0.68+0.17*weich,-0.55,0)])
			if not alt.is_empty():
				for k in 3:
					var ton := Color(0.80,0.69,0.48).lerp(Color(0.28,0.32,0.25),float(k)*0.41)*(0.85+0.15*weich)
					_band(_kies,alt[k],alt[k+1],neu[k+1],neu[k],ton)
			alt = neu
			var ausstieg := absf(wasser.z-120.0)<1.25
			var felsen := hang-wasser.y>0.63
			for k in 10:
				var p := ufer.lerp(kies,_zufall.randf_range(-0.25,1.45))
				p.z += _zufall.randf_range(-0.16,0.16)
				var r := _zufall.randf_range(0.018,0.054) if k>2 else _zufall.randf_range(0.043,0.090)
				if k == 0 and not ausstieg:
					r *= 7.0 if felsen else _zufall.randf_range(1.0,3.8)
				var mass := Vector3(_zufall.randf_range(0.83,1.46),0.46 if not felsen else 0.88,_zufall.randf_range(0.51,1.03))*r
				var basis := Basis(Vector3.UP,_zufall.randf_range(-PI,PI)) * Basis.from_scale(mass)
				var lage := Transform3D(basis,p-Vector3.UP*r*0.18)
				var farbe := Color(0.036,0.033,0.024).lerp(Color(0.23,0.21,0.16),_zufall.randf())
				if r>0.12:
					bloecke.append(lage)
					blockfarben.append(farbe)
				else:
					steine.append(lage)
					farben.append(farbe)
			# Unterbrochene Seggenbüschel auf dem feuchten Saum, höhere Halme am Wasser.
			if not felsen and _zufall.randf()<0.90:
				_schilf(kies.lerp(land,0.45),_zufall.randf_range(0.15,0.36),18)
			if not ausstieg and not felsen and sin(wasser.z*1.38)+sin(wasser.z*2.7)>-0.38:
				_schilf(ufer,_zufall.randf_range(0.28,0.73),24)
	_setze_steine(wurzel,steine,farben,8,4)
	_setze_steine(wurzel,bloecke,blockfarben,18,10)


## Kiesel bleiben grob, die Wasserbausteine daneben sind fein genug für Bruchkanten.
func _setze_steine(wurzel: Node3D, steine: Array[Transform3D], farben: PackedColorArray, segmente: int, ringe: int) -> void:
	var kiesel := SphereMesh.new()
	kiesel.radius = 1.0
	kiesel.height = 2.0
	kiesel.radial_segments = segmente
	kiesel.rings = ringe
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = kiesel
	mm.instance_count = steine.size()
	for i in steine.size():
		mm.set_instance_transform(i,steine[i])
		mm.set_instance_color(i,farben[i])
	var gruppe := MultiMeshInstance3D.new()
	gruppe.multimesh = mm
	gruppe.visibility_range_end = 122
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shader/uferstein.gdshader")
	gruppe.material_override = mat
	wurzel.add_child(gruppe)


func _schilf(ort: Vector3, wuchs: float, zahl: int) -> void:
	var basis := Color(0.027,0.050,0.012).lerp(Color(0.097,0.121,0.036),_zufall.randf())
	for i in zahl:
		var winkel := _zufall.randf_range(0,TAU)
		var seite := Vector3(cos(winkel),0,sin(winkel))
		var wurzel := ort+seite*_zufall.randf_range(0.0,0.15)-Vector3.UP*0.067
		var h := wuchs*_zufall.randf_range(0.60,1.26)
		var bogen := seite*h*_zufall.randf_range(0.18,0.68)
		var breite := seite.cross(Vector3.UP)*_zufall.randf_range(0.007,0.016)
		var gruen := basis.lerp(Color(0.26,0.21,0.056),0.65 if i%7 == 0 else _zufall.randf_range(0.0,0.15))
		var richtung := (Vector3.UP+seite*0.56).normalized()
		var links := wurzel-breite
		var rechts := wurzel+breite
		for j in range(1,4):
			var t := float(j)/3.0
			var mitte := wurzel + Vector3.UP*h*(t-0.21*t*t*t) + bogen*t*t
			var a := mitte-breite*(1.0-t)
			var b := mitte+breite*(1.0-t)
			# Beide Blattseiten nehmen Oberlicht auf. Zum Blattfuß fällt das Licht ab.
			var flaeche := [links,rechts,b,b,rechts,links]
			if j < 3:
				flaeche.append_array([links,b,a,a,b,links])
			for p: Vector3 in flaeche:
				_gruen.set_normal(richtung)
				_gruen.set_color(gruen*(0.39+0.81*clampf((p.y-wurzel.y)/h,0.0,1.0)))
				_gruen.set_uv(Vector2.ZERO)
				_gruen.add_vertex(p)
			links = a
			rechts = b
