"""Paints the area 01 textures: small, dirty and strong in colour, like the ones in apartment/textures.
    blender --background --python make_textures.py"""
import os
import bpy
import numpy as np
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "textures")
N = 256
rnd = np.random.default_rng(7)
Y, X = np.mgrid[0:N, 0:N]


def cloud(cells, octaves=4, seed=0):
    """Soft noise from 0 to 1 that repeats at the edges."""
    r = np.random.default_rng(seed); total = np.zeros((N, N)); amp = 1.0; most = 0
    for o in range(octaves):
        c = min(cells * 2 ** o, N); g = r.random((c, c)); f = np.arange(N) * c / N
        i = f.astype(int); t = f - i; t = t * t * (3 - 2 * t); j = (i + 1) % c
        a = g[np.ix_(i, i)] * (1 - t)[None] + g[np.ix_(i, j)] * t[None]
        b = g[np.ix_(j, i)] * (1 - t)[None] + g[np.ix_(j, j)] * t[None]
        total += (a * (1 - t)[:, None] + b * t[:, None]) * amp; most += amp; amp *= .55
    total /= most
    return (total - total.min()) / (total.max() - total.min())


def paint(color, shade):
    return np.array(color)[None, None] * shade[..., None]


def mix(a, b, m):
    m = m[..., None]; return a * (1 - m) + (np.array(b) if not isinstance(b, np.ndarray) else b) * m


def save(name, rgb):
    rgb = np.clip(rgb + rnd.normal(0, .018, (N, N, 1)), 0, 1)
    img = bpy.data.images.new(name, N, N)
    px = np.ones((N, N, 4), np.float32); px[..., :3] = rgb[::-1]
    img.pixels.foreach_set(px.ravel()); img.filepath_raw = os.path.join(OUT, name + ".png"); img.file_format = "PNG"; img.save()


def bricks(name, color, mortar, seed, tall=32, wide=64, vary=.35, gap=3):
    row = Y // tall; x = (X + (row % 2) * wide // 2) % N; col = x // wide
    tone = np.random.default_rng(seed).random((N // tall, N // wide))[row, col]
    joint = ((Y % tall) < gap) | ((x % wide) < gap)
    lit = ((Y % tall) == gap) | ((x % wide) == gap)
    shade = (1 - vary / 2 + vary * tone) * (.7 + .5 * cloud(4, 5, seed))
    rgb = paint(color, shade) + lit[..., None] * .05
    rgb = mix(rgb, paint(mortar, .7 + .5 * cloud(16, 3, seed + 1)), joint * 1.0)
    save(name, rgb * (1 - .45 * np.clip(cloud(3, 5, seed + 2) - .55, 0, 1)[..., None] * 2))


# 2 m of wall or floor per picture.
bricks("brick_red", (.44, .22, .15), (.17, .14, .11), 1, 16, 32, .45, 2)
bricks("brick_dark", (.36, .25, .20), (.12, .10, .09), 2, 16, 32, .45, 2)
bricks("wall_tile", (.52, .60, .47), (.20, .22, .16), 3, 32, 32, .14, 2)

s = cloud(4, 6, 10); grit = rnd.random((N, N)); wet = cloud(3, 3, 11)
rgb = paint((.29, .28, .28), .6 + .6 * s) + ((grit > .97) * .13)[..., None] - ((grit < .05) * .07)[..., None]
crack = np.abs(cloud(3, 5, 12) - .5) < .007
save("asphalt", mix(mix(rgb, (.13, .13, .15), np.clip((wet - .55) * 4, 0, 1) * .6), (.07, .07, .08), crack * .9))

tone = np.random.default_rng(4).random((2, 2))[Y // 128, X // 128]
joint = ((X % 128) < 4) | ((Y % 128) < 4)
rgb = paint((.47, .44, .37), (.85 + .25 * tone) * (.65 + .55 * cloud(4, 6, 20)))
gum = cloud(28, 1, 21) > .93; crack = (np.abs(cloud(4, 4, 22) - .5) < .008)
save("sidewalk", mix(rgb, (.12, .11, .10), np.clip(joint * 1. + crack * .8 + gum * .5, 0, 1)))

streak = cloud(4, 3, 31) * np.repeat(cloud(24, 2, 30)[:1], N, 0)
save("concrete", paint((.52, .48, .40), .6 + .55 * cloud(4, 6, 32)) - (streak[..., None] * .22))

check = ((X // 32 + Y // 32) % 2)
rgb = mix(paint((.62, .62, .47), .75 + .35 * cloud(5, 5, 40)), paint((.20, .31, .25), .75 + .4 * cloud(5, 5, 41)), check * 1.0)
save("floor_tile", mix(rgb, (.12, .11, .08), np.clip((((X % 32) < 1) | ((Y % 32) < 1)) * .8 + np.clip(cloud(3, 5, 42) - .6, 0, 1) * 1.8, 0, .85)))

rib = np.abs((Y % 16) / 16 - .5) * 2; rust = np.clip((cloud(5, 5, 50) - .52) * 5, 0, 1)
save("shutter", mix(paint((.38, .43, .40), .45 + .75 * rib), paint((.42, .20, .09), .5 + .6 * rib), rust * .85))

save("metal", mix(paint((.62, .62, .60), .75 + .3 * cloud(5, 4, 60)), (.40, .20, .10), np.clip((cloud(6, 5, 61) - .68) * 6, 0, 1) * .8))
save("cardboard", paint((.58, .41, .24), (.8 + .1 * ((X // 4) % 2)) * (.7 + .45 * cloud(4, 5, 70))))
plank = X // 32; tone = np.random.default_rng(80).random(8)[plank]
grain = cloud(8, 2, 81)[:, (X[0] * 7) % N]
save("planks", mix(paint((.50, .35, .21), (.65 + .45 * tone) * (.65 + .5 * grain)), (.07, .05, .04), ((X % 32) < 2) * 1.0))
save("cloth", paint((.75, .72, .68), (.75 + .2 * ((X // 2 + Y // 2) % 2)) * (.55 + .6 * cloud(6, 5, 90))))
print("TEXTURES DONE")
