import math
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from drawing import bevel, blank, blur, circle, exclamation, fit, grow, light, noise, paint, save_tga, textured, vertical
from paths import ADDON, ROOT

OUT = os.path.join(ROOT, "branding")

COVER = (0.105, 0.045, 0.845, 0.905)
SPINE = 0.215
MIDDLE = (SPINE + COVER[2]) / 2.0
GOLD_STOPS = [(0.0, (255, 236, 160)), (0.3, (240, 190, 84)), (0.62, (190, 130, 44)), (1.0, (122, 76, 20))]


def box(size, left, top, right, bottom, radius):
    mask = blank(size)
    ImageDraw.Draw(mask).rounded_rectangle([left * size, top * size, right * size, bottom * size], radius * size, fill=255)
    return mask


def leather(size, dark=1.0):
    tones = [(0.0, (206, 44, 48)), (0.45, (160, 26, 36)), (1.0, (98, 12, 24))]
    tones = [(p, tuple(int(c * dark) for c in color)) for p, color in tones]
    base = vertical(size, 0.02 * size, 0.96 * size, tones)
    base = textured(base, noise(size, 44, 7, size / 420.0), 0.42)
    return textured(base, noise(size, 54, 34, size / 90.0), 0.28)


def metal(size, top, bottom):
    base = vertical(size, top * size, bottom * size, GOLD_STOPS)
    return textured(base, noise(size, 26, 4, size / 700.0), 0.25)


def inlay(image, mask, top, bottom, size):
    paint(image, (44, 4, 8), ImageChops.subtract(blur(grow(mask, size / 260.0), size / 420.0), mask), 0.85)
    image.paste(metal(size, top, bottom), (0, 0), mask)
    return bevel(image, mask, max(2, int(size / 420)), 0.55, 0.5, size / 1500.0)


def frame_mask(size, inset, width, radius):
    left, top, right, bottom = SPINE + inset, COVER[1] + inset, COVER[2] - inset, COVER[3] - inset
    outer = box(size, left, top, right, bottom, radius)
    inner = box(size, left + width, top + width, right - width, bottom - width, max(0.002, radius - width))
    return ImageChops.subtract(outer, inner)


def corners(size, reach):
    mask = blank(size)
    draw = ImageDraw.Draw(mask)
    left, top, right, bottom = SPINE + 0.004, COVER[1], COVER[2], COVER[3]
    for x, y, sx, sy in ((left, top, 1, 1), (right, top, -1, 1), (left, bottom, 1, -1), (right, bottom, -1, -1)):
        points = [(x, y), (x + sx * reach, y)]
        for i in range(13):
            t = i / 12.0
            angle = t * math.pi / 2
            px = x + sx * (reach * (1 - math.sin(angle) * 0.62))
            py = y + sy * (reach * (1 - math.cos(angle) * 0.62))
            points.append((px, py - sy * reach * 0.38 * (1 - t) + sy * 0.0))
        points.append((x, y + sy * reach))
        draw.polygon([(px * size, py * size) for px, py in points], fill=255)
    return mask


def arch(size, half, spring, floor):
    mask = blank(size)
    draw = ImageDraw.Draw(mask)
    cx = MIDDLE * size
    draw.rectangle([cx - half * size, spring * size, cx + half * size, floor * size], fill=255)
    draw.ellipse([cx - half * size, (spring - half) * size, cx + half * size, (spring + half) * size], fill=255)
    return mask


def glow_disc(size, cx, cy, radius, stops):
    small = Image.radial_gradient("L").resize((int(radius * 2 * size), int(radius * 2 * size)), Image.BICUBIC)
    canvas = Image.new("L", (size, size), 255)
    canvas.paste(small, (int((cx - radius) * size), int((cy - radius) * size)))
    channels = ([], [], [])
    for value in range(256):
        t = min(1.0, value / 180.0)
        for i in range(len(stops) - 1):
            p0, c0 = stops[i]
            p1, c1 = stops[i + 1]
            if t <= p1 or i == len(stops) - 2:
                k = max(0.0, min(1.0, (t - p0) / (p1 - p0)))
                for ch in range(3):
                    channels[ch].append(int(round(c0[ch] + (c1[ch] - c0[ch]) * k)))
                break
    return Image.merge("RGB", [canvas.point(channel) for channel in channels])


