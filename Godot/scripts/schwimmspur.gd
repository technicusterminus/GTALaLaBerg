extends MeshInstance3D
## Lokale, lichtabhängige Wasserlinie. Ein durchsichtiges Netz für Bugwelle,
## die Strudel der beiden Arme und das auslaufende Kielwasser der Füße.
const WELLE := """
shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 takt;
varying vec2 ort;

void vertex() {
	ort = VERTEX.xz + vec2(0.0,0.64);
}

float zufall(vec2 p) {
	vec3 v = fract(vec3(p.xyx)*vec3(0.1031,0.1030,0.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

float kraeuseln(vec2 p) {
	vec2 e = floor(p);
	vec2 f = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(zufall(e),zufall(e+vec2(1,0)),f.x),
	           mix(zufall(e+vec2(0,1)),zufall(e+vec2(1,1)),f.x),f.y);
}

void fragment() {
	float t = takt.w;
	float vor = takt.y;
	float kraul = takt.z;
	float zug = takt.x;
	vec2 fluss = ort-vec2(0,t*(0.2+vor*1.65));
	float grob = kraeuseln(fluss*8.0);
	float fein = kraeuseln(fluss*53.0 + vec2(t*6.0,0));
	float schaum = smoothstep(0.44,0.79,fein*0.68+grob*0.32);
	vec2 p = ort+vec2(0,0.59*vor+0.09);
	float d = length(vec2(p.x,min(p.y,0.0))) - max(p.y,0.0)*0.22;
	d += (grob-0.5)*0.11+(fein-0.5)*0.049;
	float v = d-0.22;
	float kamm = exp(-abs(v)*10.0)*(1.0-smoothstep(0.1,2.95,p.y));
	float wellen = sin(48.0*v-t*4.4)*exp(-abs(v-0.21)*5.0)*(1.0-smoothstep(0.2,2.7,p.y));
	float ring = length(p)+(grob-0.5)*0.059;
	float kreis = sin(ring*32.0-6.4*t)*(1.0-smoothstep(0.16,1.05,ring));
	// Vorne fasst die Hand Wasser, die Blasen gleiten an der Schulter vorbei.
	float hand = fract(zug+step(0.0,ort.x)*0.5);
	vec2 ein = vec2(abs(ort.x)-0.20-0.19*hand,ort.y+1.24-2.7*hand);
	float eintauchen = smoothstep(0.0,0.045,hand)*(1.0-smoothstep(0.0,0.39,length(ein))) * (1.0-smoothstep(0.17,0.54,hand));
	vec2 beide = vec2(abs(ort.x)-0.16-0.32*sin(zug*6.28),ort.y+1.17-2.2*zug);
	float ziehen = smoothstep(0.0,0.06,zug)*(1.0-smoothstep(0.05,0.33,length(beide))) * (1.0-smoothstep(0.24,0.51,zug));
	float arm = mix(ziehen,eintauchen,kraul);
	vec2 heck = vec2(ort.x*2.7,ort.y-1.10);
	float tritt = mix(0.15+0.75*smoothstep(0.47,0.7,zug)*(1.0-smoothstep(0.72,1.0,zug)),
	                  0.79+0.16*sin(zug*37.7),kraul);
	float fuss = tritt*(1.0-smoothstep(0.14,1.33,length(heck)));
	float woge = mix(kreis,wellen,vor);
	float luft = vor*(arm*0.71+fuss*0.66+kamm*0.47)+0.16*(1.0-vor)*exp(-abs(ring-0.24)*17.0);
	float hell = luft*(0.18+0.82*schaum)+max(0.0,woge)*(0.12+0.22*fein);
	float dunkel = max(0.0,-woge)*0.18;
	ALBEDO = mix(vec3(0.008,0.052,0.047),vec3(0.48,0.70,0.65),hell/(0.005+hell+dunkel));
	ROUGHNESS = 0.38;
	SPECULAR = 0.28;
	ALPHA = min(0.78,hell+dunkel);
}
"""

static var _wellenlicht: Shader
var _stoff := ShaderMaterial.new()
var _zeit := 0.0


func _init() -> void:
	var ebene := PlaneMesh.new()
	ebene.size = Vector2(2.72,4.52)
	mesh = ebene
	if _wellenlicht == null:
		_wellenlicht = Shader.new()
		_wellenlicht.code = WELLE
	_stoff.shader = _wellenlicht
	material_override = _stoff
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func folge(dt: float, wasser, pegel: float, phase: float, fahrt: float, kraul: float, groesse: float) -> void:
	_zeit += dt
	_stoff.set_shader_parameter("takt",Vector4(phase,fahrt,kraul,_zeit))
	# Kleine Pegelunterschiede im Fluss ausgleichen. Bei Treppen oder
	# am Ufer darf sich die Welle nicht über eine Geländestufe ziehen.
	var ort := get_parent_node_3d().global_position
	var rechts := get_parent_node_3d().global_basis.x
	var hinten := get_parent_node_3d().global_basis.z
	var x: float = wasser.pegel(ort+rechts)
	var z: float = wasser.pegel(ort+hinten)
	var dx := x-pegel if absf(x-pegel)<0.04 else 0.0
	var dz := z-pegel if absf(z-pegel)<0.04 else 0.0
	scale = Vector3.ONE*groesse
	rotation = Vector3(-dz,0,dx)
	position = Vector3.UP*(pegel-ort.y+0.009) + basis.z*0.64
	visible = true
