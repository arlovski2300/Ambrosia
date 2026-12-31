"""Builds every model of prologue area 01 and exports each as a .glb into prologue/models.

    blender --background --python prologue/blender/build_area_01.py [-- NAME ...]

Also saves area_01.blend next to this file, with each model in its own collection. Positions below
use Godot's axes: X right, Y up, Z toward the viewer. Materials are only names here: Godot swaps
them for the ones in res://materials (see Scripts/use_shared_materials.gd).
Node names ending in -convcolonly become invisible colliders in Godot.
"""
import math
import os
import random
import sys

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), "models")
# Everything above this height fades out when a building hides the player (CutawayBuilding).
CUT = 1.15
# Clicks and walking only need low colliders. See area_01.tscn.
SOLID = 1.15

COLORS = {
    "asphalt": (.05, .05, .06), "sidewalk": (.2, .19, .18), "curb": (.28, .27, .25),
    "brick_red": (.24, .1, .07), "brick_dark": (.12, .08, .07), "concrete": (.25, .24, .22),
    "void": (0, 0, 0), "metal_dark": (.06, .06, .07), "metal_rust": (.2, .09, .05),
    "metal_light": (.4, .4, .4), "glass_dark": (.02, .03, .04), "window_lit": (.9, .6, .25),
    "window_dim": (.35, .2, .09), "wood_board": (.25, .17, .1), "neon_red": (1, .05, .08),
    "bulb_warm": (1, .8, .5), "bulb_cold": (.8, 1, .95), "car_paint": (.03, .035, .05),
    "chrome": (.6, .6, .6), "rubber": (.02, .02, .02), "enamel": (.6, .6, .55),
    "tile_floor": (.4, .4, .35), "plaster": (.35, .38, .32), "cardboard": (.35, .23, .12),
    "dumpster_paint": (.07, .13, .1), "trash_bag": (.02, .02, .025), "cloth_dark": (.1, .09, .1),
    "cloth_pale": (.45, .42, .36), "door_paint": (.25, .03, .03), "road_paint": (.4, .37, .25),
    "red_glass": (.4, .01, .02), "flame": (1, .4, .1), "skyline": (.02, .022, .03),
    "skyline_light": (1, .75, .4), "beacon": (1, .05, .05), "paper": (.5, .47, .4),
}


class Model:
    """Collects shapes per node and material, then makes one object per node."""

    def __init__(self, name):
        self.name, self.parts, self.pivots, self.solids = name, {}, {}, 0

    def add(self, node, mat, verts, faces):
        v, f = self.parts.setdefault(node, {}).setdefault(mat, ([], []))
        n = len(v)
        v.extend(verts)
        f.extend([tuple(i + n for i in face) for face in faces])

    def box(self, mat, x0, x1, y0, y1, z0, z1, node="Body", turn=None):
        """turn: (axis, degrees) around the middle."""
        c = ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
        verts = [(x, y, z) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)]
        if turn:
            verts = [rotate(v, c, *turn) for v in verts]
        self.add(node, mat, verts, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)])

    def tube(self, mat, a, b, ra, rb=None, sides=10, node="Body", caps=True):
        rb = ra if rb is None else rb
        d = [q - p for p, q in zip(a, b)]
        length = math.sqrt(sum(k * k for k in d)) or 1
        d = [k / length for k in d]
        up = (0, 1, 0) if abs(d[1]) < .9 else (1, 0, 0)
        s = norm(cross(d, up)); t = cross(s, d)
        verts = []
        for p, r in ((a, ra), (b, rb)):
            for i in range(sides):
                w = math.tau * i / sides
                verts.append(tuple(p[k] + r * (math.cos(w) * s[k] + math.sin(w) * t[k]) for k in range(3)))
        faces = [(i, (i + 1) % sides, sides + (i + 1) % sides, sides + i) for i in range(sides)]
        if caps:
            faces += [tuple(range(sides))[::-1], tuple(range(sides, sides * 2))]
        self.add(node, mat, verts, faces)

    def path(self, mat, points, r, sides=6, node="Body"):
        for a, b in zip(points, points[1:]):
            self.tube(mat, a, b, r, sides=sides, node=node)

    def loft(self, mat, rings, node="Body", closed=True, caps=True):
        """Skins a row of rings that all have the same number of points."""
        n = len(rings[0]); verts = [p for ring in rings for p in ring]; faces = []
        for r in range(len(rings) - 1):
            for i in range(n if closed else n - 1):
                j = (i + 1) % n
                faces.append((r * n + i, r * n + j, (r + 1) * n + j, (r + 1) * n + i))
        if caps:
            faces += [tuple(range(n))[::-1], tuple(range((len(rings) - 1) * n, len(rings) * n))]
        self.add(node, mat, verts, faces)

    def quad(self, mat, a, b, c, d, node="Body"):
        self.add(node, mat, [a, b, c, d], [(0, 1, 2, 3)])

    def blob(self, mat, c, r, squash=(1, 1, 1), rough=.12, seed=0, node="Body"):
        rnd = random.Random(seed); rings = []
        for i in range(1, 6):
            v = math.pi * i / 6
            rings.append([tuple(c[k] + r * squash[k] * q * rnd.uniform(1 - rough, 1 + rough) for k, q in enumerate(
                (math.sin(v) * math.cos(w), -math.cos(v), math.sin(v) * math.sin(w))))
                for w in [math.tau * j / 9 for j in range(9)]])
        self.loft(mat, rings, node)

    def solid(self, x0, x1, z0, z1, top=SOLID):
        self.solids += 1
        self.box("void", x0, x1, 0, top, z0, z1, "Solid%d-convcolonly" % self.solids)

    def build(self):
        old = bpy.data.collections.get(self.name)
        if old:
            for obj in list(old.objects):
                bpy.data.objects.remove(obj)
            bpy.data.collections.remove(old)
        col = bpy.data.collections.new(self.name)
        bpy.context.scene.collection.children.link(col)
        for node, mats in self.parts.items():
            pivot = self.pivots.get(node, (0, 0, 0))
            verts, faces, slots = [], [], []
            mesh = bpy.data.meshes.new(node)
            for slot, (mat, (v, f)) in enumerate(mats.items()):
                n = len(verts)
                verts += [blender(tuple(p[k] - pivot[k] for k in range(3))) for p in v]
                faces += [tuple(i + n for i in face) for face in f]
                slots += [slot] * len(f)
                mesh.materials.append(material(mat))
            mesh.from_pydata(verts, [], faces)
            mesh.polygons.foreach_set("material_index", slots)
            import bmesh
            bm = bmesh.new(); bm.from_mesh(mesh)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            bm.to_mesh(mesh); bm.free()
            obj = bpy.data.objects.new(node, mesh)
            obj.location = blender(pivot)
            col.objects.link(obj)
        return col


def blender(p):
    return (p[0], -p[2], p[1])


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def norm(a):
    n = math.sqrt(sum(k * k for k in a)) or 1
    return tuple(k / n for k in a)


