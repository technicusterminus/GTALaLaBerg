# Baut die Moeblierung des Hauptplatzes in Blender, je Teil ein GLB in
# Tools/Modelle: Sonnenschirm, Bistrotisch, Stuhl, Blumenkuebel, Bank und eine
# gestreifte Markise. Vorbild sind die Fotos vom Hauptplatz: Cafes mit hellen
# Marktschirmen vor den Haeusern, Markisen ueber den Laeden, Kuebel mit Blumen.
#
#   "C:/Program Files/Blender Foundation/Blender 5.1/blender.exe" -b -P Tools/baue_platzmoebel.py
#
# Masse in Metern, Z oben, die Vorderseite (zum Platz) zeigt nach +Y.
import math
import os

import bmesh
import bpy
from mathutils import Vector

ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "Modelle")


def material(name, farbe, rau=0.8, metall=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*farbe, 1.0)
    b.inputs["Roughness"].default_value = rau
    b.inputs["Metallic"].default_value = metall
    return m


def quader(bm, i, mitte, groesse):
    x, y, z = mitte
    sx, sy, sz = (g / 2 for g in groesse)
    ecken = [bm.verts.new((x + dx * sx, y + dy * sy, z + dz * sz))
             for dz in (-1, 1) for dy in (-1, 1) for dx in (-1, 1)]
    for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
        bm.faces.new([ecken[k] for k in f]).material_index = i


def rohr(bm, i, von, nach, r, seiten=8):
    von, nach = Vector(von), Vector(nach)
    z = (nach - von).normalized()
    x = z.orthogonal().normalized()
    y = z.cross(x)
    a = [bm.verts.new(von + (x * math.cos(2 * math.pi * k / seiten) + y * math.sin(2 * math.pi * k / seiten)) * r)
         for k in range(seiten)]
    b = [bm.verts.new(nach + (x * math.cos(2 * math.pi * k / seiten) + y * math.sin(2 * math.pi * k / seiten)) * r)
         for k in range(seiten)]
    for k in range(seiten):
        j = (k + 1) % seiten
        bm.faces.new((a[k], a[j], b[j], b[k])).material_index = i
    bm.faces.new(list(reversed(a))).material_index = i
    bm.faces.new(b).material_index = i


def scheibe(bm, i, mitte, r, dicke, seiten=20):
    rohr(bm, i, (mitte[0], mitte[1], mitte[2] - dicke / 2), (mitte[0], mitte[1], mitte[2] + dicke / 2), r, seiten)


def kugel(bm, i, mitte, r, ringe=5, seiten=8):
    vs = []
    for k in range(ringe + 1):
        phi = math.pi * k / ringe
        vs.append([bm.verts.new((mitte[0] + r * math.sin(phi) * math.cos(2 * math.pi * s / seiten),
                                 mitte[1] + r * math.sin(phi) * math.sin(2 * math.pi * s / seiten),
                                 mitte[2] + r * math.cos(phi))) for s in range(seiten)])
    for a, b in zip(vs, vs[1:]):
        for s in range(seiten):
            j = (s + 1) % seiten
            bm.faces.new((a[s], a[j], b[j], b[s])).material_index = i


def speichere(name, bm, materialien, glatt=()):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in materialien:
        me.materials.append(m)
    for p in me.polygons:
        p.use_smooth = p.material_index in glatt
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    ziel = os.path.join(ZIEL, "Platz_" + name + ".glb")
    bpy.ops.export_scene.gltf(filepath=ziel, export_format="GLB", use_selection=True)
    print("LALABERG_PLATZ %s %d Flaechen" % (ziel, len(me.polygons)))


