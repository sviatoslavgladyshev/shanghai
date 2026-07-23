"""Generate Android adaptive icon foreground: white bars on transparent.
Logo centred (matches gen_icon.py).
"""
from PIL import Image, ImageDraw

SIZE = 1024
OUT  = "assets/app_icon_foreground.png"

s = SIZE / 200.0

img  = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
draw = ImageDraw.Draw(img)

# Top bar (70 % white, centred)
draw.rounded_rectangle(
    [50*s, 54*s, (50+100)*s, (54+36)*s],
    radius=18*s,
    fill=(255, 255, 255, int(0.70 * 255)),
)
# Bottom bar (100 % white, centred)
draw.rounded_rectangle(
    [38*s, 110*s, (38+124)*s, (110+36)*s],
    radius=18*s,
    fill=(255, 255, 255, 255),
)

img.save(OUT)
print(f"Saved {OUT}  {img.size}")