def rotate(p, c, axis, degrees):
    a = math.radians(degrees); s, co = math.sin(a), math.cos(a)
    x, y, z = (p[k] - c[k] for k in range(3))
    if axis == "y":
        x, z = x * co + z * s, z * co - x * s
    elif axis == "x":
        y, z = y * co - z * s, z * co + y * s
    else:
        x, y = x * co - y * s, y * co + x * s
    return (x + c[0], y + c[1], z + c[2])


def free_names():
    """Node names repeat between models, and Blender would number them. Finished ones get a prefix."""
    for col in bpy.data.collections:
        for obj in col.objects:
            if not obj.name.startswith(col.name + ":"):
                obj.name = col.name + ":" + obj.name


def material(name):
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        shader = mat.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = (*COLORS[name], 1)
        mat.diffuse_color = (*COLORS[name], 1)
    return mat


# --- Buildings ---


class Block:
    """One box of a building. Its walls are cut into an Upper and a Lower node at CUT."""

    def __init__(self, model, x0, x1, z0, z1, brick, seed):
        self.m, self.x0, self.x1, self.z0, self.z1 = model, x0, x1, z0, z1
        self.brick, self.rnd = brick, random.Random(seed)

    def split(self, mat, x0, x1, y0, y1, z0, z1):
        if y0 < CUT:
            self.m.box(mat, x0, x1, y0, min(y1, CUT), z0, z1, "Lower")
        if y1 > CUT:
            self.m.box(mat, x0, x1, max(y0, CUT), y1, z0, z1, "Upper")

    def on(self, side, mat, u0, u1, y0, y1, d0, d1):
        """A box on a wall: u along it, d outward from its face."""
        if side == "+x":
            self.split(mat, self.x1 + d0, self.x1 + d1, y0, y1, u0, u1)
        elif side == "-x":
            self.split(mat, self.x0 - d1, self.x0 - d0, y0, y1, u0, u1)
        elif side == "+z":
            self.split(mat, u0, u1, y0, y1, self.z1 + d0, self.z1 + d1)
        else:
            self.split(mat, u0, u1, y0, y1, self.z0 - d1, self.z0 - d0)

    def core(self, height):
        i = .3
        self.split("void", self.x0 + i, self.x1 - i, 0, height - .1, self.z0 + i, self.z1 - i)
        self.m.box("concrete", self.x0, self.x1, height - .1, height, self.z0, self.z1, "Upper")

    def wall(self, side, y0, y1, openings, thickness=.32, mat=None):
        """Bricks around a row of openings: (u0, u1, y0, y1), sorted along the wall."""
        lo, hi = (self.z0, self.z1) if side[1] == "x" else (self.x0, self.x1)
        mat = mat or self.brick; at = lo
        for u0, u1, a, b in openings:
            self.on(side, mat, at, u0, y0, y1, -thickness, 0)
            if a > y0:
                self.on(side, mat, u0, u1, y0, a, -thickness, 0)
            if b < y1:
                self.on(side, mat, u0, u1, b, y1, -thickness, 0)
            at = u1
        self.on(side, mat, at, hi, y0, y1, -thickness, 0)

    def window(self, side, u0, u1, y0, y1, kind):
        on, r, w, h = self.on, self.rnd, u1 - u0, y1 - y0
        on(side, "concrete", u0 - .1, u1 + .1, y0 - .12, y0, -.1, .1)
        on(side, "concrete", u0 - .12, u1 + .12, y1, y1 + .16, -.05, .05)
        pane = {"lit": "window_lit", "dim": "window_dim"}.get(kind, "glass_dark")
        on(side, pane, u0, u1, y0, y1, -.22, -.2)
        for a, b, c, d in ((u0, u0 + .06, y0, y1), (u1 - .06, u1, y0, y1), (u0, u1, y0, y0 + .06),
                           (u0, u1, y1 - .06, y1), (u0, u1, y0 + h * .48, y0 + h * .48 + .06)):
            on(side, "wood_board", a, b, c, d, -.2, -.13)
        if kind == "boarded":
            y = y0 + .02
            while y < y1 - .18:
                skew = r.uniform(-.05, .05)
                on(side, "wood_board", u0 - .07 + skew, u1 + .07 + skew, y, y + .2, -.04, .02 + r.uniform(0, .03))
                y += r.choice((.24, .26, .47))
        elif kind == "curtain":
            on(side, "cloth_pale", u0 + .06, u0 + w * r.uniform(.4, .8), y0 + .06, y1 - .06, -.2, -.17)
        elif kind == "unit":  # an air conditioner hanging out of the window
            on(side, "metal_light", u0 + .15, u1 - .15, y0, y0 + .42, -.2, .35)

    def floors(self, side, first, height, count, bay, kinds, skip=()):
        lo, hi = (self.z0, self.z1) if side[1] == "x" else (self.x0, self.x1)
        bays = max(1, int((hi - lo - 1) / bay)); start = (lo + hi - bays * bay) / 2
        for floor in range(count):
            y = first + floor * height
            spots = [(start + (i + .5) * bay - .5, start + (i + .5) * bay + .5, y + .85, y + 2.35) for i in range(bays)]
            spots = [s for i, s in enumerate(spots) if (floor, i) not in skip]
            self.wall(side, y, y + height, spots)
            for s in spots:
                self.window(side, *s, self.rnd.choice(kinds))

    def cornice(self, sides, y):
        for side in sides:
            lo, hi = (self.z0, self.z1) if side[1] == "x" else (self.x0, self.x1)
            self.on(side, self.brick, lo, hi, y, y + .7, -.32, 0)
            self.on(side, "concrete", lo - .08, hi + .08, y + .7, y + .86, -.4, .14)
            self.on(side, "concrete", lo - .05, hi + .05, y - .1, y + .08, 0, .12)
            u = lo + .5
            while u < hi:
                self.on(side, "concrete", u, u + .18, y + .4, y + .7, 0, .1)
                u += .8


DEAD = ("dark", "dark", "dark", "boarded", "boarded", "curtain")


