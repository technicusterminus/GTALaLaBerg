extends RefCounted
## Die normale Fahrzeugbox dient nur der Vorauswahl. Schüsse treffen die
## aktuelle Haltung auf dem Sattel oder die tatsächlich davor liegenden Teile.
const GLIEDER := [
	["Hips","Torso",0.15],["Torso","Neck",0.16],
	["UpperLeg.L","LowerLeg.L",0.090],["LowerLeg.L","Foot.L",0.074],
	["UpperLeg.R","LowerLeg.R",0.090],["LowerLeg.R","Foot.R",0.074],
	["UpperArm.L","LowerArm.L",0.066],["LowerArm.L","Hand.L",0.055],
	["UpperArm.R","LowerArm.R",0.066],["LowerArm.R","Hand.R",0.055]]


static func gelenk(sk: Skeleton3D, name: String) -> Vector3:
	var i := sk.find_bone(name)
	return sk.to_global(sk.get_bone_global_pose(i).origin) if i>=0 else Vector3.INF


static func kopf(f: Figur) -> Vector3:
	var sk := f._skelett
	if sk == null: return Vector3.INF
	var oben := gelenk(sk,"Head_end")
	var unten := gelenk(sk,"Head")
	if not oben.is_finite() or not unten.is_finite(): return Vector3.INF
	return unten.lerp(oben,0.51)


static func _kugel(hit: Dictionary, mitte: Vector3, r: float, zone: String) -> void:
	var v: Vector3 = mitte-hit.von
	var t: float = v.dot(hit.dir)
	var d := r*r-(v-(hit.dir as Vector3)*t).length_squared()
	if d<0.0: return
	var wurzel := sqrt(d)
	if t+wurzel<0.0: return
	t = maxf(0.0,t-wurzel)
	if t>hit.weit: return
	var ort: Vector3 = hit.von+hit.dir*t
	hit.weit = t
	hit.beste = {"position":ort,"normal":(ort-mitte).normalized(),"fahrerzone":zone}


static func _fahrer(hit: Dictionary, f: Figur, helm: bool) -> void:
	if not is_instance_valid(f) or not f.is_visible_in_tree() or f._skelett==null: return
	var mitte := kopf(f)
	if mitte.is_finite(): _kugel(hit,mitte,0.165 if helm else 0.135,"Kopf")
	for g in GLIEDER:
		var a := gelenk(f._skelett,g[0])
		var b := gelenk(f._skelett,g[1])
		if not a.is_finite() or not b.is_finite(): continue
		# Überlappende Kugeln schließen auch bei stark angewinkelten Knien an.
		var n := maxi(1,ceili(a.distance_to(b)/float(g[2])))
		for i in n+1:
			_kugel(hit,a.lerp(b,float(i)/n),g[2],"Koerper")


static func _teil(hit: Dictionary, teil: MeshInstance3D, rad := -1, radius := 0.0) -> void:
	var netz := teil.mesh
	if netz==null: return
	var inv := teil.global_transform.affine_inverse()
	var a: Vector3 = inv*hit.von
	var b: Vector3 = inv*(hit.von+hit.dir*hit.weit)
	if netz.get_aabb().intersects_segment(a,b)==null: return
	if not netz.has_meta("zweiradflaechen"):
		netz.set_meta("zweiradflaechen",netz.get_faces())
	var v: PackedVector3Array = netz.get_meta("zweiradflaechen")
	for i in range(0,v.size(),3):
		var ort = Geometry3D.segment_intersects_triangle(a,b,v[i],v[i+1],v[i+2])
		if ort==null: continue
		var p := teil.to_global(ort)
		var d := p.distance_to(hit.von)
		if d>=hit.weit: continue
		var n := inv.basis.transposed()*(v[i+2]-v[i]).cross(v[i+1]-v[i])
		if n.dot(hit.dir)>0: n = -n
		hit.weit = d
		hit.beste = {"position":p,"normal":n.normalized(),"rahmen":true}
		if rad>=0 and Vector2(ort.x,ort.y).length()>radius*0.76:
			hit.beste["reifen"] = rad


static func strahl(rad, von: Vector3, bis: Vector3) -> Dictionary:
	var hit := {"von":von,"dir":von.direction_to(bis),"weit":von.distance_to(bis),"beste":{}}
	if not rad.am_strassenrand and rad.fahrerleben>0.0:
		_fahrer(hit,rad._fahrer,rad.modell!="fahrrad")
	_teil(hit,rad._netz)
	for i in rad._raeder.size():
		_teil(hit,rad._raeder[i],i,rad._lagen[i].w)
	if hit.beste.is_empty(): return {"offen":true}
	hit.beste["collider"] = rad
	return hit.beste

## Die einfachen Zweiradmodelle benutzen ein anderes Skelett als die
## Fußgänger. Der Fallclip bewegt die Glieder, dieser Körper trägt ihren
## Schwerpunkt bis zum ersten Bodenkontakt und bremst beim Rutschen.
class Sturz extends CharacterBody3D:
	var zeit := 0.0
	var person: Figur
	var liegt := false

	func beginne(rad: Node3D, f: Figur, v: Vector3, wagen: PhysicsBody3D) -> void:
		person = f
		collision_layer = 0
		collision_mask = 17
		var form := CollisionShape3D.new()
		var kugel := SphereShape3D.new()
		kugel.radius = 0.22
		form.shape = kugel
		add_child(form)
		rad.add_child(self)
		global_position = f.global_position+Vector3.UP*0.83
		f.reparent(self,true)
		if f._anim!=null: f._anim.active = true
		f.spiele("Death",1.33)
		if is_instance_valid(wagen): add_collision_exception_with(wagen)
		velocity = v

	func _physics_process(dt: float) -> void:
		zeit += dt
		person.position.y = lerpf(person.position.y,-0.22,minf(dt*8.0,1.0))
		person.rotation.z = lerpf(person.rotation.z,0.0,minf(dt*6.0,1.0))
		velocity.y -= 9.81*dt
		var k := move_and_collide(velocity*dt)
		if k != null:
			var n := k.get_normal()
			var wucht := maxf(-velocity.dot(n),0.0)
			var rad = get_parent()
			if wucht>4.0:
				rad.fahrerleben = maxf(0.0,rad.fahrerleben-(wucht-4.0)*5.0)
			velocity = velocity.slide(n)
			if n.y>0.6:
				liegt = true
				velocity = velocity.move_toward(Vector3.ZERO,dt*7.0)
				if wucht>3.0: velocity += n*minf(1.0,wucht*0.11)
				var rest := k.get_remainder().slide(n)
				if rest.length_squared()>0.000001: move_and_collide(rest)
		if (liegt and zeit>1.0 and velocity.length_squared()<0.03) or zeit>6.0:
			set_physics_process(false)
