#!/usr/bin/env python3
"""Generate designed product artwork for the M2 catalogue.

Creates dark studio-style product illustrations (drawn with PIL) in
backend/uploads/. These are branded placeholder artworks for seed/demo
products — sellers replace them with real photos via product upload.

Regenerate:  python3 backend/scripts/generate_product_images.py
"""
from PIL import Image, ImageDraw, ImageFilter

OUT = "backend/uploads"
SIZE = 900

# key -> (display detail drawn, bg gradient top, bg bottom, accent)
PRODUCTS = {
    "laptop.png": ("laptop", (38, 32, 78), (14, 12, 30), (124, 58, 237)),
    "phone.png": ("phone", (30, 41, 82), (10, 14, 28), (59, 130, 246)),
    "headphones.png": ("headphones", (48, 24, 84), (16, 10, 32), (168, 85, 247)),
    "tv.png": ("tv", (24, 36, 64), (8, 12, 24), (56, 189, 248)),
    "smartwatch.png": ("watch", (40, 30, 70), (12, 10, 26), (249, 115, 140)),
    "earbuds.png": ("earbuds", (52, 36, 84), (18, 12, 34), (196, 181, 253)),
    "sofa.png": ("sofa", (52, 44, 72), (20, 18, 30), (148, 163, 184)),
    "lamp.png": ("lamp", (64, 48, 32), (24, 18, 12), (251, 191, 36)),
    "book.png": ("book", (66, 38, 30), (26, 14, 12), (251, 146, 60)),
    "hoodie.png": ("hoodie", (44, 52, 74), (16, 20, 32), (96, 165, 250)),
    "sneakers.png": ("sneakers", (70, 30, 52), (28, 12, 24), (244, 114, 182)),
    "backpack.png": ("backpack", (44, 36, 66), (16, 14, 28), (167, 139, 250)),
    "sunglasses.png": ("sunglasses", (36, 48, 60), (12, 18, 26), (45, 212, 191)),
    "serum.png": ("bottle", (62, 40, 56), (24, 16, 22), (240, 171, 252)),
    "dumbbell.png": ("dumbbell", (34, 44, 52), (12, 16, 20), (45, 212, 191)),
    "blocks.png": ("blocks", (66, 54, 30), (26, 20, 12), (251, 191, 36)),
}


def vgrad(size, top, bottom):
    img = Image.new("RGB", (size, size), top)
    d = ImageDraw.Draw(img)
    for y in range(size):
        t = y / size
        c = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        d.line([(0, y), (size, y)], fill=c)
    return img


