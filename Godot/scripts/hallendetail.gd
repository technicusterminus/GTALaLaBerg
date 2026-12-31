extends Node
## Sockel, Dachkanten, Stützen, Tore, Türen und Fensterbänder an den Hallenwänden, dazu die
## Ziegelkrone der Stadtmauer (shader/stadtmauer.gdshaderinc). Der Plan stammt
## aus Tools/baue_hallendetail.py. Je Bauteil ein MultiMesh, in Feldern passend zur Sichtweite.

## Bauteil -> [Nummer im Shader, Tiefe vor und hinter der Wand, Sichtweite]
const ARTEN := {
	"Sockel": [0,0.07,0.05,190.0],
	"Attika": [1,0.10,0.34,320.0],
	"Stuetze": [2,0.05,0.02,190.0],
	"Tor": [3,0.045,0.02,320.0],
	"Tuer": [4,0.045,0.02,170.0],
	"Lichtband": [5,0.035,0.02,320.0],
	"Krone": [6,0.30,0.26,330.0],
}
var stadt: Stadt
var auftraege_aktiv := 0
var gestellt := {}
var _plan := {}
static var _netze := {}
static var _ring := PackedVector2Array()


func _ready() -> void:
	if stadt == null:
		return
	var plan = JSON.parse_string(FileAccess.get_file_as_string("res://strecke/hallendetail.json"))
	if plan == null:
		push_warning("strecke/hallendetail.json fehlt: Tools/baue_hallendetail.py ausführen")
		return
	_plan = plan
	stadt.sektor_bereit.connect(_sektor_bereit)


func _sektor_bereit(id: String) -> void:
	var wurzel := stadt.wurzel_von(id)
	if wurzel != null and _plan.has(id):
		stadt.vormerken(wurzel,320.0,_stelle.bind(wurzel,id))


func _stelle(wurzel: Node3D, id: String) -> void:
	auftraege_aktiv += 1
	for art: String in _plan[id]:
		# Ein Bauteil je Bild, damit der Aufbau nicht ruckelt.
		await get_tree().process_frame
		if not is_instance_valid(wurzel) or not wurzel.is_inside_tree() or wurzel.is_queued_for_deletion():
			break
		var werte: Array = _plan[id][art]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = netz(art)
		mm.instance_count = werte.size()/6
		var puffer := PackedFloat32Array()
		puffer.resize(mm.instance_count*12)
		for i in mm.instance_count:
			var j := i*6
			var b := Basis(Vector3.UP,werte[j+3]).scaled_local(Vector3(werte[j+4],werte[j+5],1.0))
			var o := i*12
			for zeile in 3:
				for spalte in 3:
					puffer[o+zeile*4+spalte] = b[spalte][zeile]
				puffer[o+zeile*4+3] = werte[j+zeile]
		mm.buffer = puffer
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.name = "Halle_"+art
		inst.visibility_range_end = ARTEN[art][3]
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		preload("res://scripts/sichtfeld.gd").haenge(wurzel,inst)
		gestellt[art] = int(gestellt.get(art,0))+werte.size()/6
	auftraege_aktiv -= 1


## Abstand zur Mittellinie der Stadtmauer. Der Verlauf steht nur einmal, im Shader.
static func an_der_stadtmauer(p: Vector2, weit: float) -> bool:
	if _ring.is_empty():
		var text: String = preload("res://shader/stadtmauer.gdshaderinc").code
		var zahl := RegEx.create_from_string("vec2\\((-?[0-9.]+),(-?[0-9.]+)\\)")
		for t in zahl.search_all(text.get_slice("MAUERRING[45]",1).get_slice(";",0)):
			_ring.append(Vector2(t.get_string(1).to_float(),t.get_string(2).to_float()))
	for i in _ring.size()-1:
		if Geometry2D.get_closest_point_to_segment(p,_ring[i],_ring[i+1]).distance_squared_to(p) < weit*weit:
			return true
	return false


## Einheitsquader: 1 m breit um die Mitte, 1 m hoch ab der Unterkante, ohne Rückseite.
static func netz(art: String) -> Mesh:
	if _netze.has(art):
		return _netze[art]
	var v: float = ARTEN[art][1]
	var h: float = -ARTEN[art][2]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seiten := [
			[Vector3(-0.5,0,v),Vector3(-0.5,1,v),Vector3(0.5,1,v),Vector3(0.5,0,v),Vector3.BACK],
			[Vector3(-0.5,1,v),Vector3(-0.5,1,h),Vector3(0.5,1,h),Vector3(0.5,1,v),Vector3.UP],
			[Vector3(-0.5,0,h),Vector3(-0.5,0,v),Vector3(0.5,0,v),Vector3(0.5,0,h),Vector3.DOWN],
			[Vector3(0.5,0,v),Vector3(0.5,1,v),Vector3(0.5,1,h),Vector3(0.5,0,h),Vector3.RIGHT],
			[Vector3(-0.5,0,h),Vector3(-0.5,1,h),Vector3(-0.5,1,v),Vector3(-0.5,0,v),Vector3.LEFT]]
	if art == "Krone":
		# Halbes Satteldach je Seite: Traufe vor der Mauer, First über ihrer Mitte.
		var tief := -0.14
		var n := Vector3(0,v-h,0.40-tief).normalized()
		seiten = [
			[Vector3(-0.5,tief,v),Vector3(-0.5,0.40,h),Vector3(0.5,0.40,h),Vector3(0.5,tief,v),n],
			[Vector3(-0.5,tief-0.05,v),Vector3(-0.5,tief,v),Vector3(0.5,tief,v),Vector3(0.5,tief-0.05,v),Vector3.BACK],
			[Vector3(-0.5,tief-0.05,h),Vector3(-0.5,tief-0.05,v),Vector3(0.5,tief-0.05,v),Vector3(0.5,tief-0.05,h),Vector3.DOWN],
			[Vector3(0.5,tief,v),Vector3(0.5,0.40,h),Vector3(0.5,tief-0.05,h),Vector3(0.5,tief-0.05,v),Vector3.RIGHT],
			[Vector3(-0.5,tief-0.05,v),Vector3(-0.5,tief-0.05,h),Vector3(-0.5,0.40,h),Vector3(-0.5,tief,v),Vector3.LEFT]]
	for seite: Array in seiten:
		for i: int in [0,1,2,0,2,3]:
			st.set_normal(seite[4])
			st.add_vertex(seite[i])
	var m := ShaderMaterial.new()
	m.shader = preload("res://shader/hallendetail.gdshader")
	m.set_shader_parameter("art",ARTEN[art][0])
	st.set_material(m)
	_netze[art] = st.commit()
	return _netze[art]