def set_dressing(name, w, d, floors, faces, seed, first=3.6):
    """A blacked-out building around the origin. `faces` are the sides anybody can see."""
    m = Model(name); b = Block(m, -w / 2, w / 2, -d / 2, d / 2, "brick_dark", seed)
    top = first + floors * 3.1; b.core(top)
    for side in ("+x", "-x", "+z", "-z"):
        lo, hi = (b.z0, b.z1) if side[1] == "x" else (b.x0, b.x1)
        if side not in faces:
            b.on(side, "brick_dark", lo, hi, 0, top, -.32, 0)
            continue
        # Shut-down shops: rolled-down shutters and boarded doors between brick piers.
        spots = []; u = lo + 1.2
        while u + 2.6 < hi - .6:
            width = b.rnd.choice((1.1, 2.6, 2.6)); spots.append((u, u + width, .0 if width < 2 else .45, 2.6)); u += width + 1.3
        b.wall(side, 0, first, spots)
        for u0, u1, y0, y1 in spots:
            if y0 == 0:
                b.on(side, "wood_board", u0, u1, 0, y1, -.2, -.14)
                b.on(side, "wood_board", u0 - .1, u1 + .1, 1.2, 1.4, -.1, -.04)
                b.on(side, "wood_board", u0 - .1, u1 + .1, .5, .7, -.1, -.03)
            else:
                y = y0
                while y < y1:
                    b.on(side, "metal_dark", u0, u1, y, y + .11, -.18, -.13); y += .13
        b.on(side, "concrete", lo, hi, first - .45, first - .15, 0, .1)
        b.floors(side, first, 3.1, floors, 2.3, DEAD)
    b.cornice(faces, top)
    # Things on the roof, for the outline against the sky.
    m.box("brick_dark", -1.5, 1, top, top + 2.2, -1.5, 1.5, "Upper")
    m.solid(b.x0, b.x1, b.z0, b.z1)
    return m


