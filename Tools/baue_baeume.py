# Baut die Baeume der Stadt in Blender und legt sie als GLB in Tools/Modelle ab:
# eine Linde (Laubbaum, wie am Lech und in den Anlagen) und eine Fichte. Statt
# der Kegel aus 26 Dreiecken aus dem Exporter: Stamm, Aeste und Laub aus vielen
# kleinen Blattkarten mit einer gerechneten Blatttextur (Alpha). Kein fremdes
# Modell, keine fremde Lizenz.
#
#   "C:/Program Files/Blender Foundation/Blender 5.1/blender.exe" -b -P Tools/baue_baeume.py
#
# Masse fuer Groesse 1 wie im Exporter (prepare-stadt.cjs): Laubbaum 6,8 m,
# Nadelbaum 8,2 m hoch. Godot skaliert je Standort.
import math
import os
import random

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "Modelle")
os.makedirs(ZIEL, exist_ok=True)


# ------------------------------------------------------------------ Texturen
def blatt_textur(name, groesse, gruen, nadel):
    """Ein Atlas aus 2 x 2 Blattbuescheln auf durchsichtigem Grund."""
    rng = np.random.default_rng(7 if nadel else 3)
    bild = np.zeros((groesse, groesse, 4), np.float32)
    yy, xx = np.mgrid[0:groesse, 0:groesse].astype(np.float32)
    kachel = groesse // 2
    for ky in range(2):
        for kx in range(2):
            ox, oy = kx * kachel, ky * kachel
            anzahl = 70 if nadel else 34
            for _ in range(anzahl):
                cx = ox + rng.uniform(0.15, 0.85) * kachel
                cy = oy + rng.uniform(0.15, 0.85) * kachel
                if nadel:
                    lang, breit = rng.uniform(0.10, 0.18) * kachel, 0.012 * kachel
                else:
                    lang, breit = rng.uniform(0.07, 0.11) * kachel, rng.uniform(0.045, 0.07) * kachel
                w = rng.uniform(0, math.pi)
                dx, dy = xx - cx, yy - cy
                a = (dx * math.cos(w) + dy * math.sin(w)) / lang
                b = (-dx * math.sin(w) + dy * math.cos(w)) / breit
                innen = (a * a + b * b) <= 1.0
                # Herzfoermige Spitze der Linde: unten etwas breiter.
                ton = rng.uniform(0.75, 1.15)
                farbe = np.array(gruen) * ton
                # Blattader und Licht: zur Mitte heller.
                licht = 1.0 - 0.25 * np.clip(np.abs(b), 0, 1)
                for k in range(3):
                    bild[..., k] = np.where(innen, farbe[k] * licht, bild[..., k])
                bild[..., 3] = np.where(innen, 1.0, bild[..., 3])
    img = bpy.data.images.new(name, groesse, groesse, alpha=True)
    img.pixels.foreach_set(bild.ravel())
    img.filepath_raw = os.path.join(ZIEL, name + ".png")
    img.file_format = "PNG"
    img.save()
    return img


def material_laub(name, bild):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bild
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = 0.8
    try:
        m.blend_method = "CLIP"
    except Exception:
        pass
    return m


def material_rinde(name, farbe):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*farbe, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.95
    return m


# ------------------------------------------------------------------ Geometrie
def ast(bm, von, nach, r0, r1, seiten=6):
    """Ein Kegelstumpf von 'von' nach 'nach' (Rinde)."""
    achse = (nach - von)
    laenge = achse.length
    z = achse.normalized()
    x = z.orthogonal().normalized()
    y = z.cross(x)
    unten, oben = [], []
    for i in range(seiten):
        w = 2 * math.pi * i / seiten
        d = x * math.cos(w) + y * math.sin(w)
        unten.append(bm.verts.new(von + d * r0))
        oben.append(bm.verts.new(nach + d * r1))
    for i in range(seiten):
        j = (i + 1) % seiten
        bm.faces.new((unten[i], unten[j], oben[j], oben[i]))


