"""Draws a Black Ledger screen to a picture, with the addon's own art and fonts, so its look can be checked without the
game. Colors, corners, sizes and places are the addon's own. The game's icons, buttons and text boxes are stand-ins.
Run: python3 tools/draw-addon.py officer warroom out.png [--lua "code run first"] [--all] [--scale 2]"""
import argparse, json, os, re, subprocess, sys, tempfile
from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDON = os.path.join(ROOT, "addon/UDLBlackLedger")
FONTS = {"Cinzel": ADDON + "/Fonts/Cinzel-SemiBold.ttf", "Crimson": ADDON + "/Fonts/CrimsonPro-Regular.ttf",
         "Metamorphous": ADDON + "/Fonts/Metamorphous-Regular.ttf", "Alegreya": ADDON + "/Fonts/AlegreyaSans-Medium.ttf",
         "game": "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf"}
WHO = {"recruit": "Bone", "squire": "Vigil", "knight": "Morth", "officer": "Rumor", "archlich": "Grave"}

ap = argparse.ArgumentParser()
ap.add_argument("rank"); ap.add_argument("screen"); ap.add_argument("out")
ap.add_argument("--lua", default=""); ap.add_argument("--all", action="store_true"); ap.add_argument("--scale", type=float, default=1.5)
ap.add_argument("--practice", default="")
a = ap.parse_args()

def family(path):
    return next((k for k in FONTS if k in path), "game")

with tempfile.TemporaryDirectory() as tmp:
    wide = os.path.join(tmp, "wide.lua")
    with open(wide, "w") as f:
        f.write("return {")
        for name, path in FONTS.items():
            font = ImageFont.truetype(path, 1000)
            f.write(name + "={" + ",".join("[%d]=%.3f" % (i, font.getlength(chr(i)) / 1000) for i in range(32, 127)) + "},")
        f.write("}")
    boot = os.path.join(tmp, "boot.lua")
    with open(boot, "w") as f:
        q = lambda s: "[==[" + s + "]==]"
        f.write("print = function(...) io.stderr:write(table.concat({...}, ' '), '\\n') end\n")
        f.write("assert(loadfile('tests/addon/draw.lua'))(%s, %s, %s, %s, %s)" % (q(WHO[a.rank]), q(a.practice) if a.practice else "nil", q("" if a.screen == "-" else a.screen), q(wide), q(a.lua)))
    got = subprocess.run(["lua5.1", boot], cwd=ROOT, capture_output=True, text=True)
    if got.returncode: sys.exit(got.stderr[-3000:])
items = json.loads(got.stdout)
items.sort(key=lambda i: i["order"])

S = a.scale
if a.all:
    L, T, R, B = 0, 1080, 1920, 0
else:
    big = next(i["box"] for i in items if i["what"] == "window")
    L, T, R, B = big[0] - 26, big[1] + 26, big[2] + 26, big[3] - 26
img = Image.new("RGB", (int((R - L) * S), int((T - B) * S)), (38, 50, 48))
arts, fonts = {}, {}

def art(path):
    if path not in arts:
        p = path.split("UDLBlackLedger\\")[-1].replace("\\", "/")
        for end in ("", ".tga"):
            if os.path.isfile(os.path.join(ADDON, p + end)):
                arts[path] = Image.open(os.path.join(ADDON, p + end)).convert("RGBA"); break
        else: arts[path] = None
    return arts[path]

def box(i):
    l, t, r, b = i["box"] if isinstance(i, dict) else i
    return round((l - L) * S), round((T - t) * S), round((r - L) * S), round((T - b) * S)

def paste(layer, x, y, clip):
    if clip:
        cl, ct, cr, cb = box(clip)
        m = Image.new("L", layer.size, 0)
        if cr <= cl or cb <= ct: return
        ImageDraw.Draw(m).rectangle((cl - x, ct - y, cr - x - 1, cb - y - 1), fill=255)
        layer.putalpha(ImageChops.multiply(layer.getchannel("A"), m))
    img.paste(layer, (x, y), layer)

def rgba(c, alpha):
    c = [1 if v is None else v for v in c] + [1] * 4
    return tuple(int(max(0, min(1, v)) * 255) for v in c[:3]) + (int(max(0, min(1, c[3] * alpha)) * 255),)