def apartment():
    """Origin: middle of the 12 x 18.5 plot. The street is on +X, the alley on +Z, the lane on -X."""
    m = Model("apartment")
    a = Block(m, -6, 6, 1.75, 9.25, "brick_red", 4)
    b = Block(m, -4, 6, -9.25, 1.75, "brick_red", 5)
    first, high, count = 3.8, 3.1, 4; top = first + high * count
    worn = ("dark", "dark", "boarded", "boarded", "curtain", "dim", "unit", "dark")
    for part in (a, b):
        part.core(top)
    # Street side, with the entrance at z = -1.25.
    a.wall("+x", 0, first, [(3, 4.4, 1.2, 2.7), (6.2, 7.6, 1.2, 2.7)])
    for u in (3, 6.2):
        a.window("+x", u, u + 1.4, 1.2, 2.7, "boarded")
        for k in range(5):
            a.on("+x", "metal_rust", u + .15 + k * .27, u + .19 + k * .27, 1.2, 2.7, .03, .06)
    b.wall("+x", 0, first, [(-7.6, -6.2, 1.2, 2.7), (-2.1, -.4, .3, 2.75)])
    b.window("+x", -7.6, -6.2, 1.2, 2.7, "boarded")
    for k in range(5):
        b.on("+x", "metal_rust", -7.45 + k * .27, -7.41 + k * .27, 1.2, 2.7, .03, .06)
    b.on("+x", "door_paint", -2.1, -1.27, .3, 2.45, -.24, -.16)
    b.on("+x", "door_paint", -1.23, -.4, .3, 2.45, -.24, -.16)
    b.on("+x", "window_dim", -2.1, -.4, 2.5, 2.75, -.24, -.2)
    for u in (-1.9, -1.03):
        b.on("+x", "glass_dark", u, u + .43, 1.5, 2.2, -.17, -.14)
        for k in range(3):
            b.on("+x", "metal_rust", u + .08 + k * .12, u + .1 + k * .12, 1.5, 2.2, -.14, -.12)
    b.on("+x", "metal_light", -1.42, -1.36, 1.15, 1.4, -.16, -.1)
    b.on("+x", "metal_light", -1.14, -1.08, 1.15, 1.4, -.16, -.1)
    b.on("+x", "metal_dark", -1.5, -1, 1.0, 1.07, -.14, -.08)  # a chain through the handles
    b.on("+x", "metal_light", -1.3, -1.2, .88, 1.03, -.1, -.04)  # and its padlock
    for u0, u1 in ((-2.45, -2.1), (-.4, -.05)):
        b.on("+x", "concrete", u0, u1, 0, 2.95, 0, .22)
    b.on("+x", "concrete", -2.6, .1, 2.95, 3.3, 0, .4)
    b.on("+x", "concrete", -2.3, -.2, 0, .3, -.3, .5)
    b.on("+x", "concrete", -2.5, 0, 0, .15, .5, .9)
    b.on("+x", "metal_dark", -1.4, -1.1, 3.02, 3.12, .4, .72)  # the light above the door
    b.on("+x", "bulb_warm", -1.36, -1.14, 2.9, 3.02, .46, .68)
    # The talk box, further up the street.
    b.on("+x", "metal_light", -3.15, -2.8, 1.25, 1.85, 0, .09)
    b.on("+x", "metal_dark", -3.1, -2.85, 1.6, 1.8, .09, .1)
    for k in range(6):
        b.on("+x", "enamel", -3.09 + (k % 2) * .13, -2.99 + (k % 2) * .13, 1.3 + k // 2 * .09, 1.36 + k // 2 * .09, .09, .11)
    b.on("+x", "beacon", -2.99, -2.95, 1.86, 1.9, .02, .08)
    for part in (a, b):
        part.floors("+x", first, high, count, 2.35, worn)
        part.on("+x", "concrete", part.z0, part.z1, first - .3, first - .05, 0, .12)
    # Alley, lane and the inner corner behind.
    a.wall("+z", 0, first, [(-3.8, -2.8, 1.6, 2.6)]); a.window("+z", -3.8, -2.8, 1.6, 2.6, "boarded")
    a.floors("+z", first, high, count, 2.6, worn)
    a.wall("-x", 0, first, []); a.floors("-x", first, high, count, 2.6, worn)
    a.on("-z", "brick_red", -6, -4, 0, top, -.32, 0)
    b.wall("-x", 0, first, [(-4.6, -3.4, 0, 2.3)]); b.floors("-x", first, high, count, 2.6, worn)
    b.on("-x", "metal_dark", -4.6, -3.4, 0, 2.3, -.2, -.12)  # the panel or door marked "?" on the map
    b.on("-x", "metal_rust", -4.7, -3.3, 2.3, 2.42, -.1, .06)
    b.on("-z", "brick_red", -4, 6, 0, top, -.32, 0)
    a.on("-x", "metal_dark", 8.6, 8.9, 2.75, 2.9, 0, .3)  # the light at the corner of the lane
    a.on("-x", "bulb_warm", 8.64, 8.86, 2.66, 2.75, .08, .28)
    for part in (a, b):
        part.cornice(("+x", "-x"), top)
    a.cornice(("+z",), top)
    # Fire escape over the alley: landings, railings and slanted ladders.
    z = 9.25
    for floor in range(count):
        y = first + floor * high + .5; side = 1 if floor % 2 else -1
        for k in range(9):
            m.box("metal_rust", 0, 3.6, y, y + .04, z + .05 + k * .12, z + .11 + k * .12, "Upper")
        for h in (.45, .9):
            m.tube("metal_rust", (0, y + h, z + 1.1), (3.6, y + h, z + 1.1), .02, sides=5, node="Upper")
        for k in range(10):
            m.tube("metal_rust", (k * .4, y, z + 1.1), (k * .4, y + .9, z + 1.1), .014, sides=4, node="Upper")
        for x in (0, 3.6):
            m.tube("metal_rust", (x, y, z), (x, y - .8, z + .02), .025, sides=5, node="Upper")
            m.tube("metal_rust", (x, y - .8, z), (x, y, z + 1.05), .02, sides=5, node="Upper")
        if floor < count - 1:
            x0, x1 = (.5, 3) if side > 0 else (3, .5)
            for off in (.35, .85):
                m.tube("metal_rust", (x0, y, z + off), (x1, y + high, z + off), .025, sides=5, node="Upper")
            for k in range(1, 11):
                t = k / 11
                m.box("metal_rust", x0 + (x1 - x0) * t - .1, x0 + (x1 - x0) * t + .1, y + high * t, y + high * t + .025, z + .35, z + .85, "Upper")
    # Pipes, a meter and vents along the alley.
    for x, r in ((-5.4, .07), (-.8, .05), (5.3, .08)):
        for y0, y1, node in ((0, CUT, "Lower"), (CUT, top, "Upper")):
            m.tube("metal_rust", (x, y0, z + .1), (x, y1, z + .1), r, node=node)
    m.box("brick_red", -1, 2, top, top + 2.4, -3, 1, "Upper")
    m.solid(-6, 6, 1.75, 9.25); m.solid(-4, 6, -9.25, 1.75)
    return m


def laundry():
    """Origin: middle of the 11 x 10 plot. The street is on -X. Machines stand along both sides."""
    m = Model("laundry"); b = Block(m, -5.5, 5.5, -5, 5, "brick_dark", 9); top = 3.7
    b.wall("-x", 0, top, [(-4.5, -1.3, .55, 2.75), (-1, 1, 0, 2.6), (1.3, 4.5, .55, 2.75)], .25)
    for u0 in (-4.5, 1.3):
        b.on("-x", "metal_light", u0, u0 + 3.2, .5, .58, -.2, .06)
        for k in range(3):
            b.on("-x", "metal_light", u0 + k * 1.57, u0 + .06 + k * 1.57, .55, 2.75, -.14, -.06)
        b.on("-x", "metal_light", u0, u0 + 3.2, 2.68, 2.75, -.14, -.06)
    for s in (-1, 1):  # both doors stand open
        m.box("metal_light", -6.45, -5.55, .06, .14, s * 1.02 - .03, s * 1.02 + .03, "Lower")
        m.box("metal_light", -6.45, -6.38, .06, CUT, s * 1.02 - .03, s * 1.02 + .03, "Lower")
        m.box("metal_light", -6.45, -6.38, CUT, 2.5, s * 1.02 - .03, s * 1.02 + .03, "Upper")
        m.box("metal_light", -6.45, -5.55, 2.42, 2.5, s * 1.02 - .03, s * 1.02 + .03, "Upper")
    for side in ("+x", "+z", "-z"):
        lo, hi = (-5, 5) if side == "+x" else (-5.5, 5.5)
        b.on(side, "brick_dark", lo, hi, 0, top, -.13, 0)
        b.on(side, "plaster", lo + .1, hi - .1, 0, top, -.25, -.13)
        b.on(side, "door_paint", lo + .2, hi - .2, 1.0, 1.12, -.27, -.25)
        b.on(side, "void", lo, hi, CUT - .01, CUT, -.25, 0)
    b.on("-x", "void", -5, -4.5, CUT - .01, CUT, -.25, 0)
    b.on("-x", "void", 4.5, 5, CUT - .01, CUT, -.25, 0)
    m.box("concrete", -5.5, 5.5, top, top + .15, -5, 5, "Upper")
    b.cornice(("-x",), top)
    m.box("tile_floor", -5.4, 5.4, 0, .02, -4.9, 4.9, "Lower")
    # Tubes on the ceiling, one of them dead.
    for i, x in enumerate((-3.4, 0, 3.4)):
        m.box("metal_light", x - .12, x + .12, top - .12, top, -1.5, 1.5, "Upper")
        m.box("enamel" if i == 2 else "bulb_cold", x - .05, x + .05, top - .18, top - .12, -1.4, 1.4, "Upper")

    def washer(x, z, way, tall=False):
        """way: 1 faces +Z, -1 faces -Z. The front is what people see."""
        w = .37; h = 1.02; node = "Lower"
        m.box("enamel", x - w, x + w, .05, h, z - .36, z + .36, node)
        f = z + way * .36
        m.box("metal_light", x - w + .02, x + w - .02, h - .2, h - .03, min(f, f + way * .02), max(f, f + way * .02), node)
        m.tube("metal_light", (x, .5, f), (x, .5, f + way * .04), .24, sides=16, node=node)
        m.tube("glass_dark", (x, .5, f + way * .03), (x, .5, f + way * .06), .19, sides=16, node=node)
        m.tube("rubber", (x + .2, h - .11, f), (x + .2, h - .11, f + way * .05), .04, sides=8, node=node)
        if tall:
            m.box("enamel", x - w, x + w, CUT, 2.05, z - .36, z + .36, "Upper")
            m.tube("metal_light", (x, 1.55, f), (x, 1.55, f + way * .04), .26, sides=16, node="Upper")
            m.tube("glass_dark", (x, 1.55, f + way * .03), (x, 1.55, f + way * .06), .21, sides=16, node="Upper")

    for i in range(8):
        washer(-3.4 + i * .8, -4.37, 1)
    m.solid(-3.8, 2.6, -4.75, -4.0)
    m.box("enamel", 3.3, 4.2, .05, .95, -4.75, -4.05, "Lower")  # the big sink at the far end
    m.box("void", 3.4, 4.1, .9, .96, -4.65, -4.15, "Lower")
    m.path("chrome", [(3.75, .95, -4.6), (3.75, 1.2, -4.6), (3.75, 1.2, -4.35)], .025, node="Lower")
    m.solid(3.3, 4.2, -4.75, -4.05)
    for i in range(6):
        washer(-3.2 + i * .8, 4.37, -1, True)
    m.solid(-3.6, 1.2, 4.0, 4.75)
    m.box("wood_board", 2.2, 4.6, .42, .48, 4.2, 4.72, "Lower")  # a bench
    for x in (2.4, 4.4):
        m.box("metal_dark", x - .04, x + .04, .05, .42, 4.25, 4.65, "Lower")
    m.solid(2.2, 4.6, 4.2, 4.72, .5)
    for x in (-2.6, .8):  # two folding tables down the middle
        m.box("enamel", x, x + 2.4, .82, .88, -.45, .45, "Lower")
        for lx in (x + .1, x + 2.24):
            for lz in (-.38, .32):
                m.box("metal_light", lx, lx + .06, .05, .82, lz, lz + .06, "Lower")
        m.solid(x, x + 2.4, -.45, .45, .9)
    rnd = random.Random(2)
    for x, z in ((-2.1, .1), (-1.3, -.1), (1.2, .05), (2.6, -.12)):
        for k in range(rnd.randrange(2, 5)):
            m.box(rnd.choice(("cloth_pale", "cloth_dark", "door_paint")), x - .19, x + .19, .88 + k * .05, .925 + k * .05, z - .15, z + .15, "Lower", ("y", rnd.uniform(-12, 12)))
    for x, z in ((2.0, -2.6), (-4.4, 2.6)):  # wire baskets on wheels
        for y in (.35, .55, .8):
            m.path("metal_light", [(x - .35, y, z - .25), (x + .35, y, z - .25), (x + .35, y, z + .25), (x - .35, y, z + .25), (x - .35, y, z - .25)], .012, 4, "Lower")
        for cx in (-.35, 0, .35):
            for cz in (-.25, .25):
                m.tube("metal_light", (x + cx, .12, z + cz), (x + cx, .8, z + cz), .012, sides=4, node="Lower")
        m.blob("cloth_pale", (x, .5, z), .27, (1.1, .8, .8), .15, int(x * 9), "Lower")
        m.solid(x - .36, x + .36, z - .27, z + .27, .8)
    m.box("metal_light", 4.6, 5.2, .05, CUT, 1.4, 2.3, "Lower")  # the soap machine
    m.box("metal_light", 4.6, 5.2, CUT, 1.8, 1.4, 2.3, "Upper")
    m.box("neon_red", 4.58, 4.6, 1.3, 1.6, 1.5, 2.2, "Upper")
    m.solid(4.6, 5.2, 1.4, 2.3)
    # The walls block walking. The front leaves the doorway open.
    m.solid(-5.5, 5.5, -5, -4.75); m.solid(-5.5, 5.5, 4.75, 5); m.solid(5.25, 5.5, -5, 5)
    m.solid(-5.5, -5.25, -5, -1); m.solid(-5.5, -5.25, 1, 5)
    return m


def street():
    """In level coordinates. The road is at height 0, sidewalks a little above it."""
    m = Model("street"); h = .02
    m.box("asphalt", -3.5, 3.5, -.2, 0, -60, 45)
    m.box("asphalt", 3.5, 45, -.2, 0, -29.5, -22.5)
    m.box("asphalt", -24, -6, -.2, 0, -17, 5.5)  # alley and lane
    m.box("sidewalk", -5.98, -3.65, -.2, h, 5.5, 45); m.box("sidewalk", -5.98, -3.65, -.2, h, -60, 1.5)
    m.box("sidewalk", -5.98, -3.65, -.2, .008, 1.5, 5.5)  # lowered where the alley comes out
    m.box("sidewalk", 3.65, 6, -.2, h, -20, 45); m.box("sidewalk", 3.65, 45, -.2, h, -22.35, -20)
    m.box("sidewalk", 3.65, 45, -.2, h, -32, -29.65); m.box("sidewalk", 3.65, 6, -.2, h, -60, -32)
    for x0, z0, z1 in ((-3.65, 5.5, 45), (-3.65, -60, 1.5), (3.5, -22.5, 45), (3.5, -60, -29.5)):
        m.box("curb", x0, x0 + .15, -.2, h + .012, z0, z1)
    m.box("curb", 3.5, 45, -.2, h + .012, -22.5, -22.35); m.box("curb", 3.5, 45, -.2, h + .012, -29.65, -29.5)
    m.box("asphalt", 6, 45, -.2, -.01, -20, 45); m.box("asphalt", -45, -24, -.2, -.01, -60, 45)
    rnd = random.Random(6); z = 24.0
    while z > -21:  # what is left of the center line
        for k in range(4):
            if rnd.random() < .6:
                m.box("road_paint", -.06, .06, -.01, .006, z - .5 * k - .42, z - .5 * k)
        z -= 4.5
    for k in range(9):  # crosswalk before the corner
        if k != 5:
            m.box("road_paint", -3.1 + k * .72, -2.75 + k * .72, -.01, .006, -21.6, -19.6 - rnd.uniform(0, .5))
    for x, z in ((.6, 9), (-1.1, -7.5), (1.8, -25)):
        m.tube("metal_dark", (x, -.02, z), (x, .012, z), .38, sides=18)
        m.tube("metal_rust", (x, 0, z), (x, .016, z), .3, sides=18)
    for x, z in ((-3.3, -2.5), (3.3, 1.5), (3.3, -18.5)):
        m.box("void", x - .17, x + .17, -.01, .008, z - .4, z + .4)
        for k in range(6):
            m.box("metal_rust", x - .17, x + .17, 0, .015, z - .38 + k * .14, z - .33 + k * .14)
    for k in range(70):  # wet paper and cardboard
        x, z = rnd.choice(((rnd.uniform(-5.8, -3), rnd.uniform(-30, 24)), (rnd.uniform(3, 5.8), rnd.uniform(-20, 24)), (rnd.uniform(-22, -6.5), rnd.uniform(2, 5))))
        s = rnd.uniform(.06, .17); y = h + .012 if abs(x) > 3.6 and x > -6 else .008
        m.box(rnd.choice(("paper", "paper", "cardboard", "cloth_dark")), x - s, x + s * .8, y, y + .006, z - s * .7, z + s * .7, turn=("y", rnd.uniform(0, 90)))
    return m


def skyline():
    """Far-off towers, and the elevated tracks that cross the end of the street."""
    m = Model("skyline"); rnd = random.Random(12)

    def tower(x, z, w, d, y0, y1, share):
        m.box("skyline", x - w / 2, x + w / 2, y0, y1, z - d / 2, z + d / 2)
        y = y0 + 3
        while y < y1 - 2:
            for side in range(2):  # the sides that face the street
                k = -.42
                while k < .42:
                    if rnd.random() < share:
                        if side == 0:
                            u = x + k * w; m.quad("skyline_light", (u, y, z + d / 2 + .1), (u + .9, y, z + d / 2 + .1), (u + .9, y + 1.1, z + d / 2 + .1), (u, y + 1.1, z + d / 2 + .1))
                        else:
                            u = z + k * d; m.quad("skyline_light", (x + w / 2 + .1, y, u + .9), (x + w / 2 + .1, y, u), (x + w / 2 + .1, y + 1.1, u), (x + w / 2 + .1, y + 1.1, u + .9))
                    k += 2.4 / (w if side == 0 else d)
            y += 3.4

    for i in range(34):
        a = math.radians(rnd.uniform(-95, 32)); r = rnd.uniform(95, 190)
        w = rnd.uniform(11, 22)
        tower(math.sin(a) * r, -math.cos(a) * r - 10, w, w * rnd.uniform(.7, 1.3), 0, rnd.uniform(22, 62) * (r / 130), rnd.uniform(.04, .16))
    for w, y0, y1 in ((24, 0, 62), (18, 62, 84), (12, 84, 104)):  # the tall stepped one
        tower(-6, -175, w, w, y0, y1, .13)
    for x in (-9, -3):
        m.tube("skyline", (x, 104, -175), (x, 124, -175), .5, .15, 6); m.blob("beacon", (x, 124, -175), .9)
    for x in range(-40, 50, 9):  # the tracks
        for z in (-45, -40):
            m.box("metal_dark", x - .2, x + .2, 0, 6, z - .2, z + .2)
        m.box("metal_dark", x - .25, x + .25, 5.4, 6, -45.5, -39.5)
    for z in (-45.2, -43.6, -41.4, -39.8):
        m.box("metal_dark", -60, 60, 6, 6.6, z - .15, z + .15)
    for k in range(160):
        m.box("wood_board", -60 + k * .75, -59.7 + k * .75, 6.6, 6.75, -45.6, -39.4)
    m.box("metal_dark", -60, 60, 7.5, 7.58, -39.45, -39.38)
    for k in range(60):
        m.box("metal_dark", -60 + k * 2, -59.94 + k * 2, 6.6, 7.55, -39.45, -39.38)
    return m


# --- Props ---


def sedan():
    """A tired full-size sedan. Its nose points along -X and the side people search is +Z."""
    m = Model("sedan")

    def ring(x, half, low, belt, top, inner=None):
        """Half a cross-section, mirrored: sill, side, shoulder, then across the top."""
        inner = top if inner is None else inner
        side = [(half * .88, low), (half, low + .16), (half, belt), (half * .955, top), (half * .84, top + .008), (half * .82, inner)]
        return [(x, y, z) for z, y in side] + [(x, y, -z) for z, y in reversed(side)]

    m.loft("car_paint", [
        ring(-2.6, .8, .36, .6, .7), ring(-2.52, .88, .3, .64, .76), ring(-2.1, .93, .26, .72, .84), ring(-1.2, .95, .25, .78, .92),
        ring(-.85, .95, .25, .8, .95), ring(1.0, .95, .25, .82, .96), ring(1.35, .95, .25, .82, .96),
        ring(1.36, .95, .25, .82, .96, .5), ring(2.42, .92, .28, .8, .93, .5), ring(2.43, .92, .28, .8, .93), ring(2.58, .86, .34, .72, .86)])
    m.box("void", 1.38, 2.41, .5, .52, -.74, .74)
    m.blob("rubber", (1.75, .62, -.35), .3, (1, .35, 1), 0, 1)  # a spare wheel in the trunk
    # The cabin: dark glass with painted pillars and roof.
    base = [(-.95, .93), (1.28, .95)]; roof = [(-.22, 1.4), (.78, 1.4)]
    for grow, mat, y in ((0, "glass_dark", 1.4),):
        m.loft(mat, [[(base[0][0], base[0][1], -.8), (base[1][0], base[1][1], -.8), (base[1][0], base[1][1], .8), (base[0][0], base[0][1], .8)],
                     [(roof[0][0], y, -.62), (roof[1][0], y, -.62), (roof[1][0], y, .62), (roof[0][0], y, .62)]])
    m.loft("car_paint", [[(-.27, 1.385, -.65), (.84, 1.385, -.65), (.84, 1.385, .65), (-.27, 1.385, .65)],
                         [(-.16, 1.45, -.56), (.72, 1.45, -.56), (.72, 1.45, .56), (-.16, 1.45, .56)]])
    for s in (-1, 1):
        for a, b in (((-.95, .93), (-.24, 1.4)), ((.28, .95), (.28, 1.4)), ((1.28, .95), (.8, 1.4))):
            m.tube("car_paint", (a[0], a[1], s * .81), (b[0], b[1], s * .63), .038 if a[0] != 1.28 else .07, sides=6)
        for x in (-.86, .27, 1.05):  # door seams
            m.box("void", x - .008, x + .008, .36, .9, s * .945, s * .956)
        for x in (.05, .86):
            m.box("chrome", x, x + .17, .74, .775, s * .95, s * .975)
        m.box("chrome", -2.2, 2.45, .5, .535, s * .94, s * .962)
        m.box("car_paint", -.82, -.64, .98, 1.1, s * .9 - .09, s * .9 + .11)
        for x in (-1.65, 1.62):
            m.tube("void", (x, .36, s * .7), (x, .36, s * .957), .4, sides=20)
            m.tube("rubber", (x, .33, s * .72), (x, .33, s * .965), .33, sides=20)
            m.tube("chrome", (x, .33, s * .9), (x, .33, s * .975), .19, .15, sides=14)
        m.box("enamel", -2.64, -2.56, .56, .69, min(s * .48, s * .78), max(s * .48, s * .78))
        m.box("red_glass", 2.54, 2.61, .6, .76, min(s * .45, s * .82), max(s * .45, s * .82))
    m.box("metal_dark", -2.63, -2.57, .54, .7, -.44, .44)
    for k in range(7):
        m.box("chrome", -2.65, -2.62, .55, .69, -.4 + k * .13, -.38 + k * .13)
    m.box("chrome", -2.74, -2.5, .36, .5, -.86, .86); m.box("chrome", 2.5, 2.73, .36, .5, -.86, .86)
    m.box("enamel", 2.6, 2.63, .58, .72, -.17, .17)
    m.tube("metal_dark", (.5, 1.45, -.3), (.62, 2.0, -.3), .008, sides=4)  # aerial
    return m


def sedan_trunk():
    """The trunk lid of the sedan, hinged at the back window. Origin on the ground, +Z is behind the car."""
    m = Model("sedan_trunk"); m.pivots["Lid"] = (0, .97, 0)
    m.loft("car_paint", [[(-.77, .945, 0), (.77, .945, 0), (.77, .985, 0), (-.77, .985, 0)],
                         [(-.75, .92, 1.08), (.75, .92, 1.08), (.75, .965, 1.08), (-.75, .965, 1.08)]], "Lid")
    m.loft("car_paint", [[(-.44, .72, 1.12), (.44, .72, 1.12), (.44, .72, 1.18), (-.44, .72, 1.18)],
                         [(-.75, .96, 1.04), (.75, .96, 1.04), (.74, .95, 1.12), (-.74, .95, 1.12)]], "Lid")
    m.box("chrome", -.1, .1, .8, .83, 1.17, 1.2, "Lid")
    return m


def dumpster():
    """Origin on the ground in the middle. Its front is +Z."""
    m = Model("dumpster"); w, d = 1.05, .62
    for s in (-1, 1):  # open box: four walls and a floor
        m.box("dumpster_paint", s * w - .03, s * w + .03, .16, 1.22, -d, d)
        for z in (-.35, 0, .35):
            m.box("dumpster_paint", min(s * w, s * (w + .07)), max(s * w, s * (w + .07)), .25, 1.15, z - .04, z + .04)
        m.box("metal_dark", s * w - .1, s * w + .1, .62, .78, -d + .1, d - .1)
        for z in (-.45, .45):
            m.tube("rubber", (s * (w - .15) - .03, .08, z), (s * (w - .15) + .03, .08, z), .08)
    m.box("dumpster_paint", -w, w, .16, 1.05, d - .03, d + .03); m.box("dumpster_paint", -w, w, .16, 1.32, -d - .03, -d + .03)
    m.box("metal_rust", -w, w, .16, .22, -d, d); m.box("metal_rust", -w - .04, w + .04, 1.02, 1.09, d - .02, d + .06)
    for x in (-.7, -.23, .23, .7):
        m.box("dumpster_paint", x - .04, x + .04, .2, 1.03, d + .03, d + .09)
    rnd = random.Random(3)
    for k in range(6):
        m.blob("trash_bag", (rnd.uniform(-.7, .7), rnd.uniform(.5, .72), rnd.uniform(-.25, .25)), .32, (1, .8, .9), .15, k)
    m.box("cardboard", .1, .7, .75, .98, -.3, .2, turn=("z", 14))
    m.pivots["Lid"] = (0, 1.32, -d)
    drop = math.degrees(math.atan2(.24, 2 * d))
    for x0, x1 in ((-w, -.02), (.02, w)):
        m.box("rubber", x0, x1, 1.32 - .13, 1.36 - .13, -d, d + .05, "Lid", ("x", drop))
    return m


def streetlamp():
    """Origin at the foot of the pole. The arm reaches along +Z."""
    m = Model("streetlamp")
    m.tube("metal_dark", (0, 0, 0), (0, .5, 0), .17, .12, 10); m.tube("metal_dark", (0, .5, 0), (0, 5.4, 0), .08, .055, 8)
    m.path("metal_dark", [(0, 5.3, 0), (0, 5.7, .2), (0, 5.85, .7), (0, 5.8, 1.3)], .04)
    m.loft("metal_dark", [[(-.16, 5.76, 1.15), (.16, 5.76, 1.15), (.16, 5.76, 1.75), (-.16, 5.76, 1.75)],
                          [(-.06, 5.9, 1.25), (.06, 5.9, 1.25), (.06, 5.9, 1.6), (-.06, 5.9, 1.6)]])
    m.box("bulb_warm", -.12, .12, 5.7, 5.76, 1.22, 1.68)
    m.box("paper", -.1, .1, 1.35, 1.65, .09, .1); m.box("paper", -.095, .02, 1.7, 1.95, .085, .095)
    return m


def fence():
    """Four meters of chain link with coils of razor wire, along X."""
    m = Model("fence"); h = 2.2
    for x in (-2, 0, 2):
        m.tube("metal_dark", (x, 0, 0), (x, h, 0), .035, sides=7); m.tube("metal_dark", (x, h, 0), (x, h + .4, .25), .02, sides=5)
    for y in (.08, h):
        m.tube("metal_dark", (-2, y, 0), (2, y, 0), .022, sides=6)
    x = -4.2
    while x < 2:  # slanted wires both ways
        for s in (1, -1):
            a, b = (x, .08), (x + h - .08, h)
            if a[0] < -2: a = (-2, .08 + (-2 - x))
            if b[0] > 2: b = (2, .08 + (2 - x))
            if b[1] > a[1]:
                m.tube("metal_dark", (s * a[0], a[1], 0), (s * b[0], b[1], 0), .006, sides=3, caps=False)
        x += .14
    coil = [(-2 + 4 * k / 170, h + .24 + .23 * math.cos(k * math.tau / 13), .1 + .23 * math.sin(k * math.tau / 13)) for k in range(171)]
    m.path("metal_light", coil, .009, 3)
    for k in range(0, 170, 4):
        x, y, z = coil[k]; m.box("metal_light", x - .035, x + .035, y - .004, y + .004, z - .012, z + .012, turn=("z", k * 37))
    return m


def camp():
    """The homeless man's corner: boxes to sleep in, bags and a camping stove. He sits at the origin, facing +Z."""
    m = Model("camp"); rnd = random.Random(8)

    def carton(x, z, w, h, d, turn, y=0, flaps=True):
        c = (x, y, z)
        def put(x0, x1, y0, y1, z0, z1, mat="cardboard"):
            verts = [rotate((x + a, y + b, z + e), c, "y", turn) for a in (x0, x1) for b in (y0, y1) for e in (z0, z1)]
            m.add("Body", mat, verts, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)])
        put(-w / 2, w / 2, 0, h, -d / 2, d / 2)
        put(-.03, .03, h, h + .004, -d / 2, d / 2, "paper")
        if flaps:
            put(w / 2, w / 2 + .2, h - .1, h - .085, -d / 2 + .02, d / 2 - .02)

    carton(0, -.02, .55, .34, .42, 5, flaps=False)  # his seat
    carton(1.15, -.25, .7, .55, .6, 12); carton(1.2, -.2, .5, .4, .45, -9, .55); carton(-1.1, -.35, .65, .7, .6, -14)
    carton(2.0, -.35, .6, .75, .6, 4); carton(-1.15, .5, .45, .35, .4, 30); carton(2.05, -.3, .45, .35, .4, 24, .75)
    # A lean-to of flattened cardboard behind him, with a mattress of it below.
    m.box("cardboard", -.7, .8, 0, .05, -1.3, -.4, turn=("y", 3)); m.box("cloth_dark", -.6, .7, .05, .13, -1.2, -.5, turn=("y", -4))
    m.box("cardboard", -.95, 1, .75, .78, -1.35, -.35, turn=("x", 24)); m.box("cardboard", -.95, -.92, 0, .8, -1.3, -.45)
    for k, (x, z) in enumerate(((-1.75, -.4), (-1.6, .25), (2.7, -.3))):
        m.blob("trash_bag", (x, .24, z), .3, (1, .85, 1), .16, k)
    # The stove: a two-ring camping one on a milk crate, with a pot.
    z = .95
    for y in (0, .1, .2, .28):
        for s in (-1, 1):
            m.box("door_paint", -.2, .2, y, y + .03, z + s * .16 - .01, z + s * .16 + .01); m.box("door_paint", s * .2 - .01, s * .2 + .01, y, y + .03, z - .16, z + .16)
    for sx in (-.2, .2):
        for sz in (-.16, .16):
            m.box("door_paint", sx - .015, sx + .015, 0, .31, z + sz - .015, z + sz + .015)
    m.box("dumpster_paint", -.27, .27, .31, .39, z - .17, z + .17); m.box("dumpster_paint", -.27, .27, .39, .62, z + .16, z + .175)
    for x in (-.13, .13):
        m.tube("metal_dark", (x, .39, z), (x, .41, z), .075, sides=10)
    for k in range(8):
        a = math.tau * k / 8; m.tube("flame", (-.13 + .05 * math.cos(a), .41, z + .05 * math.sin(a)), (-.13 + .055 * math.cos(a), .455, z + .055 * math.sin(a)), .014, .002, 5)
        m.tube("flame", (.13 + .04 * math.cos(a), .41, z + .04 * math.sin(a)), (.13 + .03 * math.cos(a), .48, z + .03 * math.sin(a)), .016, .002, 5)
    m.tube("metal_light", (-.13, .46, z), (-.13, .58, z), .09, .1, 12); m.tube("metal_dark", (-.13, .55, z), (-.36, .57, z + .06), .012, sides=5)
    m.tube("metal_rust", (.45, 0, z), (.45, .3, z), .08, sides=10)
    for k in range(6):
        x, zz = rnd.uniform(-.9, .9), rnd.uniform(.3, 1.4)
        m.tube("glass_dark" if k % 2 else "metal_light", (x, .03, zz), (x + .11, .03, zz + .1), .03, sides=7)
    m.solid(.75, 3.0, -.65, .15, .9); m.solid(-2.05, -.75, -.75, .75, .8); m.solid(-1, 1, -1.35, .2, .6); m.solid(-.35, .55, .75, 1.15, .5)
    return m


