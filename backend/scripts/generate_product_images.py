#!/usr/bin/env python3
"""Generate clean, distinct product images served by the M2 backend (/uploads)."""
from PIL import Image, ImageDraw, ImageFont

OUT = "backend/uploads"
SIZE = 512

PRODUCTS = {
    "laptop.png":       {"name": "Power Laptop",        "color": (33, 150, 243), "icon": "💻", "label": "Laptop",        "price": "$899"},
    "phone.png":        {"name": "Smartphone Pro",       "color": (108, 117, 189), "icon": "📱", "label": "Phone",        "price": "$499"},
    "headphones.png":   {"name": "Wireless Headphones",  "color": (156, 39, 176),  "icon": "🎧", "label": "Headphones",     "price": "$129"},
    "tv.png":           {"name": "Smart TV 55\"",        "color": (233, 30, 99),   "icon": "📺", "label": "TV",           "price": "$649"},
    "sofa.png":         {"name": "Modern Sofa Set",      "color": (0, 150, 136),   "icon": "🛋️", "label": "Sofa",         "price": "$1299"},
    "book.png":         {"name": "Bestseller Novel",     "color": (255, 152, 0),   "icon": "📚", "label": "Book",         "price": "$14"},
    "watch.png":        {"name": "Fitness Watch",        "color": (230, 0, 0),     "icon": "⌚", "label": "Watch",        "price": "$89"},
    "hoodie.png":       {"name": "Casual Hoodie",        "color": (121, 85, 72),   "icon": "🧥", "label": "Hoodie",       "price": "$39"},
}


def _font(size, bold=False):
    paths = [
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf" if bold
        else "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold
        else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    ]
    for p in paths:
        try:
            return ImageFont.truetype(p, size)
        except Exception:
            pass
    return ImageFont.load_default()


def _text_box(img, draw, text, font, y, fill):
    w = draw.textlength(text, font=font)
    x = (SIZE - w) / 2
    draw.text((x, y), text, fill=fill, font=font)
    return y + font.size + 8


def build(meta):
    img = Image.new("RGB", (SIZE, SIZE), meta["color"])
    draw = ImageDraw.Draw(img)

    # soft white vignette card behind content
    card_w, card_h = 340, 430
    cx = (SIZE - card_w) // 2
    draw.rounded_rectangle([cx, 60, cx + card_w, 60 + card_h],
                           radius=22, fill=(255, 255, 255, 220))

    y = _text_box(img, draw, meta["icon"], _font(120), 170, (255, 255, 255, 235))
    y = _text_box(img, draw, meta["label"], _font(34, bold=True), y - 30, (30, 30, 36, 255))
    y = _text_box(img, draw, meta["price"], _font(28, bold=True), y, meta["color"])
    _text_box(img, draw, meta["name"], _font(20), y, (90, 90, 100, 255))

    return img


def main():
    for fname, meta in PRODUCTS.items():
        build(meta).save(f"{OUT}/{fname}")
        print(f"generated {fname}")


if __name__ == "__main__":
    main()
