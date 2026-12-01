# Baut einen Rettungshubschrauber im Stil der EC 135 in Blender und legt ihn als
# Tools/Modelle/Heli_Rettung.glb ab. Kein Nachbau eines bestimmten Herstellers oder Betreibers:
# gelbe Rettungslackierung ohne Logos.
#
#   "C:/Program Files/Blender Foundation/Blender 5.1/blender.exe" -b -P Tools/baue_hubschrauber.py
#
# Masse in Metern, Z oben, Nase nach +X (Godot: +X), Heck nach -X.
# Objekte: Rumpf (mit Kufen, Leitwerk, Fenestron-Gehaeuse, Lichtern), Rotor (Ursprung am Rotorkopf,
# dreht um Z), Heckrotor (Ursprung in der Fenestron-Mitte, dreht um Y = Godot -Z).
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

ZIEL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "Modelle", "Heli_Rettung.glb")
ROTORKOPF = Vector((0.35, 0.0, 2.95))
FENESTRON = Vector((-5.55, 0.0, 1.92))


def material(name, farbe, rau, metall=0.0, leuchten=None, alpha=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*farbe, 1.0)
    b.inputs["Roughness"].default_value = rau
    b.inputs["Metallic"].default_value = metall
    if leuchten is not None:
        b.inputs["Emission Color"].default_value = (*leuchten, 1.0)
        b.inputs["Emission Strength"].default_value = 3.0
    if alpha < 1.0:
        b.inputs["Alpha"].default_value = alpha
        m.blend_method = "BLEND" if hasattr(m, "blend_method") else m.blend_method
    return m


M = {}


def mats():
    M["gelb"] = material("Lack_Gelb", (0.93, 0.70, 0.04), 0.28)
    M["dunkel"] = material("Lack_Anthrazit", (0.10, 0.11, 0.12), 0.35)
    M["weiss"] = material("Lack_Weiss", (0.88, 0.88, 0.86), 0.3)
    M["glas"] = material("Glas", (0.05, 0.07, 0.09), 0.04, 0.2)
    M["metall"] = material("Metall", (0.55, 0.56, 0.58), 0.35, 0.9)
    M["schwarz"] = material("Gummi_Schwarz", (0.03, 0.03, 0.03), 0.7)
    M["rot"] = material("Licht_Rot", (0.8, 0.05, 0.04), 0.3, 0.0, (1.0, 0.05, 0.03))
    M["gruen"] = material("Licht_Gruen", (0.05, 0.7, 0.1), 0.3, 0.0, (0.05, 1.0, 0.1))
    M["licht"] = material("Licht_Weiss", (0.9, 0.9, 0.85), 0.1, 0.0, (1.0, 0.95, 0.85))


IDX = ["gelb", "dunkel", "weiss", "glas", "metall", "schwarz", "rot", "gruen", "licht"]


def neues_objekt(name, bm, ursprung=Vector((0, 0, 0)), glatt=True):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for k in IDX:
        me.materials.append(M[k])
    for p in me.polygons:
        p.use_smooth = glatt and IDX[p.material_index] in ("gelb", "dunkel", "weiss", "glas", "metall")
    me.transform(Matrix.Translation(-ursprung))
    ob = bpy.data.objects.new(name, me)
    ob.location = ursprung
    bpy.context.collection.objects.link(ob)
    # Kanten ueber 40 Grad hart lassen (Fenster, Leitwerk), Rundungen weich.
    try:
        me.set_sharp_from_angle(angle=math.radians(40))
    except Exception:
        pass
    return ob


def mat(name):
    return IDX.index(name)


def superellipse(w, b, t, n=32, e=2.6):
    """Querschnitt: halbe Breite w, Unterkante b, Oberkante t; (y, z)-Punkte ringsum."""
    m = (b + t) / 2
    h = (t - b) / 2
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n
        c, s = math.cos(a), math.sin(a)
        y = w * math.copysign(abs(c) ** (2 / e), c)
        z = m + h * math.copysign(abs(s) ** (2 / e), s)
        pts.append((y, z))
    return pts


def fenster(x, y, z):
    """Liegt der Punkt (x, z) auf der Seite in einem Fenster? Abgerundete Formen."""
    def rundrecht(cx, cz, hx, hz, e=4.0):
        return (abs(x - cx) / hx) ** e + (abs(z - cz) / hz) ** e < 1.0
    seitlich = abs(y) > 0.42
    if x > 2.55 and z > 1.0 + max(0.0, (3.9 - x)) * 0.05 and not (abs(y) < 0.05 and z > 2.05):
        return True                                             # Frontscheiben bis ins Dach
    if not seitlich:
        return False
    return (rundrecht(1.95, 1.63, 0.48, 0.36, 3.0)             # Cockpit-Seitenfenster
            or rundrecht(0.82, 1.62, 0.52, 0.33, 5.0)          # Schiebetuer
            or rundrecht(-1.33, 1.63, 0.30, 0.28, 3.5))        # Hecktuer


