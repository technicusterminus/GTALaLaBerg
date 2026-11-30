# Uebertraegt die Bewegungen der Quaternius Universal Animation Library (CC0, Rigify-Rig mit
# DEF-Knochen) auf das Spiel-Rig von MPFB (game_engine, Unreal-Namen) und legt sie als
# Tools/Modelle/Menschen/Menschen_Animationen.glb ab: nur Skelett und Aktionen. Godot gibt
# diese Bibliothek allen Menschen (figur.gd); die Knochennamen sind bei allen gleich.
#
#   "C:/Program Files/Blender Foundation/Blender 5.1/blender.exe" -b -P Tools/uebertrage_animationen.py
#
# Verfahren je Bild und Knochen, in Weltlage: Die Quelle wird gedanklich so gedreht, dass jeder
# Knochen in der Ruhelage dorthin zeigt, wohin der Zielknochen in seiner Ruhelage zeigt. Die
# Drehung der Quelle gegenueber dieser angeglichenen Ruhelage bekommt der Zielknochen. Das
# Becken wandert mit, im Verhaeltnis der Beckenhoehen. Danach rechnet das Skript die lokalen
# Posen selbst aus (ohne Szenenupdate je Knochen) und setzt Schluesselbilder.
import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

HIER = os.path.dirname(os.path.abspath(__file__))
UAL = os.environ.get("LALABERG_UAL", r"C:\Users\syntaggs\Downloads\LaLaBerg-Pakete\quaternius-ual\entpackt"
                     r"\Animation Library[Standard]\Godot\AnimationLibrary_Godot_Standard.glb")
ZIEL = os.path.join(HIER, "Modelle", "Menschen", "Menschen_Animationen.glb")

ZUORDNUNG = {"root": "Root", "DEF-hips": "pelvis", "DEF-spine.001": "spine_01", "DEF-spine.002": "spine_02",
             "DEF-spine.003": "spine_03", "DEF-neck": "neck_01", "DEF-head": "head"}
for s, z in (("L", "l"), ("R", "r")):
    ZUORDNUNG.update({
        f"DEF-shoulder.{s}": f"clavicle_{z}", f"DEF-upper_arm.{s}": f"upperarm_{z}",
        f"DEF-forearm.{s}": f"lowerarm_{z}", f"DEF-hand.{s}": f"hand_{z}",
        f"DEF-thigh.{s}": f"thigh_{z}", f"DEF-shin.{s}": f"calf_{z}", f"DEF-foot.{s}": f"foot_{z}",
        f"DEF-toe.{s}": f"ball_{z}"})
    for finger, ziel in (("f_index", "index"), ("f_middle", "middle"), ("f_pinky", "pinky"),
                         ("f_ring", "ring"), ("thumb", "thumb")):
        for k in (1, 2, 3):
            ZUORDNUNG[f"DEF-{finger}.0{k}.{s}"] = f"{ziel}_0{k}_{z}"


