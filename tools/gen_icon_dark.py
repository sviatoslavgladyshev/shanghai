"""
Generate a 1024x1024 Ateno app icon PNG for iOS dark mode.

Dark background: #1A0B2E (deep purple) → #0D0617 (near-black with purple tint)
Logo bars: white (same placement as light icon, centred)
  Top bar:    x=50  y=54   w=100  h=36  rx=18  alpha=70%
  Bottom bar: x=38  y=110  w=124  h=36  rx=18  alpha=100%
"""
import numpy as np
from PIL import Image, ImageDraw

SIZE = 1024
OUT  = "assets/app_icon_dark.png"

# ── Dark diagonal gradient #1A0B2E → #0D0617 ─────────────────────────────────
c1 = np.array([0x1A, 0x0B, 0x2E], dtype=np.float32)  # deep indigo-purple
c2 = np.array([0x0D, 0x06, 0x17], dtype=np.float32)  # near-black purple

xx, yy = np.meshgrid(np.linspace(0, 1, SIZE), np.linspace(0, 1, SIZE))
t = ((xx + yy) / 2)[..., np.newaxis]
bg_rgb  = (c1 * (1 - t) + c2 * t).astype(np.uint8)
bg_rgba = np.concatenate([bg_rgb, np.full((SIZE, SIZE, 1), 255, np.uint8)], axis=2)
img = Image.fromarray(bg_rgba, "RGBA")

# ── White logo bars ───────────────────────────────────────────────────────────
s = SIZE / 200.0  # scale: SVG viewBox 200x200 → 1024x1024

overlay = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
draw    = ImageDraw.Draw(overlay)

# Top bar  (semi-transparent)
draw.rounded_rectangle(
    [50*s, 54*s, (50+100)*s, (54+36)*s],
    radius=18*s,
    fill=(255, 255, 255, int(0.70 * 255)),
)
# Bottom bar  (fully opaque)
draw.rounded_rectangle(
    [38*s, 110*s, (38+124)*s, (110+36)*s],
    radius=18*s,
    fill=(255, 255, 255, 255),
)

img = Image.alpha_composite(img, overlay)
img.save(OUT)
print(f"Saved {OUT}  {img.size}")