def _glatt(st, schritte=8):
    """Catmull-Rom zwischen den Stationen: weiche Rumpfform."""
    aus = []
    for k in range(len(st) - 1):
        p0 = st[max(k - 1, 0)]
        p1, p2 = st[k], st[k + 1]
        p3 = st[min(k + 2, len(st) - 1)]
        for i in range(schritte):
            t = i / schritte
            aus.append(tuple(0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t * t
                                     + (-a + 3 * b - 3 * c + d) * t ** 3) for a, b, c, d in zip(p0, p1, p2, p3)))
    aus.append(st[-1])
    return aus


def rumpf(bm):
    # Stationen: x, halbe Breite, Unterkante, Oberkante
    st = _glatt([(4.05, 0.05, 0.95, 1.05), (3.85, 0.42, 0.62, 1.55), (3.5, 0.66, 0.42, 1.95), (3.0, 0.75, 0.33, 2.18),
                 (2.3, 0.79, 0.30, 2.30), (1.2, 0.80, 0.30, 2.36), (0.0, 0.79, 0.30, 2.36), (-1.0, 0.76, 0.33, 2.33),
                 (-1.7, 0.64, 0.48, 2.28), (-2.25, 0.40, 1.05, 2.18), (-2.6, 0.27, 1.45, 2.06)])
    n = 48
    ringe = []
    for x, w, b, t in st:
        ringe.append([bm.verts.new((x, y, z)) for y, z in superellipse(w, b, t, n)])
    for k in range(len(ringe) - 1):
        for i in range(n):
            j = (i + 1) % n
            f = bm.faces.new((ringe[k][i], ringe[k][j], ringe[k + 1][j], ringe[k + 1][i]))
            c = (ringe[k][i].co + ringe[k + 1][j].co) / 2
            m = "gelb"
            if c.z < 0.62:
                m = "dunkel"                                    # Bauch
            if fenster(c.x, c.y, c.z):
                m = "glas"
            elif 0.62 <= c.z < 0.78:
                m = "weiss"                                     # Zierstreifen
            f.material_index = mat(m)
    spitze = bm.verts.new((4.12, 0.0, 1.0))
    for i in range(n):
        bm.faces.new((ringe[0][(i + 1) % n], ringe[0][i], spitze)).material_index = mat("dunkel")
    return ringe[-1], st[-1]


def heckausleger(bm, ring_rumpf):
    n = 16
    stationen = [(-2.6, 0.27, 1.75), (-3.4, 0.22, 1.80), (-4.4, 0.19, 1.86), (-5.05, 0.18, 1.90)]
    ringe = []
    for x, r, zm in stationen:
        ringe.append([bm.verts.new((x, r * math.cos(2 * math.pi * i / n), zm + r * math.sin(2 * math.pi * i / n) * 1.05))
                      for i in range(n)])
    for k in range(len(ringe) - 1):
        for i in range(n):
            j = (i + 1) % n
            f = bm.faces.new((ringe[k][i], ringe[k][j], ringe[k + 1][j], ringe[k + 1][i]))
            f.material_index = mat("gelb")
    # Rumpfende schliessen
    mitte = bm.verts.new((-2.62, 0, 1.75))
    for i in range(len(ring_rumpf)):
        bm.faces.new((ring_rumpf[(i + 1) % len(ring_rumpf)], ring_rumpf[i], mitte)).material_index = mat("gelb")


def ring_scheibe(bm, mitte, achse, r_aussen, r_innen, dicke, n, m):
    """Ringfoermiges Gehaeuse (Fenestron): Aussen- und Innenwand, Vorder- und Rueckseite."""
    achse = Vector(achse).normalized()
    u = achse.orthogonal().normalized()
    v = achse.cross(u)
    lagen = []
    for r in (r_aussen, r_innen):
        for s in (-1, 1):
            lagen.append([bm.verts.new(mitte + (u * math.cos(2 * math.pi * i / n) + v * math.sin(2 * math.pi * i / n)) * r + achse * s * dicke / 2)
                          for i in range(n)])
    aa, ab, ia, ib = lagen
    for i in range(n):
        j = (i + 1) % n
        for f in ((aa[i], aa[j], ab[j], ab[i]), (ib[i], ib[j], ia[j], ia[i]), (ab[i], ab[j], ib[j], ib[i]), (ia[i], ia[j], aa[j], aa[i])):
            bm.faces.new(f).material_index = m


