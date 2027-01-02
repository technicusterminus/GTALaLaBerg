extends RefCounted
## Gemeinsames, ortsfestes Relief hinter dem spielbaren Gelände. Die
## Bergformen sind eine freie Interpretation des Voralpenlands.
const MITTE := Vector2(-2195,3910)
const TEILUNG := 1536
# Abstand vom Mittelpunkt, Grundhöhe, zusätzliche Höhe im Süden.
# Zwischen Rücken liegen Senken, die bei einem Standortwechsel sichtbar werden.
const PROFIL: Array[Vector3] = [
	Vector3(9250,-2750,0), Vector3(9950,12,0), Vector3(10700,131,38),
	Vector3(11600,58,14), Vector3(12700,135,80), Vector3(13800,178,151),
	Vector3(15100,69,55), Vector3(16700,160,262), Vector3(18300,255,419),
	Vector3(20200,114,126), Vector3(21900,232,470), Vector3(24400,342,953),
	Vector3(26600,176,394), Vector3(28200,272,1147), Vector3(31400,418,1745),
	Vector3(35200,212,821)]


## Wird ausschließlich im vorhandenen Geländeauftrag berechnet. Der letzte
## Abschnitt benutzt direkt die ersten Punkte, auch an der Nord-Süd-Naht.
static func baue() -> Array:
	var rauschen := FastNoiseLite.new()
	rauschen.seed = 45219
	rauschen.frequency = 1.0
	rauschen.fractal_type = FastNoiseLite.FRACTAL_NONE
	var orte := PackedVector3Array()
	var dreiecke := PackedInt32Array()
	orte.resize(TEILUNG*PROFIL.size())
	dreiecke.resize(TEILUNG*(PROFIL.size()-1)*6)
	for i in TEILUNG:
		var winkel := TAU*float(i)/TEILUNG
		var blick := Vector2(sin(winkel),cos(winkel))
		var sued := smoothstep(-0.15,0.82,blick.y)
		var versatz := rauschen.get_noise_2dv(blick*3.1)
		# Weite Taleinschnitte statt gleich hoher Spitzen rund um den Horizont.
		var massiv := 0.81 + 0.30*rauschen.get_noise_2dv(blick*2.8+Vector2(3.1,-8.7))
		massiv += 0.19*rauschen.get_noise_2dv(blick*6.8+Vector2(-1.3,1.2))
		for j in PROFIL.size():
			var reihe := PROFIL[j]
			var q := blick*reihe.x
			var ruecken := rauschen.get_noise_2dv(q*0.00035)
			var falte := rauschen.get_noise_2dv(q*0.00113)
			var fels := 1.0-absf(rauschen.get_noise_2dv(q*0.0033))
			var fein := rauschen.get_noise_2dv(q*0.014)
			var radius := reihe.x + (reihe.x-9250.0)*versatz*0.085 + 245.0*ruecken
			var p := MITTE+blick*radius
			var h := reihe.y
			if j>0:
				var alpen := reihe.z*sued*massiv
				h += alpen + (0.28*reihe.y+0.22*alpen)*ruecken
				h += (24.0+0.12*alpen)*falte+(fels-0.60)*(14.0+0.093*alpen)
				h += fein*(6.0+0.018*alpen)
			var a := j*TEILUNG+i
			orte[a] = Vector3(p.x,h,p.y)
			if j == 0: continue
			var b := j*TEILUNG+(i+1)%TEILUNG
			var ausgabe := ((j-1)*TEILUNG+i)*6
			dreiecke[ausgabe] = a-TEILUNG
			dreiecke[ausgabe+1] = b-TEILUNG
			dreiecke[ausgabe+2] = a
			dreiecke[ausgabe+3] = a
			dreiecke[ausgabe+4] = b-TEILUNG
			dreiecke[ausgabe+5] = b
	# Die langen Flanken teilen ihre Lichtnormalen. Ohne den umlaufenden
	# Ausgleich zeichnet die Sonne jeden Dreiecksstreifen in den Hang.
	var normalen := PackedVector3Array()
	normalen.resize(orte.size())
	for j in PROFIL.size():
		var start := j*TEILUNG
		var vorn := maxi(0,j-1)*TEILUNG
		var hinten := mini(PROFIL.size()-1,j+1)*TEILUNG
		for i in TEILUNG:
			var quer := orte[start+(i+2)%TEILUNG]-orte[start+(i+TEILUNG-2)%TEILUNG]
			var lang := orte[hinten+i]-orte[vorn+i]
			normalen[start+i] = lang.cross(quer).normalized()
	var daten := []
	daten.resize(Mesh.ARRAY_MAX)
	daten[Mesh.ARRAY_VERTEX] = orte
	daten[Mesh.ARRAY_NORMAL] = normalen
	daten[Mesh.ARRAY_INDEX] = dreiecke
	return daten


static func anzeigen(eltern: Node3D, daten: Array) -> void:
	var netz := ArrayMesh.new()
	netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,daten)
	var stoff := ShaderMaterial.new()
	stoff.shader = preload("res://shader/fernpanorama.gdshader")
	stoff.set_shader_parameter("struktur",preload("res://texturen/wolkenfeld.png"))
	var knoten := MeshInstance3D.new()
	knoten.name = "Voralpenland"
	knoten.mesh = netz
	knoten.material_override = stoff
	knoten.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	knoten.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	eltern.add_child(knoten)
