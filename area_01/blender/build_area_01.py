"""Builds the models of area 01, cut away like the apartment office: walls that face the camera stop
at one height with a pale edge on top, walls nearest the camera are only a low edge on the floor.
    blender --background --python build_area_01.py [-- NAME ...]
Positions use Godot's axes. old_shapes.py is the original level's builder; the props come from it.
Materials are only names here: Godot swaps them for the ones in area_01/materials."""
import os
import random
import sys
import bpy
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import old_shapes as old
from old_shapes import Model, Block
OUT = os.path.join(os.path.dirname(HERE), "models")
old.CUT = 100  # Nothing is split in two anymore.
TALL = 3.1  # Where outside walls are cut.
ROOM = 2.7  # Where the laundry is cut, the same as the office.
for name in ("trim", "shutter", "wall_tile", "graffiti"):
    old.COLORS[name] = (.5, .5, .5)

# Blockier than the originals.
smooth_tube = Model.tube
def tube(self, mat, a, b, ra, rb=None, sides=10, node="Body", caps=True):
    smooth_tube(self, mat, a, b, ra, rb, 8 if ra > .15 else min(sides, 5), "Body", caps)
def box(self, *args, **kw):
    args = args[:7] + ("Body",) + args[8:]; kw.pop("node", None); old_box(self, *args, **kw)
old_box = Model.box
Model.tube, Model.box = tube, box
old_blob = Model.blob
def blob(self, mat, c, r, squash=(1, 1, 1), rough=.12, seed=0, node="Body"):
    rnd = random.Random(seed); rings = []
    for i in range(1, 4):
        v = old.math.pi * i / 4
        rings.append([tuple(c[k] + r * squash[k] * q * rnd.uniform(1 - rough, 1 + rough) for k, q in enumerate(
            (old.math.sin(v) * old.math.cos(w), -old.math.cos(v), old.math.sin(v) * old.math.sin(w))))
            for w in [old.math.tau * j / 6 for j in range(6)]])
    self.loft(mat, rings)
Model.blob = blob
Model.solid = lambda *a, **k: None  # Collision is made of boxes in the scene.


def cap(m, x0, x1, z0, z1, y):
    m.box("trim", x0 - .02, x1 + .02, y, y + .05, z0 - .02, z1 + .02)


def facade(name, length, side, seed, y=TALL, plain=False):
    """A shut-down row of shops along Z ("+x") or X ("+z"). The face is at 0 and the wall behind it."""
    m = Model(name); half = length / 2
    b = Block(m, -.3, 0, -half, half, "brick_dark", seed) if side == "+x" else Block(m, -half, half, -.3, 0, "brick_dark", seed)
    spots = []; u = -half + 1.0
    while not plain and u + 2.6 < half - .5:
        width = b.rnd.choice((1.1, 2.6, 2.6)); spots.append((u, u + width, 0 if width < 2 else .45, 2.5)); u += width + 1.2
    b.wall(side, 0, y, spots, .3)
    for i, (u0, u1, y0, y1) in enumerate(spots):
        if y0 == 0:
            b.on(side, "wood_board", u0, u1, 0, y1, -.2, -.14)
            for h in (.5, 1.2, 1.9):
                b.on(side, "wood_board", u0 - .1, u1 + .1, h, h + .2, -.1, -.03 + b.rnd.uniform(0, .04))
        else:
            b.on(side, "shutter", u0, u1, y0, y1, -.18, -.12)
            b.on(side, "concrete", u0 - .1, u1 + .1, y0 - .12, y0, -.12, .1)
            b.on(side, ("door_paint", "dumpster_paint", "wood_board")[i % 3], u0 - .1, u1 + .1, 2.5, 2.82, -.1, .12)
            if b.rnd.random() < .6:
                p = b.rnd.uniform(u0 + .2, u1 - .8)
                b.on(side, "paper", p, p + .4, 1.2, 1.75, -.12, -.11); b.on(side, "paper", p + .45, p + .8, 1.3, 1.75, -.12, -.108)
    b.on(side, "concrete", -half, half, 0, .22, 0, .05)
    b.on(side, "concrete", -half, half, 2.88, 3.02, 0, .09)
    cap(m, b.x0, b.x1, b.z0, b.z1, y)
    return m


