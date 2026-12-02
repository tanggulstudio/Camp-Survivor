"""Builds the app icons from the desktop build's icon (../../desktop/icon.png, 512x512):
  assets/icon.png        project icon (window, web, Android launcher)
  assets/icon.ico        Windows exe icon, 16-256 px
  assets/icon_fg.png     Android adaptive icon foreground (picture inside the 66 % safe zone)
  assets/icon_bg.png     Android adaptive icon background (plain dark green, the game's clear colour)
Run from godot/game:  python tools/make_icon.py   (needs Pillow)
"""
import os
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(HERE)
SRC = os.path.join(GAME, '..', '..', 'desktop', 'icon.png')
OUT = os.path.join(GAME, 'assets')

src = Image.open(SRC).convert('RGBA')
src.save(os.path.join(OUT, 'icon.png'))
src.save(os.path.join(OUT, 'icon.ico'), sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])

# adaptive icon: 432 px canvas, the picture scaled into the middle 66 %
fg = Image.new('RGBA', (432, 432), (0, 0, 0, 0))
inner = src.resize((288, 288), Image.LANCZOS)
fg.paste(inner, (72, 72), inner)
fg.save(os.path.join(OUT, 'icon_fg.png'))
Image.new('RGBA', (432, 432), (14, 25, 18, 255)).save(os.path.join(OUT, 'icon_bg.png'))
print('icons written to', OUT)