def kasten(bm, mitte, groesse, m, kippen=0.0):
    x, y, z = mitte
    sx, sy, sz = (g / 2 for g in groesse)
    e = []
    for dz in (-1, 1):
        for dy in (-1, 1):
            for dx in (-1, 1):
                p = Vector((dx * sx, dy * sy, dz * sz))
                p = Matrix.Rotation(kippen, 3, "Y") @ p
                e.append(bm.verts.new(Vector((x, y, z)) + p))
    for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
        bm.faces.new([e[k] for k in f]).material_index = m


def rohr(bm, punkte, r, m, n=10):
    ringe = []
    for k, p in enumerate(punkte):
        p = Vector(p)
        a = Vector(punkte[min(k + 1, len(punkte) - 1)]) - Vector(punkte[max(k - 1, 0)])
        z = a.normalized()
        x = z.orthogonal().normalized()
        y = z.cross(x)
        ringe.append([bm.verts.new(p + (x * math.cos(2 * math.pi * i / n) + y * math.sin(2 * math.pi * i / n)) * r) for i in range(n)])
    for k in range(len(ringe) - 1):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((ringe[k][i], ringe[k][j], ringe[k + 1][j], ringe[k + 1][i])).material_index = m
    bm.faces.new(list(reversed(ringe[0]))).material_index = m
    bm.faces.new(ringe[-1]).material_index = m


def leitwerk(bm):
    # Fenestron-Gehaeuse mit Seitenleitwerk darueber und Sporn darunter
    ring_scheibe(bm, FENESTRON, (0, 1, 0), 0.62, 0.40, 0.32, 28, mat("gelb"))
    # Seitenleitwerk: gepfeilte Flosse
    flosse = [(-5.25, 2.35), (-5.75, 3.25), (-6.15, 3.3), (-6.05, 2.2)]
    for dy in (0.06, -0.06):
        pass
    vs = [bm.verts.new((x, s * 0.06, z)) for s in (-1, 1) for x, z in flosse]
    for f in ((0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)):
        bm.faces.new([vs[k] for k in f]).material_index = mat("gelb")
    kasten(bm, (-5.95, 0, 1.25), (0.5, 0.08, 0.45), mat("dunkel"))            # Sporn unten
    # Hoehenleitwerk mit Endscheiben
    kasten(bm, (-4.6, 0, 1.95), (0.55, 2.5, 0.07), mat("gelb"))
    for s in (-1, 1):
        kasten(bm, (-4.62, s * 1.25, 2.0), (0.6, 0.05, 0.5), mat("dunkel"))
    # Leitwerkslicht und Blitzer
    kasten(bm, (-6.1, 0, 3.32), (0.1, 0.08, 0.06), mat("rot"))


def triebwerk(bm):
    # Verkleidung auf dem Dach
    st = [(1.0, 0.25, 2.33, 2.5), (0.6, 0.5, 2.33, 2.72), (-0.6, 0.55, 2.33, 2.78), (-1.6, 0.42, 2.3, 2.62), (-2.2, 0.15, 2.2, 2.32)]
    n = 20
    ringe = [[bm.verts.new((x, y, z)) for y, z in superellipse(w, b, t, n, 3.0)] for x, w, b, t in st]
    for k in range(len(ringe) - 1):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((ringe[k][i], ringe[k][j], ringe[k + 1][j], ringe[k + 1][i])).material_index = mat("gelb")
    for r in (ringe[0], ringe[-1]):
        bm.faces.new(r if r is ringe[-1] else list(reversed(r))).material_index = mat("gelb")
    # Zwei Auspuffe, Lufteinlaesse
    for s in (-1, 1):
        rohr(bm, [(-1.2, s * 0.42, 2.55), (-1.55, s * 0.55, 2.62)], 0.09, mat("schwarz"))
        kasten(bm, (0.55, s * 0.5, 2.6), (0.35, 0.04, 0.16), mat("schwarz"))
    # Rotormast
    rohr(bm, [(ROTORKOPF.x, 0, 2.7), (ROTORKOPF.x, 0, ROTORKOPF.z - 0.05)], 0.11, mat("metall"))


def kufen(bm):
    for s in (-1, 1):
        y = s * 1.02
        pfad = [(-1.75, y, 0.06), (1.9, y, 0.06), (2.3, y, 0.16), (2.45, y, 0.34)]
        rohr(bm, pfad, 0.045, mat("metall"), 10)
        for x in (1.35, -0.95):
            rohr(bm, [(x, y, 0.06), (x, y * 0.92, 0.25), (x, y * 0.62, 0.40)], 0.05, mat("metall"), 10)
        # Trittstufe
        kasten(bm, (0.9, s * 0.92, 0.38), (0.5, 0.18, 0.03), mat("schwarz"))