def words(i, text, size, fam, color, h, v, wrap):
    key = (fam, round(size * S)); font = fonts.setdefault(key, ImageFont.truetype(FONTS[fam], key[1]))
    x0, y0, x1, y1 = box(i)
    width = x1 - x0
    lines = []
    text = re.sub(r"\|cnIQ4:", "|cffa335ee", re.sub(r"\|H.*?\|h(.*?)\|h", r"\1", text))   # an item link shows its name alone
    for raw in text.split("\n"):
        runs, col = [], None
        for part in re.split(r"(\|c[0-9a-fA-F]{8}|\|r|\|T.*?\|t)", raw):
            if part.startswith("|c") and len(part) == 10: col = tuple(int(part[k:k + 2], 16) for k in (4, 6, 8))
            elif part == "|r": col = None
            elif part.startswith("|T"): runs.append(("[]", (130, 110, 80)))
            elif part: runs += [(w, col) for w in re.findall(r"\s+|\S+", part.replace("||", "|"))]
        line, used = [], 0
        for w, col in runs:
            n = font.getlength(w)
            if wrap and used + n > width + 3 * S and line and w.strip(): lines.append(line); line, used = [], 0
            line.append((w, col, n)); used += n
        lines.append(line)
    step = size * 1.2 * S
    total = step * len(lines)
    y = y0 if v == "TOP" else y1 - total if v == "BOTTOM" else (y0 + y1 - total) / 2
    layer = Image.new("RGBA", (img.width, max(1, int(total) + 8)), (0, 0, 0, 0)); d = ImageDraw.Draw(layer)
    for n, line in enumerate(lines):
        used = sum(w[2] for w in line)
        x = x0 if h == "LEFT" else x1 - used if h == "RIGHT" else (x0 + x1 - used) / 2
        for w, col, wide in line:
            c = (col + (color[3],)) if col else color
            d.text((x + 1, n * step + 1), w, font=font, fill=(0, 0, 0, c[3])); d.text((x, n * step), w, font=font, fill=c); x += wide
    paste(layer, 0, int(y), i.get("clip"))

for i in items:
    x0, y0, x1, y1 = box(i)
    w, h = x1 - x0, y1 - y0
    if w <= 0 and i["what"] != "text" or i["alpha"] <= 0: continue
    if i["what"] == "tex":
        w, h = max(1, w), max(1, h)
        if w > 4000 or h > 20000 or not i["path"]: continue
        c = rgba(i["color"], i["alpha"])
        if c[3] == 0: continue
        pic = art(i["path"]) if "UDLBlackLedger" in i["path"] else None
        if pic:
            u = [v if v is not None else d for v, d in zip((i["coord"] + [0, 1, 0, 1])[:4], (0, 1, 0, 1))]
            # A piece cut from one column or one row of the picture is stretched from it.
            bx = [u[0] * pic.width, u[2] * pic.height, u[1] * pic.width, u[3] * pic.height]
            if u[1] == u[0]: bx[0], bx[2] = max(0, bx[0] - .5), min(pic.width, bx[0] + .5)
            if u[3] == u[2]: bx[1], bx[3] = max(0, bx[1] - .5), min(pic.height, bx[1] + .5)
            part = pic.resize((w, h), Image.BILINEAR, box=tuple(bx)) if bx[2] > bx[0] and bx[3] > bx[1] else pic.resize((w, h))
            part = ImageChops.multiply(part, Image.new("RGBA", (w, h), c))
        elif i["path"] == "solid" or "WHITE8" in i["path"]: part = Image.new("RGBA", (w, h), c)
        else:
            # A game icon: a stand-in.
            part = Image.new("RGBA", (w, h), (92, 74, 52, c[3])); ImageDraw.Draw(part).rectangle((0, 0, w - 1, h - 1), outline=(20, 16, 12, c[3]))
        paste(part, x0, y0, i.get("clip"))
    elif i["what"] == "text":
        words(i, i["text"], i["size"], family(i["font"]), rgba(i["color"], i["alpha"]), i["h"], i["v"], i["wrap"])
    elif i["what"] == "words":
        if i["switch"]: i["box"][2] -= 42
        words(i, i["text"], i["size"], "Alegreya", tuple(int(255 * v + .5) for v in i["color"][:3]) + (int(255 * i["alpha"]),), "RIGHT" if i["switch"] else "CENTER", "MIDDLE", False)
    elif i["what"] == "EditBox" and "InputBox" in i["template"]:
        if not i["skinned"]:
            part = Image.new("RGBA", (w, max(1, h)), (8, 8, 8, 200)); ImageDraw.Draw(part).rectangle((0, 0, w - 1, h - 1), outline=(120, 120, 120, 255)); paste(part, x0, y0, i.get("clip"))
        if i["text"]: words(i, i["text"], 14, "Alegreya", (255, 255, 255, 255), "LEFT", "MIDDLE", False)
    elif i["what"] == "CheckButton":
        part = Image.new("RGBA", (w, max(1, h)), (20, 18, 16, 255)); d = ImageDraw.Draw(part); d.rectangle((0, 0, w - 1, h - 1), outline=(150, 130, 90, 255))
        if i["checked"]: d.line((w * .2, h * .5, w * .45, h * .8, w * .85, h * .15), fill=(255, 210, 60, 255), width=3)
        paste(part, x0, y0, i.get("clip"))
img.save(a.out)
print(a.out, img.size, len(items), "pieces")
