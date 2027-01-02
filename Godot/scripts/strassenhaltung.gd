extends SkeletonModifier3D
## Die Änderungen werden nach der Animation angewendet und von Godot danach
## zurückgenommen. Keine bleibende Drehung bei angehaltenen oder seltenen Posen.
var kopf := -1
var brust := -1
var becken := -1
var _ruhe_drehung: Array[Quaternion] = []
var kontakt := PackedInt32Array()
var abstand := PackedFloat32Array()
var beine := PackedInt32Array()
var finger := PackedInt32Array()
var boden := true
var ruhe := 0.0
var nah := true
var schluesselbein := PackedInt32Array()
var breite := 1.0
var tiefe := 1.0
var phase := 0.0
var takt := 1.0
var neugier := 0.0
var aufrecht := 0.0
var seite := 0.0
var neigung := 0.0
var schulter := 0.0
var locker := 0.0
var rolle := 0.0
var formal := false
var grundlaecheln := 0.0
var betonung := 1.0
var partner: Node3D
var augenniveau := 1.59
var augendifferenz := 0.0
var wirbelsaeule := PackedInt32Array()
static var _stoffe := {}
const FARBEN := ["ba563a","21616c","b18749","375386","8e354f","e1d8bd","476144","403954","232b32","85a5aa"]
const HAARE := ["e6bd98","bc9171","8a7770","fff3dc","d3b2a7"]
const IRIS := ["755035","576d62","49657a","543922","877149"]
var augen: MeshInstance3D
var kopfteile: Array[MeshInstance3D] = []
var ruhepose := Transform3D.IDENTITY
var details := false
const BART := ["Mann_jung","Mann_mittel","Senior","Mann_kraeftig","Mann_anzug",
	"Arbeiter","Mann_afrikanisch","Punk","Rollstuhlfahrer"]
var augenblick := Vector2.ZERO
var armposen: Array[Array] = []   # Knochen, Rotation in Ruhe, linke Seite, Hand
var armruhe := Vector2.ZERO
var handdrehung := 0.0
var handseite := 1.0
const TEINT := ["ffefe6","fffbf4","ecd4c0","f1ddcf","ffffff"]
static var _standclip: Animation
static var _armvorlage: Array[Array] = []
var _mit_mischer := false
var _ferne_ruhe := -1.0
var _ferne_beine: Array[Quaternion] = []
var _ferne_huefte := Transform3D.IDENTITY


## Die Standanimation ist allen Figuren gemeinsam, die Knochenindizes nicht.
static func _lese_armvorlage(stand: Animation) -> void:
	if _standclip == stand:
		return
	_standclip = stand
	_armvorlage.clear()
	for i in stand.get_track_count():
		if stand.track_get_type(i)!=Animation.TYPE_ROTATION_3D or stand.track_get_path(i).get_subname_count()==0: continue
		var knochen := String(stand.track_get_path(i).get_subname(0))
		if knochen.trim_suffix("_l").trim_suffix("_r") not in ["upperarm","lowerarm","hand"]: continue
		_armvorlage.append([knochen,stand.rotation_track_interpolate(i,0.25),knochen.ends_with("_l"),knochen.begins_with("hand")])


