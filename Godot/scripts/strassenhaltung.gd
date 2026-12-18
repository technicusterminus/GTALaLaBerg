extends SkeletonModifier3D
## Die Änderungen werden nach der Animation angewendet und von Godot danach
## zurückgenommen. Keine bleibende Drehung bei angehaltenen oder seltenen Posen.
var kopf := -1
var brust := -1
var becken := -1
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
var augenblick := Vector2.ZERO
var armposen: Array[Array] = []   # Knochen, Rotation in Ruhe, linke Seite, Hand
var armruhe := Vector2.ZERO
var handdrehung := 0.0
var handseite := 1.0
const TEINT := ["ffefe6","fffbf4","ecd4c0","f1ddcf","ffffff"]

func einrichten(sk: Skeleton3D, samen: int, typ: String, stand: Animation) -> void:
	# Armhaltung der vorhandenen Standanimation als entspannte Gegenpose.
	for i in stand.get_track_count():
		if stand.track_get_type(i)!=Animation.TYPE_ROTATION_3D or stand.track_get_path(i).get_subname_count()==0: continue
		var knochen := String(stand.track_get_path(i).get_subname(0))
		if knochen.trim_suffix("_l").trim_suffix("_r") not in ["upperarm","lowerarm","hand"]: continue
		var index := sk.find_bone(knochen)
		if index>=0:
			armposen.append([index,stand.rotation_track_interpolate(i,0.25),knochen.ends_with("_l"),knochen.begins_with("hand")])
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
	var stil := rng.randi_range(0,FARBEN.size()-1)
	var haar := rng.randi_range(0,HAARE.size()-1)
	var haut := rng.randi_range(0,TEINT.size()-1)
	var iris := rng.randi_range(0,IRIS.size()-1)
	handseite = -1.0 if rng.randf()<0.35 else 1.0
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
					or name_mat.begins_with("Human.afro"))
			if (frisur or name_mat in ["Human.body","Human.low-poly"]) and mat.albedo_texture!=null:
				var variante := haar if frisur else (haut if name_mat=="Human.body" else iris)
				var schluessel := [mat,variante]
				if not _stoffe.has(schluessel):
					var detail := ShaderMaterial.new()
					if frisur:
						detail.shader = preload("res://shader/strassenhaar.gdshader")
						var locken := name_mat.contains("afro")
						detail.set_shader_parameter("ton",Color(HAARE[haar]))
						detail.set_shader_parameter("schnitt",0.14 if locken else 0.32)
						detail.set_shader_parameter("locken",locken)
						detail.set_shader_parameter("haaransatz",sk.get_bone_global_rest(kopf).origin)
						detail.set_shader_parameter("fuelle",0.0025*haar if not locken and typ!="Senior" else 0.0)
					elif name_mat=="Human.body":
						detail.shader = preload("res://shader/strassenhaut.gdshader")
						detail.set_shader_parameter("ton",Color(TEINT[haut]))
					else:
						detail.shader = preload("res://shader/strassenaugen.gdshader")
						detail.set_shader_parameter("iris",Color(IRIS[iris]))
					detail.set_shader_parameter("atlas",mat.albedo_texture)
					_stoffe[schluessel]=detail
				mi.set_surface_override_material(i,_stoffe[schluessel])
				if name_mat=="Human.low-poly": augen=mi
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
				ton = Color("adb3ac")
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
	sk.add_child(self)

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

func _process_modification() -> void:
	var sk := get_skeleton()
	if kopf<0 or brust<0 or sk==null: return
	if boden and becken>=0 and not kontakt.is_empty():
		# Die Clips enthalten eine absolute Beckenhöhe für nur eine Statur.
		# Am tiefsten Punkt der belasteten Sohle korrigieren, ohne die
		# Beinlängen zu ändern oder das angehobene Bein herunterzuziehen.
		if ruhe>0.01:
			var basis := sk.get_bone_rest(becken).basis.get_rotation_quaternion()
			sk.set_bone_pose_rotation(becken,sk.get_bone_pose_rotation(becken).slerp(basis,0.66*ruhe))
			for i in beine:
				var ziel := sk.get_bone_rest(i).basis.get_rotation_quaternion()
				sk.set_bone_pose_rotation(i,sk.get_bone_pose_rotation(i).slerp(ziel,0.61*ruhe))
		var tief := INF
		for i in kontakt.size():
			tief = minf(tief,sk.get_bone_global_pose(kontakt[i]).origin.y-abstand[i])
		var huefte := sk.get_bone_global_pose(becken)
		huefte.origin.y += clampf(0.009-tief,-0.38,0.24)
		sk.set_bone_global_pose(becken,huefte)
	if not nah: return
	if ruhe>0.01:
		for i in wirbelsaeule:
			var ziel := sk.get_bone_rest(i).basis.get_rotation_quaternion()
			sk.set_bone_pose_rotation(i,sk.get_bone_pose_rotation(i).slerp(ziel,0.60*ruhe))
		for i in finger:
			var ziel := sk.get_bone_rest(i).basis.get_rotation_quaternion()
			sk.set_bone_pose_rotation(i,sk.get_bone_pose_rotation(i).slerp(ziel,0.65*ruhe))
	var rumpf := sk.get_bone_global_pose(brust)
	rumpf.basis = Basis(Vector3.RIGHT,schulter)*rumpf.basis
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
