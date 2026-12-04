"""Draw the gamepad button pictures used in the button hints (assets/ui/pad/*.png).

    python tools/make_pad_glyphs.py

Xbox-style layout (Steam Deck uses the same letters): A green, B red, X blue, Y yellow, bumpers, sticks,
the D-pad arrows, View (select) and Menu (start). Drawn with Pillow at 4x and scaled down, 48 px tall.
Made by this script (no outside art).
"""
import os

from PIL import Image, ImageDraw, ImageFont

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "ui", "pad")
S = 4
H = 48
FONT = None
for f in [r"C:\Windows\Fonts\arialbd.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"]:
    if os.path.exists(f):
        FONT = f
        break


def font(px):
    return ImageFont.truetype(FONT, px * S) if FONT else ImageFont.load_default()


def save(img, name):
    img = img.resize((img.width // S, img.height // S), Image.LANCZOS)
    img.save(os.path.join(OUT, name + ".png"))


def face(name, letter, col):
    w = H * S
    im = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([2 * S, 2 * S, w - 2 * S, w - 2 * S], fill=(30, 30, 34, 255), outline=(235, 235, 235, 255), width=3 * S)
    f = font(26)
    tw = d.textbbox((0, 0), letter, font=f)
    d.text(((w - (tw[2] - tw[0])) / 2 - tw[0], (w - (tw[3] - tw[1])) / 2 - tw[1]), letter, font=f, fill=col)
    save(im, name)


def pill(name, text):
    w, h = int(H * 1.5) * S, H * S
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([2 * S, 6 * S, w - 2 * S, h - 6 * S], radius=10 * S, fill=(30, 30, 34, 255), outline=(235, 235, 235, 255), width=3 * S)
    f = font(19)
    tw = d.textbbox((0, 0), text, font=f)
    d.text(((w - (tw[2] - tw[0])) / 2 - tw[0], (h - (tw[3] - tw[1])) / 2 - tw[1]), text, font=f, fill=(240, 240, 240, 255))
    save(im, name)


def dpad(name, which):
    w = H * S
    im = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    a, b = w * 0.34, w * 0.66
    cross = [(a, 3 * S), (b, 3 * S), (b, a), (w - 3 * S, a), (w - 3 * S, b), (b, b), (b, w - 3 * S), (a, w - 3 * S), (a, b), (3 * S, b), (3 * S, a), (a, a)]
    d.polygon(cross, fill=(30, 30, 34, 255), outline=(235, 235, 235, 255), width=3 * S)
    arm = {"up": [a, 3 * S, b, a], "down": [a, b, b, w - 3 * S], "left": [3 * S, a, a, b], "right": [b, a, w - 3 * S, b]}[which]
    d.rectangle([arm[0] + 3 * S, arm[1] + 3 * S, arm[2] - 3 * S, arm[3] - 3 * S], fill=(255, 210, 122, 255))
    save(im, name)


def icon(name, kind):
    w = H * S
    im = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([2 * S, 2 * S, w - 2 * S, w - 2 * S], fill=(30, 30, 34, 255), outline=(235, 235, 235, 255), width=3 * S)
    c = (240, 240, 240, 255)
    if kind == "menu":
        for i in range(3):
            y = w * (0.35 + 0.15 * i)
            d.rectangle([w * 0.3, y - 2 * S, w * 0.7, y + 2 * S], fill=c)
    else:
        d.rectangle([w * 0.28, w * 0.3, w * 0.58, w * 0.56], outline=c, width=3 * S)
        d.rectangle([w * 0.42, w * 0.44, w * 0.72, w * 0.7], outline=c, width=3 * S)
    save(im, name)


def main():
    os.makedirs(OUT, exist_ok=True)
    face("a", "A", (110, 210, 110, 255))
    face("b", "B", (240, 90, 80, 255))
    face("x", "X", (90, 150, 250, 255))
    face("y", "Y", (250, 210, 70, 255))
    pill("lb", "LB")
    pill("rb", "RB")
    pill("lt", "LT")
    pill("rt", "RT")
    face("ls", "L", (220, 220, 220, 255))
    face("rs", "R", (220, 220, 220, 255))
    for k in ["up", "down", "left", "right"]:
        dpad("dpad_" + k, k)
    icon("start", "menu")
    icon("select", "view")
    print("wrote", len(os.listdir(OUT)), "files to", OUT)


if __name__ == "__main__":
    main()
