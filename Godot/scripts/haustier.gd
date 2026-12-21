extends Node3D
var kopf:Node3D
var blick:=0.0
var schwanz:Node3D
var zeit:=0.0
var grund:=Vector3.ZERO
var baer:=false
var gerufen:=0.0

func teil(eltern:Node3D,p:Vector3,r:Vector3,c:String) -> MeshInstance3D:
	var m:=MeshInstance3D.new()
	var form:=SphereMesh.new()
	form.radius=1
	form.height=2
	form.radial_segments=18
	form.rings=10
	var fell:=StandardMaterial3D.new()
	fell.albedo_color=Color(c)
	fell.roughness=0.93
	form.material=fell
	m.mesh=form
	m.scale=r
	m.position=p
	eltern.add_child(m)
	return m

func baue(nr:int) -> void:
	baer=nr==2
	zeit=nr*1.91
	var fell:String=["6a4431","997149","52372b"][nr]
	var wange:String=["c3926a","edd1a5","a87d58"][nr]
	kopf=Node3D.new()
	add_child(kopf)
	kopf.position.y=0.49
	teil(self,Vector3(0,0.255,0),Vector3(0.165 if baer else 0.095,0.231,0.128),fell)
	teil(self,Vector3(0,0.232,0.073),Vector3(0.115 if baer else 0.08,0.153,0.066),wange)
	teil(kopf,Vector3.ZERO,Vector3(0.151,0.14,0.133),fell)
	for s in [-1,1]:
		var ohr:=Vector3(s*0.132,0.103 if baer else 0.004,0)
		teil(kopf,ohr,Vector3(0.055,0.057,0.035),fell)
		teil(kopf,ohr+Vector3.BACK*0.022,Vector3(0.032,0.037,0.017),wange)
		if not baer:teil(kopf,Vector3(s*0.044,0.006,0.093),Vector3(0.066,0.069,0.05),wange)
		var auge:=Vector3(s*0.054,0.01,0.12 if baer else 0.139)
		teil(kopf,auge,Vector3.ONE*(0.012 if baer else 0.022),"1d1510")
		teil(kopf,auge+Vector3(0.004,0.005,0.011 if baer else 0.019),Vector3.ONE*0.004,"fffdf4")
		teil(self,Vector3(s*0.143,0.253,0.051),Vector3(0.058 if baer else 0.032,0.17,0.05),fell).rotation.x=-0.31
		teil(self,Vector3(s*0.143,0.099,0.102),Vector3(0.046,0.052,0.05),wange)
		teil(self,Vector3(s*0.089,0.082,0.073),Vector3(0.069,0.08,0.124),fell)
		teil(self,Vector3(s*0.089,0.044,0.174),Vector3(0.061,0.045,0.06),wange)
	teil(kopf,Vector3(0,-0.047,0.133),Vector3(0.073,0.053,0.072 if baer else 0.045),wange)
	teil(kopf,Vector3(0,-0.028,0.199 if baer else 0.171),Vector3(0.037 if baer else 0.019,0.017,0.019),"261e19")
	if not baer:
		schwanz=Node3D.new()
		add_child(schwanz)
		for j in 17:
			teil(schwanz,Vector3(sin(j*0.22)*0.16,0.07+0.0014*j*j,-0.075-j*0.027),Vector3(0.022,0.032,0.036),fell)
	else:scale=Vector3.ONE*2.15
	grund=position

func _process(dt:float) -> void:
	zeit+=dt
	gerufen=maxf(gerufen-dt,0)
	kopf.rotation.y=0.48*sin(zeit*1.2) if gerufen<=0 else 0.0
	kopf.rotation.x=0.09*sin(zeit*2.2) if gerufen<=0 else -0.3+0.18*sin(zeit*6)
	kopf.position.y=0.49+0.006*sin(zeit*3)
	if schwanz!=null:schwanz.rotation.y=0.52*sin(zeit*2.8)
