"""KALK reklám – 9:16 renderelő.

A telefonos jelenetek VALÓDI KALK-képernyőképekből készülnek (docs/kepek), perspektivikusan forgatott,
fotószerű iPhone-keretben; a hangulatklipek (klipek/*.mp4) Picsart AI-ból jönnek.
A képkockák csövön mennek az ffmpeg-be (nincs ideiglenes PNG-tenger a lemezen).

Futtatás:  .venv/bin/python video/render.py   (a marketing mappából)
"""
import json
import math
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent
KEPEK = ROOT.parent.parent / "docs" / "kepek"
W, H, FPS = 1080, 1920, 30
FONT = "/System/Library/Fonts/SFNS.ttf"
ACCENT = (255, 90, 31)


# ---------- betűk ----------

def font(size, weight="Semibold"):
    f = ImageFont.truetype(FONT, size)
    try:
        f.set_variation_by_name(weight)
    except Exception:
        pass
    return f


def ease(t):  # easeInOutCubic
    t = max(0.0, min(1.0, t))
    return 4 * t * t * t if t < 0.5 else 1 - (-2 * t + 2) ** 3 / 2


def ease_out(t):
    t = max(0.0, min(1.0, t))
    return 1 - (1 - t) ** 3


# ---------- telefon textúrák ----------

PW, PH = 860, 1840          # telefon előlap (px a textúrán)
R_BODY, RIM, BEZEL = 150, 12, 20


def rounded_mask(size, r):
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size[0] - 1, size[1] - 1], r, fill=255)
    return m


