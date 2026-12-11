# Draws the app icon. Needs Pillow (pip install pillow).
# Usage: python3 tools/make_icon.py App/Assets.xcassets/AppIcon.appiconset/AppIcon.png
import sys
from PIL import Image, ImageDraw, ImageFilter

K = 4                      # draw 4x larger, then shrink, for smooth edges
S = 1024 * K
def s(v): return int(v * K)

def vgrad(size, top, bottom):
    """Vertical gradient image."""
    g = Image.linear_gradient("L").resize(size)
    return Image.composite(Image.new("RGB", size, bottom), Image.new("RGB", size, top), g)

def diag_disc(box, light, dark):
    """A disc lit from the top-left, as an RGBA layer the size of the canvas."""
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    big = Image.linear_gradient("L").resize((w * 2, h * 2)).rotate(-45)
    g = big.crop((w // 2, h // 2, w // 2 + w, h // 2 + h))
    face = Image.composite(Image.new("RGB", (w, h), dark), Image.new("RGB", (w, h), light), g)
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).ellipse([0, 0, w - 1, h - 1], fill=255)
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    layer.paste(face, (x0, y0), mask)
    return layer

def shadow(img, box, radius, offset, alpha, ellipse=True):
    m = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(m)
    b = [box[0], box[1] + offset, box[2], box[3] + offset]
    (d.ellipse if ellipse else d.rectangle)(b, fill=alpha)
    m = m.filter(ImageFilter.GaussianBlur(radius))
    img.paste((0, 0, 0), (0, 0), m)

img = vgrad((S, S), (34, 34, 38), (10, 10, 12)).convert("RGBA")

# Arrow pad
cx, cy, r = 512, 470, 300
pad = [s(cx - r), s(cy - r), s(cx + r), s(cy + r)]
shadow(img, pad, s(40), s(24), 200)
img.alpha_composite(diag_disc(pad, (96, 96, 102), (40, 40, 44)))
ring = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(ring).ellipse(pad, outline=(255, 255, 255, 34), width=s(3))
img.alpha_composite(ring)
d = ImageDraw.Draw(img)

# Sunken OK button
ok = [s(cx - 118), s(cy - 118), s(cx + 118), s(cy + 118)]
d.ellipse(ok, fill=(8, 8, 10, 255))
inner = [s(cx - 96), s(cy - 96), s(cx + 96), s(cy + 96)]
img.alpha_composite(diag_disc(inner, (60, 60, 64), (20, 20, 22)))
d = ImageDraw.Draw(img)

# Dot arrows
for dx, dy in [(0, -1), (0, 1), (-1, 0), (1, 0)]:
    x, y = cx + dx * 210, cy + dy * 210
    d.ellipse([s(x - 16), s(y - 16), s(x + 16), s(y + 16)], fill=(245, 245, 245, 255))

# Four colored dots, like a remote's app buttons
colors = [(232, 52, 64), (52, 196, 90), (66, 110, 240), (245, 184, 40)]
for i, c in enumerate(colors):
    x = 512 + (i - 1.5) * 130
    y = 868
    d.ellipse([s(x - 30), s(y - 30), s(x + 30), s(y + 30)], fill=c + (255,))

img.convert("RGB").resize((1024, 1024), Image.LANCZOS).save(sys.argv[1])