func einrichten(sk: Skeleton3D, samen: int, typ: String, stand: Animation, mischer: AnimationMixer = null) -> void:
	_lese_armvorlage(stand)
	for vorlage in _armvorlage:
		var index := sk.find_bone(vorlage[0])
		if index>=0:
			armposen.append([index,vorlage[1],vorlage[2],vorlage[3]])
	kopf = sk.find_bone("head")
	if kopf>=0: augenniveau = sk.get_bone_global_rest(kopf).origin.y+0.094
	becken = sk.find_bone("pelvis")
	for k in ["spine_01","spine_02","spine_03"]:
		var index := sk.find_bone(k)
		if index>=0: wirbelsaeule.append(index)
	for seitenname in ["_l","_r"]:
		for k in ["foot","ball"]:
			var fuss := sk.find_bone(k+seitenname)
			if fuss>=0:
				kontakt.append(fuss)
				abstand.append(sk.get_bone_global_rest(fuss).origin.y)
		for k in ["thigh","calf","foot"]:
			var bein := sk.find_bone(k+seitenname)
			if bein>=0: beine.append(bein)
		for k in ["index","middle","ring","pinky"]:
			for gelenk in ["_01","_02"]:
				var glied := sk.find_bone(k+gelenk+seitenname)
				if glied>=0: finger.append(glied)
	# Die lokale Ruhepose bleibt bei allen Animationswechseln gleich.
	if mischer != null:
		_mit_mischer = true
		_ferne_beine.resize(beine.size())
		mischer.mixer_applied.connect(_pose_gemischt)
	_ruhe_drehung.resize(sk.get_bone_count())
	for liste in [beine,wirbelsaeule,finger,PackedInt32Array([becken])]:
		for knochen: int in liste:
			if knochen >= 0:
				_ruhe_drehung[knochen] = sk.get_bone_rest(knochen).basis.get_rotation_quaternion()
	brust = sk.find_bone("spine_03")
	for knochen in ["clavicle_l","clavicle_r"]:
		var index := sk.find_bone(knochen)
		if index>=0: schluesselbein.append(index)
	var rng := RandomNumberGenerator.new()
	rng.seed = samen*3571+41
	phase = rng.randf()*TAU
	takt = rng.randf_range(0.83,1.18)
	neugier = rng.randf_range(0.14,0.39)
	aufrecht = rng.randf_range(0.043,0.132)
	if typ.begins_with("Senior"):
		aufrecht *= 0.45
	breite = rng.randf_range(0.939,1.061)
	tiefe = rng.randf_range(0.95,1.052)
	grundlaecheln = rng.randf_range(0.0,0.29)
	betonung = rng.randf_range(0.74,1.12)
	formal = typ in ["Mann_anzug","Frau_elegant"] or (typ!="Kind" and rng.randf()<0.28)
	_materialien(sk,samen,typ,rng)
	sk.add_child(self)


## Nur die Oberfläche an die fertige Pose binden. Keine Korrektur des Beckens,
## der Hände oder des Blickwinkels beim Fahren, Schwimmen und Zielen.
func spielergesicht(sk: Skeleton3D, profil: int, typ: String) -> void:
	kopf = sk.find_bone("head")
	if kopf<0: return
	var rng := RandomNumberGenerator.new()
	rng.seed = 102+profil
	_materialien(sk,profil,typ,rng,true)
	active = false
	sk.add_child(self)
	if augen!=null:
		sk.skeleton_updated.connect(_spielerpose.bind(sk))
		_spielerpose(sk)


func _spielerpose(sk: Skeleton3D) -> void:
	_kopflage(sk.get_bone_global_pose(kopf))