def emblem(image, size, bold, ember):
    half, spring, floor, rim = 0.192, 0.405, 0.735, 0.036
    outer = arch(size, half + rim, spring, floor + rim * 0.55)
    inner = arch(size, half, spring, floor)
    band = ImageChops.subtract(outer, inner)
    paint(image, (40, 3, 8), ImageChops.subtract(blur(grow(outer, size / 90.0), size / 90.0), outer), 0.75)
    stops = [(0.0, (255, 150, 44)), (0.25, (206, 78, 22)), (0.55, (104, 26, 18)), (0.85, (42, 8, 12)), (1.0, (22, 4, 8))]
    dark = glow_disc(size, MIDDLE, 0.5, 0.36, [(p, tuple(int(c * ember) for c in color)) for p, color in stops])
    image.paste(dark, (0, 0), inner)
    recess = ImageChops.multiply(ImageChops.subtract(inner, ImageChops.offset(inner, 0, int(size / 40))), inner)
    paint(image, (12, 2, 4), blur(recess, size / 70.0), 0.7)
    image.paste(metal(size, spring - half - rim, floor + rim), (0, 0), band)
    image = bevel(image, band, max(2, int(size / 260)), 0.6, 0.55, size / 900.0)

    seams = blank(size)
    draw = ImageDraw.Draw(seams)
    joint = max(2, int(size / 210))
    cx, cy = MIDDLE * size, spring * size
    for i in range(8):
        angle = math.pi + i * math.pi / 7
        r0, r1 = (half - 0.01) * size, (half + rim + 0.01) * size
        draw.line([(cx + math.cos(angle) * r0, cy + math.sin(angle) * r0), (cx + math.cos(angle) * r1, cy + math.sin(angle) * r1)], fill=255, width=joint)
    for y in (0.485, 0.572, 0.659):
        for side in (-1, 1):
            draw.line([(cx + side * (half - 0.01) * size, y * size), (cx + side * (half + rim + 0.01) * size, y * size)], fill=255, width=joint)
    paint(image, (70, 34, 8), ImageChops.multiply(blur(seams, size / 1400.0), band), 0.85)

    top, bottom = 0.238, 0.556
    mark = exclamation(size, cx, top * size, bottom * size, 0.084 * bold * size, 0.041 * bold * size, 0.655 * size, 0.055 * min(bold, 1.1) * size)
    halo = blur(grow(mark, size / 50.0), size / 26.0)
    image = light(image, (255, 176, 56), halo, 0.6 * ember)
    cast = blur(ImageChops.offset(mark, int(size / 110), int(size / 75)), size / 120.0)
    paint(image, (30, 2, 4), cast, 0.55)
    paint(image, (56, 14, 4), blur(grow(mark, size / (120.0 / bold)), size / 900.0), 1.0)
    gold = vertical(size, top * size, 0.735 * size, [(0.0, (255, 250, 196)), (0.3, (255, 222, 84)), (0.68, (252, 172, 28)), (1.0, (214, 112, 8))])
    image.paste(gold, (0, 0), mark)
    edge = max(2, int(size / 150))
    shine = ImageChops.subtract(mark, ImageChops.offset(mark, edge, edge))
    image = light(image, (255, 255, 240), ImageChops.multiply(blur(shine, size / 700.0), mark), 0.85)
    shade = ImageChops.subtract(mark, ImageChops.offset(mark, -edge, -edge))
    paint(image, (158, 70, 0), ImageChops.multiply(blur(shade, size / 700.0), mark), 0.6)
    return image


def cover_art(size, bold=1.0, ember=1.0):
    image = leather(size)
    panel = box(size, SPINE, COVER[1], COVER[2], COVER[3], 0.03)
    edge = ImageChops.subtract(panel, blur(box(size, SPINE + 0.05, COVER[1] + 0.05, COVER[2] - 0.05, COVER[3] - 0.05, 0.05), size / 26.0))
    paint(image, (44, 2, 10), ImageChops.multiply(edge, panel), 0.55)
    image = inlay(image, frame_mask(size, 0.040, 0.0125, 0.03), COVER[1], COVER[3], size)
    image = inlay(image, frame_mask(size, 0.064, 0.0045, 0.02), COVER[1], COVER[3], size)
    return emblem(image, size, bold, ember)


