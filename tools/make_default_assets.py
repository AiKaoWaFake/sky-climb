#!/usr/bin/env python3
"""Creates the default editable PNG art in assets/ (16x16 sprites, 24x24 character frames, 32x32 background tiles)."""
import os, random
from PIL import Image, ImageDraw
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets')
def col(h): return tuple(int(c, 16) * 17 for c in h) + (255,)
def bm_img(hexs, color):                      # 8x8 bitmap -> 16x16 sprite (2x), one colour + darker edge
    v = int(hexs, 16); im = Image.new('RGBA', (16, 16), (0, 0, 0, 0)); px = im.load()
    for r in range(8):
        for c in range(8):
            if (v >> (63 - (r * 8 + c))) & 1:
                for dy in range(2):
                    for dx in range(2): px[c * 2 + dx, r * 2 + dy] = col(color)
    edge = tuple(max(0, int(x * 0.6)) for x in col(color)[:3]) + (255,)
    src = im.copy(); sp = src.load()
    for y in range(16):
        for x in range(16):
            if sp[x, y][3] and any(not (0 <= x + a < 16 and 0 <= y + b < 16) or sp[x + a, y + b][3] == 0 for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                px[x, y] = edge
    return im
sprites = [  # (file, 8x8 bitmap, colour)  ids 0..18, order matters (19 warning, 20 shard drawn below)
 ('00_hp_potion', '18183C7EFFFFFF7E', 'F22'), ('01_heart_container', '66FFFFFF7E3C1800', 'F6A'), ('02_jump_boost', '183C7EFF18181818', 'FE2'),
 ('03_spring_shoes', '7E067E607E067E00', 'F92'), ('04_jetpack', '183C3C3C3C7E5A18', '999'), ('05_parachute', '3C7EFFDB4224183C', 'FFF'),
 ('06_shield', 'FFFFFFFF7E7E3C18', '36F'), ('07_star', '1818FF7E3C7E6642', 'FF8'), ('08_score_x2', '3C66060C18307E00', '2E5'),
 ('09_hazard_ufo', '003C7EFFDB7E2400', '4F4'), ('10_hazard_meteor', '80C060387CFEFE7C', 'F80'), ('11_hazard_bird', '0081C3663C180000', 'A4C'),
 ('12_event_fog', '003C7EFFFF7E00FF', 'CCC'), ('13_event_alien', '003C7EFFDB7E2400', '4F4'), ('14_event_birds', '0081C3663C180000', 'C6F'),
 ('15_event_meteors', '80C060387CFEFE7C', 'F80'), ('16_event_quake', '1830180C1830180C', 'C84'), ('17_event_reverse', '002466FF66240000', '4DF'),
 ('18_event_rain', '2418FFE7E7E7E7FF', 'F6A')]
def warn_sign():                             # 19: danger sign (yellow triangle, black !)
    im = Image.new('RGBA', (16, 16), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.polygon([(7.5, 0), (15, 15), (0, 15)], fill=col('FD0'), outline=col('000'))
    d.rectangle([7, 5, 8, 10], fill=col('000')); d.rectangle([7, 12, 8, 13], fill=col('000')); return im
def shard():                                 # 20: falling icicle, point down, dark outline so it shows on ice backgrounds
    im = Image.new('RGBA', (16, 16), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.polygon([(1, 0), (14, 0), (8, 15), (7, 15)], fill=col('28C'), outline=col('013'))
    d.polygon([(3, 1), (6, 1), (7, 11)], fill=col('9DF')); d.line([4, 1, 7, 9], fill=col('FFF')); return im
os.makedirs(f'{root}/platforms', exist_ok=True)
warn_sign().save(f'{root}/sprites/19_hazard_warning.png'); shard().save(f'{root}/sprites/20_hazard_shard.png')
for name, b, c in sprites: bm_img(b, c).save(f'{root}/sprites/{name}.png')
def char(frame):                              # 24x24 character, facing right (mirrored in hardware when moving left)
    im = Image.new('RGBA', (24, 24), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.rounded_rectangle([1, 1, 22, 20], 7, fill=col('8D2'), outline=col('461'))
    d.rectangle([5, 6, 9, 11], fill=col('FFF')); d.rectangle([13, 6, 17, 11], fill=col('FFF'))
    d.rectangle([8, 8, 9, 10], fill=col('000')); d.rectangle([16, 8, 17, 10], fill=col('000'))
    d.rectangle([7, 14, 16, 15], fill=col('461'))
    if frame == 0: d.rectangle([5, 21, 9, 23], fill=col('461')); d.rectangle([14, 21, 18, 23], fill=col('461'))
    else: d.rectangle([2, 21, 6, 23], fill=col('461')); d.rectangle([17, 21, 21, 23], fill=col('461'))
    return im
for f in (0, 1): char(f).save(f'{root}/character/frame{f}.png')
def platform(kind):                          # 64x10 platform sprite (type 0 normal, 1 moving, 2 breakable, 3 ice); transparent corners
    sty = {'normal': ('4B4', '8E6', '262'), 'moving': ('46F', '8AF', '224'), 'breakable': ('A63', 'C95', '421'), 'ice': ('6CF', 'CFF', '39B')}[kind]
    im = Image.new('RGBA', (64, 10), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.rounded_rectangle([0, 0, 63, 9], 4, fill=col(sty[0]), outline=col(sty[2])); d.line([4, 1, 59, 1], fill=col(sty[1])); d.line([4, 2, 59, 2], fill=col(sty[1]))
    if kind == 'normal':
        for x in range(6, 60, 6): d.line([x, 3, x, 5], fill=col('6D5'))
    elif kind == 'moving':
        for x in (14, 22): d.polygon([(x, 3), (x + 4, 5), (x, 7)], fill=col('FFF'))
        for x in (42, 50): d.polygon([(x + 4, 3), (x, 5), (x + 4, 7)], fill=col('FFF'))
    elif kind == 'breakable':
        d.line([16, 3, 20, 6, 17, 9], fill=col('421')); d.line([36, 3, 32, 6, 38, 9], fill=col('421')); d.line([50, 3, 53, 7], fill=col('421'))
    else:
        for x in (12, 30, 48): d.line([x, 4, x + 3, 7], fill=col('FFF'))
    return im
for i, k in enumerate(('normal', 'moving', 'breakable', 'ice')): platform(k).save(f'{root}/platforms/{i:02d}_{k}.png')
random.seed(7)
def tile(name):
    bases = {'0': '7C6', '1': 'BDF', '2': '315', '3': '556', '4': 'BEF'}; im = Image.new('RGBA', (32, 32), col(bases[name])); d = ImageDraw.Draw(im)
    if name == '0':
        for _ in range(26): x, y = random.randrange(32), random.randrange(30); d.line([x, y, x, y + 2], fill=col('6B5'))
        for _ in range(8): d.point((random.randrange(32), random.randrange(32)), fill=col('9E8'))
    elif name == '1':
        for cx, cy in ((9, 9), (23, 23)): d.ellipse([cx - 7, cy - 3, cx + 7, cy + 3], fill=col('FFF')); d.ellipse([cx - 3, cy - 6, cx + 3, cy], fill=col('FFF'))
    elif name == '2':
        for _ in range(14): d.point((random.randrange(32), random.randrange(32)), fill=col(random.choice(['FFF', 'AAF', 'FF8'])))
    elif name == '3':
        for _ in range(12): x, y = random.randrange(32), random.randrange(26); d.line([x, y, x - 2, y + 5], fill=col('99A'))
    else:
        d.line([0, 8, 12, 14, 20, 10, 31, 20], fill=col('FFF')); d.line([6, 31, 14, 24, 18, 31], fill=col('9DF'))
        for _ in range(6): d.point((random.randrange(32), random.randrange(32)), fill=col('DFF'))
    im.save(f'{root}/backgrounds/stage{name}.png')
for n in '01234': tile(n)
print('default assets written to', os.path.abspath(root))