func _materialien(sk: Skeleton3D, samen: int, typ: String, rng: RandomNumberGenerator, spieler := false) -> void:
	var stil := rng.randi_range(0,FARBEN.size()-1)
	var haar := rng.randi_range(0,HAARE.size()-1)
	var haut := rng.randi_range(0,TEINT.size()-1)
	var iris := rng.randi_range(0,IRIS.size()-1)
	handseite = -1.0 if rng.randf()<0.35 else 1.0
	# Einheitliche Merkmale je Passant, auch nach dem erneuten Laden.
	var gesicht := Vector4(rng.randf_range(-0.005,0.005),rng.randf_range(-0.003,0.004),
		rng.randf_range(-0.004,0.005),rng.randf_range(-0.004,0.005))
	var teint := Vector2(rng.randf_range(0.0,0.9),rng.randf_range(0.0,1.0) if typ in BART else 0.0)
	var haarfarbe := Color(HAARE[haar])
	var haarlinie: float = {"Mann_jung":0.047,"Kind":0.042,"Frau_jung":0.069,
		"Mann_mittel":0.068,"Mann_kraeftig":0.068,"Arbeiter":0.07,
		"Mann_afrikanisch":0.057,"Frau_elegant":0.054,"Frau_strasse":0.054}.get(typ,0.0)
	var frisurform := Vector4(rng.randf_range(-0.005,0.005),rng.randf_range(0.004,0.012),
		rng.randf_range(-0.026,0.032),rng.randf_range(-0.5,0.5))
	# Grundproportionen in Metern, mit individueller Streuung. Die Mundpartie
	# bleibt an den animierten Lippen verankert.
	const FORMEN := [
		Vector4(0.008,0.002,-0.003,0.002), Vector4(-0.006,-0.002,0.004,0.008),
		Vector4(0.004,0.005,-0.002,-0.005), Vector4(-0.007,0.005,0.001,-0.003),
		Vector4(0.003,-0.003,0.006,0.005)]
	gesicht = gesicht*0.54 + FORMEN[posmod(samen,FORMEN.size())]
	if typ=="Kind": gesicht *= 0.55
	var kontur := Vector4(rng.randf_range(-0.005,0.006),rng.randf_range(-0.003,0.004),
		rng.randf_range(-0.8,0.8),rng.randf_range(0.0,1.0))
	var saum := Vector3(haarlinie,rng.randf_range(-0.004,0.009),rng.randf_range(-0.5,0.5))
	if kopf>=0:
		ruhepose = sk.get_bone_global_rest(kopf).affine_inverse()
	var grau := rng.randf_range(0.43,0.89) if typ.begins_with("Senior") else 0.0
	if typ.contains("mittel") or typ=="Mann_anzug":
		grau = rng.randf_range(0.0,0.48)
	# Susn, Tobi, Bini, Basti. Die vier Profile behalten ihre Merkmale auch
	# nach dem erneuten Einstieg. Der Mund bleibt an der vorhandenen Mimik.
	if spieler:
		iris = [1,2,4,0][samen]
		haut = 1
		haarfarbe = [Color("ffdfc5"),Color("c69f80"),Color("e6ad89"),Color("714330")][samen]
		gesicht = Vector4(.002,.001,.001,.002) if samen==1 else Vector4.ZERO
		kontur = Vector4(.001,0,.1,.22)
		teint = Vector2(.12,.34) if samen==1 else Vector2(.25,0)
		saum = Vector3(haarlinie,0,.17 if samen==1 else -.09)
		frisurform = Vector4(.002,.004,0,.12)
	var wurzel := haarfarbe.srgb_to_linear()*0.065
	var iro: MeshInstance3D
	var hautnetz: Mesh
	for mi: MeshInstance3D in sk.get_parent().find_children("*","MeshInstance3D",true,false):
		if mi.mesh==null: continue
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i) as BaseMaterial3D
			if mat==null: continue
			var original := mi.mesh.surface_get_material(i)
			if original==null: continue
			var name_mat := original.resource_name
			var ton := Color.WHITE
			var frisur := (name_mat.begins_with("Human.short") or name_mat.begins_with("Human.bob")
					or name_mat.begins_with("Human.long") or name_mat.begins_with("Human.ponytail")
					or name_mat.begins_with("Human.afro") or name_mat.begins_with("Human.braid"))
			if spieler:
				if not frisur and name_mat not in ["Human.low-poly","Human.body"]: continue
				# Susns eigene Wangen- und Lippenfarben liegen am Körpernetz.
				if samen==0 and name_mat=="Human.body" and mat.vertex_color_use_as_albedo: continue
			if (frisur or name_mat in ["Human.body","Human.low-poly"]) and mat.albedo_texture!=null:
				var variante := haar if frisur else (haut if name_mat=="Human.body" else iris)
				var schluessel := [original,haarfarbe] if spieler and frisur else [mat,variante]
				if not _stoffe.has(schluessel):
					var detail := ShaderMaterial.new()
					if frisur:
						detail.shader = preload("res://shader/strassenhaar.gdshader")
						var locken := name_mat.contains("afro")
						detail.set_shader_parameter("ton",haarfarbe)
						detail.set_shader_parameter("schnitt",0.085 if locken else 0.36)
						detail.set_shader_parameter("locken",locken)
						var bob := name_mat.contains("bob")
						detail.set_shader_parameter("pony",bob or name_mat.contains("short03"))
						detail.set_shader_parameter("bob",bob)
						detail.set_shader_parameter("schraeg",name_mat.contains("bob01"))
						detail.set_shader_parameter("hut",typ=="Senior")
						detail.set_shader_parameter("lang",bob or name_mat.contains("long") or name_mat.contains("ponytail") or name_mat.contains("braid"))
					elif name_mat=="Human.body":
						detail.shader = preload("res://shader/strassenhaut.gdshader")
						detail.set_shader_parameter("ton",Color(TEINT[haut]))
					else:
						detail.shader = preload("res://shader/strassenaugen.gdshader")
						detail.set_shader_parameter("iris",Color(IRIS[iris]))
					detail.set_shader_parameter("atlas",mat.albedo_texture)
					_stoffe[schluessel]=detail
				mi.set_surface_override_material(i,_stoffe[schluessel])
				if name_mat=="Human.low-poly":
					augen=mi
				else:
					kopfteile.append(mi)
					mi.set_instance_shader_parameter("saum",saum)
					mi.set_instance_shader_parameter("profil",frisurform if frisur else gesicht)
					if frisur:
						mi.set_instance_shader_parameter("grau",grau)
					else:
						hautnetz = mi.mesh
						mi.set_instance_shader_parameter("kontur",kontur)
						mi.set_instance_shader_parameter("kranz",grau if typ=="Senior" else 0.0)
						mi.set_instance_shader_parameter("teint",teint)
						mi.set_instance_shader_parameter("wurzel",Vector3(wurzel.r,wurzel.g,wurzel.b))
				continue
			elif name_mat.contains("suit") and not name_mat.contains("worksuit") and mat.albedo_texture!=null and mat.normal_texture!=null:
				var key := [mat,stil]
				if not _stoffe.has(key):
					var m := ShaderMaterial.new()
					m.shader = preload("res://shader/strassenkleidung.gdshader")
					m.set_shader_parameter("stoff",mat.albedo_texture)
					m.set_shader_parameter("relief",mat.normal_texture)
					m.set_shader_parameter("oben",Color(FARBEN[stil]))
					m.set_shader_parameter("staerke",0.87 if stil!=8 else 0.17)
					_stoffe[key]=m
				mi.set_surface_override_material(i,_stoffe[key])
				continue
			elif name_mat.begins_with("Human.shoes"):
				ton = Color(["9e9089","eedac5","9cabb8"][stil%3])
			elif name_mat=="Iro":
				iro = mi
				continue
			elif name_mat.begins_with("Human.eyebrow") or name_mat.contains("eyelash"):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ton = Color(HAARE[haar])
			else:
				continue
			var key := [mat,ton]
			if not _stoffe.has(key):
				var m := mat.duplicate() as BaseMaterial3D
				m.albedo_color *= ton
				if name_mat.contains("eyebrow") or name_mat.contains("eyelash"):
					m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
					m.albedo_color.a=1.0 if name_mat.contains("eyebrow") else 0.63
					m.roughness=0.88
					m.metallic_specular=0.15
				_stoffe[key]=m
			mi.set_surface_override_material(i,_stoffe[key])
	if spieler: return
	if augen!=null and kopf>=0 and typ!="Kind" and posmod(samen,17) in [1,5,8,15]:
		preload("res://scripts/brillenrahmen.gd").aufsetzen(sk,kopf,augen.mesh.get_aabb().get_center(),(samen >> 2) & 1)
	if iro!=null and hautnetz!=null and augen!=null and kopf>=0:
		var farbe := Color("aa386e") if typ=="Punkerin" else Color("338565")
		preload("res://scripts/haarkamm.gd").aufsetzen(sk,kopf,hautnetz,augen.mesh.get_aabb().get_center(),farbe,haar%3)
		iro.hide()

