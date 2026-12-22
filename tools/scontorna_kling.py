"""Video di Kling (sfondo verde) -> WebP animato trasparente 400x500 per il commentatore.
Come in Mercante in Fiera: 10 fotogrammi al secondo, avanti e indietro (così il giro si chiude senza scatti).
uso: python3 tools/scontorna_kling.py video.mp4 web/avatar/anim/nome.webp"""
import subprocess, sys
import numpy as np
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
W, H = 400, 500
raw = subprocess.run(["ffmpeg", "-v", "error", "-i", src, "-vf", f"fps=10,scale={W}:{H}:flags=lanczos",
                      "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True, check=True).stdout
fr = np.frombuffer(raw, np.uint8).reshape(-1, H, W, 3)
out = []
for f in fr:
    a = f.astype(np.int16)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    # quanto il pixel è "verde dello sfondo": verde molto acceso e molto più del rosso e del blu
    d = g - np.maximum(r, b)
    k = np.clip((d - 60) / 70.0, 0, 1) * np.clip((g - 120) / 60.0, 0, 1)
    alpha = (1 - k) * 255
    # niente verde che sbava sui bordi
    g2 = np.where(k > 0, np.minimum(g, np.maximum(r, b) + 10), g)
    rgba = np.dstack([r, g2, b, alpha]).clip(0, 255).astype(np.uint8)
    out.append(Image.fromarray(rgba, "RGBA"))
seq = out + out[-2:0:-1]
seq[0].save(dst, save_all=True, append_images=seq[1:], duration=100, loop=0, quality=80, method=4)
print(dst, len(seq))