def clutter():
    """Small things for the street in level coordinates: a hydrant, a mailbox, bins and bags."""
    m = Model("clutter")
    x, z = -4.0, -4.6
    m.tube("door_paint", (x, .05, z), (x, .62, z), .11, .1); m.blob("door_paint", (x, .64, z), .12, rough=0)
    m.tube("door_paint", (x - .2, .45, z), (x + .2, .45, z), .05); m.tube("door_paint", (x, .45, z), (x + .19, .45, z), .07); m.solid(x - .2, x + .2, z - .2, z + .2, .7)
    x, z = 4.1, -1.5
    m.box("metal_dark", x - .25, x + .25, .25, 1.05, z - .28, z + .28); m.tube("metal_dark", (x - .25, 1.05, z), (x + .25, 1.05, z), .28, sides=16)
    for dx in (-.2, .2):
        for dz in (-.22, .22):
            m.box("metal_dark", x + dx - .03, x + dx + .03, .05, .25, z + dz - .03, z + dz + .03)
    m.solid(x - .27, x + .27, z - .3, z + .3)
    for x, z, fallen in ((-6.9, 5.0, False), (-7.6, 5.05, False), (5.5, 14.6, False)):
        m.tube("metal_light", (x, .02, z), (x, .8, z), .23, .27, 14); m.tube("metal_light", (x, .8, z), (x, .9, z), .29, .1, 14); m.solid(x - .25, x + .25, z - .25, z + .25, .9)
    for k, (x, z) in enumerate(((-8.3, 5.05), (-8.8, 5.1), (-5.6, 2.2 + 3.7), (5.5, 3.3), (5.6, 2.8), (-10.4, 1.9), (-15.2, 1.95), (-5.6, -14))):
        m.blob("trash_bag", (x, .24, z), .3, (1, .85, 1), .16, k + 20)
    # Construction barriers close the street at the bottom.
    for x in (-2.4, 0, 2.4):
        for y in (.45, .85):
            m.box("enamel", x - 1, x + 1, y, y + .22, 24.4, 24.45)
            for k in range(4):
                m.box("door_paint", x - .95 + k * .5, x - .7 + k * .5, y, y + .22, 24.38, 24.47)
        for s in (-.8, .8):
            m.box("metal_light", x + s - .03, x + s + .03, 0, 1.15, 24.42, 24.48)
        m.tube("beacon", (x - .8, 1.15, 24.45), (x - .8, 1.32, 24.45), .07)
    m.solid(-3.5, 3.5, 24.3, 24.6)
    return m


