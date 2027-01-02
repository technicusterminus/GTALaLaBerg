extends RefCounted

# Antriebskraft je Rad, Endtempo, Grundton, Gangabstand, Pegel.
const PROFILE := {
	"fahrrad":[490,10,0.0,5,-30],
	"motorrad":[2450,59,1.34,13,-3],
	"tourer":[1880,46,1.05,10,-4],
	"roller":[1030,25,1.25,7,-6],
	"city":[1020,36,0.96,8,-9],
	"klein":[1220,41,0.88,9,-8],
	"limousine":[1720,52,0.73,11,-6],
	"kombi":[1430,46,0.69,10,-7],
	"bus":[890,32,0.60,7,-4],
	"stadtbus":[710,25,0.50,6,-3],
	"transporter":[1160,38,0.64,8,-5],
	"lkw":[780,29,0.47,6,-2],
	"sport":[2120,61,0.94,14,-4],
	"super":[2590,68,1.02,15,-3],
	"renn":[3050,74,1.17,16,-2]
}

## Erst wenn die Hinterachse tatsächlich quer über den Boden schiebt oder
## die Handbremse bei Fahrt blockiert, wird Reifenreibung hörbar. Ein
## Lenkeinschlag der Vorderräder allein ist kein Maß für Haftungsverlust.
static func reifenreibung(tempo: float, seitlich: float, hand: bool, kontakt: bool) -> float:
	if not kontakt or tempo <= 5.0:
		return 0.0
	var quer := absf(seitlich)
	var drift := smoothstep(2.8, 5.8, quer) * smoothstep(0.20, 0.41, quer/tempo)
	var blockiert := 0.72 if hand else 0.0
	return smoothstep(5.0, 10.0, tempo) * maxf(drift, blockiert)


## Selbst erzeugtes, breitbandiges Rollen auf rauem Asphalt. Ein
## langsamer Filter entfernt den Bass, zwei schnellere mildern die Höhen.
## Die letzten Abtastwerte dienen als Vorlauf für eine nahtlose Schleife.
static var _quietsch: AudioStreamWAV
static func quietschton() -> AudioStreamWAV:
	if _quietsch != null:
		return _quietsch
	var rate := 22050
	var n := rate * 2
	var daten := PackedByteArray()
	daten.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var rauschen := PackedFloat32Array()
	rauschen.resize(n)
	for i in n:
		rauschen[i] = rng.randf_range(-1.0, 1.0)
	var rau := 0.0
	var weich := 0.0
	var tief := 0.0
	for i in range(-768,n):
		rau = lerpf(rau, rauschen[i], 0.39)
		weich = lerpf(weich, rau, 0.30)
		tief = lerpf(tief, weich, 0.052)
		if i >= 0:
			daten.encode_s16(i*2, int(clampf((weich-tief)*1.25, -1.0, 1.0)*30000.0))
	_quietsch = AudioStreamWAV.new()
	_quietsch.format = AudioStreamWAV.FORMAT_16_BITS
	_quietsch.mix_rate = rate
	_quietsch.data = daten
	_quietsch.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_quietsch.loop_end = n
	return _quietsch


static func profil(typ:String) -> Array:
	return PROFILE.get(typ,PROFILE.klein)

# Radmitten im Koordinatensystem des Aufbaus. Nur der erste Reifen im Strahl zählt.
static func rad(lagen:Array,ort:Vector3,dir:Vector3) -> int:
	var nr := -1
	var nah := INF
	for i in lagen.size():
		var r:Vector4=lagen[i]
		var weg := Vector3(r.x,r.y,r.z)-ort
		var t := clampf(weg.dot(dir),-0.18,0.4)
		var d := weg-dir*t
		if absf(d.z)<0.22 and Vector2(d.x,d.y).length()<=r.w*1.04 and t<nah:
			nr=i
			nah=t
	return nr

