#!/usr/bin/env python3
"""PNG -> FPGA ROM files. Usage: python tools/png2mem.py [--mif]
 assets/sprites/NN_name.png     16x16 (ids 0..20 in file-name order)   -> mem/spr16.mem + spr16_pal.mem
 assets/platforms/NN_name.png    64x10 (0 normal, 1 moving, 2 breakable, 3 ice)  -> mem/plat.mem  + plat_pal.mem
 assets/character/frame0|1.png  24x24 (rising / falling)               -> mem/char.mem   + char_pal.mem
 assets/backgrounds/stage0..4.png 32x32 tiles (one per stage)          -> mem/bg.mem     + bg_pal.mem
Format: one hex value per line ($readmemh). Pixels are 4-bit palette indices; palette entries are RGB444 (12 bit).
Sprites/character: index 0 = transparent (alpha < 128). Backgrounds: all 16 colours opaque. ('.hex' = same format, rename if you like.)"""
import os, sys, glob
from PIL import Image
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
def pixels(im): return [im.getpixel((x, y)) for y in range(im.size[1]) for x in range(im.size[0])]
def c444(rgb): return ((rgb[0] >> 4) << 8) | ((rgb[1] >> 4) << 4) | (rgb[2] >> 4)
def build_palette(images, maxc):
    cols = {}
    for im in images:
        for p in pixels(im):
            if p[3] >= 128: cols[c444(p)] = cols.get(c444(p), 0) + 1
    if len(cols) <= maxc: return sorted(cols)
    pix = [((c >> 8) * 17, ((c >> 4) & 15) * 17, (c & 15) * 17) for c in cols for _ in range(min(cols[c], 50))]
    q = Image.new('RGB', (len(pix), 1)); q.putdata(pix); q = q.quantize(colors=maxc, method=Image.Quantize.MEDIANCUT)
    pal = q.getpalette()[:maxc * 3]; return sorted({c444(tuple(pal[i:i + 3])) for i in range(0, len(pal), 3)})
def nearest(c, pal):
    r, g, b = c >> 8, (c >> 4) & 15, c & 15
    return min(range(len(pal)), key=lambda i: ((pal[i] >> 8) - r) ** 2 + (((pal[i] >> 4) & 15) - g) ** 2 + ((pal[i] & 15) - b) ** 2)
def convert(im, pal, transparent):
    out = []
    for p in pixels(im):
        if transparent and p[3] < 128: out.append(0)
        else: out.append(nearest(c444(p), pal) + (1 if transparent else 0))
    return out
def pad(lst, depth, fill=0): return lst + [fill] * (depth - len(lst))
def write(name, vals, width, depth, mif):
    vals = pad(vals, depth); hx = '%%0%dX' % width
    open(f'{root}/mem/{name}.mem', 'w').write('\n'.join(hx % v for v in vals) + '\n')
    if mif:
        bits = width * 4
        open(f'{root}/mem/{name}.mif', 'w').write(f'WIDTH={bits};\nDEPTH={depth};\nADDRESS_RADIX=HEX;\nDATA_RADIX=HEX;\nCONTENT BEGIN\n' + ''.join(f'  {i:X} : {v:0{width}X};\n' for i, v in enumerate(vals)) + 'END;\n')
def load(path, size):
    im = Image.open(path).convert('RGBA')
    if im.size != size: sys.exit(f'{path}: expected {size[0]}x{size[1]}, got {im.size[0]}x{im.size[1]}')
    return im
def main():
    mif = '--mif' in sys.argv; os.makedirs(f'{root}/mem', exist_ok=True)
    files = sorted(glob.glob(f'{root}/assets/sprites/*.png'))
    if len(files) > 32: sys.exit('at most 32 sprites (5-bit id)')
    idx, pals = [], []
    for f in files:
        im = load(f, (16, 16)); p = build_palette([im], 15); idx += convert(im, p, True); pals += [0] + p + [0] * (15 - len(p))
    write('spr16', idx, 1, 8192, mif); write('spr16_pal', pals, 3, 512, mif)
    pf = sorted(glob.glob(f'{root}/assets/platforms/*.png'))
    if len(pf) != 4: sys.exit('assets/platforms needs exactly 4 PNGs (normal, moving, breakable, ice)')
    idx, pals = [], []
    for f in pf:                                   # address = {type[1:0], row[3:0], col[5:0]}; rows 10..15 are padding
        im = load(f, (64, 10)); p = build_palette([im], 15); v = convert(im, p, True); idx += pad(v, 1024); pals += [0] + p + [0] * (15 - len(p))
    write('plat', idx, 1, 4096, mif); write('plat_pal', pals, 3, 64, mif)
    fr = [load(f'{root}/assets/character/frame{i}.png', (24, 24)) for i in (0, 1)]
    p = build_palette(fr, 15); idx = sum((convert(im, p, True) for im in fr), []); write('char', idx, 1, 2048, mif); write('char_pal', [0] + p + [0] * (15 - len(p)), 3, 16, mif)
    idx, pals = [], []
    for s in range(5):
        im = load(f'{root}/assets/backgrounds/stage{s}.png', (32, 32)); p = build_palette([im], 16); idx += convert(im, p, False); pals += p + [0] * (16 - len(p))
    write('bg', idx, 1, 8192, mif); write('bg_pal', pals, 3, 128, mif)
    print(f'{len(files)} sprites, 4 platform sprites, 2 character frames, 5 background tiles -> {root}/mem/')
main()
