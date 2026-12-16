# Resize/recompress JPEG textures in place. usage: shrink_tex.py <maxsize> <quality> dir...
import sys, os
from PIL import Image
size, q = int(sys.argv[1]), int(sys.argv[2])
for d in sys.argv[3:]:
    for root, _, files in os.walk(d):
        for f in files:
            if not f.lower().endswith((".jpg", ".jpeg")): continue
            p = os.path.join(root, f)
            im = Image.open(p)
            if max(im.size) > size:
                im = im.resize((size, size * im.size[1] // im.size[0]), Image.LANCZOS)
            im.convert("RGB").save(p, "JPEG", quality=q, optimize=True)