def blattkarten(bm, uv_schicht, mitte, radius, anzahl, groesse, rng, flach=0.0, kronenmitte=None):
    """Blattkarten in einer Kugel um 'mitte'. Die Normale jeder Karte zeigt von
    der Kronenmitte weg - so faellt das Licht weich ueber die ganze Krone statt
    jede Karte einzeln hell oder dunkel zu schattieren."""
    kronenmitte = kronenmitte or mitte
    normalen = []
    for _ in range(anzahl):
        # Gleichverteilt in der Kugel, nach aussen gehaeuft (dort sieht man Laub).
        while True:
            p = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))
            if p.length <= 1.0:
                break
        p = p.normalized() * (p.length ** 0.4)
        p = mitte + Vector((p.x * radius, p.y * radius, p.z * radius * (1.0 - flach)))
        # Zufaellig gedreht, aber eher waagerecht als senkrecht.
        q = Matrix.Rotation(rng.uniform(0, 2 * math.pi), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.9, 0.9), 4, "X")
        s = groesse * rng.uniform(0.75, 1.25)
        ecken = [q @ Vector((-s, -s, 0)), q @ Vector((s, -s, 0)), q @ Vector((s, s, 0)), q @ Vector((-s, s, 0))]
        vs = [bm.verts.new(p + e) for e in ecken]
        f = bm.faces.new(vs)
        # Eine der vier Atlaskacheln.
        kx, ky = rng.integers(0, 2), rng.integers(0, 2)
        uvs = [(kx * 0.5, ky * 0.5), (kx * 0.5 + 0.5, ky * 0.5), (kx * 0.5 + 0.5, ky * 0.5 + 0.5), (kx * 0.5, ky * 0.5 + 0.5)]
        for loop, uv in zip(f.loops, uvs):
            loop[uv_schicht].uv = uv
        n = (p - kronenmitte)
        n = n.normalized() if n.length > 1e-4 else Vector((0, 0, 1))
        normalen.extend([n] * 4)
    return normalen


def baue_linde(rinde, laub):
    rng = np.random.default_rng(11)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    stamm_h = 2.4
    ast(bm, Vector((0, 0, -0.2)), Vector((0.05, 0.02, stamm_h)), 0.24, 0.17, 8)
    kronenmitte = Vector((0, 0, 4.4))
    enden = []
    for i in range(7):
        w = 2 * math.pi * i / 7 + rng.uniform(-0.3, 0.3)
        neigung = rng.uniform(0.5, 1.0)
        von = Vector((0.05, 0.02, stamm_h - rng.uniform(0.0, 0.5)))
        nach = von + Vector((math.cos(w) * 1.7 * neigung, math.sin(w) * 1.7 * neigung, rng.uniform(1.4, 2.6)))
        ast(bm, von, nach, 0.10, 0.04, 5)
        enden.append(nach)
    ast(bm, Vector((0.05, 0.02, stamm_h)), Vector((0.1, 0, 5.6)), 0.14, 0.05, 6)
    enden.append(Vector((0.1, 0, 5.6)))
    rinde_flaechen = len(bm.faces)
    normalen = []
    # Dichte Laubbuesche um die Astenden und eine Grundmasse in der Kronenmitte.
    for e in enden:
        normalen += blattkarten(bm, uv, e, 1.35, 70, 0.42, rng, kronenmitte=kronenmitte)
    normalen += blattkarten(bm, uv, kronenmitte, 2.4, 260, 0.45, rng, flach=0.15, kronenmitte=kronenmitte)
    return fertig(bm, "Baum_Linde", rinde, laub, rinde_flaechen, normalen)


def baue_fichte(rinde, nadeln):
    rng = np.random.default_rng(23)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    hoehe = 8.2
    ast(bm, Vector((0, 0, -0.2)), Vector((0, 0, hoehe)), 0.20, 0.03, 8)
    rinde_flaechen = len(bm.faces)
    normalen = []
    # Astquirle von unten nach oben, Radius nimmt nach oben ab (Kegel), die Aeste
    # haengen leicht.
    z = 1.3
    while z < hoehe - 0.3:
        anteil = (z - 1.3) / (hoehe - 1.3)
        r = 2.0 * (1.0 - anteil) + 0.25
        for i in range(9):
            w = 2 * math.pi * i / 9 + rng.uniform(-0.25, 0.25) + z
            richtung = Vector((math.cos(w), math.sin(w), -0.25))
            for k in range(4):
                p = Vector((0, 0, z)) + richtung * (r * (k + 1) / 4.5)
                normalen += blattkarten(bm, uv, p, 0.35 + 0.15 * (1 - anteil), 3, 0.38, rng, flach=0.5,
                                        kronenmitte=Vector((0, 0, z + 0.5)))
        z += 0.55
    return fertig(bm, "Baum_Fichte", rinde, nadeln, rinde_flaechen, normalen)


def baue_ahorn(rinde, laub):
    """Spitzahorn: kurzer Stamm, breite runde Krone, dichter als die Linde."""
    rng = np.random.default_rng(31)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    stamm_h = 2.0
    ast(bm, Vector((0, 0, -0.2)), Vector((0.0, 0.03, stamm_h)), 0.22, 0.16, 8)
    kronenmitte = Vector((0, 0, 4.0))
    enden = []
    for i in range(9):
        w = 2 * math.pi * i / 9 + rng.uniform(-0.25, 0.25)
        von = Vector((0, 0.03, stamm_h - rng.uniform(0.0, 0.3)))
        nach = von + Vector((math.cos(w) * 2.1, math.sin(w) * 2.1, rng.uniform(1.0, 2.2)))
        ast(bm, von, nach, 0.09, 0.035, 5)
        enden.append(nach)
    rinde_flaechen = len(bm.faces)
    normalen = []
    for e in enden:
        normalen += blattkarten(bm, uv, e, 1.25, 60, 0.40, rng, kronenmitte=kronenmitte)
    normalen += blattkarten(bm, uv, kronenmitte, 2.6, 300, 0.44, rng, flach=0.25, kronenmitte=kronenmitte)
    return fertig(bm, "Baum_Ahorn", rinde, laub, rinde_flaechen, normalen)


