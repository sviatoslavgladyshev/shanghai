"""
Generate dark-mode iOS app icon sizes from assets/app_icon_dark.png
and update ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json
to include both light and dark variants for iOS 13+ dark mode.
"""
import json, os
from PIL import Image

SRC   = "assets/app_icon_dark.png"
DEST  = "ios/Runner/Assets.xcassets/AppIcon.appiconset"
CONTENTS = os.path.join(DEST, "Contents.json")

# All icon entries (light icons are already in DEST)
ICONS = [
    {"size": "20x20",       "idiom": "iphone", "scale": "2x"},
    {"size": "20x20",       "idiom": "iphone", "scale": "3x"},
    {"size": "29x29",       "idiom": "iphone", "scale": "1x"},
    {"size": "29x29",       "idiom": "iphone", "scale": "2x"},
    {"size": "29x29",       "idiom": "iphone", "scale": "3x"},
    {"size": "40x40",       "idiom": "iphone", "scale": "2x"},
    {"size": "40x40",       "idiom": "iphone", "scale": "3x"},
    {"size": "60x60",       "idiom": "iphone", "scale": "2x"},
    {"size": "60x60",       "idiom": "iphone", "scale": "3x"},
    {"size": "20x20",       "idiom": "ipad",   "scale": "1x"},
    {"size": "20x20",       "idiom": "ipad",   "scale": "2x"},
    {"size": "29x29",       "idiom": "ipad",   "scale": "1x"},
    {"size": "29x29",       "idiom": "ipad",   "scale": "2x"},
    {"size": "40x40",       "idiom": "ipad",   "scale": "1x"},
    {"size": "40x40",       "idiom": "ipad",   "scale": "2x"},
    {"size": "76x76",       "idiom": "ipad",   "scale": "1x"},
    {"size": "76x76",       "idiom": "ipad",   "scale": "2x"},
    {"size": "83.5x83.5",   "idiom": "ipad",   "scale": "2x"},
    {"size": "1024x1024",   "idiom": "ios-marketing", "scale": "1x"},
]

src_img = Image.open(SRC).convert("RGBA")
dark_entries = []

for entry in ICONS:
    w_str, h_str = entry["size"].split("x")
    w = float(w_str)
    scale = int(entry["scale"].replace("x", ""))
    px = round(w * scale)
    
    dark_name = f"Dark-Icon-App-{entry['size']}@{entry['scale']}-{entry['idiom']}.png"
    
    resized = src_img.resize((px, px), Image.LANCZOS)
    resized.save(os.path.join(DEST, dark_name))
    
    dark_entries.append({
        "appearances": [{"appearance": "luminosity", "value": "dark"}],
        "filename": dark_name,
        "idiom": entry["idiom"],
        "scale": entry["scale"],
        "size": entry["size"],
    })
    print(f"  {dark_name}  ({px}x{px})")

# Read existing Contents.json and append dark entries
with open(CONTENTS, "r") as f:
    contents = json.load(f)

# Remove any previously added dark entries to avoid duplicates
contents["images"] = [img for img in contents["images"] 
                      if not img.get("filename", "").startswith("Dark-")]
contents["images"].extend(dark_entries)

with open(CONTENTS, "w") as f:
    json.dump(contents, f, indent=2)

print(f"\nUpdated {CONTENTS} with {len(dark_entries)} dark mode entries.")