def apartment_front():
    """The street side of the apartment building, 18.5 m.."""
    m = Model("apartment_front"); b = Block(m, -.3, 0, -9.25, 9.25, "brick_red", 5); on = b.on; s = "+x"
    b.wall(s, 0, TALL, [(-7.6, -6.2, 1.1, 2.6), (-2.1, -.4, .3, 2.7), (3, 4.4, 1.1, 2.6), (6.2, 7.6, 1.1, 2.6)], .3)
    for u, kind in ((-7.6, "boarded"), (3, "dim"), (6.2, "boarded")):
        b.window(s, u, u + 1.4, 1.1, 2.6, kind)
        for k in range(5):
            on(s, "metal_rust", u + .15 + k * .27, u + .2 + k * .27, 1.1, 2.6, .03, .07)
    on(s, "window_dim", -2.1, -.4, 2.45, 2.7, -.24, -.2)
    for u0, u1 in ((-2.45, -2.1), (-.4, -.05)):
        on(s, "concrete", u0, u1, 0, 2.75, 0, .22)
    on(s, "concrete", -2.6, .1, 2.75, TALL, 0, .4)
    on(s, "concrete", -2.3, -.2, 0, .3, -.3, .5); on(s, "concrete", -2.5, 0, 0, .15, .5, .9)
    on(s, "bulb_warm", -1.38, -1.12, 2.66, 2.75, .12, .36)
    on(s, "metal_light", -3.15, -2.8, 1.25, 1.85, 0, .09); on(s, "metal_dark", -3.1, -2.85, 1.6, 1.8, .09, .1)
    for k in range(6):
        on(s, "enamel", -3.09 + (k % 2) * .13, -2.99 + (k % 2) * .13, 1.3 + k // 2 * .09, 1.36 + k // 2 * .09, .09, .11)
    on(s, "concrete", -9.25, 9.25, 0, .22, 0, .05); on(s, "concrete", -9.25, 9.25, 2.88, 3.02, 0, .08)
    cap(m, -.3, 0, -9.25, 9.25, TALL)
    return m


def apartment_door():
    """The two front doors on their own, so they can be clicked. The middle of the doorway is at 0."""
    m = Model("apartment_door")
    for s in (-1, 1):
        z = sorted((s * .02, s * .85)); m.box("door_paint", -.24, -.16, .3, 2.4, *z)
        z = sorted((s * .2, s * .63)); m.box("glass_dark", -.17, -.14, 1.5, 2.2, *z)
        z = sorted((s * .08, s * .14)); m.box("metal_light", -.17, -.09, 1.1, 1.4, *z)
    return m


def apartment_alley():
    """The alley side, 12 m along X: pipes, a meter, a vent and what is left of the fire escape."""
    m = Model("apartment_alley"); b = Block(m, -6, 6, -.3, 0, "brick_red", 4); on = b.on; s = "+z"
    b.wall(s, 0, TALL, [(-3.8, -2.8, 1.5, 2.5), (3.2, 4.2, 1.5, 2.5)], .3)
    b.window(s, -3.8, -2.8, 1.5, 2.5, "boarded"); b.window(s, 3.2, 4.2, 1.5, 2.5, "dim")
    for x, r in ((-5.4, .08), (-.8, .06), (5.3, .09)):
        m.tube("metal_rust", (x, 0, .12), (x, TALL, .12), r)
        for h in (.6, 1.9):
            on(s, "metal_dark", x - .12, x + .12, h, h + .06, 0, .2)
    on(s, "metal_light", -1.6, -1.1, 1.1, 1.7, 0, .18); on(s, "glass_dark", -1.5, -1.2, 1.4, 1.62, .18, .2)
    on(s, "metal_dark", 2.0, 2.7, 2.2, 2.7, 0, .1)
    for x in (.5, .95):
        m.tube("metal_rust", (x, 1.1, .35), (x, TALL, .35), .025)
    for k in range(7):
        m.box("metal_rust", .5, .95, 1.2 + k * .29, 1.24 + k * .29, .33, .37)
    on(s, "concrete", -6, 6, 0, .22, 0, .05)
    cap(m, -6, 6, -.3, 0, TALL)
    return m


def washer(m, x, z, way):
    w, h, f = .37, 1.02, z + way * .36
    m.box("enamel", x - w, x + w, .05, h, z - .36, z + .36)
    m.box("metal_light", x - w + .02, x + w - .02, h - .2, h - .03, min(f, f + way * .02), max(f, f + way * .02))
    m.tube("metal_light", (x, .5, f), (x, .5, f + way * .04), .25); m.tube("glass_dark", (x, .5, f + way * .03), (x, .5, f + way * .06), .19)
    m.box("door_paint", x + .15, x + .25, h - .16, h - .07, min(f, f + way * .05), max(f, f + way * .05))


def laundry():
    """Inside the laundry, around the middle of its floor (11 x 10). Its walls are separate models."""
    m = Model("laundry"); rnd = random.Random(2)
    m.box("tile_floor", -5.5, 5.5, -.2, .02, -5, 5)
    for i in range(8):
        washer(m, -3.4 + i * .8, -4.35, 1)
    for i in range(6):
        washer(m, -3.2 + i * .8, 4.37, -1)
    m.box("enamel", 3.3, 4.2, .05, .95, -4.72, -4.05); m.box("void", 3.4, 4.1, .9, .96, -4.62, -4.15)
    m.path("chrome", [(3.75, .95, -4.6), (3.75, 1.2, -4.6), (3.75, 1.2, -4.35)], .025)
    m.box("wood_board", 2.2, 4.6, .42, .48, 4.2, 4.72)
    for x in (2.4, 4.4):
        m.box("metal_dark", x - .04, x + .04, .05, .42, 4.25, 4.65)
    for x in (-2.6, .8):
        m.box("enamel", x, x + 2.4, .82, .88, -.45, .45)
        for lx in (x + .1, x + 2.24):
            for lz in (-.38, .32):
                m.box("metal_light", lx, lx + .06, .02, .82, lz, lz + .06)
    for x, z in ((-2.1, .1), (-1.3, -.1), (1.2, .05), (2.6, -.12)):
        for k in range(rnd.randrange(2, 5)):
            m.box(rnd.choice(("cloth_pale", "cloth_dark", "door_paint")), x - .19, x + .19, .88 + k * .05, .925 + k * .05, z - .15, z + .15, turn=("y", rnd.uniform(-12, 12)))
    for x, z in ((2.0, -2.6), (-4.4, 2.6)):
        for y in (.35, .55, .8):
            m.path("metal_light", [(x - .35, y, z - .25), (x + .35, y, z - .25), (x + .35, y, z + .25), (x - .35, y, z + .25), (x - .35, y, z - .25)], .014)
        for cx in (-.35, .35):
            for cz in (-.25, .25):
                m.tube("metal_light", (x + cx, .02, z + cz), (x + cx, .8, z + cz), .014)
        m.blob("cloth_pale", (x, .5, z), .3, (1.1, .8, .8), .15, int(x * 9))
    m.box("metal_light", 4.6, 5.2, .02, 1.5, 1.4, 2.3); m.box("neon_red", 4.58, 4.6, 1.05, 1.35, 1.5, 2.2)
    for x, z in ((-3.4, 1.7), (-.2, 2.4), (3.1, 1.2), (.6, -2.9)):  # dropped socks and paper
        m.box(rnd.choice(("cloth_pale", "paper", "door_paint")), x - .12, x + .12, .021, .03, z - .08, z + .08, turn=("y", rnd.uniform(0, 90)))
    return m


def laundry_front():
    """The shop front, 10 m along Z. The street is on -X and people inside look at the +X face."""
    m = Model("laundry_front"); holes = [(-4.5, -1.3, .55, 2.3), (-1, 1, 0, 2.3), (1.3, 4.5, .55, 2.3)]; at = -5
    def wall(z0, z1, y0, y1):
        m.box("brick_dark", 0, .14, y0, y1, z0, z1); m.box("wall_tile", .14, .25, y0, y1, z0, z1)
    for z0, z1, y0, y1 in holes:
        wall(at, z0, 0, ROOM); wall(z0, z1, y1, ROOM); at = z1
        if y0:
            wall(z0, z1, 0, y0)
            m.box("metal_light", -.05, .28, y0 - .04, y0 + .04, z0, z1)
            for k in range(4):
                z = z0 + k * (z1 - z0) / 3; m.box("metal_light", .08, .16, y0, y1, max(z - .03, z0), min(z + .03, z1))
            m.box("metal_light", .08, .16, y1 - .07, y1, z0, z1)
    wall(at, 5, 0, ROOM)
    m.box("door_paint", .25, .27, 1.0, 1.1, -5, -1.0); m.box("door_paint", .25, .27, 1.0, 1.1, 1.0, 5)
    for z in (-1.02, 1.02):  # both doors stand open
        for y in (.06, 2.18):
            m.box("metal_light", -.9, 0, y, y + .1, z - .03, z + .03)
        m.box("metal_light", -.9, -.82, .06, 2.28, z - .03, z + .03)
    cap(m, 0, .25, -5, 5, ROOM)
    return m


def laundry_front_edge():
    m = Model("laundry_front_edge")
    m.box("trim", 0, .22, -.22, .12, -5, -1); m.box("trim", 0, .22, -.22, .12, 1, 5)
    return m


def laundry_back():
    """The wall behind the washing machines, 11 m along X. The room is on +Z."""
    m = Model("laundry_back")
    m.box("brick_dark", -5.5, 5.5, 0, ROOM, 0, .13); m.box("wall_tile", -5.5, 5.5, 0, ROOM, .13, .25)
    m.box("door_paint", -5.2, 5.5, 1.12, 1.22, .25, .27); m.box("paper", -2.2, -1.7, 1.5, 2.1, .25, .26)
    m.box("paper", -1.55, -1.2, 1.6, 2.05, .25, .26); m.box("metal_dark", 1.4, 2.1, 1.7, 2.3, .25, .32)
    m.box("concrete", 1.45, 2.05, 1.75, 2.25, .32, .33)
    cap(m, -5.5, 5.5, 0, .25, ROOM)
    return m


def ground():
    m = Model("ground"); h = .02
    m.box("asphalt", -3.5, 3.5, -.2, 0, -30, 25); m.box("asphalt", 3.5, 19, -.2, 0, -29.5, -22.5); m.box("asphalt", -24, -6, -.2, 0, 1.5, 5.5); m.box("asphalt", -24, -18, -.2, 0, -17, 1.5); m.box("asphalt", -18, -16, -.2, 0, -17, -6)
    m.box("asphalt", -6, -3.5, -.2, 0, -30, -29.5) 
    m.box("sidewalk", -6, -3.65, -.2, h, 5.5, 25); m.box("sidewalk", -6, -3.65, -.2, h, -32, 1.5); m.box("sidewalk", -6, -3.65, -.2, .008, 1.5, 5.5)
    m.box("sidewalk", 3.65, 6, -.2, h, -20, 25); m.box("sidewalk", 3.65, 19, -.2, h, -22.35, -20)
    m.box("sidewalk", 3.65, 19, -.2, h, -32, -29.65); m.box("sidewalk", -3.65, 3.65, -.2, h, -32, -29.65)
    for x0, z0, z1 in ((-3.65, 5.5, 25), (-3.65, -29.65, 1.5), (3.5, -22.5, 25)):
        m.box("curb", x0, x0 + .15, -.2, h + .05, z0, z1)
    m.box("curb", 3.5, 19, -.2, h + .05, -22.5, -22.35); m.box("curb", -3.5, 19, -.2, h + .05, -29.65, -29.5)
    rnd = random.Random(6); z = 24.0
    while z > -21:
        for k in range(4):
            if rnd.random() < .6:
                m.box("road_paint", -.07, .07, -.01, .006, z - .5 * k - .42, z - .5 * k)
        z -= 4.5
    for k in range(9):
        if k != 5:
            m.box("road_paint", -3.1 + k * .72, -2.75 + k * .72, -.01, .006, -21.6, -19.6 - rnd.uniform(0, .5))
    for x, z in ((.6, 9), (-1.1, -7.5), (1.8, -25)):
        m.tube("metal_rust", (x, -.02, z), (x, .014, z), .38)
    for x, z in ((-3.3, -2.5), (3.3, 1.5), (3.3, -18.5)):
        m.box("void", x - .17, x + .17, -.01, .008, z - .4, z + .4)
        for k in range(6):
            m.box("metal_rust", x - .17, x + .17, 0, .015, z - .38 + k * .14, z - .33 + k * .14)
    for k in range(80):
        x, z = rnd.choice(((rnd.uniform(-5.8, -3), rnd.uniform(-29, 24)), (rnd.uniform(3, 5.8), rnd.uniform(-20, 24)), (rnd.uniform(-22, -6.5), rnd.uniform(2, 5)), (rnd.uniform(-3, 3), rnd.uniform(-28, 24))))
        s = rnd.uniform(.08, .17); y = .03 if abs(x) > 3.6 and x > -6 else .01
        m.box(rnd.choice(("paper", "paper", "cardboard", "cloth_dark")), x - s, x + s * .8, y, y + .006, z - s * .7, z + s * .7, turn=("y", rnd.uniform(0, 90)))
    return m


def edges():
    """What is left of the walls nearest the camera."""
    m = Model("edges")
    for x0, x1, z0, z1 in ((-24, -6, 5.5, 5.72), (6, 6.22, -20, 4), (6, 6.22, 14, 25), (17, 17.22, 4, 14.22), (6, 17, 14, 14.22),
                           (6, 19, -20, -19.78), (-6, 6, 25, 25.22), (19, 19.22, -32, -19.78), (-18, -17.78, -6, 1.5),
                           (-18, -16, -6, -5.78), (-16, -15.78, -17, -6)):
        m.box("trim", x0, x1, -.22, .12, z0, z1)
    return m


def strip(name, x0, x1, z0, z1):
    m = Model(name); m.box("trim", x0, x1, -.22, .12, z0, z1); return m


def fence():
    m = Model("fence"); h = 2.1
    for x in (-2, 0, 2):
        m.tube("metal_dark", (x, 0, 0), (x, h + .3, 0), .045)
    for y in (.08, h):
        m.tube("metal_dark", (-2, y, 0), (2, y, 0), .03)
    x = -4.2
    while x < 2:
        for s in (1, -1):
            a, b = [x, .08], [x + h - .08, h]
            if a[0] < -2: a = [-2, .08 + (-2 - x)]
            if b[0] > 2: b = [2, .08 + (2 - x)]
            if b[1] > a[1]:
                m.tube("metal_light", (s * a[0], a[1], 0), (s * b[0], b[1], 0), .009, sides=3, caps=False)
        x += .28
    m.path("metal_light", [(-2 + 4 * k / 50, h + .18 + .18 * (1, 0, -1, 0)[k % 4], .18 * (0, 1, 0, -1)[k % 4]) for k in range(51)], .012)
    return m


def barrier():
    m = Model("barrier")
    for y in (.45, .85):
        m.box("enamel", -1, 1, y, y + .22, -.03, .03)
        for k in range(4):
            m.box("door_paint", -.95 + k * .5, -.7 + k * .5, y, y + .22, -.04, .04)
    for s in (-.8, .8):
        m.box("metal_light", s - .03, s + .03, 0, 1.15, -.04, .04); m.box("metal_light", s - .04, s + .04, 0, .05, -.3, .3)
    m.box("beacon", -.87, -.73, 1.15, 1.32, -.06, .06)
    return m


def clutter():
    m = Model("clutter"); x, z = -4.0, -4.6
    m.tube("door_paint", (x, .02, z), (x, .62, z), .16, .14); m.blob("door_paint", (x, .64, z), .15, rough=0)
    m.box("door_paint", x - .24, x + .24, .4, .5, z - .05, z + .05); m.box("door_paint", x, x + .22, .38, .52, z - .07, z + .07)
    x, z = 4.1, -1.5
    m.box("car_paint", x - .25, x + .25, .25, 1.05, z - .28, z + .28); m.tube("car_paint", (x - .25, 1.05, z), (x + .25, 1.05, z), .28)
    for dx in (-.2, .2):
        for dz in (-.22, .22):
            m.box("metal_dark", x + dx - .03, x + dx + .03, .02, .25, z + dz - .03, z + dz + .03)
    for x, z in ((-6.9, 5.0), (-7.6, 5.05), (5.5, 14.6)):
        m.tube("metal_light", (x, .02, z), (x, .8, z), .23, .27); m.tube("metal_dark", (x, .8, z), (x, .9, z), .29, .1)
    for k, (x, z) in enumerate(((-8.3, 5.05), (-8.8, 5.1), (-5.6, 5.9), (5.5, 3.3), (5.6, 2.8), (-10.4, 1.9), (-15.2, 1.95), (-5.6, -14))):
        m.blob("trash_bag", (x, .24, z), .32, (1, .85, 1), .16, k + 20)
    return m


MODELS = {
    "ground": ground, "edges": edges, "fence": fence, "barrier": barrier, "clutter": clutter, "laundry": laundry,
    "laundry_front": laundry_front, "laundry_front_edge": laundry_front_edge, "laundry_back": laundry_back,
    "laundry_back_edge": lambda: strip("laundry_back_edge", -5.5, 5.5, 0, .22),
    "apartment_front": apartment_front, "apartment_door": apartment_door, "apartment_alley": apartment_alley,
    "apartment_alley_edge": lambda: strip("apartment_alley_edge", -6, 6, -.22, 0),
    "shops_west": lambda: facade("shops_west", 19.5, "+x", 21), "shops_west_edge": lambda: strip("shops_west_edge", -.22, 0, -9.75, 9.75),
    "shops_north": lambda: facade("shops_north", 15, "+x", 22), "shops_end": lambda: facade("shops_end", 25, "+z", 25),
    "lane_wall": lambda: facade("lane_wall", 22.5, "+x", 26, plain=True), "yard_wall": lambda: facade("yard_wall", 8, "+z", 27, plain=True),
    "sedan": old.sedan, "sedan_trunk": old.sedan_trunk, "dumpster": old.dumpster, "streetlamp": old.streetlamp, "camp": old.camp,
    "laundry_sign": old.laundry_sign,
}


def people():
    """The old level's people with a tenth of their polygons. Their paint is in the vertices."""
    for name, source in (("homeless_man", 2200), ("old_woman", 1900)):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=os.path.join(HERE, "old_people", name + ".glb"))
        body = next(o for o in bpy.data.objects if o.name.startswith("Body"))
        mod = body.modifiers.new("Blocky", "DECIMATE"); mod.ratio = source / len(body.data.polygons)
        bpy.context.view_layer.objects.active = body
        bpy.ops.object.modifier_move_to_index(modifier="Blocky", index=0); bpy.ops.object.modifier_apply(modifier="Blocky")
        for p in body.data.polygons:
            p.use_smooth = False
        for o in list(bpy.data.objects):
            if o.name.startswith("Icosphere"):
                bpy.data.objects.remove(o)
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_yup=True, export_animations=True, export_vertex_color="ACTIVE", export_all_vertex_colors=True)
        print("BUILT", name, len(body.data.polygons))


names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(MODELS) + ["people"]
if "people" in names:
    names.remove("people"); people()
bpy.ops.wm.read_factory_settings(use_empty=True)
for name in names:
    old.free_names(); col = MODELS[name]().build()
    if name == "laundry_sign":
        old.add_sign_letters(col)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in col.objects:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), use_selection=True, export_yup=True, export_animations=False)
    print("BUILT", name, sum(len(o.data.polygons) for o in col.objects))