def book(size, bold=1.0, ember=0.9):
    left, top, right, bottom = COVER
    canvas = Image.new("RGB", (size, size), (0, 0, 0))
    alpha = blank(size)

    back = box(size, left + 0.045, top + 0.055, right + 0.062, bottom + 0.062, 0.035)
    canvas.paste(leather(size, 0.62), (0, 0), back)
    canvas = bevel(canvas, back, max(2, int(size / 300)), 0.35, 0.5, size / 900.0)
    alpha = ImageChops.lighter(alpha, back)

    pages = box(size, left + 0.05, top + 0.035, right + 0.040, bottom + 0.040, 0.012)
    paper = vertical(size, top * size, (bottom + 0.05) * size, [(0.0, (250, 236, 200)), (0.6, (226, 202, 154)), (1.0, (176, 146, 100))])
    lines = blank(size)
    draw = ImageDraw.Draw(lines)
    for i in range(5):
        x = (right + 0.006 + i * 0.0074) * size
        y = (bottom + 0.006 + i * 0.0074) * size
        draw.line([(x, top * size), (x, (bottom + 0.05) * size)], fill=255, width=max(1, int(size / 700)))
        draw.line([(left * size, y), ((right + 0.05) * size, y)], fill=255, width=max(1, int(size / 700)))
    paint(paper, (122, 92, 54), lines, 0.75)
    canvas.paste(paper, (0, 0), pages)
    alpha = ImageChops.lighter(alpha, pages)

    front = box(size, left, top, right, bottom, 0.035)
    drop = ImageChops.multiply(blur(ImageChops.offset(front, int(size / 90), int(size / 90)), size / 90.0), ImageChops.invert(front))
    paint(canvas, (30, 14, 6), ImageChops.multiply(drop, alpha), 0.75)
    canvas.paste(cover_art(size, bold, ember), (0, 0), front)

    spine = ImageChops.multiply(front, box(size, left - 0.1, top - 0.1, SPINE, bottom + 0.1, 0.0))
    shade = Image.linear_gradient("L").rotate(90).resize((max(2, int((SPINE - left) * size)), size))
    fold = blank(size)
    fold.paste(ImageChops.invert(shade), (int(left * size), 0))
    paint(canvas, (36, 2, 8), ImageChops.multiply(fold, spine), 0.72)
    paint(canvas, (36, 2, 8), ImageChops.multiply(blur(box(size, SPINE - 0.012, top, SPINE + 0.006, bottom, 0.0), size / 260.0), front), 0.8)
    canvas = light(canvas, (255, 150, 140), ImageChops.multiply(blur(box(size, SPINE + 0.008, top, SPINE + 0.013, bottom, 0.0), size / 700.0), front), 0.3)
    for y in (0.165, 0.375, 0.585, 0.795):
        bump = ImageChops.multiply(box(size, left - 0.01, y - 0.021, SPINE - 0.012, y + 0.021, 0.008), front)
        canvas = inlay(canvas, bump, y - 0.03, y + 0.03, size)

    canvas = bevel(canvas, front, max(2, int(size / 260)), 0.38, 0.45, size / 800.0)
    caps = ImageChops.multiply(corners(size, 0.172), front)
    canvas = inlay(canvas, caps, top, bottom, size)
    studs = blank(size)
    draw = ImageDraw.Draw(studs)
    for x, y in ((SPINE + 0.047, top + 0.043), (right - 0.043, top + 0.043), (SPINE + 0.047, bottom - 0.043), (right - 0.043, bottom - 0.043)):
        radius = 0.0165
        draw.ellipse([(x - radius) * size, (y - radius) * size, (x + radius) * size, (y + radius) * size], fill=255)
    paint(canvas, (70, 36, 8), grow(studs, size / 420.0), 0.8)
    canvas.paste(vertical(size, top * size, bottom * size, [(0.0, (255, 246, 206)), (1.0, (214, 160, 76))]), (0, 0), studs)
    canvas = bevel(canvas, studs, max(1, int(size / 500)), 0.7, 0.55, size / 1300.0)
    alpha = ImageChops.lighter(alpha, front)

    outline = grow(alpha, size / 260.0)
    picture = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    picture.paste((22, 6, 8, 255), (0, 0), blur(outline, size / 1200.0))
    picture.paste(canvas, (0, 0), alpha)
    return picture


def round_icon(size, bold=1.0, radius=0.335, ember=0.7):
    big = int(size / (2.0 * radius))
    art = cover_art(big, bold, ember)
    left = int((MIDDLE - radius) * big)
    top = int((0.476 - radius) * big)
    icon = art.crop((left, top, left + size, top + size))
    rim = ImageChops.subtract(circle(size, size / 2.0, size / 2.0, size / 2.0), blur(circle(size, size / 2.0, size / 2.0, size * 0.455), size / 30.0))
    paint(icon, (20, 2, 6), rim, 0.7)
    icon = icon.convert("RGBA")
    icon.putalpha(circle(size, size / 2.0, size / 2.0, size / 2.0 - size / 400.0))
    return icon


def sheet(full, icon, small_full, small_icon, path):
    width, height = 1360, 760
    board = Image.new("RGBA", (width, height), (27, 27, 27, 255))
    ImageDraw.Draw(board).rectangle([680, 0, width, height], fill=(232, 228, 220, 255))
    board.alpha_composite(fit(full, 400), (40, 40))
    board.alpha_composite(fit(full, 400), (720, 40))
    for row, (large, small) in enumerate(((full, small_full), (icon, small_icon))):
        x = 40
        for size in (128, 64, 48, 32, 24, 20):
            picture = fit(large if size > 64 else small, size)
            board.alpha_composite(picture, (x, 480 + row * 140))
            board.alpha_composite(picture, (x + 680, 480 + row * 140))
            x += size + 22
    board.convert("RGB").save(path)


def main():
    os.makedirs(OUT, exist_ok=True)
    full = book(2048)
    small_full = book(1024, 1.28, 0.55)
    icon = round_icon(1024, 1.15, 0.36, 0.7)
    small_icon = round_icon(1024, 1.58, 0.36, 0.5)
    for size in (1024, 400):
        fit(full, size).save(os.path.join(OUT, "logo-%d.png" % size))
    os.makedirs(os.path.join(ROOT, "dist"), exist_ok=True)
    sheet(full, icon, small_full, small_icon, os.path.join(ROOT, "dist", "logo-preview.png"))
    media = os.path.join(ADDON, "Media")
    save_tga(fit(small_full, 64), os.path.join(media, "Logo64.tga"))
    save_tga(fit(small_icon, 64), os.path.join(media, "Icon64.tga"))
    save_tga(fit(icon, 128), os.path.join(media, "Icon128.tga"))
    print("logo written to", OUT, "and", media)


if __name__ == "__main__":
    main()