# Die Materialien bleiben geteilt. Nur im Nahbereich werden die drei Achsen
# der aktuellen Pose samt Augenmittelpunkt an die Instanzen übertragen.
func kopfdetails(an: bool) -> void:
	if an==details: return
	details=an
	if not an:
		for mi in kopfteile:
			for parameter in [&"kopf_x",&"kopf_y",&"kopf_z"]:
				mi.set_instance_shader_parameter(parameter,Vector4.ZERO)

var standgewicht := 0.0
var _naechster_blick := 0.0
var _blick_ende := 0.0
var _gast: Node3D


static func im_blickfeld(ziel: Vector3) -> bool:
	return ziel.z < -0.3 and absf(ziel.x) < -ziel.z*1.38 and ziel.length_squared() <= 25.0


func _begegnung(zeit: float, figur: Node3D) -> Vector3:
	if zeit >= _naechster_blick:
		_naechster_blick = zeit+0.42
		var szene := figur.get_tree().current_scene
		if szene != null and "spieler" in szene:
			var gast: Node3D = szene.spieler
			if is_instance_valid(gast) and gast.is_visible_in_tree() and im_blickfeld(figur.to_local(gast.global_position)):
				_gast = gast
				_blick_ende = zeit + 0.91 + 0.37*sin(phase+zeit)
				_naechster_blick = _blick_ende + 4.3 + sin(phase)
	if zeit < _blick_ende and is_instance_valid(_gast) and _gast.is_visible_in_tree():
		var ort := figur.to_local(_gast.global_position)
		if im_blickfeld(ort):
			return ort
	return Vector3.ZERO


