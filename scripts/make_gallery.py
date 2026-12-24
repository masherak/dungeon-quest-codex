import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paths import CACHE, ROOT
from release import facts, gallery

WIDTH, HEIGHT = 1920, 1080
GOLD = (247, 211, 116)
LIGHT = (231, 221, 203)
DIM = (176, 161, 138)
BRONZE = (158, 112, 56)
PALATINO = "/System/Library/Fonts/Palatino.ttc"
OPTIMA = "/System/Library/Fonts/Optima.ttc"
LEFT, COLUMN = 64, 430
SHOT_LEFT, SHOT_RIGHT, SHOT_TOP, SHOT_BOTTOM = 520, 1872, 70, 1010


def font(path, size, index):
    return ImageFont.truetype(path, size, index=index)


def gradient(size, top, bottom):
    base = Image.linear_gradient("L").resize(size)
    return Image.composite(Image.new("RGB", size, bottom), Image.new("RGB", size, top), base)


def glow(canvas, center, radius, color, strength):
    spot = Image.radial_gradient("L").resize((radius * 2, radius * 2), Image.BICUBIC)
    spot = ImageChops.invert(spot).point(lambda v: int(max(0, v - 75) * strength))
    mask = Image.new("L", canvas.size, 0)
    mask.paste(spot, (center[0] - radius, center[1] - radius))
    canvas.paste(Image.new("RGB", canvas.size, color), (0, 0), mask)


def bricks(canvas):
    lines = Image.new("L", canvas.size, 0)
    draw = ImageDraw.Draw(lines)
    height, width = 72, 168
    for row in range(HEIGHT // height + 2):
        y = row * height
        draw.line((0, y, WIDTH, y), fill=26, width=2)
        start = -(width // 2) if row % 2 else 0
        for x in range(start, WIDTH + width, width):
            draw.line((x, y, x, y + height), fill=26, width=2)
    lines = lines.filter(ImageFilter.GaussianBlur(1.2))
    canvas.paste(Image.new("RGB", canvas.size, (0, 0, 0)), (0, 0), lines.point(lambda v: min(255, v * 4)))
    shifted = ImageChops.offset(lines, 0, 2)
    canvas.paste(Image.new("RGB", canvas.size, (120, 92, 62)), (0, 0), shifted)


def background():
    canvas = gradient((WIDTH, HEIGHT), (44, 33, 25), (16, 12, 10))
    bricks(canvas)
    glow(canvas, (170, 190), 640, (168, 58, 34), 0.5)
    glow(canvas, (1250, 560), 1000, (92, 62, 34), 0.45)
    draw = ImageDraw.Draw(canvas)
    draw.rectangle((14, 14, WIDTH - 15, HEIGHT - 15), outline=BRONZE, width=3)
    draw.rectangle((21, 21, WIDTH - 22, HEIGHT - 22), outline=(70, 50, 28), width=1)
    return canvas


def cut(shot):
    part = shot.convert("RGB")
    marked = part.copy()
    marker = (255, 0, 255)
    width, height = marked.size
    for point in ((0, 0), (width - 1, 0), (0, height - 1), (width - 1, height - 1)):
        if marked.getpixel(point) != marker:
            ImageDraw.floodfill(marked, point, marker, thresh=20)
    channels = [channel.point(lambda v, want=want: 255 if v == want else 0) for channel, want in zip(marked.split(), marker)]
    outside = ImageChops.multiply(ImageChops.multiply(channels[0], channels[1]), channels[2])
    alpha = ImageChops.invert(outside).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.8))
    part.putalpha(alpha)
    return part


def place(canvas, picture, area):
    left, top, right, bottom = area
    scale = min((right - left) / picture.width, (bottom - top) / picture.height)
    size = (round(picture.width * scale), round(picture.height * scale))
    picture = picture.resize(size, Image.LANCZOS)
    x = left + (right - left - size[0]) // 2
    y = top + (bottom - top - size[1]) // 2
    shadow = Image.new("L", canvas.size, 0)
    shadow.paste(picture.getchannel("A"), (x, y + 16))
    shadow = shadow.filter(ImageFilter.GaussianBlur(26)).point(lambda v: int(v * 0.8))
    canvas.paste(Image.new("RGB", canvas.size, (0, 0, 0)), (0, 0), shadow)
    canvas.paste(picture, (x, y), picture)
    return x, y, size


def wrap(draw, text, face, width):
    lines, line = [], ""
    for word in text.split():
        attempt = (line + " " + word).strip()
        if line and draw.textlength(attempt, font=face) > width:
            lines.append(line)
            line = word
        else:
            line = attempt
    return lines + [line]


def write(canvas, title, points):
    draw = ImageDraw.Draw(canvas)
    logo = Image.open(os.path.join(ROOT, "branding", "logo-1024.png")).convert("RGBA").resize((178, 178), Image.LANCZOS)
    canvas.paste(logo, (LEFT - 19, 92), logo)
    size = 62
    while True:
        face = font(PALATINO, size, 2)
        lines = wrap(draw, title, face, COLUMN)
        if max(draw.textlength(line, font=face) for line in lines) <= COLUMN and len(lines) <= 5:
            break
        size -= 2
    y = 306
    for line in lines:
        draw.text((LEFT + 2, y + 3), line, font=face, fill=(0, 0, 0))
        draw.text((LEFT, y), line, font=face, fill=GOLD)
        y += int(size * 1.16)
    y += 22
    draw.line((LEFT, y, LEFT + COLUMN - 20, y), fill=BRONZE, width=3)
    y += 30
    face = font(OPTIMA, 32, 0)
    for point in points:
        lines = wrap(draw, point, face, COLUMN - 34)
        cx, cy = LEFT + 9, y + 19
        draw.polygon(((cx, cy - 8), (cx + 8, cy), (cx, cy + 8), (cx - 8, cy)), fill=GOLD)
        for line in lines:
            draw.text((LEFT + 34, y), line, font=face, fill=LIGHT)
            y += 40
        y += 16
    if y > HEIGHT - 50:
        sys.exit("the text does not fit: " + title)


def main():
    target = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "dist", "gallery")
    shots = os.path.join(CACHE, "shots")
    plan = gallery(facts())
    os.makedirs(target, exist_ok=True)
    for page in plan["pages"]:
        canvas = background()
        shot = Image.open(os.path.join(shots, page["shot"]))
        picture = cut(shot)
        place(canvas, picture, (SHOT_LEFT, SHOT_TOP, SHOT_RIGHT, SHOT_BOTTOM))
        write(canvas, page["title"], page["points"])
        path = os.path.join(target, page["out"])
        canvas.save(path, optimize=True)
        print(path, os.path.getsize(path) // 1024, "KB")


main()