def ausrichtung(von: Vector, nach: Vector) -> Quaternion:
    return von.normalized().rotation_difference(nach.normalized())


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # Ziel: ein MPFB-Mensch mit Spiel-Rig (Mittelmass), nur das Skelett zaehlt.
    sys.path.insert(0, HIER)
    from bl_ext.user_default.mpfb.services.humanservice import HumanService
    mensch = HumanService.create_human(feet_on_ground=True)
    HumanService.add_builtin_rig(mensch, "game_engine")
    ziel = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    for o in list(bpy.data.objects):
        if o.type == "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    ziel.name = "Rig"
    ziel.data.name = "Rig"
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)

    bpy.ops.import_scene.gltf(filepath=UAL)
    quelle = next(o for o in bpy.data.objects if o.type == "ARMATURE" and o != ziel)
    for o in list(bpy.data.objects):
        if o.type == "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    aktionen = [a for a in bpy.data.actions if a.name != "A_TPose"]
    print("LALABERG_ANIM Quelle", quelle.name, len(aktionen), "Aktionen")

    zw, qw = ziel.matrix_world.copy(), quelle.matrix_world.copy()
    zw_rot, qw_rot = zw.to_quaternion(), qw.to_quaternion()
    # Ruhelagen in Weltlage
    ruhe_z = {b.name: zw @ b.matrix_local for b in ziel.data.bones}
    ruhe_q = {b.name: qw @ b.matrix_local for b in quelle.data.bones}
    richt = lambda m, b: (m.to_quaternion() @ Vector((0, 1, 0)))   # Blender-Knochen zeigen entlang +Y
    versatz = {}
    for q_name, z_name in ZUORDNUNG.items():
        if q_name in ruhe_q and z_name in ruhe_z:
            versatz[z_name] = (q_name, ausrichtung(richt(ruhe_q[q_name], q_name), richt(ruhe_z[z_name], z_name)))
    becken_z = ruhe_z["pelvis"].translation.z
    becken_q = ruhe_q["DEF-hips"].translation.z
    massstab = becken_z / becken_q if becken_q > 1e-4 else 1.0

    reihenfolge = []
    def gehe(b):
        reihenfolge.append(b)
        for k in b.children:
            gehe(k)
    for b in ziel.data.bones:
        if b.parent is None:
            gehe(b)

    szene = bpy.context.scene
    ziel.animation_data_create()
    quelle.animation_data_create()
    for akt in aktionen:
        quelle.animation_data.action = akt
        if hasattr(quelle.animation_data, "action_slot") and len(getattr(akt, "slots", [])) > 0:
            quelle.animation_data.action_slot = akt.slots[0]
        neu = bpy.data.actions.new(akt.name + "_neu")
        ziel.animation_data.action = neu
        start, ende = int(akt.frame_range[0]), int(akt.frame_range[1])
        for f in range(start, ende + 1):
            szene.frame_set(f)
            pose_arm = {}        # Ziel: gewuenschte Armaturlage je Knochen
            for b in reihenfolge:
                pb = ziel.pose.bones[b.name]
                rest_lokal = (b.parent.matrix_local.inverted() @ b.matrix_local) if b.parent else b.matrix_local
                if b.name in versatz:
                    q_name, off = versatz[b.name]
                    qs = (qw @ quelle.pose.bones[q_name].matrix).to_quaternion()
                    qs_ruhe = ruhe_q[q_name].to_quaternion()
                    delta = qs @ (off @ qs_ruhe).inverted()
                    welt_rot = delta @ ruhe_z[b.name].to_quaternion()
                    arm_rot = zw_rot.inverted() @ welt_rot
                else:
                    arm_rot = None
                if b.parent:
                    eltern = pose_arm[b.parent.name]
                    lage = eltern @ rest_lokal
                else:
                    lage = b.matrix_local.copy()
                if b.name == "pelvis":
                    q_pos = (qw @ quelle.pose.bones["DEF-hips"].matrix).translation
                    q_ruhe = ruhe_q["DEF-hips"].translation
                    welt = ruhe_z["pelvis"].translation + (q_pos - q_ruhe) * massstab
                    lage.translation = zw.inverted() @ welt
                if arm_rot is not None:
                    m = arm_rot.to_matrix().to_4x4()
                    m.translation = lage.translation
                    lage = m
                pose_arm[b.name] = lage
                # lokale Pose: matrix = parent.matrix @ rest_lokal @ basis
                eltern_m = pose_arm[b.parent.name] if b.parent else Matrix.Identity(4)
                basis = rest_lokal.inverted() @ eltern_m.inverted() @ lage if b.parent else b.matrix_local.inverted() @ lage
                pb.rotation_mode = "QUATERNION"
                loc, rot, _ = basis.decompose()
                pb.rotation_quaternion = rot
                pb.keyframe_insert("rotation_quaternion", frame=f)
                if b.name in ("pelvis",):
                    pb.location = loc
                    pb.keyframe_insert("location", frame=f)
        neu.use_fake_user = True
        print("LALABERG_ANIM", akt.name, ende - start + 1, "Bilder")

    # Nur das Ziel-Skelett mit seinen Aktionen exportieren.
    bpy.data.objects.remove(quelle, do_unlink=True)
    namen = {a.name + "_neu": a.name for a in aktionen}
    for a in aktionen:
        bpy.data.actions.remove(a)
    for a in bpy.data.actions:
        if a.name in namen:
            a.name = namen[a.name]
    ziel.animation_data.action = None
    for a in bpy.data.actions:
        spur = ziel.animation_data.nla_tracks.new()
        spur.name = a.name
        spur.strips.new(a.name, int(a.frame_range[0]), a)
        spur.mute = True
    os.makedirs(os.path.dirname(ZIEL), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    ziel.select_set(True)
    bpy.ops.export_scene.gltf(filepath=ZIEL, export_format="GLB", use_selection=True,
                              export_animations=True, export_animation_mode="NLA_TRACKS",
                              export_force_sampling=True, export_optimize_animation_size=True)
    print("LALABERG_ANIM fertig", ZIEL, len(bpy.data.actions))


if __name__ == "__main__":
    main()