def baue_birke(rinde, laub):
    """Birke: schlanker weisser Stamm, lichte, ueberhaengende Krone."""
    rng = np.random.default_rng(47)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    ast(bm, Vector((0, 0, -0.2)), Vector((0.1, 0.05, 7.5)), 0.14, 0.04, 8)
    kronenmitte = Vector((0.05, 0.02, 5.2))
    enden = []
    for i in range(10):
        z = 2.6 + i * 0.45
        w = rng.uniform(0, 2 * math.pi)
        von = Vector((0.03 * z / 7.5, 0.02, z))
        nach = von + Vector((math.cos(w) * 1.2, math.sin(w) * 1.2, rng.uniform(-0.2, 0.6)))
        ast(bm, von, nach, 0.04, 0.015, 4)
        enden.append(nach)
    rinde_flaechen = len(bm.faces)
    normalen = []
    for e in enden:
        normalen += blattkarten(bm, uv, e + Vector((0, 0, -0.4)), 0.9, 34, 0.30, rng, flach=-0.3, kronenmitte=kronenmitte)
    normalen += blattkarten(bm, uv, kronenmitte, 1.7, 140, 0.32, rng, flach=-0.2, kronenmitte=kronenmitte)
    return fertig(bm, "Baum_Birke", rinde, laub, rinde_flaechen, normalen)


def baue_strauch(rinde, laub):
    """Strauch (Hartriegel, Liguster): viele Triebe aus dem Boden, dichtes Laub bis unten."""
    rng = np.random.default_rng(59)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    for i in range(7):
        w = 2 * math.pi * i / 7 + rng.uniform(-0.3, 0.3)
        ast(bm, Vector((0, 0, -0.05)), Vector((math.cos(w) * 0.5, math.sin(w) * 0.5, rng.uniform(0.9, 1.3))), 0.025, 0.01, 4)
    rinde_flaechen = len(bm.faces)
    mitte = Vector((0, 0, 0.65))
    normalen = blattkarten(bm, uv, mitte, 0.85, 260, 0.20, rng, flach=0.25, kronenmitte=mitte)
    return fertig(bm, "Strauch", rinde, laub, rinde_flaechen, normalen)


def fertig(bm, name, rinde, laub, rinde_flaechen, normalen):
    for i, f in enumerate(bm.faces):
        f.material_index = 0 if i < rinde_flaechen else 1
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(rinde)
    me.materials.append(laub)
    # Rinde: echte Flaechennormalen; Laub: von der Kronenmitte weg.
    me.update()
    alle = [None] * len(me.vertices)
    for p in me.polygons:
        for vi in p.vertices:
            alle[vi] = p.normal.copy() if p.material_index == 0 else None
    laub_vi = [vi for p in me.polygons if p.material_index == 1 for vi in p.vertices]
    for vi, n in zip(laub_vi, normalen):
        alle[vi] = n
    me.normals_split_custom_set_from_vertices([tuple(n) for n in alle])
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob


def exportiere(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    ziel = os.path.join(ZIEL, ob.name + ".glb")
    bpy.ops.export_scene.gltf(filepath=ziel, export_format="GLB", use_selection=True)
    print("LALABERG_BAUM %s %d Flaechen" % (ziel, len(ob.data.polygons)))


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rinde = material_rinde("Rinde", (0.11, 0.085, 0.065))
    laub = material_laub("Laub", blatt_textur("laub_linde", 512, (0.30, 0.46, 0.13), False))
    nadeln = material_laub("Nadeln", blatt_textur("laub_fichte", 512, (0.15, 0.27, 0.12), True))
    exportiere(baue_linde(rinde, laub))
    exportiere(baue_fichte(rinde, nadeln))
    ahornlaub = material_laub("Ahornlaub", blatt_textur("laub_ahorn", 512, (0.24, 0.40, 0.10), False))
    birkenlaub = material_laub("Birkenlaub", blatt_textur("laub_birke", 512, (0.40, 0.52, 0.16), False))
    strauchlaub = material_laub("Strauchlaub", blatt_textur("laub_strauch", 512, (0.20, 0.33, 0.09), False))
    exportiere(baue_ahorn(rinde, ahornlaub))
    exportiere(baue_birke(material_rinde("Birkenrinde", (0.78, 0.76, 0.72)), birkenlaub))
    exportiere(baue_strauch(rinde, strauchlaub))
