extends RefCounted
## Eine Stadtminute pro Sekunde. Die Strahlen ändern sich laufend, die
## teurere Himmelsreflexion höchstens einmal pro Stadtminute.

const NACHT := {
	"sonne": Color("a6c8ff"), "raum": Color("94aee2"), "reflex": Color("879cd5"),
	"kraft": Vector3(.135,.16,.075), "dunst": Color("354e70"),
	"himmel": Vector3(0,0,1)
}
const MORGEN := {
	"sonne": Color("ffe1b9"), "raum": Color("ffefdd"), "reflex": Color("c4dfff"),
	"kraft": Vector3(.30,.25,.17), "dunst": Color("dfded4"),
	"himmel": Vector3.ZERO
}
const TAG := {
	"sonne": Color("fff7e5"), "raum": Color("e1eeff"), "reflex": Color("c4d8f8"),
	"kraft": Vector3(.365,.24,.135), "dunst": Color("c5daea"),
	"himmel": Vector3(1,0,0)
}
const ABEND := {
	"sonne": Color("ff9953"), "raum": Color("ecbdc6"), "reflex": Color("c1b6eb"),
	"kraft": Vector3(.33,.21,.115), "dunst": Color("d68c83"),
	"himmel": Vector3(0,1,0)
}

# Uhrzeit, Farbstimmung, Neigung und Drehung des Hauptlichts.
const LAUF := [
	[0.0,NACHT,Vector3(-50,30,0)],
	[4.4,NACHT,Vector3(-30,-18,0)],
	[5.6,ABEND,Vector3(-22,-29,0)],
	[6.2,MORGEN,Vector3(-43,-32,0)],
	[10.0,TAG,Vector3(-56,-16,0)],
	[13.0,TAG,Vector3(-64,8,0)],
	[16.0,TAG,Vector3(-44,39,0)],
	[19.35,ABEND,Vector3(-19,71,0)],
	[21.45,NACHT,Vector3(-32,62,0)],
	[24.0,NACHT,Vector3(-50,30,0)]
]

var _env: Environment
var _sonne: DirectionalLight3D
var _reflex: DirectionalLight3D
var _himmel: ShaderMaterial
var _takt := -1
var _minute := -1

func einrichten(env: Environment, sonne: DirectionalLight3D, reflex: DirectionalLight3D) -> void:
	_env=env
	_sonne=sonne
	_reflex=reflex
	_himmel=env.sky.sky_material as ShaderMaterial

func stellen(stunden: float, aktiv: bool) -> void:
	if not aktiv:
		if _takt<0: return
		_takt=-1
		_minute=-1
		# Die Kamera setzt Sonnen- und Umgebungsstärke je nach Raum.
		_sonne.rotation_degrees=Vector3(-43,-32,0)
		_sonne.light_color=MORGEN.sonne
		_env.ambient_light_color=MORGEN.raum
		_env.fog_light_color=MORGEN.dunst
		_reflex.light_color=MORGEN.reflex
		_reflex.light_energy=MORGEN.kraft.z
		_himmel.set_shader_parameter("tagesfarben",Vector3.ZERO)
		_himmel.set_shader_parameter("gestirn",Vector3(-.57,.48,-.66))
		return
	var uhr:=fposmod(stunden,24.0)
	var takt:=int(uhr*600.0)
	if _takt==takt: return
	_takt=takt
	var i:=1
	while uhr>LAUF[i][0]: i+=1
	var von:Array=LAUF[i-1]
	var bis:Array=LAUF[i]
	var a:Dictionary=von[1]
	var b:Dictionary=bis[1]
	var k:=smoothstep(von[0],bis[0],uhr)
	var energie:Vector3=a.kraft.lerp(b.kraft,k)
	_sonne.rotation_degrees=von[2].lerp(bis[2],k)
	_sonne.light_color=a.sonne.lerp(b.sonne,k)
	_sonne.light_energy=energie.x
	_env.ambient_light_color=a.raum.lerp(b.raum,k)
	_env.ambient_light_energy=energie.y
	_reflex.light_color=a.reflex.lerp(b.reflex,k)
	_reflex.light_energy=energie.z
	_env.fog_light_color=a.dunst.lerp(b.dunst,k)
	var minute:=int(uhr*60.0)
	if _minute!=minute:
		_minute=minute
		var farben:Vector3=a.himmel.lerp(b.himmel,k)
		# Für den Übergang von der Küche die ursprüngliche Morgensonne
		# beibehalten, im weiteren Verlauf dem Schattenwurf folgen.
		var gewicht:=smoothstep(0.0,5.8,absf(uhr-6.2))
		var richtung:=Vector3(-.57,.48,-.66).lerp(_sonne.basis.z,gewicht)
		_himmel.set_shader_parameter("tagesfarben",farben)
		_himmel.set_shader_parameter("gestirn",richtung)
