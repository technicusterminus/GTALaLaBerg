class_name Oberkoerper
extends SkeletonModifier3D
## Zielen im Gehen: legt die Anschlagshaltung (Pistol_Aim_Neutral) ueber Wirbelsaeule, Kopf und
## Arme, die Beine laufen mit ihrer eigenen Animation weiter. Weich ein- und ausgeblendet.

const WURZEL := "spine_01"        ## dieser Knochen und alles darueber gehoert zum Oberkoerper
const BLENDE := 7.0               ## 1/s: in gut einer Siebtelsekunde im Anschlag

var ziel := 0.0                   ## 1 = Anschlag, 0 = Animation allein
var _stand := 0.0
var _pose := {}                   ## Knochenindex -> Drehung in der Anschlagshaltung


## Liest die Haltung aus anim zur Zeit zeit, nur fuer die Knochen ab WURZEL aufwaerts.
func richte_ein(sk: Skeleton3D, anim: Animation, zeit: float) -> void:
	_pose.clear()
	var wurzel := sk.find_bone(WURZEL)
	if wurzel < 0:
		return
	zeit = minf(zeit, anim.length)
	for t in anim.get_track_count():
		if anim.track_get_type(t) != Animation.TYPE_ROTATION_3D:
			continue
		var i := sk.find_bone(String(anim.track_get_path(t).get_concatenated_subnames()))
		if i >= 0 and _unter(sk, i, wurzel):
			_pose[i] = anim.rotation_track_interpolate(t, zeit)


func im_anschlag() -> bool:
	return _stand > 0.0


static func _unter(sk: Skeleton3D, i: int, wurzel: int) -> bool:
	while i >= 0:
		if i == wurzel:
			return true
		i = sk.get_bone_parent(i)
	return false


func _process_modification_with_delta(delta: float) -> void:
	_stand = move_toward(_stand, ziel, delta * BLENDE)
	if _stand <= 0.0:
		return
	var sk := get_skeleton()
	if sk == null:
		return
	var w := smoothstep(0.0, 1.0, _stand)
	for i: int in _pose:
		sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i).slerp(_pose[i], w))
