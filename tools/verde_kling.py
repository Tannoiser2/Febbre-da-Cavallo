"""Prepara le immagini di partenza per Kling: la posa su sfondo verde 1024x1280, nella stessa
posizione usata per le animazioni di Mercante in Fiera (così combaciano con la posa ferma)."""
import sys
from PIL import Image
W, H = 1024 / 1.3527, 1280 / 1.3516
OX, OY = 0.1757 * W, 0.1964 * H
for n in sys.argv[1:]:
    p = Image.open(f"web/avatar/{n}.webp").convert("RGBA").resize((round(W), round(H)), Image.LANCZOS)
    c = Image.new("RGBA", (1024, 1280), (0, 255, 1, 255))
    c.alpha_composite(p, (round(OX), round(OY)))
    c.convert("RGB").save(f"kling/{n}_verde.jpg", quality=95)
