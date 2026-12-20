from PIL import Image, ImageDraw, ImageFont, ImageFilter
c = Image.open('assets/carte/c12.webp').convert('RGB')
d = ImageDraw.Draw(c)
px = c.load()
def fill(box, ref):
    col = px[ref]; d.rectangle(box, fill=col)
# titolo
d.rectangle((38, 26, 284, 70), fill=(206, 29, 16))
fb = ImageFont.truetype('assets/font/Bangers-Regular.ttf', 34)
def centro(txt, f, y, col, x0=0, x1=320, stroke=0, sc=None):
    w = d.textlength(txt, font=f); d.text(((x0+x1-w)/2, y), txt, font=f, fill=col, stroke_width=stroke, stroke_fill=sc)
centro("TUTTI A CASA!", fb, 30, (255, 222, 60), stroke=2, sc=(110, 20, 20))
# effetto di sopra
d.rectangle((66, 86, 290, 114), fill=(222, 204, 172))
fs = ImageFont.truetype('assets/font/BarlowCondensed-Bold.ttf', 17)
centro("LE CARTE DIETRO L'ULTIMO CAVALLO", fs, 84, (60, 40, 20), 62, 296)
centro("TORNANO NEL MAZZO", fs, 99, (60, 40, 20), 62, 296)
# foto
r = Image.open('assets/ritratti/ventresca.webp').convert('RGB')
x0, y0, x1, y1 = 24, 127, 296, 368
w, h = x1-x0, y1-y0
s = max(w/r.width, h/r.height); r = r.resize((int(r.width*s)+1, int(r.height*s)+1), Image.LANCZOS)
r = r.crop(((r.width-w)//2, 0, (r.width-w)//2 + w, h))
c.paste(r, (x0, y0))
# effetto di sotto
d.rectangle((40, 382, 280, 446), fill=(218, 196, 158))
fg = ImageFont.truetype('assets/font/Bangers-Regular.ttf', 40)
centro("CAVALLO +1", fg, 384, (70, 45, 15))
fz = ImageFont.truetype('assets/font/BarlowCondensed-Bold.ttf', 16)
d.rounded_rectangle((92, 428, 228, 446), 8, fill=(236, 222, 196), outline=(70, 45, 15), width=2)
centro("SCARTA DOPO L'USO", fz, 427, (40, 28, 10))
c.save('assets/carte/c33.webp', quality=90)
c.crop((0, 341, 320, 494)).save('assets/carte/s33.webp', quality=90)
c.resize((240, 370), Image.LANCZOS).save('web/img/carte/c33.webp', quality=88)
c.crop((0, 341, 320, 494)).resize((200, 96), Image.LANCZOS).save('web/img/carte/s33.webp', quality=88)
c.save('/tmp/c33.png')