def sonnenschirm():
    """Quadratischer Marktschirm, 3 x 3 m, leicht pyramidal, mit Volant."""
    stoff = material("Schirmstoff", (0.86, 0.82, 0.72), 0.9)
    holz = material("Schirmholz", (0.42, 0.30, 0.18), 0.7)
    fuss = material("Schirmfuss", (0.25, 0.25, 0.26), 0.6, 0.6)
    bm = bmesh.new()
    rohr(bm, 1, (0, 0, 0.1), (0, 0, 2.75), 0.025, 8)
    quader(bm, 2, (0, 0, 0.05), (0.5, 0.5, 0.1))
    spitze = bm.verts.new((0, 0, 2.75))
    h = 1.5
    ecken = [bm.verts.new((dx * h, dy * h, 2.30)) for dx, dy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for k in range(4):
        bm.faces.new((ecken[k], ecken[(k + 1) % 4], spitze)).material_index = 0
    # Volant ringsum, 25 cm.
    unten = [bm.verts.new((v.co.x, v.co.y, 2.05)) for v in ecken]
    for k in range(4):
        j = (k + 1) % 4
        bm.faces.new((ecken[k], ecken[j], unten[j], unten[k])).material_index = 0
    # Streben unter dem Stoff.
    for v in ecken:
        rohr(bm, 1, (0, 0, 2.0), (v.co.x * 0.95, v.co.y * 0.95, 2.28), 0.012, 4)
    speichere("Sonnenschirm", bm, [stoff, holz, fuss])


def bistrotisch():
    platte = material("Tischplatte", (0.78, 0.76, 0.72), 0.4)
    guss = material("Guss", (0.08, 0.09, 0.09), 0.5, 0.7)
    bm = bmesh.new()
    scheibe(bm, 0, (0, 0, 0.74), 0.35, 0.025, 24)
    rohr(bm, 1, (0, 0, 0.05), (0, 0, 0.73), 0.028, 8)
    for k in range(3):
        w = 2 * math.pi * k / 3
        rohr(bm, 1, (0, 0, 0.12), (math.cos(w) * 0.30, math.sin(w) * 0.30, 0.01), 0.018, 6)
    speichere("Bistrotisch", bm, [platte, guss])


def stuhl():
    """Bistrostuhl: Metallgestell, Sitz und Lehne aus Holzlatten."""
    gestell = material("Guss", (0.08, 0.09, 0.09), 0.5, 0.7)
    holz = material("Stuhlholz", (0.48, 0.32, 0.18), 0.65)
    bm = bmesh.new()
    for dx, dy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        rohr(bm, 0, (dx * 0.19, dy * 0.19, 0.0), (dx * 0.18, dy * 0.18, 0.45), 0.012, 6)
    for k in range(5):
        quader(bm, 1, (0, -0.18 + k * 0.09, 0.46), (0.42, 0.07, 0.02))
    rohr(bm, 0, (-0.18, -0.19, 0.45), (-0.19, -0.23, 0.88), 0.012, 6)
    rohr(bm, 0, (0.18, -0.19, 0.45), (0.19, -0.23, 0.88), 0.012, 6)
    for k in range(3):
        quader(bm, 1, (0, -0.21 - k * 0.005, 0.62 + k * 0.10), (0.40, 0.02, 0.06))
    speichere("Stuhl", bm, [gestell, holz])


def blumenkuebel():
    holz = material("Kuebelholz", (0.30, 0.22, 0.14), 0.85)
    erde = material("Erde", (0.10, 0.07, 0.05), 1.0)
    gruen = material("Pflanzengruen", (0.10, 0.25, 0.06), 0.9)
    rot = material("Bluete_Rot", (0.70, 0.06, 0.06), 0.7)
    weiss = material("Bluete_Weiss", (0.88, 0.86, 0.80), 0.7)
    bm = bmesh.new()
    # Kasten aus Brettern mit Fugen.
    for k in range(4):
        quader(bm, 0, (0, 0, 0.08 + k * 0.14), (0.80, 0.80, 0.12))
    quader(bm, 1, (0, 0, 0.60), (0.74, 0.74, 0.04))
    # Pflanze: Buschballen aus Kugeln, Blueten darin.
    import random
    rnd = random.Random(5)
    for _ in range(9):
        kugel(bm, 2, (rnd.uniform(-0.25, 0.25), rnd.uniform(-0.25, 0.25), rnd.uniform(0.72, 0.95)),
              rnd.uniform(0.14, 0.22), 4, 7)
    for _ in range(26):
        kugel(bm, 3 if rnd.random() < 0.6 else 4,
              (rnd.uniform(-0.33, 0.33), rnd.uniform(-0.33, 0.33), rnd.uniform(0.80, 1.08)), 0.045, 3, 5)
    speichere("Blumenkuebel", bm, [holz, erde, gruen, rot, weiss], glatt=(2, 3, 4))


def bank():
    holz = material("Bankholz", (0.40, 0.26, 0.15), 0.7)
    guss = material("Guss", (0.08, 0.09, 0.09), 0.5, 0.7)
    bm = bmesh.new()
    for x in (-0.80, 0.80):
        quader(bm, 1, (x, 0.0, 0.22), (0.06, 0.50, 0.44))   # Wange
        quader(bm, 1, (x, -0.24, 0.62), (0.05, 0.06, 0.40))  # Lehnenstuetze
    for k in range(4):
        quader(bm, 0, (0, -0.18 + k * 0.12, 0.45), (1.80, 0.09, 0.035))
    for k in range(3):
        quader(bm, 0, (0, -0.26, 0.58 + k * 0.12), (1.80, 0.035, 0.09))
    speichere("Bank", bm, [holz, guss])


def markise():
    """Gestreifte Markise: 3 m breit, 1,3 m tief, nach vorn geneigt, mit Volant.
    Die Streifen sind eigene Flaechen in zwei Materialien."""
    hell = material("Markise_Hell", (0.85, 0.82, 0.74), 0.9)
    dunkel = material("Markise_Dunkel", (0.12, 0.26, 0.18), 0.9)
    arm = material("Guss", (0.08, 0.09, 0.09), 0.5, 0.7)
    bm = bmesh.new()
    breite, tiefe, fall = 3.0, 1.3, 0.45
    streifen = 12
    for k in range(streifen):
        x0 = -breite / 2 + breite * k / streifen
        x1 = x0 + breite / streifen
        i = k % 2
        a = bm.verts.new((x0, 0.0, 0.0)); b = bm.verts.new((x1, 0.0, 0.0))
        c = bm.verts.new((x1, tiefe, -fall)); d = bm.verts.new((x0, tiefe, -fall))
        bm.faces.new((a, b, c, d)).material_index = i
        e = bm.verts.new((x1, tiefe, -fall - 0.25)); f = bm.verts.new((x0, tiefe, -fall - 0.25))
        bm.faces.new((d, c, e, f)).material_index = i
    for x in (-breite / 2 + 0.1, breite / 2 - 0.1):
        rohr(bm, 2, (x, 0.0, -0.05), (x, tiefe, -fall - 0.02), 0.015, 5)
    quader(bm, 2, (0, 0.03, 0.0), (breite, 0.08, 0.10))
    speichere("Markise", bm, [hell, dunkel, arm])


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sonnenschirm()
    bistrotisch()
    stuhl()
    blumenkuebel()
    bank()
    markise()
