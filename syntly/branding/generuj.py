"""Generuje ikony i logo Syntly Desk ze znaku S (ten sam co na syntly.pl).
Uruchom: python3 syntly/branding/generuj.py  (wymaga: cairocffi, Pillow, czcionka Inter)
"""
import io, math, os, sys
import cairocffi as cairo
from PIL import Image, ImageDraw, ImageFont

GRANAT = (0x0B / 255, 0x1D / 255, 0x36 / 255)
NIEBIESKI = (0x5A / 255, 0xA9 / 255, 0xE6 / 255)
TU = os.path.dirname(os.path.abspath(__file__))
WYJ = os.path.join(TU, "pliki")


def znak(ctx, gora=GRANAT, dol=NIEBIESKI):
    """Znak S w układzie 0..100 (jak SVG na stronie)."""
    ctx.set_line_width(17)
    ctx.set_line_cap(cairo.LINE_CAP_BUTT)
    ctx.set_source_rgb(*gora)
    ctx.move_to(78, 20); ctx.line_to(36, 20)
    ctx.arc_negative(36, 35, 15, -math.pi / 2, math.pi / 2)
    ctx.line_to(50, 50); ctx.stroke()
    ctx.arc(78, 20, 8.5, 0, 2 * math.pi); ctx.fill()
    ctx.set_source_rgb(*dol)
    ctx.move_to(49.5, 50); ctx.line_to(64, 50)
    ctx.arc(64, 65, 15, -math.pi / 2, math.pi / 2)
    ctx.line_to(22, 80); ctx.stroke()
    ctx.arc(22, 80, 8.5, 0, 2 * math.pi); ctx.fill()


def ikona(n, tlo=True, gora=GRANAT, dol=NIEBIESKI):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, n, n)
    c = cairo.Context(s)
    if tlo:
        r = n * 0.22
        c.new_sub_path()
        c.arc(n - r, r, r, -math.pi / 2, 0)
        c.arc(n - r, n - r, r, 0, math.pi / 2)
        c.arc(r, n - r, r, math.pi / 2, math.pi)
        c.arc(r, r, r, math.pi, 3 * math.pi / 2)
        c.close_path()
        c.set_source_rgb(1, 1, 1)
        c.fill()
    m = 0.15 if tlo else 0.04
    c.translate(n * m, n * m)
    c.scale(n * (1 - 2 * m) / 100, n * (1 - 2 * m) / 100)
    znak(c, gora, dol)
    buf = io.BytesIO()
    s.write_to_png(buf)
    return Image.open(io.BytesIO(buf.getvalue())).convert("RGBA")


def ico(sciezka, rozmiary):
    obrazy = [ikona(n) for n in rozmiary]
    obrazy[-1].save(sciezka, format="ICO", sizes=[(n, n) for n in rozmiary],
                    append_images=obrazy[:-1])


def czcionka(px):
    for f in ("/usr/share/fonts/opentype/inter/InterDisplay-SemiBold.otf",
              "/usr/share/fonts/opentype/inter/Inter-SemiBold.otf"):
        if os.path.exists(f):
            return ImageFont.truetype(f, px)
    sys.exit("Brak czcionki Inter")


def png(surface):
    buf = io.BytesIO()
    surface.write_to_png(buf)
    return Image.open(io.BytesIO(buf.getvalue())).convert("RGBA")


def ikona_mac(n):
    """Ikona w stylu macOS: zaokrąglony kwadrat 824/1024 z marginesem i delikatnym cieniem."""
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, n, n)
    c = cairo.Context(s)
    k = n / 1024
    x0, w, r = 100 * k, 824 * k, 185 * k

    def ksztalt(dy=0.0):
        c.new_sub_path()
        c.arc(x0 + w - r, x0 + r + dy, r, -math.pi / 2, 0)
        c.arc(x0 + w - r, x0 + w - r + dy, r, 0, math.pi / 2)
        c.arc(x0 + r, x0 + w - r + dy, r, math.pi / 2, math.pi)
        c.arc(x0 + r, x0 + r + dy, r, math.pi, 3 * math.pi / 2)
        c.close_path()

    for i in range(8, 0, -1):
        ksztalt(dy=10 * k)
        c.set_source_rgba(0, 0, 0, 0.035)
        c.set_line_width(i * 3 * k)
        c.stroke()
    ksztalt()
    c.set_source_rgb(1, 1, 1)
    c.fill_preserve()
    c.set_source_rgba(0, 0, 0, 0.08)
    c.set_line_width(2 * k)
    c.stroke()
    m = x0 + w * 0.17
    c.translate(m, m)
    c.scale(w * 0.66 / 100, w * 0.66 / 100)
    znak(c)
    return png(s)