def prep_screen(path):
    """Mac-ablakos képernyőképből iPhone-képernyő: címsor levágva, fölé iOS státuszsor + Dynamic Island."""
    src = Image.open(path).convert("RGB")
    sw, sh = src.size
    crop_top = int(sh * 0.052)          # a Mac-ablak közlekedési lámpái
    src = src.crop((0, crop_top, sw, sh))
    scr_w = PW - 2 * (RIM + BEZEL)
    scr_h = PH - 2 * (RIM + BEZEL)
    status_h = int(scr_h * 0.055)
    bg = src.getpixel((sw // 2, 4))
    canvas = Image.new("RGB", (scr_w, scr_h), bg)
    body_h = scr_h - status_h
    scaled = src.resize((scr_w, int(src.height * scr_w / src.width)), Image.LANCZOS)
    canvas.paste(scaled.crop((0, 0, scr_w, min(body_h, scaled.height))), (0, status_h))
    d = ImageDraw.Draw(canvas)
    lum = sum(bg) / 3
    ink = (20, 20, 22) if lum > 128 else (245, 245, 245)
    d.text((70, status_h * 0.28), "9:41", font=font(34, "Semibold"), fill=ink)
    # akkumulátor + jel
    bx, by = scr_w - 120, int(status_h * 0.36)
    d.rounded_rectangle([bx, by, bx + 52, by + 24], 7, outline=ink, width=3)
    d.rounded_rectangle([bx + 5, by + 5, bx + 40, by + 19], 4, fill=ink)
    for i in range(4):
        hgt = 8 + i * 5
        d.rounded_rectangle([bx - 70 + i * 13, by + 24 - hgt, bx - 62 + i * 13, by + 24], 2, fill=ink)
    # Dynamic Island
    iw, ih = 250, 72
    d.rounded_rectangle([(scr_w - iw) // 2, 22, (scr_w + iw) // 2, 22 + ih], ih // 2, fill=(0, 0, 0))
    return canvas


def phone_front(screen):
    """Fotószerű előlap: titán perem, fekete keret, képernyő, üvegcsillanás."""
    img = Image.new("RGBA", (PW, PH), (0, 0, 0, 0))
    # titán perem (függőleges színátmenet)
    rim = Image.new("RGB", (PW, PH))
    grad = np.linspace(0, 1, PH)[:, None]
    c1, c2 = np.array([92, 92, 98]), np.array([38, 38, 42])
    arr = (c1 * (1 - grad) + c2 * grad)[:, None, :].repeat(PW, axis=1).astype(np.uint8)
    rim = Image.fromarray(arr.reshape(PH, PW, 3))
    img.paste(rim, (0, 0), rounded_mask((PW, PH), R_BODY))
    # fekete keret
    inner = Image.new("RGB", (PW - 2 * RIM, PH - 2 * RIM), (6, 6, 8))
    img.paste(inner, (RIM, RIM), rounded_mask(inner.size, R_BODY - RIM))
    # képernyő
    s = screen.resize((PW - 2 * (RIM + BEZEL), PH - 2 * (RIM + BEZEL)), Image.LANCZOS)
    img.paste(s, (RIM + BEZEL, RIM + BEZEL), rounded_mask(s.size, R_BODY - RIM - BEZEL))
    # vékony fényes élcsík a peremen
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([1, 1, PW - 2, PH - 2], R_BODY, outline=(170, 170, 178, 160), width=2)
    return img


def phone_back():
    img = Image.new("RGBA", (PW, PH), (0, 0, 0, 0))
    grad = np.linspace(0, 1, PH)[:, None]
    c1, c2 = np.array([58, 56, 54]), np.array([24, 23, 22])
    arr = (c1 * (1 - grad) + c2 * grad)[:, None, :].repeat(PW, axis=1).astype(np.uint8)
    img.paste(Image.fromarray(arr.reshape(PH, PW, 3)), (0, 0), rounded_mask((PW, PH), R_BODY))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([1, 1, PW - 2, PH - 2], R_BODY, outline=(150, 150, 156, 170), width=3)
    # kameramodul (márkajelzés nélkül)
    d.rounded_rectangle([54, 54, 54 + 330, 54 + 330], 80, fill=(34, 33, 32), outline=(90, 90, 94), width=3)
    for cx, cy in [(140, 140), (140, 300), (290, 220)]:
        d.ellipse([cx - 62, cy - 62, cx + 62, cy + 62], fill=(14, 14, 16), outline=(70, 70, 74), width=6)
        d.ellipse([cx - 26, cy - 26, cx + 26, cy + 26], fill=(28, 36, 52))
    return img


# ---------- perspektíva ----------

def find_coeffs(dst, src):
    """PIL PERSPECTIVE együtthatók: a kimeneti (dst) pontokból a forrás (src) pontokba."""
    A, B = [], []
    for (x, y), (u, v) in zip(dst, src):
        A.append([x, y, 1, 0, 0, 0, -u * x, -u * y]); B.append(u)
        A.append([0, 0, 0, x, y, 1, -v * x, -v * y]); B.append(v)
    return np.linalg.solve(np.array(A, float), np.array(B, float)).tolist()


def project(x, y, z, cx, cy, f=2600):
    s = f / (f + z)
    return cx + x * s, cy + y * s


def render_phone(frame, front, back, angle_deg, scale=0.62, cx=W / 2, cy=H / 2 + 40, tilt=0.0):
    """Y-tengely körül forgatott telefon perspektívával, oldalél-vastagsággal, tükörképpel."""
    a = math.radians(angle_deg)
    hw, hh = PW * scale / 2, PH * scale / 2
    thick = 70 * scale
    showing_front = math.cos(a) >= 0
    tex = front if showing_front else back

    def corners(zoff):
        pts = []
        for (x, y) in [(-hw, -hh), (hw, -hh), (hw, hh), (-hw, hh)]:
            xr = x * math.cos(a) - zoff * math.sin(a)
            zr = x * math.sin(a) + zoff * math.cos(a)
            yr = y + x * tilt
            pts.append(project(xr, yr, zr, cx, cy))
        return pts

    front_pts = corners(-thick / 2)
    back_pts = corners(thick / 2)
    face = front_pts if showing_front else [back_pts[1], back_pts[0], back_pts[3], back_pts[2]]

    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # lekerekített fémvastagság: a test sziluettje több mélységi rétegben (hátulról előre)
    if abs(math.sin(a)) > 0.03:
        n = 8
        zs = [(-thick / 2) + thick * i / (n - 1) for i in range(n)]
        zs.sort(key=lambda z: -(z * math.cos(a)))  # a kamerától legtávolabbi először
        sw, sh = SILHOUETTE.size
        for i, z in enumerate(zs):
            pts = corners(z)
            if not showing_front:
                pts = [pts[1], pts[0], pts[3], pts[2]]
            co = find_coeffs(pts, [(0, 0), (sw, 0), (sw, sh), (0, sh)])
            sil = SILHOUETTE.transform((W, H), Image.PERSPECTIVE, co, Image.BILINEAR)
            shade = 0.55 + 0.45 * (i / (n - 1))
            arr = np.array(sil)
            arr[..., :3] = (arr[..., :3].astype(np.float32) * shade).astype(np.uint8)
            layer = Image.alpha_composite(layer, Image.fromarray(arr))
    # előlap / hátlap
    tw, th = tex.size
    coeffs = find_coeffs(face, [(0, 0), (tw, 0), (tw, th), (0, th)])
    warped = tex.transform((W, H), Image.PERSPECTIVE, coeffs, Image.BICUBIC)
    layer = Image.alpha_composite(layer, warped)

    # üvegcsillanás: forgással vándorló átlós fénycsík
    if showing_front:
        sheen = Image.new("L", (W, H), 0)
        sd = ImageDraw.Draw(sheen)
        off = (angle_deg / 40.0) * 500
        sd.polygon([(cx - 700 + off, 0), (cx - 520 + off, 0), (cx + 200 + off, H), (cx + 20 + off, H)], fill=38)
        sheen = sheen.filter(ImageFilter.GaussianBlur(40))
        face_mask = Image.new("L", (W, H), 0)
        ImageDraw.Draw(face_mask).polygon(face, fill=255)
        sheen = Image.fromarray((np.array(sheen, float) * np.array(face_mask, float) / 255).astype(np.uint8))
        white = Image.new("RGBA", (W, H), (255, 255, 255, 0))
        white.putalpha(sheen)
        layer = Image.alpha_composite(layer, white)

    # tükörkép a „padlón”
    bottom = max(p[1] for p in front_pts + back_pts)
    refl = layer.transpose(Image.FLIP_TOP_BOTTOM)
    shift = int(2 * bottom - H)
    refl = refl.transform((W, H), Image.AFFINE, (1, 0, 0, 0, 1, -shift + 18), Image.BILINEAR)
    fade = np.zeros((H, W), float)
    rows = np.arange(H)
    start = int(bottom + 18)
    fade[start:, :] = np.clip(0.22 * (1 - (rows[start:] - start) / 380.0), 0, 0.22)[:, None]
    ra = np.array(refl, float)
    ra[..., 3] *= fade
    frame = Image.alpha_composite(frame, Image.fromarray(ra.astype(np.uint8)))

    # lágy árnyék / fény a telefon alatt
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([cx - hw * 1.1, bottom - 30, cx + hw * 1.1, bottom + 50], fill=(0, 0, 0, 150))
    frame = Image.alpha_composite(frame, glow.filter(ImageFilter.GaussianBlur(30)))
    return Image.alpha_composite(frame, layer)


# ---------- háttér, felirat, logó ----------

def studio_bg(glow=1.0):
    y, x = np.mgrid[0:H, 0:W]
    d = np.sqrt(((x - W / 2) / W) ** 2 + ((y - H * 0.46) / H) ** 2)
    base = np.clip(1 - d * 1.6, 0, 1)
    r = 8 + 30 * base * glow
    g = 7 + 14 * base * glow
    b = 7 + 8 * base * glow
    arr = np.stack([r, g, b, np.full_like(r, 255)], -1).astype(np.uint8)
    return Image.fromarray(arr, "RGBA")


BG = None
END_BG = None


def _silhouette():
    sil = Image.new("RGBA", (PW, PH), (0, 0, 0, 0))
    grad = np.linspace(0, 1, PW)[None, :]
    c1, c2 = np.array([150, 150, 158]), np.array([70, 70, 76])
    col = (c1 * (1 - np.abs(grad - 0.5) * 2)[..., None] + c2 * (np.abs(grad - 0.5) * 2)[..., None])
    arr = np.repeat(col, PH, axis=0).astype(np.uint8)
    sil.paste(Image.fromarray(arr, "RGB"), (0, 0), rounded_mask((PW, PH), R_BODY))
    return sil


SILHOUETTE = None


def caption(frame, text, t_in, t, y=1640, size=58, sub=None):
    """Prémium felirat: lágy beúszás alulról, áttűnés."""
    if t < t_in:
        return frame
    k = ease_out((t - t_in) / 0.6)
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    f = font(size, "Semibold")
    tw = d.textlength(text, font=f)
    dy = (1 - k) * 30
    d.text(((W - tw) / 2, y + dy), text, font=f, fill=(255, 255, 255, int(255 * k)))
    if sub:
        f2 = font(34, "Regular")
        sw = d.textlength(sub, font=f2)
        d.text(((W - sw) / 2, y + size + 22 + dy), sub, font=f2, fill=(200, 200, 205, int(220 * k)))
    # olvashatóság: finom sötét sáv mögé
    shade = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shade).rectangle([0, y - 120, W, H], fill=(0, 0, 0, int(110 * k)))
    shade = shade.filter(ImageFilter.GaussianBlur(60))
    frame = Image.alpha_composite(frame, shade)
    return Image.alpha_composite(frame, layer)


def kalk_mark(frame, cx, cy, size, slide=0.0, alpha=1.0):
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    h = size * 0.118
    bw = size * 0.5
    a = int(255 * alpha)
    x0 = cx - size / 2
    y0 = cy - size / 2
    tx = x0 + size * (0.215 + 0.03 * slide)
    bx = x0 + size * (0.285 - 0.03 * slide)
    d.rounded_rectangle([tx, y0 + size * 0.327, tx + bw, y0 + size * 0.327 + h], h / 2, fill=(245, 241, 234, a))
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(glow).rounded_rectangle([bx, y0 + size * 0.555, bx + bw, y0 + size * 0.555 + h], h / 2, fill=ACCENT + (int(a * 0.7),))
    layer = Image.alpha_composite(layer, glow.filter(ImageFilter.GaussianBlur(size * 0.05)))
    ImageDraw.Draw(layer).rounded_rectangle([bx, y0 + size * 0.555, bx + bw, y0 + size * 0.555 + h], h / 2, fill=ACCENT + (a,))
    return Image.alpha_composite(frame, layer)


# ---------- AI-klip olvasó ----------

class Clip:
    def __init__(self, path):
        self.p = subprocess.Popen(
            ["ffmpeg", "-v", "error", "-i", str(path), "-vf", f"scale={W}:{H}:force_original_aspect_ratio=increase,crop={W}:{H},fps={FPS}",
             "-f", "rawvideo", "-pix_fmt", "rgba", "-"], stdout=subprocess.PIPE)
        self.last = None

    def next(self):
        buf = self.p.stdout.read(W * H * 4)
        if len(buf) == W * H * 4:
            self.last = Image.frombuffer("RGBA", (W, H), buf, "raw", "RGBA", 0, 1).copy()
        return self.last


_yy, _xx = np.mgrid[0:H, 0:W]
_VIG = np.clip(1 - 0.45 * (((_xx - W / 2) / (W * 0.75)) ** 2 + ((_yy - H / 2) / (H * 0.75)) ** 2), 0.45, 1)
_GRADE = (_VIG[..., None] * np.array([0.88 * 1.04, 0.88, 0.88 * 0.95])).astype(np.float32)


def grade(img):
    """Egységes, mozis színkezelés az AI-klipekre: kicsit sötétebb, melegebb, vignetta."""
    a = np.asarray(img).astype(np.float32)
    a[..., :3] *= _GRADE
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


# ---------- főprogram ----------

def main():
    plan = json.loads((ROOT / "timeline.json").read_text())
    global BG, END_BG, SILHOUETTE
    SILHOUETTE = _silhouette()
    BG = studio_bg()
    END_BG = studio_bg(glow=1.2)
    screens = {k: phone_front(prep_screen(KEPEK / v)) for k, v in plan["screens"].items()}
    back = phone_back()
    out = ROOT / "build" / "video_nohang.mp4"
    enc = subprocess.Popen(
        ["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgba", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-",
         "-c:v", "libx264", "-preset", "medium", "-crf", "17", "-pix_fmt", "yuv420p", str(out)], stdin=subprocess.PIPE)

    total = plan["total"]
    clips = {}
    prev_frame = None
    for n in range(int(total * FPS)):
        t = n / FPS
        seg = next(s for s in plan["segments"] if s["start"] <= t < s["end"])
        lt = t - seg["start"]
        dur = seg["end"] - seg["start"]
        kind = seg["kind"]

        if kind == "clip":
            if seg["file"] not in clips:
                clips[seg["file"]] = Clip(ROOT / "klipek" / seg["file"])
            fr = grade(clips[seg["file"]].next())
        elif kind == "phone":
            fr = BG.copy()
            a0, a1 = seg["angle"]
            ang = a0 + (a1 - a0) * ease(lt / dur)
            scr = screens[seg["screen"]]
            if seg.get("from_screen") and lt < 0.5:
                # képernyőváltás: áttűnés
                k = lt / 0.5
                scr = Image.blend(screens[seg["from_screen"]], scr, k)
            sc = seg.get("scale", 0.62)
            if seg.get("rise"):
                k = ease_out(lt / 1.6)
                sc *= 0.82 + 0.18 * k
                fr = render_phone(fr, scr, back, ang, scale=sc, cy=H / 2 + 40 + (1 - k) * 260)
                dark = Image.new("RGBA", (W, H), (0, 0, 0, int(255 * (1 - min(1, lt / 1.0)))))
                fr = Image.alpha_composite(fr, dark)
            else:
                fr = render_phone(fr, scr, back, ang, scale=sc)
            if seg.get("title"):
                ti = seg.get("title_in", 1.4)
                if lt >= ti:
                    k = ease_out((lt - ti) / 0.9)
                    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
                    d = ImageDraw.Draw(layer)
                    f = font(120, "Bold")
                    tw = d.textlength(seg["title"], font=f)
                    d.text(((W - tw) / 2, 150 + (1 - k) * 20), seg["title"], font=f, fill=(255, 255, 255, int(255 * k)))
                    fr = Image.alpha_composite(fr, layer)
        elif kind == "end":
            fr = END_BG.copy()
            k = ease_out(lt / 1.2)
            fr = kalk_mark(fr, W / 2, H / 2 - 230, 360, slide=1 - k, alpha=k)
            d = ImageDraw.Draw(fr)
            f = font(150, "Bold")
            tw = d.textlength("KALK", font=f)
            d.text(((W - tw) / 2, H / 2 - 20), "KALK", font=f, fill=(255, 255, 255, int(255 * ease_out((lt - 0.4) / 1.0))))
            for i, (txt, sz, col, yy) in enumerate([
                ("iPhone  ·  Mac", 44, (220, 220, 225), H / 2 + 170),
                ("Számológép éttermeknek, vállalkozóknak, utazóknak.", 32, (150, 150, 158), H / 2 + 250),
            ]):
                kk = ease_out((lt - 0.9 - i * 0.3) / 0.9)
                ff = font(sz, "Medium" if i == 0 else "Regular")
                w2 = d.textlength(txt, font=ff)
                d.text(((W - w2) / 2, yy), txt, font=ff, fill=col + (int(255 * kk),))
        else:
            fr = BG.copy()

        for c in seg.get("captions", []):
            fr = caption(fr, c["text"], c["at"], lt, sub=c.get("sub"))

        # vágások: rövid áttűnés a szegmensek elején (kivéve az elsőt)
        if prev_frame is not None and lt < 0.25 and seg.get("xfade", True):
            fr = Image.blend(prev_frame, fr, lt / 0.25)
        # kezdeti és záró elsötétítés
        if t < 0.6:
            fr = Image.blend(Image.new("RGBA", (W, H), (0, 0, 0, 255)), fr, t / 0.6)
        if t > total - 0.8:
            fr = Image.blend(fr, Image.new("RGBA", (W, H), (0, 0, 0, 255)), (t - (total - 0.8)) / 0.8)

        enc.stdin.write(fr.tobytes())
        if lt >= dur - 1 / FPS:
            prev_frame = fr
        if n % 60 == 0:
            print(f"{t:5.1f}s / {total}s", file=sys.stderr, flush=True)

    enc.stdin.close()
    enc.wait()
    print("kész:", out)


if __name__ == "__main__":
    main()
