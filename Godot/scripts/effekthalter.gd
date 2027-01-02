extends Node3D
## Hält einen dauernden Effekt an einem Wagen oder Geschoss. Der Ort folgt dem Träger, die Ausrichtung nicht:
## Rauch steigt auch aus einem umgestürzten Wagen nach oben.
const Effekte := "res://scripts/effekte.gd"
## Gesetzt bei Geschossen: der Halter hängt dann in der Welt, und die Spur bleibt stehen, wenn das Ziel weg ist.
var folgt: Node3D = null
var licht: OmniLight3D
var helligkeit := 1.0
var effekt := ""
var _quelle: Node3D
var _gedimmt := false
var _groesse := 1.0
var _takt := 0.0
var _zeit := randf()*9.0
var _aus := false
var _gebunden := false


func richte_ein(quelle: Node3D, daten: Resource, gedimmt: bool, groesse: float) -> void:
	_quelle = quelle
	_gedimmt = gedimmt
	_groesse = groesse
	quelle.set("effect",daten)
	quelle.set("autoplay",false)
	quelle.top_level = true
	add_child(quelle)


## Flackerndes Licht des Feuers, ohne Schatten.
func leuchte(farbe: Color, weite: float, kraft: float, hoehe: float) -> void:
	licht = OmniLight3D.new()
	licht.light_color = farbe
	licht.omni_range = weite
	licht.shadow_enabled = false
	licht.position.y = hoehe
	helligkeit = kraft
	add_child(licht)


func _ready() -> void:
	_gebunden = folgt != null
	_folge()
	_quelle.call("play")


func _process(delta: float) -> void:
	if _gebunden:
		if is_instance_valid(folgt): global_position = folgt.global_position
		else: aus(3.0)
	_folge()
	_zeit += delta
	if licht != null:
		licht.light_energy = helligkeit*(0.78+0.13*sin(_zeit*23.0)+0.09*sin(_zeit*41.0+1.3))
	_takt -= delta
	if _gedimmt and _takt <= 0.0:
		_takt = 1.5
		_quelle.set("color",load(Effekte).tageslicht(get_tree(),effekt))


func _folge() -> void:
	_quelle.global_transform = Transform3D(Basis.from_scale(Vector3.ONE*_groesse),global_position)


## Nichts Neues mehr ausstoßen, das Vorhandene ausklingen lassen, dann verschwinden.
func aus(nachlauf := 6.0) -> void:
	if _aus: return
	_aus = true
	_quelle.call("stop_root")
	var t := create_tween()
	if licht != null: t.tween_property(self,"helligkeit",0.0,1.2)
	t.tween_interval(nachlauf)
	t.tween_callback(queue_free)