def lichter(bm):
    kasten(bm, (0.0, 0.0, 0.26), (0.18, 0.12, 0.06), mat("rot"))       # Blitzer unten
    kasten(bm, (-1.2, 0.0, 2.34), (0.14, 0.1, 0.06), mat("rot"))       # Blitzer oben
    kasten(bm, (-4.6, 1.27, 2.27), (0.08, 0.04, 0.05), mat("gruen"))   # Positionslicht rechts
    kasten(bm, (-4.6, -1.27, 2.27), (0.08, 0.04, 0.05), mat("rot"))    # Positionslicht links
    # Suchscheinwerfer unter der Nase
    rohr(bm, [(3.0, 0.3, 0.33), (3.0, 0.3, 0.18)], 0.03, mat("metall"), 8)
    kasten(bm, (3.05, 0.3, 0.14), (0.22, 0.2, 0.14), mat("dunkel"))
    kasten(bm, (3.17, 0.3, 0.14), (0.02, 0.16, 0.1), mat("licht"))


def rotor_bauen():
    bm = bmesh.new()
    c = ROTORKOPF
    rohr(bm, [(c.x, 0, c.z - 0.12), (c.x, 0, c.z + 0.12)], 0.2, mat("metall"), 16)   # Kopf
    rohr(bm, [(c.x, 0, c.z + 0.12), (c.x, 0, c.z + 0.2)], 0.12, mat("dunkel"), 16)   # Haube
    for k in range(4):
        w = math.pi / 2 * k
        rich = Vector((math.cos(w), math.sin(w), 0))
        quer = Vector((-math.sin(w), math.cos(w), 0))
        punkte = 12
        reihen = []
        for i in range(punkte + 1):
            t = i / punkte
            r = 0.25 + t * (5.1 - 0.25)
            sehne = 0.30 if t > 0.05 else 0.16
            verwindung = math.radians(8.0 * (1 - t))
            p = c + rich * r + Vector((0, 0, 0.02 - 0.05 * t * t))
            v = quer * math.cos(verwindung) * sehne / 2 + Vector((0, 0, math.sin(verwindung) * sehne / 2))
            dick = Vector((0, 0, 0.025 * (1 - 0.5 * t)))
            reihen.append([bm.verts.new(p + v + dick * 0.3), bm.verts.new(p - v + dick * 0.3),
                           bm.verts.new(p - v - dick * 0.3), bm.verts.new(p + v - dick * 0.7)])
        for i in range(punkte):
            for j in range(4):
                jj = (j + 1) % 4
                f = bm.faces.new((reihen[i][j], reihen[i][jj], reihen[i + 1][jj], reihen[i + 1][j]))
                f.material_index = mat("dunkel") if i < punkte - 1 else mat("gelb")   # gelbe Blattspitzen
        bm.faces.new(reihen[-1]).material_index = mat("gelb")
    return neues_objekt("Rotor", bm, c, glatt=False)


def heckrotor_bauen():
    bm = bmesh.new()
    c = FENESTRON
    rohr(bm, [c + Vector((0, -0.12, 0)), c + Vector((0, 0.12, 0))], 0.09, mat("metall"), 12)
    for k in range(10):
        w = 2 * math.pi * k / 10
        rich = Vector((math.cos(w), 0, math.sin(w)))
        quer = Vector((-math.sin(w), 0, math.cos(w)))
        a = c + rich * 0.09
        b = c + rich * 0.38
        kipp = Vector((0, 0.04, 0))
        vs = [bm.verts.new(a + quer * 0.05 + kipp), bm.verts.new(b + quer * 0.05 + kipp),
              bm.verts.new(b - quer * 0.05 - kipp), bm.verts.new(a - quer * 0.05 - kipp)]
        bm.faces.new(vs).material_index = mat("dunkel")   # beidseitig zeichnet Godot (cull aus)
    # Leitschaufeln (stehen) gehoeren zum Rumpf; hier nur der Rotor.
    return neues_objekt("Heckrotor", bm, c, glatt=False)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats()
    bm = bmesh.new()
    ende, _ = rumpf(bm)
    heckausleger(bm, ende)
    leitwerk(bm)
    triebwerk(bm)
    kufen(bm)
    lichter(bm)
    rumpf_ob = neues_objekt("Rumpf", bm)
    rotor_bauen()
    heckrotor_bauen()
    os.makedirs(os.path.dirname(ZIEL), exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=ZIEL, export_format="GLB", use_selection=True)
    print("LALABERG_HELI", ZIEL, sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH"), "Flaechen")


if __name__ == "__main__":
    main()