func aktualisiere(delta: float, zeit: float, figur: Node3D, clip: String, redet: bool) -> void:
	var t := zeit*takt+phase
	var gehen := clip in ["Walk","Walk_Formal"]
	var blick := 0.0
	var nick := 0.0
	var schief := 0.0
	if is_instance_valid(partner):
		var ziel := figur.to_local(partner.global_position)
		blick = clampf(atan2(-ziel.x,-ziel.z),-0.59,0.59)
		var impuls := maxf(0.0,sin(t*2.13))**6
		nick = impuls*sin(t*10.3)*(0.076 if redet else 0.126)
		nick += clampf(atan2(augendifferenz-ziel.y,maxf(0.5,ziel.length())),-0.27,0.27)
		schief = sin(0.97*t)*0.058
	elif gehen or clip=="Idle":
		# Kurzer Blick zur Seite, längere Ruhephase dazwischen.
		var fenster := smoothstep(0.54,0.94,sin(t*1.31))
		blick = neugier*fenster*sin(t*0.55+phase)
		nick = 0.029*sin(t*1.71)+0.045*fenster
		schief = 0.024*sin(t*1.39)
		var gast := _begegnung(zeit,figur)
		if gast != Vector3.ZERO:
			blick = clampf(atan2(-gast.x,-gast.z),-0.53,0.53)
			nick = clampf(atan2(augenniveau-float(_gast.get("augenhoehe"))-gast.y,gast.length()),-0.19,0.19)
	else:
		_blick_ende = 0.0
	# Beim Stehen verlagert sich das Gewicht langsam von einem Bein zum anderen.
	var stand := clip in ["Idle","Reden"]
	var last := 0.038*clampf(2.4*sin(t*0.68),-1.0,1.0) if stand else 0.0
	standgewicht = lerpf(standgewicht,last,1.0-exp(-(3.1 if stand else 8.0)*delta))
	# Augen reagieren vor der Kopfdrehung. Kurze Fixationen mit Ruhephasen.
	if augen!=null and figur.global_position.distance_squared_to(figur.get_viewport().get_camera_3d().global_position)<100.0:
		var impuls := smoothstep(0.68,0.95,sin(t*3.6))
		var fixierung := Vector2((blick-seite)*0.082,(nick-neigung)*0.057)
		fixierung += Vector2(sin(t*1.14),cos(t*0.97)*0.6)*impuls*0.012
		var neu := augenblick.lerp(fixierung.limit_length(0.029),1.0-exp(-22.0*delta))
		if neu.distance_squared_to(augenblick)>0.0000005:
			augenblick=neu
			augen.set_instance_shader_parameter("blick",neu)
	# Eine oder beide Hände betonen einen Satz, dann wieder Pause.
	var zielarme := Vector2.ZERO
	var drehung := 0.0
	if clip=="Reden":
		var links := smoothstep(-0.7,0.7,sin(t*1.62)*handseite)
		var pause := smoothstep(0.44,0.98,sin(t*2.39+phase))
		var beide := smoothstep(0.21,0.93,cos(t*1.23))
		zielarme = Vector2(links,1.0-links)*(1.0-beide)*0.93
		zielarme = zielarme.lerp(Vector2(0.98,0.98),pause)
		drehung = 0.39*sin(t*3.19+phase)
	var k := 1.0-exp(-7.0*delta)
	armruhe = armruhe.lerp(zielarme,k)
	handdrehung = lerpf(handdrehung,drehung,k)
	ruhe = lerpf(ruhe,1.0 if clip in ["Idle","Reden"] else 0.0,k)
	locker = lerpf(locker,0.045 if gehen else 0.017,k)
	seite = lerpf(seite,blick,k)
	neigung = lerpf(neigung,nick-(aufrecht if gehen else 0.037*ruhe),k)
	rolle = lerpf(rolle,schief,k)
	schulter = lerpf(schulter,(-0.38*aufrecht if gehen else 0.0)+0.009*sin(t*1.96),k)