def laundry_sign():
    """A lit sign on a pole. Both faces look along Z, so it reads from up and down the street."""
    m = Model("laundry_sign")
    m.tube("metal_dark", (0, 0, 0), (0, 4.9, 0), .07, sides=8)
    m.box("metal_dark", .08, 1.0, 2.35, 5.05, -.13, .13); m.box("void", .13, .95, 2.4, 5.0, -.14, .14)
    for y in (2.6, 4.8):
        m.box("metal_dark", 0, .1, y, y + .06, -.04, .04)
    for z in (-.16, .16):  # a tube around the edge
        m.path("neon_red", [(.17, 2.44, z), (.91, 2.44, z), (.91, 4.96, z), (.17, 4.96, z), (.17, 2.44, z)], .014, 6)
    return m


def add_sign_letters(col):
    for z, turn in ((.15, 0), (-.15, math.pi)):
        for i, letter in enumerate("LAUNDRY"):
            curve = bpy.data.curves.new("Letter", "FONT"); curve.body = letter; curve.size = .4; curve.extrude = .02; curve.offset = .006
            curve.align_x = "CENTER"; curve.resolution_u = 3
            obj = bpy.data.objects.new("Letter%d%s" % (i, "b" if turn else "f"), curve)
            col.objects.link(obj); obj.location = blender((.54, 4.58 - i * .345, z)); obj.rotation_euler = (math.pi / 2, 0, turn)
            bpy.context.view_layer.update()
            mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
            mesh.materials.clear(); mesh.materials.append(material("neon_red"))
            solid = bpy.data.objects.new(obj.name + "Mesh", mesh); solid.matrix_world = obj.matrix_world
            bpy.data.objects.remove(obj); col.objects.link(solid)


