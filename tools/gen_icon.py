"""  
Generate a 1024x1024 Ateno app icon PNG.

Logo geometry mirrors ateno_logo.dart (SVG viewBox 200x200):
  Top bar:    x=50  y=54   w=100  h=36  rx=18  alpha=70%   (centred)
  Bottom bar: x=38  y=110  w=124  h=36  rx=18  alpha=100%  (centred)
Gradient: #667EEA (top-left) -> #764BA2 (bottom-right)
"""
import numpy as np
from PIL import Image, ImageDraw

SIZE = 1024
OUT  = "assets/app_icon.png"

# ── Diagonal gradient background #667EEA → #764BA2 ──────────────────────────
c1 = np.array([0x66, 0x7E, 0xEA], dtype=np.float32)
c2 = np.array([0x76, 0x4B, 0xA2], dtype=np.float32)

xx, yy = np.meshgrid(np.linspace(0, 1, SIZE), np.linspace(0, 1, SIZE))
t = ((xx + yy) / 2)[..., np.newaxis]
bg_rgb  = (c1 * (1 - t) + c2 * t).astype(np.uint8)
bg_rgba = np.concatenate([bg_rgb, np.full((SIZE, SIZE, 1), 255, np.uint8)], axis=2)
img = Image.fromarray(bg_rgba, "RGBA")

# ── White logo bars ───────────────────────────────────────────────────────────
s = SIZE / 200.0  # scale: SVG viewBox 200x200 → 1024x1024

overlay = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
draw    = ImageDraw.Draw(overlay)

# Top bar  (semi-transparent, centred)
draw.rounded_rectangle(
    [50*s, 54*s, (50+100)*s, (54+36)*s],
    radius=18*s,
    fill=(255, 255, 255, int(0.70 * 255)),
)
# Bottom bar  (fully opaque, centred)
draw.rounded_rectangle(
    [38*s, 110*s, (38+124)*s, (110+36)*s],
    radius=18*s,
    fill=(255, 255, 255, 255),
)

img = Image.alpha_composite(img, overlay)
img.save(OUT)
print(f"Saved {OUT}  {img.size}")