## Auch beim Spulen, Überblenden und manuellen Fortschalten neu berechnen.
func _pose_gemischt() -> void:
	_ferne_ruhe = -1.0


func _process_modification() -> void:
	var sk := get_skeleton()
	if kopf<0 or brust<0 or sk==null: return
	if nah or not boden:
		_ferne_ruhe = -1.0
	if boden and becken>=0 and not kontakt.is_empty():
		# Zwischen zwei Schritten des Fernclips nimmt Godot die Korrektur
		# zurück. Nur dieselbe Pose bei identischer Gewichtung erneut auflegen.
		var fern := not nah and _mit_mischer
		if fern and _ferne_ruhe == ruhe:
			if ruhe > 0.01:
				for k in beine.size():
					sk.set_bone_pose_rotation(beine[k], _ferne_beine[k])
			sk.set_bone_global_pose(becken, _ferne_huefte)
			return
		# Die Clips enthalten eine absolute Beckenhöhe für nur eine Statur.
		# Am tiefsten Punkt der belasteten Sohle korrigieren, ohne die
		# Beinlängen zu ändern oder das angehobene Bein herunterzuziehen.
		if ruhe>0.01:
			var basis := _ruhe_drehung[becken]
			sk.set_bone_pose_rotation(becken,sk.get_bone_pose_rotation(becken).slerp(basis,0.66*ruhe))
			for k in beine.size():
				var i := beine[k]
				var drehung := sk.get_bone_pose_rotation(i).slerp(_ruhe_drehung[i],0.61*ruhe)
				sk.set_bone_pose_rotation(i,drehung)
				if fern:
					_ferne_beine[k] = drehung
		var tief := INF
		for i in kontakt.size():
			tief = minf(tief,sk.get_bone_global_pose(kontakt[i]).origin.y-abstand[i])
		var huefte := sk.get_bone_global_pose(becken)
		huefte.origin.y += clampf(0.009-tief,-0.38,0.24)
		sk.set_bone_global_pose(becken,huefte)
		if fern:
			_ferne_huefte = huefte
			_ferne_ruhe = ruhe
	if not nah: return
	if ruhe>0.01:
		for i in wirbelsaeule:
			var ziel := _ruhe_drehung[i]
			sk.set_bone_pose_rotation(i,sk.get_bone_pose_rotation(i).slerp(ziel,0.60*ruhe))
		for i in finger:
			var ziel := _ruhe_drehung[i]
			sk.set_bone_pose_rotation(i,sk.get_bone_pose_rotation(i).slerp(ziel,0.65*ruhe))
	var rumpf := sk.get_bone_global_pose(brust)
	rumpf.basis = Basis(Vector3.FORWARD,standgewicht)*Basis(Vector3.RIGHT,schulter)*rumpf.basis
	sk.set_bone_global_pose(brust,rumpf)
	for i in schluesselbein:
		var seitenpose := sk.get_bone_global_pose(i)
		seitenpose.origin.y -= locker
		sk.set_bone_global_pose(i,seitenpose)
	if armruhe.length_squared()>0.0001:
		for arm in armposen:
			var i: int = arm[0]
			var anteil := armruhe.x if arm[2] else armruhe.y
			var q := sk.get_bone_pose_rotation(i).slerp(arm[1],anteil)
			if arm[3]:
				q = q*Quaternion(Vector3.UP,handdrehung*(1.0-anteil))
			sk.set_bone_pose_rotation(i,q)
	var pose := sk.get_bone_global_pose(kopf)
	pose.basis = Basis.from_euler(Vector3(neigung,seite,rolle))*pose.basis*Basis.from_scale(Vector3(breite,1.0,tiefe))
	sk.set_bone_global_pose(kopf,pose)
	if details and augen!=null:
		_kopflage(pose)


func _kopflage(pose: Transform3D) -> void:
	var lage := pose*ruhepose
	var zentrum := lage*augen.mesh.get_aabb().get_center()
	var x := lage.basis.x
	var y := lage.basis.y
	var z := lage.basis.z
	for mi in kopfteile:
		mi.set_instance_shader_parameter("kopf_x",Vector4(x.x,x.y,x.z,zentrum.x))
		mi.set_instance_shader_parameter("kopf_y",Vector4(y.x,y.y,y.z,zentrum.y))
		mi.set_instance_shader_parameter("kopf_z",Vector4(z.x,z.y,z.z,zentrum.z))
