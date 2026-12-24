import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

BLACK = (0, 0, 0)


def ramp(stops, top=255.0):
    channels = ([], [], [])
    for value in range(256):
        t = min(1.0, value / top)
        for i in range(len(stops) - 1):
            p0, c0 = stops[i]
            p1, c1 = stops[i + 1]
            if t <= p1 or i == len(stops) - 2:
                k = 0.0 if p1 == p0 else max(0.0, min(1.0, (t - p0) / (p1 - p0)))
                for ch in range(3):
                    channels[ch].append(int(round(c0[ch] + (c1[ch] - c0[ch]) * k)))
                break
    return channels


def colorize(gray, stops, top=255.0):
    r, g, b = ramp(stops, top)
    return Image.merge("RGB", (gray.point(r), gray.point(g), gray.point(b)))


def vertical(size, y0, y1, stops):
    height = max(1, int(y1 - y0))
    base = Image.linear_gradient("L").resize((size, height), Image.BICUBIC)
    canvas = Image.new("L", (size, size), 0)
    canvas.paste(255, (0, int(y0) + height, size, size))
    canvas.paste(base, (0, int(y0)))
    return colorize(canvas, stops)


def blank(size):
    return Image.new("L", (size, size), 0)


def blur(mask, radius):
    return mask.filter(ImageFilter.GaussianBlur(radius))


def grow(mask, radius):
    return blur(mask, radius).point(lambda v: 255 if v > 26 else 0)


def paint(image, color, mask, opacity=1.0):
    image.paste(color, (0, 0), scaled(mask, opacity) if opacity < 1.0 else mask)


def light(image, color, mask, opacity=1.0):
    layer = Image.composite(Image.new("RGB", image.size, color), Image.new("RGB", image.size, BLACK), scaled(mask, opacity))
    return ImageChops.screen(image, layer)


def circle(size, cx, cy, radius):
    mask = blank(size)
    ImageDraw.Draw(mask).ellipse([cx - radius, cy - radius, cx + radius, cy + radius], fill=255)
    return mask


def noise(size, sigma, cell, softness):
    small = Image.effect_noise((max(8, size // cell), max(8, size // cell)), sigma)
    return small.resize((size, size), Image.BICUBIC).filter(ImageFilter.GaussianBlur(softness))


def textured(image, grain, amount):
    layer = Image.merge("RGB", (grain, grain, grain))
    return Image.blend(image, ImageChops.overlay(image, layer), amount)


def bevel(image, mask, distance, high, low, softness):
    up = ImageChops.subtract(mask, ImageChops.offset(mask, distance, distance))
    down = ImageChops.subtract(mask, ImageChops.offset(mask, -distance, -distance))
    image = light(image, (255, 244, 224), blur(up, softness), high)
    paint(image, (10, 6, 4), blur(down, softness), low)
    return image


def exclamation(size, cx, top, bottom, top_half, bottom_half, dot_y, dot_r):
    mask = blank(size)
    draw = ImageDraw.Draw(mask)
    draw.polygon([(cx - top_half, top + top_half * 0.55), (cx + top_half, top + top_half * 0.55), (cx + bottom_half, bottom), (cx - bottom_half, bottom)], fill=255)
    draw.ellipse([cx - top_half, top, cx + top_half, top + top_half * 1.1], fill=255)
    draw.ellipse([cx - bottom_half, bottom - bottom_half, cx + bottom_half, bottom + bottom_half], fill=255)
    draw.ellipse([cx - dot_r, dot_y - dot_r, cx + dot_r, dot_y + dot_r], fill=255)
    return mask


def fit(image, size):
    return image.resize((size, size), Image.LANCZOS)


def save_tga(image, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    image.save(path, format="TGA")


def scaled(mask, opacity):
    return mask.point(lambda v: int(v * opacity))