# Private Kopie der Oberflächen. Andere Autos teilen weiter das Ausgangsnetz.
static func delle(teil:MeshInstance3D,richtung:Vector3,staerke:float) -> void:
	if not is_instance_valid(teil) or teil.mesh==null: return
	var n := -(teil.global_basis.inverse()*richtung).normalized()
	var box := teil.mesh.get_aabb()
	var breite := absf(n.x)*box.size.x+absf(n.z)*box.size.z
	if breite<0.25: return
	var neu := ArrayMesh.new()
	for i in teil.mesh.get_surface_count():
		var a := teil.mesh.surface_get_arrays(i)
		var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		for j in v.size():
			var p := v[j]
			var k := smoothstep(0.5,0.96,0.5+(p-box.get_center()).dot(n)/breite)
			p-=n*k*staerke
			p.y+=staerke*k*(0.14+0.15*sin(p.x*11+p.z*6))
			v[j]=p
		a[Mesh.ARRAY_VERTEX]=v
		neu.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		neu.surface_set_material(i,teil.mesh.surface_get_material(i))
	teil.mesh=neu

static func tuer(teil:MeshInstance3D,angel:Vector3,seite:float) -> Node3D:
	var pivot := Node3D.new()
	teil.add_child(pivot)
	pivot.position=angel
	var blatt := MeshInstance3D.new()
	pivot.add_child(blatt)
	blatt.position=-angel
	var rest := ArrayMesh.new()
	var tuerblatt := ArrayMesh.new()
	var netz := teil.mesh
	for i in netz.get_surface_count():
		var a := netz.surface_get_arrays(i)
		var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var ind:PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		if ind.is_empty():
			ind.resize(v.size())
			for j in v.size(): ind[j]=j
		var fest := PackedInt32Array()
		var offen := PackedInt32Array()
		for j in range(0,ind.size(),3):
			var m := (v[ind[j]]+v[ind[j+1]]+v[ind[j+2]])/3.0
			var beweglich := m.x<angel.x and m.x>angel.x-1.16 and m.y>0.32 and m.y<1.68 and m.z*seite>absf(angel.z)*0.72
			if beweglich:
				for k in 3:
					var punkt := v[ind[j+k]]
					if punkt.x>angel.x+0.18 or punkt.x<angel.x-1.36 or punkt.z*seite<absf(angel.z)*0.46 or punkt.y<0.24: beweglich=false
			var ziel := offen if beweglich else fest
			ziel.append(ind[j])
			ziel.append(ind[j+1])
			ziel.append(ind[j+2])
		for h in 2:
			var ix := offen if h==1 else fest
			if ix.is_empty(): continue
			var ziel := tuerblatt if h==1 else rest
			a[Mesh.ARRAY_INDEX]=ix
			ziel.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
			ziel.surface_set_material(ziel.get_surface_count()-1,netz.surface_get_material(i))
	teil.mesh=rest
	blatt.mesh=tuerblatt
	var glas = teil.get_instance_shader_parameter("glasbruch")
	if glas != null:
		blatt.set_instance_shader_parameter("glasbruch",glas)
		blatt.set_meta("tuerblatt",true)
	return pivot

static func beschuss(wagen:Node3D,ort:Vector3,kraft:float,dir:Vector3) -> void:
	var basis: Node3D=wagen._huelle if wagen is Auto else wagen._traeger
	var punkt := basis.to_local(ort)
	var laenge := Wagenmesh.masse(wagen.modell).x
	var motor := punkt.x>laenge*0.29 and punkt.y<1.17
	if wagen.modell in ["bus","stadtbus","super"]: motor=punkt.x< -laenge*0.31 and punkt.y<1.32
	if Wagenmesh.ist_einspurig(wagen.modell): motor=absf(punkt.x)<0.42 and punkt.y<0.7
	if motor:
		wagen.motorzustand=maxf(0,wagen.motorzustand-kraft*0.15)
		if wagen.motorzustand<50: Einschuss.rauch(wagen,Vector3.FORWARD if wagen is Auto else Vector3.RIGHT)
		if wagen.motorzustand<=0:
			wagen.verletze(200,dir,Schaden.Art.BESCHUSS)
			return
	var anteil := 0.095 if motor else (0.014 if punkt.y>1.0 else 0.038)
	wagen.verletze(kraft*anteil,dir,Schaden.Art.BESCHUSS)