def backdrop(size, top, bottom, accent):
    img = vgrad(size, top, bottom)
    glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    r = size // 2
    gd.ellipse([size // 2 - r, size // 2 - r, size // 2 + r, size // 2 + r],
               fill=accent + (70,))
    glow = glow.filter(ImageFilter.GaussianBlur(160))
    img = Image.alpha_composite(img.convert("RGBA"), glow).convert("RGB")
    d = ImageDraw.Draw(img, "RGBA")
    # floor shadow + horizon glow line
    d.ellipse([size * 0.22, size * 0.76, size * 0.78, size * 0.84], fill=(0, 0, 0, 90))
    d.ellipse([size * 0.30, size * 0.78, size * 0.70, size * 0.82], fill=(0, 0, 0, 90))
    return img, d


def rr(d, box, radius, **kw):
    d.rounded_rectangle(box, radius=radius, **kw)


# ---------------- individual illustrations (centered ~900px canvas) --------
def draw_headphones(d):
    d.arc([250, 210, 650, 560], start=180, end=360, fill=(232, 232, 240), width=42)
    d.arc([250, 210, 650, 560], start=180, end=360, fill=(124, 58, 237), width=14)
    rr(d, [212, 400, 322, 580], 34, fill=(26, 26, 34), outline=(150, 150, 170), width=4)
    rr(d, [578, 400, 688, 580], 34, fill=(26, 26, 34), outline=(150, 150, 170), width=4)
    rr(d, [234, 434, 300, 546], 24, fill=(70, 64, 112))
    rr(d, [600, 434, 666, 546], 24, fill=(70, 64, 112))


def draw_laptop(d):
    rr(d, [218, 262, 682, 568], 18, fill=(22, 22, 30), outline=(160, 160, 180), width=4)
    rr(d, [240, 284, 660, 546], 10, fill=(76, 29, 149))
    d.polygon([(240, 546), (340, 284), (470, 284), (370, 546)], fill=(124, 58, 237))
    d.polygon([(180, 568), (720, 568), (760, 636), (140, 636)], fill=(34, 34, 44), outline=(160, 160, 180))
    rr(d, [376, 578, 524, 596], 8, fill=(90, 90, 110))


def draw_phone(d):
    rr(d, [326, 150, 574, 720], 44, fill=(18, 18, 26), outline=(170, 170, 190), width=5)
    rr(d, [346, 176, 554, 694], 30, fill=(37, 99, 235))
    d.polygon([(346, 500), (460, 176), (554, 176), (554, 420)], fill=(96, 165, 250))
    rr(d, [414, 188, 486, 206], 9, fill=(10, 10, 16))
    d.ellipse([430, 640, 470, 680], fill=(255, 255, 255))


def draw_tv(d):
    rr(d, [150, 270, 750, 590], 16, fill=(14, 14, 20), outline=(150, 150, 170), width=4)
    rr(d, [170, 290, 730, 570], 8, fill=(12, 74, 110))
    d.polygon([(170, 570), (380, 290), (520, 290), (330, 570)], fill=(14, 116, 144))
    d.rectangle([420, 590, 480, 640], fill=(60, 60, 74))
    rr(d, [320, 640, 580, 664], 10, fill=(60, 60, 74))


def draw_watch(d):
    rr(d, [396, 120, 504, 300], 26, fill=(30, 30, 42), outline=(120, 120, 140), width=3)
    rr(d, [396, 600, 504, 780], 26, fill=(30, 30, 42), outline=(120, 120, 140), width=3)
    d.ellipse([300, 300, 600, 600], fill=(16, 16, 22), outline=(190, 190, 205), width=8)
    d.ellipse([330, 330, 570, 570], fill=(30, 27, 55))
    d.line([(450, 450), (450, 380)], fill=(255, 255, 255), width=12)
    d.line([(450, 450), (510, 480)], fill=(244, 114, 182), width=12)
    d.ellipse([438, 438, 462, 462], fill=(255, 255, 255))
    rr(d, [600, 420, 626, 480], 12, fill=(160, 160, 175))


def draw_earbuds(d):
    rr(d, [300, 470, 600, 660], 60, fill=(238, 238, 246), outline=(180, 180, 195), width=4)
    d.line([(300, 545), (600, 545)], fill=(190, 190, 205), width=5)
    d.ellipse([395, 545, 505, 585], fill=(124, 58, 237))
    for cx in (360, 540):
        d.ellipse([cx - 52, 300, cx + 52, 420], fill=(245, 245, 250), outline=(180, 180, 195), width=4)
        d.ellipse([cx - 26, 330, cx + 26, 382], fill=(20, 20, 28))
        rr(d, [cx - 14, 400, cx + 14, 530], 13, fill=(245, 245, 250), outline=(180, 180, 195), width=3)


def draw_sofa(d):
    rr(d, [250, 330, 650, 470], 30, fill=(52, 58, 84))
    rr(d, [270, 360, 440, 470], 22, fill=(66, 74, 104))
    rr(d, [460, 360, 630, 470], 22, fill=(66, 74, 104))
    rr(d, [180, 420, 290, 600], 34, fill=(44, 50, 74))
    rr(d, [610, 420, 720, 600], 34, fill=(44, 50, 74))
    rr(d, [260, 450, 640, 600], 26, fill=(58, 66, 96))
    rr(d, [310, 470, 430, 570], 18, fill=(76, 86, 122))
    rr(d, [470, 470, 590, 570], 18, fill=(76, 86, 122))
    d.rectangle([230, 600, 260, 660], fill=(30, 30, 40))
    d.rectangle([640, 600, 670, 660], fill=(30, 30, 40))


def draw_lamp(d):
    d.polygon([(360, 300), (540, 300), (590, 470), (310, 470)], fill=(251, 191, 36))
    d.polygon([(360, 300), (540, 300), (560, 380), (340, 380)], fill=(253, 224, 71))
    d.rectangle([438, 470, 462, 640], fill=(120, 113, 108))
    rr(d, [350, 640, 550, 676], 18, fill=(87, 83, 78))
    glow = Image.new("RGBA", (900, 900), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([260, 480, 640, 720], fill=(253, 224, 71, 60))
    return glow.filter(ImageFilter.GaussianBlur(40))


def draw_book(d):
    layer = Image.new("RGBA", (900, 900), (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    ld.rectangle([330, 210, 580, 660], fill=(234, 88, 12))
    ld.rectangle([330, 210, 368, 660], fill=(154, 52, 18))
    ld.rectangle([580, 230, 596, 640], fill=(245, 239, 214))
    for i, y in enumerate(range(300, 560, 52)):
        ld.rectangle([400, y, 540 - (i % 2) * 40, y + 16], fill=(255, 237, 213))
    ld.ellipse([420, 460, 500, 540], outline=(255, 237, 213), width=8)
    return layer.rotate(-10, resample=Image.BICUBIC, center=(450, 450))


def draw_hoodie(d):
    d.pieslice([360, 170, 540, 330], start=180, end=360, fill=(59, 130, 246))
    d.ellipse([402, 250, 498, 326], fill=(30, 58, 138))
    d.polygon([(360, 260), (300, 330), (250, 560), (330, 580), (360, 420)], fill=(37, 99, 235))
    d.polygon([(540, 260), (600, 330), (650, 560), (570, 580), (540, 420)], fill=(37, 99, 235))
    d.polygon([(360, 260), (540, 260), (575, 640), (325, 640)], fill=(59, 130, 246))
    rr(d, [390, 520, 510, 620], 16, fill=(30, 64, 175))
    d.rectangle([325, 620, 575, 650], fill=(30, 64, 175))


def draw_sneakers(d):
    d.polygon([(230, 470), (300, 430), (430, 330), (520, 300), (560, 360), (640, 430), (700, 480), (700, 540), (230, 540)], fill=(190, 24, 93))
    d.polygon([(230, 540), (700, 540), (700, 590), (230, 590)], fill=(245, 245, 250))
    d.line([(230, 565), (700, 565)], fill=(219, 39, 119), width=8)
    for x in (430, 480, 530):
        d.line([(x, 400), (x + 60, 420)], fill=(255, 255, 255), width=10)
    d.polygon([(520, 300), (560, 360), (640, 430), (610, 450), (540, 380)], fill=(157, 23, 77))


def draw_backpack(d):
    d.arc([380, 180, 520, 300], start=180, end=360, fill=(76, 29, 149), width=18)
    rr(d, [290, 280, 610, 680], 60, fill=(76, 29, 149))
    rr(d, [290, 280, 610, 400], 55, fill=(109, 40, 217))
    rr(d, [340, 470, 560, 640], 36, fill=(91, 33, 182))
    d.line([(340, 540), (560, 540)], fill=(196, 181, 253), width=8)
    rr(d, [420, 255, 480, 300], 16, fill=(30, 27, 55))
    d.line([(330, 330), (330, 630)], fill=(167, 139, 250), width=10)
    d.line([(570, 330), (570, 630)], fill=(167, 139, 250), width=10)


def draw_sunglasses(d):
    rr(d, [230, 360, 420, 510], 40, fill=(15, 23, 42), outline=(45, 212, 191), width=8)
    rr(d, [480, 360, 670, 510], 40, fill=(15, 23, 42), outline=(45, 212, 191), width=8)
    d.line([(420, 400), (480, 400)], fill=(45, 212, 191), width=12)
    d.line([(230, 380), (160, 340)], fill=(45, 212, 191), width=12)
    d.line([(670, 380), (740, 340)], fill=(45, 212, 191), width=12)
    d.polygon([(260, 390), (330, 390), (290, 470), (255, 470)], fill=(45, 212, 191))
    d.polygon([(510, 390), (580, 390), (540, 470), (505, 470)], fill=(45, 212, 191))


def draw_bottle(d):
    rr(d, [375, 210, 525, 320], 20, fill=(30, 27, 55))
    d.rectangle([420, 320, 480, 380], fill=(240, 171, 252))
    rr(d, [340, 380, 560, 700], 34, fill=(88, 28, 135), outline=(216, 180, 254), width=4)
    rr(d, [375, 460, 525, 580], 16, fill=(250, 245, 255))
    d.ellipse([425, 490, 475, 540], fill=(192, 132, 252))


def draw_dumbbell(d):
    d.rectangle([270, 435, 630, 465], fill=(148, 163, 184))
    for x, w, h in [(270, 44, 200), (322, 36, 260), (366, 30, 310), (534, 30, 310), (574, 36, 260), (618, 44, 200)]:
        rr(d, [x, 450 - h // 2, x + w, 450 + h // 2], 12, fill=(30, 41, 59), outline=(100, 116, 139), width=3)


def draw_blocks(d):
    cols = [(220, 146, 60), (59, 130, 246), (22, 163, 74), (220, 38, 38), (168, 85, 247)]
    pos = [(240, 480), (380, 480), (520, 480), (310, 340), (450, 340)]
    for (x, y), c in zip(pos, cols):
        rr(d, [x, y, x + 140, y + 140], 22, fill=c, outline=(255, 255, 255), width=4)
        d.ellipse([x + 45, y + 45, x + 95, y + 95], outline=(255, 255, 255), width=6)


DRAWERS = {
    "headphones": draw_headphones, "laptop": draw_laptop, "phone": draw_phone,
    "tv": draw_tv, "watch": draw_watch, "earbuds": draw_earbuds,
    "sofa": draw_sofa, "lamp": draw_lamp, "hoodie": draw_hoodie,
    "sneakers": draw_sneakers, "backpack": draw_backpack,
    "sunglasses": draw_sunglasses, "bottle": draw_bottle,
    "dumbbell": draw_dumbbell, "blocks": draw_blocks,
}


def main():
    import os
    os.makedirs(OUT, exist_ok=True)
    for filename, (kind, top, bottom, accent) in PRODUCTS.items():
        img, d = backdrop(SIZE, top, bottom, accent)
        if kind == "book":
            img_rgba = img.convert("RGBA")
            img_rgba.alpha_composite(draw_book(d))
            img = img_rgba.convert("RGB")
            d = ImageDraw.Draw(img)
        elif kind == "lamp":
            glow = draw_lamp(d)
            img = Image.alpha_composite(img.convert("RGBA"), glow).convert("RGB")
            d = ImageDraw.Draw(img)
            draw_lamp(d)  # body on top of its glow
        else:
            DRAWERS[kind](d)
        img.save(f"{OUT}/{filename}", optimize=True)
        print(f"wrote {OUT}/{filename}")


if __name__ == "__main__":
    main()
