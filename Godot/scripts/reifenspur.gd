extends Node
## Reifenspuren (Paket 4): Wer rutscht, bremst mit blockierten Raedern oder durchdreht, hinterlaesst
## dunkle Streifen auf der Strasse. Alle Streifen stecken in einem MultiMesh (ein Zeichenaufruf),
## als Ring: die aeltesten verschwinden zuerst, und jeder Streifen verblasst ueber Minuten.

const ANZAHL := 1200           ## so viele Streifen liegen hoechstens auf der Strasse
const BREITE := 0.2
const SCHRITT := 0.3           ## neuer Streifen alle 30 cm
const LUECKE := 1.6            ## weiter auseinander: neue Spur statt Verbindung
const VERBLASSEN := 240.0      ## Sekunden, bis eine Spur fast weg ist

var zahl := 0                  ## je gelegte Streifen (fuer Pruefungen)
var _mm := MultiMesh.new()
var _knoten := MultiMeshInstance3D.new()
var _naechster := 0
var _letzte := {}              ## Rad-ID -> [Ort, Zeit]
var _geboren := PackedFloat32Array()
var _staerke := PackedFloat32Array()
var _takt := 0.0


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(BREITE, 1.0)
	quad.orientation = PlaneMesh.FACE_Y
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.03, 0.03, 0.03)
	mat.roughness = 0.75
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Leicht vor die Strasse gezogen, damit kein Flimmern entsteht.
	mat.render_priority = 1
	quad.material = mat
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = quad
	_mm.instance_count = ANZAHL
	_mm.visible_instance_count = 0
	_mm.custom_aabb = AABB(Vector3(-6000, -200, -6000), Vector3(12000, 1400, 12000))
	_knoten.multimesh = _mm
	_knoten.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_geboren.resize(ANZAHL)
	_staerke.resize(ANZAHL)
	add_child(_knoten)


func _jetzt() -> float:
	return Time.get_ticks_msec() / 1000.0


## Ein Rad rutscht am Ort mit dieser Bodennormale; staerke 0..1 macht die Spur dunkler.
func markiere(rad: int, ort: Vector3, normale: Vector3, staerke: float) -> void:
	var jetzt := _jetzt()
	var alt: Array = _letzte.get(rad, [])
	if alt.is_empty() or jetzt - float(alt[1]) > 0.25:
		_letzte[rad] = [ort, jetzt]
		return
	var von: Vector3 = alt[0]
	var weg := ort - von
	var l := weg.length()
	if l < SCHRITT:
		return
	_letzte[rad] = [ort, jetzt]
	if l > LUECKE:
		return
	var n := normale.normalized() if normale.length_squared() > 0.01 else Vector3.UP
	var z := weg / l
	var x := n.cross(z).normalized()
	# QuadMesh FACE_Y: Breite entlang x, Laenge entlang z der Basis.
	# Rechtshaendig: x × n = z, auf die Strasse projiziert, dann auf die Laenge gestreckt.
	var basis := Basis(x, n, x.cross(n).normalized() * l)
	var mitte := (von + ort) / 2.0 + n * 0.025
	var i := _naechster
	_naechster = (_naechster + 1) % ANZAHL
	_mm.set_instance_transform(i, Transform3D(basis, mitte))
	_geboren[i] = jetzt
	_staerke[i] = clampf(staerke, 0.2, 1.0)
	_mm.set_instance_color(i, Color(1, 1, 1, 0.62 * _staerke[i]))
	_mm.visible_instance_count = maxi(_mm.visible_instance_count, i + 1)
	zahl += 1


## Rad hebt ab oder greift wieder: die naechste Markierung beginnt neu.
func ende(rad: int) -> void:
	_letzte.erase(rad)


func _process(delta: float) -> void:
	# Verblassen: alle paar Sekunden die Deckkraft nachfuehren, nicht jedes Bild.
	_takt += delta
	if _takt < 3.0 or _mm.visible_instance_count == 0:
		return
	_takt = 0.0
	var jetzt := _jetzt()
	for i in _mm.visible_instance_count:
		var alter := jetzt - _geboren[i]
		var a := 0.62 * _staerke[i] * clampf(1.0 - alter / VERBLASSEN, 0.0, 1.0)
		_mm.set_instance_color(i, Color(1, 1, 1, a))
