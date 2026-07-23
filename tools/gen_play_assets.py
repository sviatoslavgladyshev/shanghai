"""
Generate Android Play Store assets:
  1. play_icon_512.png      — 512x512 app icon (same style as app_icon.png)
  2. play_feature_graphic.png — 1024x500 feature graphic
"""
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import os

OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "assets")
os.makedirs(OUT_DIR, exist_ok=True)

# ── Shared gradient helper ────────────────────────────────────────────────────
def make_gradient(w, h, c1=(0x66, 0x7E, 0xEA), c2=(0x76, 0x4B, 0xA2)):
    c1a = np.array(c1, dtype=np.float32)
    c2a = np.array(c2, dtype=np.float32)
    xx, yy = np.meshgrid(np.linspace(0, 1, w), np.linspace(0, 1, h))
    t = ((xx + yy) / 2)[..., np.newaxis]
    rgb = (c1a * (1 - t) + c2a * t).astype(np.uint8)
    rgba = np.concatenate([rgb, np.full((h, w, 1), 255, np.uint8)], axis=2)
    return Image.fromarray(rgba, "RGBA")

def draw_logo_bars(img, cx, cy, bar_h, gap, bar_w_top, bar_w_bot, radius):
    """Draw the two Ateno logo bars centred at (cx, cy)."""
    overlay = Image.new("RGBA", img.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)
    # Top bar (70% opacity)
    x0 = cx - bar_w_top / 2
    y0 = cy - gap / 2 - bar_h
    draw.rounded_rectangle([x0, y0, x0 + bar_w_top, y0 + bar_h],
                            radius=radius, fill=(255, 255, 255, int(0.70 * 255)))
    # Bottom bar (100% opacity)
    x0 = cx - bar_w_bot / 2
    y0 = cy + gap / 2
    draw.rounded_rectangle([x0, y0, x0 + bar_w_bot, y0 + bar_h],
                            radius=radius, fill=(255, 255, 255, 255))
    return Image.alpha_composite(img, overlay)

# ── 1. 512x512 app icon ───────────────────────────────────────────────────────
S = 512
s = S / 200.0
img = make_gradient(S, S)
img = draw_logo_bars(img,
    cx=S / 2, cy=S / 2,
    bar_h=36*s, gap=20*s,
    bar_w_top=100*s, bar_w_bot=124*s,
    radius=18*s)
icon_path = os.path.join(OUT_DIR, "play_icon_512.png")
img.save(icon_path)
print(f"Saved {icon_path}  {img.size}")

# ── 2. 1024x500 feature graphic ───────────────────────────────────────────────
W, H = 1024, 500
fg = make_gradient(W, H)

# Logo: scaled to ~90px tall, centred slightly above middle
logo_scale = 90 / (36 * 2 + 20)   # bar_h*2 + gap  → 90px total logo height
bar_h  = 36 * logo_scale
gap    = 20 * logo_scale
bar_w_top = 100 * logo_scale
bar_w_bot = 124 * logo_scale
radius = 18 * logo_scale

fg = draw_logo_bars(fg,
    cx=W / 2, cy=H / 2 - 28,
    bar_h=bar_h, gap=gap,
    bar_w_top=bar_w_top, bar_w_bot=bar_w_bot,
    radius=radius)

# "Ateno" wordmark below the logo bars
txt_overlay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
draw = ImageDraw.Draw(txt_overlay)

# Try system fonts; fall back to default
font = None
for candidate in [
    "/System/Library/Fonts/Supplemental/Futura.ttc",
    "/System/Library/Fonts/Helvetica.ttc",
    "/System/Library/Fonts/SFNSDisplay.ttf",
    "/System/Library/Fonts/SFNS.ttf",
]:
    if os.path.exists(candidate):
        try:
            font = ImageFont.truetype(candidate, 52)
            break
        except Exception:
            pass

text = "Ateno"
bbox = draw.textbbox((0, 0), text, font=font)
tw = bbox[2] - bbox[0]
th = bbox[3] - bbox[1]
tx = (W - tw) / 2 - bbox[0]
ty = H / 2 - 28 + (bar_h + gap) / 2 + gap + 16   # below bottom bar

draw.text((tx, ty), text, font=font, fill=(255, 255, 255, 230))

fg = Image.alpha_composite(fg, txt_overlay)

feat_path = os.path.join(OUT_DIR, "play_feature_graphic.png")
fg.save(feat_path)
print(f"Saved {feat_path}  {fg.size}")
