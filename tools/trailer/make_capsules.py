"""Monta as imagens da página da Steam (cápsulas, capa da biblioteca, logo, fundo) a partir
da arte de capa que o diretor do trailer grava (scripts/tests/trailer.gd, key_*.png).

    python tools/trailer/make_capsules.py <pasta user://trailer> <pasta de saída>

Precisa do pillow. Os tamanhos são os que a Steam pede em "Recursos gráficos".
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FONT = os.path.join(ROOT, "assets", "fonts", "LilitaOne-Regular.ttf")
MUSTARD = (255, 194, 46)
MUSTARD_DARK = (232, 150, 24)
INK = (41, 23, 15)
CREAM = (255, 242, 209)
RED = (226, 74, 66)


def logo(width, tagline=False):
    """O nome do jogo como na tela de abertura: letras mostarda gordas com contorno escuro,
    uma sombra dura embaixo e um brilho em cima. Devolve RGBA com `width` px de largura."""
    scale = 4  # desenha grande e reduz: contorno liso
    size = 400
    font = ImageFont.truetype(FONT, size)
    stroke = 44
    text = "PINGUÇO"
    box = font.getbbox(text, stroke_width=stroke)
    w, h = box[2] - box[0] + 80, box[3] - box[1] + 120
    im = Image.new("RGBA", (w, h + (150 if tagline else 0)), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    x, y = 40 - box[0], 30 - box[1]
    d.text((x, y + 34), text, font=font, fill=INK, stroke_width=stroke, stroke_fill=INK)  # sombra dura
    d.text((x, y), text, font=font, fill=MUSTARD_DARK, stroke_width=stroke, stroke_fill=INK)
    # miolo mais claro deslocado para cima = volume de adesivo
    top = Image.new("RGBA", im.size, (0, 0, 0, 0))
    ImageDraw.Draw(top).text((x, y - 12), text, font=font, fill=MUSTARD)
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).text((x, y), text, font=font, fill=255)
    im.paste(top, (0, 0), Image.composite(top.getchannel("A"), Image.new("L", im.size, 0), mask))
    if tagline:
        f2 = ImageFont.truetype(FONT, 104)
        t = "Encha o copo. Esvazie o juízo."
        tw = d.textlength(t, font=f2)
        d.text(((w - tw) / 2, h + 6), t, font=f2, fill=CREAM, stroke_width=16, stroke_fill=INK)
    del scale
    k = width / im.width
    return im.resize((width, max(1, round(im.height * k))), Image.LANCZOS)


def cover(im, size, focus=(0.5, 0.5)):
    """Recorta `im` na proporção de `size` em volta do ponto de interesse e redimensiona."""
    w, h = size
    k = max(w / im.width, h / im.height)
    cw, ch = w / k, h / k
    x = min(max(focus[0] * im.width - cw / 2, 0), im.width - cw)
    y = min(max(focus[1] * im.height - ch / 2, 0), im.height - ch)
    return im.resize(size, Image.LANCZOS, box=(x, y, x + cw, y + ch)).convert("RGB")


def shade(im, y0, y1, strength=0.78, color=(28, 12, 8)):
    """Escurece de y0 (nada) até y1 (cheio), em fração da altura: a faixa onde vai o logo."""
    w, h = im.size
    grad = Image.new("L", (1, h), 0)
    for y in range(h):
        t = (y / h - y0) / (y1 - y0) if y1 != y0 else 1.0
        grad.putpixel((0, y), int(255 * strength * min(max(t, 0.0), 1.0)))
    im.paste(Image.new("RGB", im.size, color), (0, 0), grad.resize((w, h)))
    return im


def put_logo(im, width_frac, center, tagline=False):
    lg = logo(round(im.width * width_frac), tagline)
    im.paste(lg, (round(center[0] * im.width - lg.width / 2), round(center[1] * im.height - lg.height / 2)), lg)
    return im


def main():
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)

    def art(name):
        return Image.open(os.path.join(src, "key_%s.png" % name)).convert("RGB")

    wide, hero, vert = art("boteco_fregueses"), art("boteco_hero"), art("boteco_vertical")
    jobs = {
        # nome: (arte, tamanho, foco, sombra (y0, y1), largura do logo, centro do logo)
        "header_capsule_920x430": (wide, (920, 430), (0.5, 0.42), (0.38, 1.0), 0.66, (0.5, 0.74)),
        "main_capsule_1232x706": (wide, (1232, 706), (0.5, 0.45), (0.45, 1.0), 0.62, (0.5, 0.78)),
        "small_capsule_462x174": (wide, (462, 174), (0.5, 0.4), (-0.6, 0.9), 0.78, (0.5, 0.52)),
        "vertical_capsule_748x896": (vert, (748, 896), (0.5, 0.42), (0.5, 1.0), 0.9, (0.5, 0.84)),
        "library_capsule_600x900": (vert, (600, 900), (0.5, 0.42), (0.52, 1.0), 0.9, (0.5, 0.85)),
        "library_header_920x430": (wide, (920, 430), (0.5, 0.42), (0.38, 1.0), 0.66, (0.5, 0.74)),
    }
    for name, (im, size, focus, sh, lw, lc) in jobs.items():
        big = (size[0] * 2, size[1] * 2)  # compõe em dobro e reduz
        c = shade(cover(im, big, focus), sh[0], sh[1])
        put_logo(c, lw, lc)
        c.resize(size, Image.LANCZOS).save(os.path.join(out, name + ".png"))
    # capa larga da biblioteca: só a arte, sem logo nem texto (regra da Steam)
    cover(hero, (3840, 1240)).save(os.path.join(out, "library_hero_3840x1240.png"))
    # logo com fundo transparente
    canvas = Image.new("RGBA", (1280, 720), (0, 0, 0, 0))
    lg = logo(1080)
    canvas.paste(lg, ((1280 - lg.width) // 2, (720 - lg.height) // 2), lg)
    canvas.save(os.path.join(out, "library_logo_1280x720.png"))
    # fundo da página: a arte suavizada (a Steam ainda escurece por cima)
    bg = cover(art("boteco_bar_wide"), (1438, 810)).filter(ImageFilter.GaussianBlur(2))
    shade(bg, -1.0, 1.0, 0.35).save(os.path.join(out, "page_background_1438x810.png"))
    for f in sorted(os.listdir(out)):
        print(f)


if __name__ == "__main__":
    main()