MODELS = {
    "street": street, "skyline": skyline, "apartment": apartment, "laundry": laundry, "sedan": sedan,
    "sedan_trunk": sedan_trunk, "dumpster": dumpster, "streetlamp": streetlamp, "fence": fence, "camp": camp,
    "clutter": clutter, "laundry_sign": laundry_sign,
    # The blacked-out buildings: below the alley, past the apartment, both beside the laundry, behind the lane.
    "block_a": lambda: set_dressing("block_a", 18, 21.5, 3, ("+x", "-z"), 21),
    "block_b": lambda: set_dressing("block_b", 12, 17, 3, ("+x", "-z"), 22),
    "block_c": lambda: set_dressing("block_c", 12, 14, 2, ("-x", "-z", "+z"), 23),
    "block_d": lambda: set_dressing("block_d", 12, 24, 3, ("-x", "-z", "+z"), 24),
    "block_e": lambda: set_dressing("block_e", 10, 24, 2, ("+x",), 25),
}


def main():
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(MODELS)
    os.makedirs(OUT, exist_ok=True)
    blend = os.path.join(HERE, "area_01.blend")
    if os.path.exists(blend):
        bpy.ops.wm.open_mainfile(filepath=blend)
    else:
        bpy.ops.wm.read_factory_settings(use_empty=True)
    for name in names:
        free_names()
        col = MODELS[name]().build()
        if name == "laundry_sign":
            add_sign_letters(col)
        bpy.ops.object.select_all(action="DESELECT")
        for obj in col.objects:
            obj.select_set(True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), use_selection=True, export_yup=True, export_animations=False)
        print("BUILT", name, sum(len(o.data.polygons) for o in col.objects), "faces")
    free_names()
    bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)