def zasobnik_mac(n):
    """Ikona paska menu macOS: czarny znak na przezroczystym tle (macOS sam dobiera kolor)."""
    return ikona(n, tlo=False, gora=(0, 0, 0), dol=(0, 0, 0))


def logo(sciezka, kolor_tekstu, w=300, h=60):
    skala = 4
    W, H = w * skala, h * skala
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    jasny = kolor_tekstu[0] > 128
    z = ikona(H, tlo=False, gora=(1, 1, 1) if jasny else GRANAT)
    im.alpha_composite(z, (0, 0))
    d = ImageDraw.Draw(im)
    f = czcionka(int(H * 0.5))
    tekst = "Syntly Desk"
    bb = d.textbbox((0, 0), tekst, font=f)
    x = H + int(H * 0.18)
    y = (H - (bb[3] - bb[1])) // 2 - bb[1]
    d.text((x, y), tekst, font=f, fill=kolor_tekstu)
    szer = min(W, x + bb[2] + skala * 4)
    im = im.crop((0, 0, szer, H)).resize((szer // skala, h), Image.LANCZOS)
    im.save(sciezka)


def etykieta(sciezka):
    skala = 4
    im = Image.new("RGBA", (96 * skala, 32 * skala), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    f = czcionka(15 * skala)
    bb = d.textbbox((0, 0), "Syntly Desk", font=f)
    d.text(((im.width - bb[2]) // 2, (im.height - (bb[3] - bb[1])) // 2 - bb[1]),
           "Syntly Desk", font=f, fill=(11, 29, 54, 255))
    im.resize((96, 32), Image.LANCZOS).save(sciezka)


SVG = ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">'
       '<path d="M78 20 H36 A15 15 0 0 0 36 50 H50" fill="none" stroke="#0B1D36" stroke-width="17"/>'
       '<path d="M49.5 50 H64 A15 15 0 0 1 64 80 H22" fill="none" stroke="#5AA9E6" stroke-width="17"/>'
       '<circle cx="78" cy="20" r="8.5" fill="#0B1D36"/><circle cx="22" cy="80" r="8.5" fill="#5AA9E6"/></svg>\n')

if __name__ == "__main__":
    os.makedirs(WYJ, exist_ok=True)
    ICO = [16, 20, 24, 32, 40, 48, 64, 96, 128, 256]
    ikona(1024).save(f"{WYJ}/icon.png")
    ikona(512).save(f"{WYJ}/icon-512.png")
    for n, nazwa in ((32, "32x32"), (64, "64x64"), (128, "128x128"), (256, "128x128@2x")):
        ikona(n).save(f"{WYJ}/{nazwa}.png")
    ico(f"{WYJ}/icon.ico", ICO)
    ico(f"{WYJ}/tray-icon.ico", [16, 20, 24, 32])
    logo(f"{WYJ}/logo_light.png", (11, 29, 54, 255))
    logo(f"{WYJ}/logo_dark.png", (255, 255, 255, 255))
    etykieta(f"{WYJ}/label.png")
    open(f"{WYJ}/icon.svg", "w").write(SVG)
    mac = ikona_mac(1024)
    mac.save(f"{WYJ}/mac-icon.png")
    mac.save(f"{WYJ}/AppIcon.icns", format="ICNS")
    zasobnik_mac(60).save(f"{WYJ}/mac-tray-dark-x2.png")
    zasobnik_mac(48).save(f"{WYJ}/mac-tray-light-x2.png")
    print("OK:", sorted(os.listdir(WYJ)))
